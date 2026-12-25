# -*- coding: utf-8 -*-
"""zKatana-LF engine: runs the compiled projectdiscovery/katana CLI per job and
normalizes its JSONL output into stable, language-neutral JSON results."""

from __future__ import annotations

import collections
import hashlib
import json
import os
import posixpath
import re
import subprocess
import threading
import time
import uuid
from typing import Any, Dict, List, Tuple
from urllib.parse import parse_qs, urlsplit
from xml.sax.saxutils import escape as xml_escape

from . import __version__, config, proto, rules

STATIC_EXTS = {
    ".js", ".mjs", ".cjs", ".css", ".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg", ".ico", ".bmp",
    ".woff", ".woff2", ".ttf", ".eot", ".otf", ".map", ".mp3", ".mp4", ".webm", ".avi", ".mov",
    ".pdf", ".zip", ".rar", ".7z", ".tar", ".gz", ".xml",
}
PAGE_EXTS = {"", ".html", ".htm", ".php", ".asp", ".aspx", ".jsp", ".shtml"}

CATEGORY_LABELS = ("api", "js", "css", "image", "font", "doc", "archive", "admin", "sensitive", "form", "page", "other")

SENSITIVE_RULES: List[Tuple[str, str, str]] = [
    ("git-exposure", "high", r"(^|/)\.git(/|$)"),
    ("env-exposure", "high", r"(^|/)\.env(\.|$|/)"),
    ("svn-exposure", "medium", r"(^|/)\.svn(/|$)"),
    ("backup-archive", "medium", r"\.(bak|old|orig|swp|tmp|sql|zip|tar|gz|7z|rar)(\?|$)"),
    ("admin-panel", "medium", r"(^|/)(admin|administrator|wp-admin|phpmyadmin|manage|dashboard)(/|$)"),
    ("api-docs", "low", r"(^|/)(swagger(-ui)?(\.html|\.json)?|api-docs|openapi(\.json|\.yaml)?|redoc|graphql)(/|$)"),
    ("debug-endpoint", "medium", r"(^|/)(phpinfo|server-status|debug|trace|actuator|metrics)(/|\.|$)"),
    ("config-file", "low", r"(^|/)(config|configuration|settings)(\.(json|yml|yaml|xml|ini|php)|/)"),
    ("login-page", "info", r"(^|/)(login|signin|sign-in|auth)(/|\.|$)"),
]

SECURITY_HEADERS: List[Tuple[str, str, int]] = [
    ("strict-transport-security", "medium", 12),
    ("content-security-policy", "medium", 20),
    ("x-frame-options", "low", 8),
    ("x-content-type-options", "low", 5),
    ("referrer-policy", "low", 5),
    ("permissions-policy", "info", 2),
]
SEVERITY_ORDER = {"high": 0, "medium": 1, "low": 2, "info": 3}
SEVERITY_WEIGHT = {"high": 25, "medium": 10, "low": 4, "info": 1}


def _host(url: str) -> str:
    try:
        return (urlsplit(url).hostname or "").lower()
    except Exception:  # noqa: BLE001
        return ""


def _root_domain(host: str) -> str:
    h = host.strip().lower()
    if h.startswith("www."):
        h = h[4:]
    return h


def _path_of(url: str) -> str:
    try:
        return urlsplit(url).path or "/"
    except Exception:  # noqa: BLE001
        return "/"


def _query_of(url: str) -> str:
    try:
        return urlsplit(url).query or ""
    except Exception:  # noqa: BLE001
        return ""


def _ext_of(path: str) -> str:
    try:
        return posixpath.splitext(path.lower())[1]
    except Exception:  # noqa: BLE001
        return ""


def _matched_sensitive_rules(url: str) -> List[Tuple[str, str]]:
    low = url.lower()
    out: List[Tuple[str, str]] = []
    for name, severity, pattern in SENSITIVE_RULES:
        if re.search(pattern, low):
            out.append((name, severity))
    return out


def classify_item(item: Dict[str, Any]) -> str:
    url = str(item.get("url") or "")
    path = _path_of(url).lower()
    ext = _ext_of(path)
    ctype = str(item.get("content_type") or "").lower()
    if _matched_sensitive_rules(url):
        return "sensitive"
    if re.search(r"(^|/)(admin|administrator|wp-admin|phpmyadmin|manage|dashboard)(/|$)", path):
        return "admin"
    if ext in (".js", ".mjs", ".cjs") or "javascript" in ctype:
        return "js"
    if ext == ".css" or "text/css" in ctype:
        return "css"
    if ext in (".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg", ".ico", ".bmp") or ctype.startswith("image/"):
        return "image"
    if ext in (".woff", ".woff2", ".ttf", ".eot", ".otf") or "font" in ctype:
        return "font"
    if ext in (".pdf", ".doc", ".docx", ".xls", ".xlsx", ".ppt", ".pptx", ".txt", ".md", ".csv"):
        return "doc"
    if ext in (".zip", ".rar", ".7z", ".tar", ".gz"):
        return "archive"
    if item.get("forms_count", 0):
        return "form"
    if ("/api/" in path or path.rstrip("/").endswith("/api") or "/graphql" in path or "/v1/" in path
            or "/v2/" in path or "/v3/" in path or ext == ".json" or "application/json" in ctype
            or bool(_query_of(url))):
        return "api"
    if ext in PAGE_EXTS:
        return "page"
    return "other"


class KatanaEngine:
    def __init__(self, cfg: Dict[str, Any], logger=None) -> None:
        self.cfg = cfg
        self.root = cfg.get("root") or config._find_root()
        self.spool_dir = cfg.get("spool_dir") or os.path.join(self.root, "spool")
        os.makedirs(self.spool_dir, exist_ok=True)
        self.log = logger or (lambda msg: print(msg, flush=True))
        self.started_at = time.time()
        self._stats_lock = threading.Lock()
        self._job_seq = 0
        self._jobs_total = 0
        self._jobs_ok = 0
        self._jobs_failed = 0
        self._active = 0
        self._sem = threading.BoundedSemaphore(max(1, int(cfg.get("max_parallel", 3))))
        self._worker = ""
        self._worker_lock = threading.Lock()
        self._clean_old_spool()

    def _clean_old_spool(self) -> None:
        try:
            cutoff = time.time() - 24 * 3600
            for name in os.listdir(self.spool_dir):
                p = os.path.join(self.spool_dir, name)
                try:
                    if os.path.isfile(p) and os.path.getmtime(p) < cutoff:
                        os.remove(p)
                except Exception:  # noqa: BLE001
                    pass
        except Exception:  # noqa: BLE001
            pass

    def _worker_exe(self) -> str:
        with self._worker_lock:
            if not self._worker:
                self._worker = config.find_worker_exe(self.cfg)
            return self._worker

    def _next_job_id(self) -> str:
        with self._stats_lock:
            self._job_seq += 1
            return "k%06d_%s" % (self._job_seq, uuid.uuid4().hex[:8])

    def _make_blob(self, data: bytes, suffix: str, mime: str) -> Dict[str, Any]:
        name = "blob_%s%s" % (uuid.uuid4().hex[:12], suffix)
        path = os.path.join(self.spool_dir, name)
        with open(path, "wb") as f:
            f.write(data)
        return {"path": path, "name": name, "size": len(data), "sha256": hashlib.sha256(data).hexdigest(), "mime": mime}

    # ------------------------------------------------------------ public API
    def info(self) -> Dict[str, Any]:
        exe = self._worker_exe()
        return {
            "service": "zKatana-LF",
            "version": __version__,
            "app": self.cfg.get("app") or config.SERVICE_APP_NAME,
            "endpoint": self.cfg.get("endpoint") or config.DEFAULT_ENDPOINT,
            "backend": "projectdiscovery/katana",
            "backend_version": config.BACKEND_VERSION,
            "worker_exe": exe,
            "worker_available": bool(exe),
            "apis": [a for a in config.ALL_APIS if a not in (config.API_BYE, config.API_SHUTDOWN)],
            "modes": ["crawl", "endpoints", "forms", "tech", "security", "scope", "sitemap", "batch"],
            "max_parallel": int(self.cfg.get("max_parallel", 3)),
            "spool_dir": self.spool_dir,
        }

    def health(self) -> Dict[str, Any]:
        with self._stats_lock:
            active, total, ok, failed = self._active, self._jobs_total, self._jobs_ok, self._jobs_failed
        exe = self._worker_exe()
        return {
            "status": "ready" if exe else "degraded",
            "backend_ready": bool(exe),
            "active_jobs": active,
            "jobs_total": total,
            "jobs_ok": ok,
            "jobs_failed": failed,
            "uptime_s": round(time.time() - self.started_at, 1),
        }

    def ping(self) -> Dict[str, Any]:
        return {"pong": True, "service": "zKatana-LF", "version": __version__}

    def crawl(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("crawl", params)

    def endpoints(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("endpoints", params)

    def forms(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("forms", params)

    def tech(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("tech", params)

    def security(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("security", params)

    def scope(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("scope", params)

    def sitemap(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("sitemap", params)

    def batch(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("batch", params)

    # ----------------------------------------------------------- job runner
    def _run(self, mode: str, params: Dict[str, Any]) -> Dict[str, Any]:
        exe = self._worker_exe()
        if not exe:
            raise proto.ProtocolError(proto.E_BACKEND_UNAVAILABLE, "katana executable not found; build it in the zAI_Build workspace or set KATANA_LF_EXE")
        if not isinstance(params, dict):
            raise proto.ProtocolError(proto.E_BAD_REQUEST, "params must be an object")
        job = rules.build_job(mode, params)
        job_id = self._next_job_id()
        job_dir = os.path.join(self.spool_dir, job_id)
        os.makedirs(job_dir, exist_ok=True)
        out_path = os.path.join(job_dir, "out.jsonl")
        args = [exe] + rules.build_args(job, out_path)
        timeout_s = float(self.cfg.get("job_timeout_s", 150))
        acquired = self._sem.acquire(timeout=30.0)
        if not acquired:
            raise proto.ProtocolError(proto.E_BUSY, "too many concurrent katana jobs")
        with self._stats_lock:
            self._active += 1
            self._jobs_total += 1
        started = time.perf_counter()
        try:
            with open(os.path.join(job_dir, "args.json"), "w", encoding="utf-8") as f:
                json.dump({"args": args[1:], "job": job}, f, ensure_ascii=False, indent=2)
            try:
                r = subprocess.run(args, cwd=job_dir, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=timeout_s)
            except subprocess.TimeoutExpired:
                with self._stats_lock:
                    self._jobs_failed += 1
                raise proto.ProtocolError(proto.E_JOB_TIMEOUT, "katana job timed out after %.0fs" % timeout_s)
            stdout = r.stdout.decode("utf-8", "replace")
            stderr = r.stderr.decode("utf-8", "replace")
            try:
                with open(os.path.join(job_dir, "katana_stdout.log"), "w", encoding="utf-8") as f:
                    f.write(stdout)
                with open(os.path.join(job_dir, "katana_stderr.log"), "w", encoding="utf-8") as f:
                    f.write(stderr)
            except Exception:  # noqa: BLE001
                pass
            rows: List[Dict[str, Any]] = []
            bad_lines = 0
            if os.path.isfile(out_path):
                with open(out_path, "r", encoding="utf-8", errors="replace") as f:
                    for line in f:
                        line = line.strip()
                        if not line:
                            continue
                        try:
                            obj = json.loads(line)
                        except Exception:  # noqa: BLE001
                            bad_lines += 1
                            continue
                        if isinstance(obj, dict) and isinstance(obj.get("request"), dict):
                            rows.append(obj)
            if r.returncode != 0 and not rows:
                with self._stats_lock:
                    self._jobs_failed += 1
                detail = (stderr + "\n" + stdout).strip()[-1200:]
                raise proto.ProtocolError(proto.E_JOB_FAILED, "katana exited with code %s" % r.returncode, detail)
            items, stats = self._normalize(rows, job)
            stats["bad_lines"] = bad_lines
            stats["returncode"] = r.returncode
            if stderr.strip():
                stats["stderr_tail"] = stderr.strip()[-400:]
            data = self._shape(mode, job, items, stats)
            data["job_id"] = job_id
            data["mode"] = mode
            data["backend"] = "projectdiscovery/katana"
            data["backend_version"] = config.BACKEND_VERSION
            data["targets"] = job["targets"]
            data["elapsed_ms"] = round((time.perf_counter() - started) * 1000.0, 1)
            data["item_count"] = len(data.get("items", []))
            with self._stats_lock:
                self._jobs_ok += 1
            return self._apply_blob(data, params)
        finally:
            with self._stats_lock:
                self._active -= 1
            self._sem.release()

    # ------------------------------------------------------- normalization
    def _normalize(self, rows: List[Dict[str, Any]], job: Dict[str, Any]) -> Tuple[List[Dict[str, Any]], Dict[str, Any]]:
        by_key: Dict[Tuple[str, str], Dict[str, Any]] = {}
        ordered: List[Tuple[str, str]] = []
        raw_forms: List[Tuple[str, Dict[str, Any]]] = []
        status_counts: collections.Counter = collections.Counter()
        content_types: collections.Counter = collections.Counter()
        methods: collections.Counter = collections.Counter()
        hosts: collections.Counter = collections.Counter()
        total_rows = 0
        for row in rows:
            total_rows += 1
            req = row.get("request") or {}
            resp = row.get("response") or {}
            url = str(req.get("endpoint") or "").strip()
            if not url:
                continue
            method = str(req.get("method") or "GET").upper()
            key = (method, url)
            headers = resp.get("headers") if isinstance(resp.get("headers"), dict) else {}
            low_headers = {str(k).lower(): str(v) for k, v in headers.items()}
            ctype = low_headers.get("content-type", "")
            forms = resp.get("forms") if isinstance(resp.get("forms"), list) else []
            xhr = resp.get("xhrrequests") if isinstance(resp.get("xhrrequests"), list) else []
            techs = resp.get("technologies") if isinstance(resp.get("technologies"), list) else []
            error = str(row.get("error") or "")
            fetched = bool(resp) and resp.get("status_code") is not None
            item = by_key.get(key)
            if item is None:
                item = {
                    "url": url,
                    "method": method,
                    "status_code": 0,
                    "content_length": 0,
                    "content_type": "",
                    "tag": str(req.get("tag") or ""),
                    "attribute": str(req.get("attribute") or ""),
                    "source": str(req.get("source") or ""),
                    "error": error,
                    "fetched": False,
                    "forms_count": 0,
                    "xhr_count": 0,
                    "technologies": [],
                    "host": _host(url),
                    "path": _path_of(url),
                    "query": _query_of(url),
                    "query_params": sorted(parse_qs(_query_of(url), keep_blank_values=False).keys()),
                    "_headers": {},
                    "_forms": [],
                    "_xhr": [],
                }
                by_key[key] = item
                ordered.append(key)
            if fetched:
                item["fetched"] = True
                item["status_code"] = int(resp.get("status_code") or 0)
                item["content_length"] = int(resp.get("content_length") or 0)
                item["content_type"] = ctype
                item["error"] = ""
                item["_headers"] = low_headers
                if forms:
                    dedup_forms = []
                    seen = set()
                    for fm in forms:
                        if not isinstance(fm, dict):
                            continue
                        sig = json.dumps(fm, ensure_ascii=False, sort_keys=True)
                        if sig not in seen:
                            seen.add(sig)
                            dedup_forms.append(fm)
                    item["_forms"] = dedup_forms
                    item["forms_count"] = len(dedup_forms)
                    for fm in dedup_forms:
                        raw_forms.append((url, fm))
                if xhr:
                    item["_xhr"] = xhr
                    item["xhr_count"] = len(xhr)
                if techs:
                    for t in techs:
                        if isinstance(t, str) and t not in item["technologies"]:
                            item["technologies"].append(t)
            elif error and not item["error"]:
                item["error"] = error
        items: List[Dict[str, Any]] = []
        fetched_count = 0
        unfetched_count = 0
        for key in ordered:
            it = by_key[key]
            if it["fetched"]:
                fetched_count += 1
                status_counts[str(it["status_code"])] += 1
                if it["content_type"]:
                    content_types[it["content_type"].split(";")[0].strip()] += 1
            else:
                unfetched_count += 1
            methods[it["method"]] += 1
            if it["host"]:
                hosts[it["host"]] += 1
            it["category"] = classify_item(it)
            items.append(it)
        stats = {
            "total_rows": total_rows,
            "unique_endpoints": len(items),
            "fetched_count": fetched_count,
            "unfetched_count": unfetched_count,
            "status_counts": dict(status_counts),
            "content_types": dict(content_types.most_common(12)),
            "methods": dict(methods),
            "hosts_count": len(hosts),
            "top_hosts": [{"host": h, "count": c} for h, c in hosts.most_common(10)],
            "raw_forms": raw_forms,
        }
        return items, stats

    @staticmethod
    def _public_item(it: Dict[str, Any], in_scope: Any = None) -> Dict[str, Any]:
        d = {
            "url": it["url"],
            "method": it["method"],
            "status_code": it["status_code"],
            "content_length": it["content_length"],
            "content_type": it["content_type"],
            "tag": it["tag"],
            "attribute": it["attribute"],
            "source": it["source"],
            "error": it["error"],
            "fetched": it["fetched"],
            "forms_count": it["forms_count"],
            "xhr_count": it["xhr_count"],
            "technologies": list(it["technologies"]),
            "category": it["category"],
            "host": it["host"],
            "path": it["path"],
            "query": it["query"],
            "query_params": list(it["query_params"]),
        }
        if in_scope is not None:
            d["in_scope"] = bool(in_scope)
        return d

    def _in_scope(self, url: str, roots: List[str]) -> bool:
        h = _host(url)
        for root in roots:
            if h == root or h.endswith("." + root):
                return True
        return False

    def _shape(self, mode: str, job: Dict[str, Any], items: List[Dict[str, Any]], stats: Dict[str, Any]) -> Dict[str, Any]:
        raw_forms = stats.pop("raw_forms", [])
        roots = []
        for u in job["targets"]:
            h = _root_domain(_host(u))
            if h and h not in roots:
                roots.append(h)
        base: Dict[str, Any] = {
            "targets": job["targets"],
            "stats": stats,
            "total": stats["unique_endpoints"],
            "fetched": stats["fetched_count"],
            "unfetched": stats["unfetched_count"],
            "status_counts": stats["status_counts"],
            "methods": stats["methods"],
            "hosts_count": stats["hosts_count"],
            "top_hosts": stats["top_hosts"],
        }
        if mode == "crawl":
            base["items"] = [self._public_item(it) for it in items]
            base["count"] = len(items)
            return base
        if mode == "endpoints":
            cat_counts: collections.Counter = collections.Counter()
            for it in items:
                cat_counts[it["category"]] += 1
            cat = job.get("category", "all")
            selected = [it for it in items if cat == "all" or it["category"] == cat]
            base["items"] = [self._public_item(it) for it in selected]
            base["count"] = len(selected)
            base["category"] = cat
            base["category_counts"] = {k: cat_counts.get(k, 0) for k in CATEGORY_LABELS if cat_counts.get(k, 0)}
            base["query_param_count"] = sum(1 for it in items if it["query_params"])
            return base
        if mode == "forms":
            seen: Dict[str, Dict[str, Any]] = {}
            order: List[str] = []
            for page_url, fm in raw_forms:
                method = str(fm.get("method") or "GET").upper()
                action = str(fm.get("action") or "")
                enctype = str(fm.get("enctype") or "")
                params = fm.get("parameters") if isinstance(fm.get("parameters"), list) else []
                params = [str(x) for x in params]
                sig = json.dumps([method, action, enctype, params], ensure_ascii=False)
                if sig not in seen:
                    seen[sig] = {"page": page_url, "method": method, "action": action, "enctype": enctype,
                                 "parameters": params, "parameter_count": len(params), "pages_count": 1}
                    order.append(sig)
                else:
                    seen[sig]["pages_count"] += 1
            forms = [seen[s] for s in order]
            pages_with_forms = sorted({it["url"] for it in items if it["forms_count"] > 0})
            form_methods: collections.Counter = collections.Counter(f["method"] for f in forms)
            base["forms"] = forms
            base["count"] = len(forms)
            base["pages_with_forms"] = len(pages_with_forms)
            base["form_methods"] = dict(form_methods)
            base["items"] = [self._public_item(it) for it in items if it["forms_count"] > 0]
            return base
        if mode == "tech":
            counter: collections.Counter = collections.Counter()
            pages: Dict[str, List[str]] = {}
            tech_items = []
            for it in items:
                if it["technologies"]:
                    tech_items.append({"url": it["url"], "status_code": it["status_code"],
                                       "technologies": list(it["technologies"])})
                    for t in it["technologies"]:
                        counter[t] += 1
                        pages.setdefault(t, [])
                        if len(pages[t]) < 5:
                            pages[t].append(it["url"])
            techs = [{"name": name, "count": count, "sample_pages": pages.get(name, [])} for name, count in counter.most_common()]
            base["techs"] = techs
            base["count"] = len(techs)
            base["pages_with_tech"] = len(tech_items)
            base["items"] = tech_items
            return base
        if mode == "security":
            findings: List[Dict[str, Any]] = []
            seen_f: set = set()
            for it in items:
                for rule, severity in _matched_sensitive_rules(it["url"]):
                    sig = (it["url"], rule)
                    if sig in seen_f:
                        continue
                    seen_f.add(sig)
                    findings.append({
                        "rule": rule,
                        "severity": severity,
                        "url": it["url"],
                        "method": it["method"],
                        "status_code": it["status_code"],
                        "fetched": it["fetched"],
                        "category": it["category"],
                    })
            findings.sort(key=lambda x: (SEVERITY_ORDER.get(x["severity"], 9), x["url"]))
            page_items = [it for it in items if it["fetched"] and it["status_code"] > 0
                          and ("html" in it["content_type"] or it["category"] in ("page", "form", "admin", "api"))]
            header_present: collections.Counter = collections.Counter()
            header_missing: collections.Counter = collections.Counter()
            pages_audited = 0
            header_page_details = []
            for it in page_items:
                pages_audited += 1
                low = it.get("_headers") or {}
                missing = []
                for hname, _sev, _w in SECURITY_HEADERS:
                    if hname in low and low[hname].strip():
                        header_present[hname] += 1
                    else:
                        header_missing[hname] += 1
                        missing.append(hname)
                header_page_details.append({"url": it["url"], "status_code": it["status_code"], "headers_present": len(SECURITY_HEADERS) - len(missing),
                                            "missing": missing})
            header_findings = []
            for hname, sev, _w in SECURITY_HEADERS:
                present = header_present.get(hname, 0)
                missing = header_missing.get(hname, 0)
                pct = round(100.0 * present / pages_audited, 1) if pages_audited else 0.0
                header_findings.append({"header": hname, "severity": sev, "present_pages": present,
                                        "missing_pages": missing, "coverage_pct": pct})
            sev_counts: collections.Counter = collections.Counter(f["severity"] for f in findings)
            risk = 0
            for f in findings:
                risk += SEVERITY_WEIGHT.get(f["severity"], 1)
            for hname, _sev, weight in SECURITY_HEADERS:
                if pages_audited:
                    risk += weight * header_missing.get(hname, 0) / float(pages_audited)
            risk_score = int(max(0, min(100, round(risk))))
            rating = "low" if risk_score < 25 else ("medium" if risk_score < 60 else "high")
            base["items"] = [self._public_item(it) for it in items]
            base["count"] = len(items)
            base["findings"] = findings
            base["findings_count"] = len(findings)
            base["severity_counts"] = {k: sev_counts.get(k, 0) for k in ("high", "medium", "low", "info")}
            base["header_findings"] = header_findings
            base["header_pages"] = header_page_details
            base["pages_audited"] = pages_audited
            base["risk_score"] = risk_score
            base["rating"] = rating
            return base
        if mode == "scope":
            out_items = []
            domains: collections.Counter = collections.Counter()
            in_scope_domains = set()
            for it in items:
                ins = self._in_scope(it["url"], roots)
                domains[it["host"]] += 1
                if ins:
                    in_scope_domains.add(it["host"])
                out_items.append(self._public_item(it, ins))
            dom_list = [{"domain": d, "count": c, "in_scope": d in in_scope_domains}
                        for d, c in domains.most_common()]
            ins_count = sum(1 for x in out_items if x["in_scope"])
            base["items"] = out_items
            base["count"] = len(out_items)
            base["in_scope_count"] = ins_count
            base["out_scope_count"] = len(out_items) - ins_count
            base["domains"] = dom_list
            base["domains_count"] = len(dom_list)
            base["roots"] = roots
            return base
        if mode == "sitemap":
            urls: List[str] = []
            seen_u: set = set()
            for it in items:
                if not it["fetched"] or not (200 <= it["status_code"] < 300):
                    continue
                ext = _ext_of(it["path"].lower())
                if ext in STATIC_EXTS or ext not in PAGE_EXTS:
                    continue
                if it["url"] in seen_u:
                    continue
                seen_u.add(it["url"])
                urls.append(it["url"])
            urls.sort()
            lines = ['<?xml version="1.0" encoding="UTF-8"?>',
                     '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">']
            for u in urls:
                lines.append("  <url><loc>%s</loc></url>" % xml_escape(u))
            lines.append("</urlset>")
            xml = "\n".join(lines) + "\n"
            base["urls"] = urls
            base["count"] = len(urls)
            base["url_count"] = len(urls)
            base["bytes"] = len(xml.encode("utf-8"))
            base["xml"] = xml
            base["items"] = [self._public_item(it) for it in items if it["url"] in seen_u]
            return base
        if mode == "batch":
            per_target = []
            for t in job["targets"]:
                root = _root_domain(_host(t))
                matched = [it for it in items if _host(it["url"]) == root or _host(it["url"]).endswith("." + root)]
                st = collections.Counter(str(it["status_code"]) for it in matched if it["fetched"])
                per_target.append({
                    "target": t,
                    "root": root,
                    "endpoints": len(matched),
                    "fetched": sum(1 for it in matched if it["fetched"]),
                    "unfetched": sum(1 for it in matched if not it["fetched"]),
                    "status_counts": dict(st),
                })
            matched_all = sum(p["endpoints"] for p in per_target)
            base["items"] = [self._public_item(it) for it in items]
            base["count"] = len(items)
            base["per_target"] = per_target
            base["external_endpoints"] = max(0, len(items) - matched_all)
            return base
        raise proto.ProtocolError(proto.E_BAD_REQUEST, "unknown mode: %s" % mode)

    def _apply_blob(self, data: Dict[str, Any], params: Dict[str, Any]) -> Dict[str, Any]:
        if not params.get("save_blob"):
            return data
        fmt = str(params.get("blob_format") or "json").lower()
        if fmt not in ("json", "text"):
            raise proto.ProtocolError(proto.E_BAD_REQUEST, "blob_format must be json or text")
        suffix, mime = ".json", "application/json"
        payload: bytes
        if fmt == "text":
            raw = None
            if isinstance(data.get("xml"), str):
                raw = data["xml"]
                suffix, mime = ".xml", "application/xml"
            elif isinstance(data.get("text"), str):
                raw = data["text"]
                suffix, mime = ".txt", "text/plain"
            if raw is None:
                raw = json.dumps(data, ensure_ascii=False, indent=2)
                suffix, mime = ".txt", "text/plain"
            payload = raw.encode("utf-8")
        else:
            payload = json.dumps(data, ensure_ascii=False, indent=2).encode("utf-8")
        data["blob"] = self._make_blob(payload, suffix, mime)
        return data
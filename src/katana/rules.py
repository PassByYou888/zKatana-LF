# -*- coding: utf-8 -*-
"""Request validation and katana argument preparation for zKatana-LF."""

from __future__ import annotations

import re
from typing import Any, Dict, List
from urllib.parse import urlparse

from . import proto

MAX_URLS = 10
MAX_DEPTH = 4
MAX_PAGES = 100
CATEGORIES = ("all", "api", "js", "css", "image", "font", "doc", "archive", "admin", "sensitive", "form", "page", "other")


def _bad(msg: str) -> None:
    raise proto.ProtocolError(proto.E_BAD_REQUEST, msg)


def validate_url(u: Any, field: str = "url") -> str:
    if not isinstance(u, str) or not u.strip():
        raise proto.ProtocolError(proto.E_INVALID_URL, "%s is required" % field)
    u = u.strip()
    try:
        p = urlparse(u)
    except Exception:  # noqa: BLE001
        raise proto.ProtocolError(proto.E_INVALID_URL, "invalid %s: %s" % (field, u))
    if p.scheme not in ("http", "https") or not p.netloc:
        raise proto.ProtocolError(proto.E_INVALID_URL, "only http/https URLs are supported: %s" % u)
    return u


def _int_param(p: Dict[str, Any], key: str, default: int, lo: int, hi: int) -> int:
    v = p.get(key, default)
    if v is None:
        return default
    if isinstance(v, bool) or not isinstance(v, (int, float)):
        _bad("%s must be a number" % key)
    v = int(v)
    if v < lo:
        v = lo
    if v > hi:
        v = hi
    return v


def _bool_param(p: Dict[str, Any], key: str, default: bool) -> bool:
    v = p.get(key, default)
    if isinstance(v, bool):
        return v
    if isinstance(v, str):
        return v.strip().lower() in ("1", "true", "yes", "on")
    return bool(v)


def _string_list(p: Dict[str, Any], key: str, limit: int = MAX_URLS) -> List[str]:
    v = p.get(key)
    if v is None:
        return []
    if isinstance(v, str):
        v = [v]
    if not isinstance(v, list):
        _bad("%s must be an array" % key)
    out: List[str] = []
    for item in v:
        if not isinstance(item, str) or not item.strip():
            _bad("%s must contain non-empty strings" % key)
        out.append(item.strip())
    if len(out) > limit:
        raise proto.ProtocolError(proto.E_TOO_MANY_URLS, "%s allows at most %d entries" % (key, limit))
    return out


def _collect_targets(p: Dict[str, Any], require_two: bool = False) -> List[str]:
    urls: List[str] = []
    single = p.get("url")
    if single is not None:
        urls.append(validate_url(single, "url"))
    for key in ("urls", "targets"):
        for u in _string_list(p, key):
            urls.append(validate_url(u, key))
    dedup: List[str] = []
    for u in urls:
        if u not in dedup:
            dedup.append(u)
    if not dedup:
        raise proto.ProtocolError(proto.E_INVALID_URL, "url or urls is required")
    if len(dedup) > MAX_URLS:
        raise proto.ProtocolError(proto.E_TOO_MANY_URLS, "at most %d targets are allowed" % MAX_URLS)
    if require_two and len(dedup) < 2:
        raise proto.ProtocolError(proto.E_INVALID_URL, "batch requires at least 2 urls")
    return dedup


def _regex_param(p: Dict[str, Any], key: str) -> str:
    v = p.get(key)
    if v is None:
        return ""
    if not isinstance(v, str):
        _bad("%s must be a string" % key)
    v = v.strip()
    if not v:
        return ""
    try:
        re.compile(v)
    except re.error as exc:
        raise proto.ProtocolError(proto.E_INVALID_RULE, "invalid %s regex: %s" % (key, exc))
    return v


def build_job(mode: str, params: Dict[str, Any]) -> Dict[str, Any]:
    if not isinstance(params, dict):
        _bad("params must be an object")
    p = dict(params)
    if mode == "batch":
        urls = _collect_targets(p, require_two=True)
    else:
        urls = _collect_targets(p)
    job: Dict[str, Any] = {
        "mode": mode,
        "targets": urls,
        "depth": _int_param(p, "depth", 1, 1, MAX_DEPTH),
        "max_pages": _int_param(p, "max_pages", 20, 1, MAX_PAGES),
        "duration_s": _int_param(p, "duration_s", 20, 5, 60),
        "concurrency": _int_param(p, "concurrency", 5, 1, 10),
        "rate_limit": _int_param(p, "rate_limit", 25, 1, 100),
        "delay_s": _int_param(p, "delay_s", 0, 0, 2),
        "timeout_s": _int_param(p, "timeout_s", 10, 2, 30),
        "retries": _int_param(p, "retries", 1, 0, 2),
        "field_scope": str(p.get("field_scope") or "rdn").strip().lower(),
        "display_out_scope": _bool_param(p, "display_out_scope", mode == "scope"),
        "no_scope": _bool_param(p, "no_scope", False),
        "js_crawl": _bool_param(p, "js_crawl", False),
        "jsluice": _bool_param(p, "jsluice", False),
        "form_extraction": _bool_param(p, "form_extraction", mode == "forms"),
        "xhr_extraction": _bool_param(p, "xhr_extraction", False),
        "tech_detect": _bool_param(p, "tech_detect", mode == "tech"),
    }
    if job["field_scope"] not in ("rdn", "fqdn", "dn"):
        _bad("field_scope must be rdn, fqdn or dn")
    if mode == "forms":
        job["form_extraction"] = True
    if mode == "tech":
        job["tech_detect"] = True
    kf = p.get("known_files")
    if isinstance(kf, str) and kf.strip():
        kf = kf.strip().lower()
        if kf not in ("all", "robotstxt", "sitemapxml"):
            _bad("known_files must be all, robotstxt or sitemapxml")
        job["known_files"] = kf
    mr = _regex_param(p, "match_regex")
    if mr:
        job["match_regex"] = mr
    fr = _regex_param(p, "filter_regex")
    if fr:
        job["filter_regex"] = fr
    exts = _string_list(p, "exclude_extensions", 30)
    if exts:
        clean = []
        for e in exts:
            e = e.strip().lstrip(".").lower()
            if e and e not in clean:
                clean.append(e)
        if clean:
            job["exclude_extensions"] = clean
    if mode == "endpoints":
        cat = p.get("category", "all")
        if not isinstance(cat, str) or cat.strip().lower() not in CATEGORIES:
            _bad("category must be one of: %s" % ", ".join(CATEGORIES))
        job["category"] = cat.strip().lower()
    return job


def build_args(job: Dict[str, Any], output_path: str) -> List[str]:
    """Translate a validated job into katana CLI arguments."""
    args: List[str] = []
    for u in job["targets"]:
        args += ["-u", u]
    args += ["-d", str(job["depth"]), "-mdp", str(job["max_pages"]), "-ct", "%ds" % job["duration_s"]]
    args += ["-c", str(job["concurrency"]), "-rl", str(job["rate_limit"]), "-rd", str(job["delay_s"])]
    args += ["-timeout", str(job["timeout_s"]), "-retry", str(job["retries"])]
    args += ["-fs", job["field_scope"]]
    if job.get("display_out_scope"):
        args.append("-do")
    if job.get("no_scope"):
        args.append("-ns")
    if job.get("js_crawl"):
        args.append("-jc")
    if job.get("jsluice"):
        args.append("-jsl")
    if job.get("form_extraction"):
        args.append("-fx")
    if job.get("xhr_extraction"):
        args.append("-xhr")
    if job.get("tech_detect"):
        args.append("-td")
    if job.get("known_files"):
        args += ["-kf", job["known_files"]]
    if job.get("match_regex"):
        args += ["-mr", job["match_regex"]]
    if job.get("filter_regex"):
        args += ["-fr", job["filter_regex"]]
    if job.get("exclude_extensions"):
        args += ["-ef", ",".join(job["exclude_extensions"])]
    args += ["-jsonl", "-nc", "-silent", "-ob", "-or", "-duc", "-o", output_path]
    return args
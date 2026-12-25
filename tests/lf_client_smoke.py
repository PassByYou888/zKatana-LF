# -*- coding: utf-8 -*-
"""End-to-end smoke test: talk to a running zKatana-LF service over LingoFuse.

    python tests/lf_client_smoke.py [endpoint] [--shutdown-server]
"""

from __future__ import annotations

import json
import os
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "src"))
if os.name == "nt":
    try:
        os.add_dll_directory(os.path.join(HERE, "deploy"))
    except Exception:  # noqa: BLE001
        pass
    os.environ["PATH"] = os.path.join(HERE, "deploy") + os.pathsep + os.environ.get("PATH", "")

from katana import config  # noqa: E402

config.ensure_lingofuse_importable()
from lingofuse import C4  # noqa: E402

BOOKS = "https://books.toscrape.com/"
HTTPBIN = "https://httpbin.org/"
PYTHON = "https://www.python.org/"


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    endpoint = args[0] if args else "ipc:katana"
    shutdown = "--shutdown-server" in sys.argv
    client = C4("Katana", endpoint, timeout=240000)
    checks = []
    details = {}

    def check(name, cond, detail=""):
        checks.append((name, bool(cond)))
        details[name] = str(detail)[:300]
        print("[%s] %s %s" % ("PASS" if cond else "FAIL", name, detail))

    info = client.json_call("katana.info", {})
    idata = info.get("data", {})
    check("info", info.get("ok") and idata.get("backend") == "projectdiscovery/katana" and idata.get("worker_available") is True,
          "version=%s backend=%s katana=%s" % (idata.get("version"), idata.get("backend"), idata.get("backend_version")))

    health = client.json_call("katana.health", {})
    hdata = health.get("data", {})
    check("health", health.get("ok") and hdata.get("backend_ready") is True and hdata.get("status") == "ready", "status=%s" % hdata.get("status"))

    ping = client.json_call("katana.ping", {"note": "smoke"})
    check("ping", ping.get("ok") and ping.get("data", {}).get("pong") is True)

    cr = client.json_call("katana.crawl", {"url": BOOKS, "depth": 1, "max_pages": 10, "duration_s": 20, "rate_limit": 25, "concurrency": 5})
    cd = cr.get("data", {})
    check("crawl_books", cr.get("ok") and cd.get("fetched", 0) >= 4 and cd.get("count", 0) >= 50 and cd.get("status_counts", {}).get("200", 0) >= 4,
          "items=%s fetched=%s status=%s" % (cd.get("count"), cd.get("fetched"), cd.get("status_counts")))
    items = cd.get("items") or []
    check("crawl_item_shape", bool(items) and {"url", "method", "status_code", "category", "fetched", "query_params"} <= set(items[0].keys()),
          "first=%s" % (items[0].get("url") if items else ""))

    cb = client.json_call("katana.crawl", {"url": BOOKS, "depth": 1, "max_pages": 8, "duration_s": 15, "rate_limit": 25, "concurrency": 5, "save_blob": True})
    cbd = cb.get("data", {})
    b = cbd.get("blob") or {}
    blob_ok = bool(b.get("path")) and os.path.isfile(b["path"]) and os.path.getsize(b["path"]) == b.get("size") and b.get("size", 0) > 500
    check("crawl_blob_json", cb.get("ok") and blob_ok and b.get("name", "").endswith(".json"), "name=%s size=%s" % (b.get("name"), b.get("size")))

    ep = client.json_call("katana.endpoints", {"url": HTTPBIN, "depth": 1, "max_pages": 20, "duration_s": 20, "rate_limit": 25, "concurrency": 5})
    epd = ep.get("data", {})
    cc = epd.get("category_counts") or {}
    check("endpoints_httpbin", ep.get("ok") and epd.get("count", 0) >= 6 and cc.get("js", 0) >= 2 and cc.get("api", 0) >= 1,
          "count=%s categories=%s" % (epd.get("count"), cc))
    epf = client.json_call("katana.endpoints", {"url": HTTPBIN, "depth": 1, "max_pages": 20, "duration_s": 20, "rate_limit": 25, "concurrency": 5, "category": "js"})
    epfd = epf.get("data", {})
    check("endpoints_filter_js", epf.get("ok") and epfd.get("category") == "js" and epfd.get("count", 0) >= 2 and all(x.get("category") == "js" for x in epfd.get("items") or []),
          "count=%s" % epfd.get("count"))

    fm = client.json_call("katana.forms", {"url": HTTPBIN, "depth": 1, "max_pages": 20, "duration_s": 20, "rate_limit": 25, "concurrency": 5})
    fmd = fm.get("data", {})
    forms = fmd.get("forms") or []
    check("forms_httpbin", fm.get("ok") and len(forms) >= 1 and any(f.get("method") == "POST" and f.get("parameter_count", 0) >= 10 for f in forms),
          "forms=%s methods=%s" % (len(forms), fmd.get("form_methods")))

    tc = client.json_call("katana.tech", {"url": HTTPBIN, "depth": 1, "max_pages": 20, "duration_s": 20, "rate_limit": 25, "concurrency": 5})
    tcd = tc.get("data", {})
    names = [t.get("name") for t in tcd.get("techs") or []]
    check("tech_httpbin", tc.get("ok") and len(names) >= 2 and any("Swagger" in n for n in names) and any("React" in n for n in names), "techs=%s" % names[:8])

    sec = client.json_call("katana.security", {"url": PYTHON, "depth": 1, "max_pages": 8, "duration_s": 20, "rate_limit": 20, "concurrency": 5})
    secd = sec.get("data", {})
    check("security_python", sec.get("ok") and secd.get("pages_audited", 0) >= 1 and len(secd.get("header_findings") or []) == 6 and secd.get("risk_score", 0) >= 1,
          "pages=%s risk=%s rating=%s headers=%s" % (secd.get("pages_audited"), secd.get("risk_score"), secd.get("rating"), len(secd.get("header_findings") or [])))
    hf = secd.get("header_findings") or []
    check("security_header_audit", any(h.get("header") == "content-security-policy" and h.get("coverage_pct", 100) < 100 for h in hf) and secd.get("findings_count", 0) >= 1,
          "findings=%s" % secd.get("findings_count"))

    sc = client.json_call("katana.scope", {"url": PYTHON, "depth": 1, "max_pages": 8, "duration_s": 20, "rate_limit": 20, "concurrency": 5})
    scd = sc.get("data", {})
    check("scope_python", sc.get("ok") and scd.get("in_scope_count", 0) >= 10 and scd.get("out_scope_count", 0) >= 10 and scd.get("domains_count", 0) >= 5,
          "in=%s out=%s domains=%s roots=%s" % (scd.get("in_scope_count"), scd.get("out_scope_count"), scd.get("domains_count"), scd.get("roots")))

    sm = client.json_call("katana.sitemap", {"url": BOOKS, "depth": 1, "max_pages": 10, "duration_s": 20, "rate_limit": 25, "concurrency": 5})
    smd = sm.get("data", {})
    check("sitemap_books", sm.get("ok") and smd.get("url_count", 0) >= 2 and "<urlset" in (smd.get("xml") or "") and smd.get("bytes", 0) > 100,
          "urls=%s bytes=%s" % (smd.get("url_count"), smd.get("bytes")))

    bt = client.json_call("katana.batch", {"urls": [BOOKS, HTTPBIN], "depth": 1, "max_pages": 8, "duration_s": 20, "rate_limit": 25, "concurrency": 5})
    btd = bt.get("data", {})
    per = btd.get("per_target") or []
    check("batch_two_targets", bt.get("ok") and len(per) == 2 and all(p.get("endpoints", 0) >= 3 for p in per),
          "per_target=%s" % [(p.get("root"), p.get("endpoints")) for p in per])

    bad = client.json_call("katana.crawl", {"url": "not-a-url"})
    check("error_invalid_url", bad.get("ok") is False and bad.get("error", {}).get("code") == "INVALID_URL", "code=%s" % bad.get("error", {}).get("code"))

    bad2 = client.json_call("katana.endpoints", {"url": BOOKS, "category": "bogus"})
    check("error_bad_category", bad2.get("ok") is False and bad2.get("error", {}).get("code") == "BAD_REQUEST", "code=%s" % bad2.get("error", {}).get("code"))

    bad3 = client.json_call("katana.crawl", {"url": BOOKS, "match_regex": "("})
    check("error_invalid_rule", bad3.get("ok") is False and bad3.get("error", {}).get("code") == "INVALID_RULE", "code=%s" % bad3.get("error", {}).get("code"))

    bad4 = client.json_call("katana.crawl", {"urls": ["https://example.com/%d" % i for i in range(11)]})
    check("error_too_many_urls", bad4.get("ok") is False and bad4.get("error", {}).get("code") == "TOO_MANY_URLS", "code=%s" % bad4.get("error", {}).get("code"))

    bye = client.json_call("katana.bye", {"reason": "smoke done"})
    check("bye", bye.get("ok") and bye.get("data", {}).get("bye") is True)

    if shutdown:
        try:
            client.json_call("katana.shutdown", {"reason": "smoke"})
        except Exception:  # noqa: BLE001
            pass

    passed = sum(1 for _, ok in checks if ok)
    out = {"ok": passed == len(checks), "passed": passed, "total": len(checks),
           "results": [{"name": n, "ok": ok, "detail": details.get(n, "")} for n, ok in checks]}
    with open(os.path.join(HERE, "lf_smoke_out.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=2)
    print("LF_SMOKE_OK %d/%d" % (passed, len(checks)) if passed == len(checks) else "LF_SMOKE_FAIL %d/%d" % (passed, len(checks)), flush=True)
    try:
        C4.full_cleanup()
    except Exception:  # noqa: BLE001
        pass
    return 0 if passed == len(checks) else 1


if __name__ == "__main__":
    code = 1
    try:
        code = main()
    except Exception as exc:  # noqa: BLE001
        print("LF_SMOKE FAIL:", type(exc).__name__, exc, flush=True)
    sys.stdout.flush()
    sys.stderr.flush()
    os._exit(code)
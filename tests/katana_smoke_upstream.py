# -*- coding: utf-8 -*-
"""Formal upstream smoke test for the bundled projectdiscovery/katana v1.9.0 binary.

Run from the repository root:
    python -X utf8 tests\katana_smoke_upstream.py

It drives the real katana.exe against live public sites and checks the JSONL it
produces. Output ends with SMOKE_OK n/n on success.

Binary lookup order: KATANA_WORKER_EXE, bin\katana.exe, deploy\katana.exe.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys

TESTS = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.dirname(TESTS)
_CANDIDATES = [
    os.environ.get("KATANA_WORKER_EXE", ""),
    os.path.join(BASE, "bin", "katana.exe"),
    os.path.join(BASE, "deploy", "katana.exe"),
]
EXE = next((p for p in _CANDIDATES if p and os.path.isfile(p)), _CANDIDATES[1])
OUT = os.path.join(TESTS, "smoke_out")
ANSI = re.compile(r"\x1b\[[0-9;]*m")

BOOKS = "https://books.toscrape.com/"
HTTPBIN = "https://httpbin.org/"
PYTHON = "https://www.python.org/"
JSONPLACEHOLDER = "https://jsonplaceholder.typicode.com/"


def run(args, timeout=90):
    cmd = [EXE] + args
    env = dict(os.environ)
    env["NO_COLOR"] = "1"
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout, env=env)
    return p.returncode, ANSI.sub("", p.stdout or ""), ANSI.sub("", p.stderr or "")


def crawl(name, args, timeout=90):
    path = os.path.join(OUT, name + ".jsonl")
    if os.path.exists(path):
        os.remove(path)
    rc, out, err = run(["-jsonl", "-nc", "-silent", "-o", path] + args, timeout=timeout)
    rows = []
    if os.path.exists(path):
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            for line in fh:
                line = line.strip()
                if not line:
                    continue
                try:
                    rows.append(json.loads(line))
                except Exception:
                    pass
    return rc, rows, out, err


def fetched_200(rows):
    return [r for r in rows if (r.get("response") or {}).get("status_code") == 200 and (r.get("request") or {}).get("endpoint")]


def endpoints(rows):
    return {(r.get("request") or {}).get("endpoint") for r in rows if (r.get("request") or {}).get("endpoint")}


def main():
    os.makedirs(OUT, exist_ok=True)
    checks = []
    details = {}

    def check(name, cond, detail=""):
        checks.append((name, bool(cond)))
        details[name] = str(detail)[:260]
        print("[%s] %s %s" % ("PASS" if cond else "FAIL", name, detail), flush=True)

    check("binary_present", os.path.isfile(EXE) and os.path.getsize(EXE) > 30_000_000,
          "size=%s" % (os.path.getsize(EXE) if os.path.isfile(EXE) else 0))
    rc, out, err = run(["-version"], timeout=20)
    text = out + "\n" + err
    check("version_v1.9.0", rc == 0 and "v1.9.0" in text, "rc=%s" % rc)

    rc, out, err = run(["-h"], timeout=20)
    help_text = out + "\n" + err
    flags_ok = all(flag in help_text for flag in ["-jsonl", "-fx", "-td", "-fs", "-do", "-jsl"])
    check("help_flags", rc == 0 and flags_ok, "rc=%s flags=%s" % (rc, flags_ok))

    rc, rows, out, err = crawl("books", ["-u", BOOKS, "-d", "1", "-mdp", "10", "-ct", "20s", "-c", "5", "-rl", "25"])
    eps = endpoints(rows)
    ok200 = fetched_200(rows)
    shape_ok = bool(rows) and all((r.get("request") or {}).get("method") and "timestamp" in r for r in rows[:3])
    check("books_records", rc == 0 and len(rows) >= 20 and len(eps) >= 20, "rows=%s endpoints=%s" % (len(rows), len(eps)))
    check("books_200", len(ok200) >= 4 and all(r["response"]["status_code"] == 200 for r in ok200 if r.get("response")), "ok200=%s" % len(ok200))
    check("jsonl_request_shape", shape_ok, "row0=%s" % (json.dumps(rows[0], ensure_ascii=False)[:140] if rows else "none"))

    rc, rows, out, err = crawl("httpbin", ["-u", HTTPBIN, "-d", "1", "-mdp", "20", "-ct", "20s", "-c", "5", "-rl", "25", "-fx", "-td", "-xhr"])
    eps = endpoints(rows)
    forms = []
    techs = set()
    for r in rows:
        resp = r.get("response") or {}
        forms.extend(resp.get("forms") or [])
        for t in resp.get("technologies") or []:
            techs.add(t)
    check("httpbin_endpoints", rc == 0 and len(eps) >= 6, "endpoints=%s" % len(eps))
    form_ok = any(f.get("method") == "POST" and f.get("action", "").endswith("/post") and len(f.get("parameters") or []) >= 10 for f in forms)
    check("httpbin_forms", form_ok, "forms=%s params=%s" % (len(forms), [len(f.get("parameters") or []) for f in forms]))
    check("httpbin_tech", {"React", "Swagger UI", "jQuery"} <= techs, "techs=%s" % sorted(techs))
    xhr_or_js = any(str((r.get("request") or {}).get("endpoint", "")).endswith(".js") for r in rows)
    check("httpbin_js", xhr_or_js, "js_endpoints=%s" % sum(1 for e in eps if str(e).endswith(".js")))

    rc, rows, out, err = crawl("python", ["-u", PYTHON, "-d", "1", "-mdp", "8", "-ct", "20s", "-c", "5", "-rl", "20"])
    eps = endpoints(rows)
    ok200 = fetched_200(rows)
    check("python_org", rc == 0 and len(eps) >= 20 and len(ok200) >= 3, "rows=%s endpoints=%s ok200=%s" % (len(rows), len(eps), len(ok200)))

    rc, rows, out, err = crawl("scope_fqdn", ["-u", PYTHON, "-d", "1", "-mdp", "5", "-ct", "15s", "-fs", "fqdn", "-rl", "20"])
    eps = endpoints(rows)
    fetched = [r for r in rows if (r.get("response") or {}).get("status_code")]
    fetched_eps = endpoints(fetched)
    fetched_hosts = sorted({e.split("/")[2] for e in fetched_eps if e.startswith("http") and len(e.split("/")) > 2})
    check("field_scope_fqdn", rc == 0 and len(fetched_eps) >= 1 and all(h == "www.python.org" or h == "python.org" for h in fetched_hosts),
          "fetched=%s fetched_hosts=%s discovered=%s" % (len(fetched_eps), fetched_hosts[:6], len(eps)))

    rc, rows, out, err = crawl("out_of_scope", ["-u", PYTHON, "-d", "1", "-mdp", "6", "-ct", "15s", "-do", "-rl", "20"])
    eps = endpoints(rows)
    hosts = {e.split("/")[2] for e in eps if e.startswith("http") and len(e.split("/")) > 2}
    outside = [h for h in hosts if not (h == "python.org" or h.endswith(".python.org"))]
    check("display_out_of_scope", rc == 0 and len(outside) >= 1, "hosts=%s outside=%s" % (len(hosts), len(outside)))

    rc, rows, out, err = crawl("jsonplaceholder", ["-u", JSONPLACEHOLDER, "-d", "1", "-mdp", "15", "-ct", "15s", "-c", "5", "-rl", "25"])
    eps = endpoints(rows)
    check("spa_seed", rc == 0 and len(eps) >= 8 and any("json" in e or "/posts" in e or "/users" in e for e in eps),
          "endpoints=%s" % len(eps))

    rc, out, err = run(["--definitely-not-a-flag"], timeout=20)
    check("invalid_flag_fails", rc != 0, "rc=%s" % rc)

    check("smoke_artifacts", all(os.path.getsize(os.path.join(OUT, n + ".jsonl")) > 100 for n in ["books", "httpbin", "python"]),
          "files=%s" % len([f for f in os.listdir(OUT) if f.endswith(".jsonl")]))

    passed = sum(1 for _, ok in checks if ok)
    result = {"ok": passed == len(checks), "passed": passed, "total": len(checks),
              "results": [{"name": n, "ok": ok, "detail": details.get(n, "")} for n, ok in checks]}
    with open(os.path.join(TESTS, "smoke_result.json"), "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=2)
    print("SMOKE_OK %d/%d" % (passed, len(checks)) if passed == len(checks) else "SMOKE_FAIL %d/%d" % (passed, len(checks)), flush=True)
    return 0 if passed == len(checks) else 1


if __name__ == "__main__":
    sys.exit(main())
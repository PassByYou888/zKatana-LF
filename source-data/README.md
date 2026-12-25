# Source Data Notes

本目录记录上游项目、公开测试站点与实测证据口径；不重新分发抓取到的网页原文或第三方内容。

## Upstream

- Project: projectdiscovery/katana
- Version tested: v1.9.0
- License: MIT
- Repository: https://github.com/projectdiscovery/katana
- Go module: `github.com/projectdiscovery/katana v1.9.0`
- Binary: `katana.exe` built with Go 1.25.0 and `CGO_ENABLED=0`

## Public sites used for real smoke and demo runs

- `https://books.toscrape.com/` — sandbox bookstore; used for site inventory, batch recon and crawl checks.
- `https://quotes.toscrape.com/` — sandbox quote site with pagination; used for form mapping, sensitive surface checks and sitemap publisher.
- `https://httpbin.org/` — HTTP echo service; used for scrape/endpoint depth and batch tests.
- `https://jsonplaceholder.typicode.com/` — JSON API sandbox; used for API endpoint and depth comparison.
- `https://petstore.swagger.io/` — Swagger UI sandbox; used for tech fingerprint and API surface checks.
- `https://www.python.org/` — public site with rich JS/CSS assets; used for JS scout, surface mix, security headers and scope checks.

## Evidence

- `tests/katana_smoke_upstream.py`: 16 upstream CLI checks; recorded `SMOKE_OK 16/16`.
- `tests/lf_client_smoke.py`: 20 LingoFuse end-to-end checks; recorded `LF_SMOKE_OK 20/20`.
- Pascal client smoke: 14 checks; recorded `KATANA_CLIENT_SMOKE 14/14`, `KATANA_CLIENT_OK`.
- Demo 1541 CLI: 14 checks; recorded `CLI_ALL 14/14`, `CLI_ALL_OK`.
- Demo 1558 Delphi: 12 checks; recorded `DELPHI_COMPAT 12/12`, `DELPHI_COMPAT_OK`.
- Demos 1542-1557 LCL GUI: real service runs; 16 real PNG screenshots under `demos/pascal/screenshots/`; business exports (CSV/XML/TXT/JSON) listed in `demos/pascal/LEDGER.md`.
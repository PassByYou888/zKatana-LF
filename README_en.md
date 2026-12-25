# zKatana-LF

> **Z-series open-source navigation**: this project is part of the Z-series open-source ecosystem. Project entry [zpascal.net](https://zpascal.net) · Capability and download overview [zpascal.net](https://zpascal.net/) · Desktop workbench [Z-Studio](https://zpascal.net/zstudio.html) · GitHub [@PassByYou888](https://github.com/PassByYou888) · Feedback [Issues](https://github.com/PassByYou888/zKatana-LF/issues)

> Chinese version: [README.md](README.md) | English version: [README_en.md](README_en.md)

[Chinese](README.md)

**projectdiscovery/katana v1.9.0 behind a language-neutral LingoFuse JSON protocol, with a first-class Pascal client and 20 real-world demos for crawling, URL discovery and security surface mapping.**

[![GitHub stars](https://img.shields.io/badge/upstream-katana%20%E2%98%8518k-blue)](https://github.com/projectdiscovery/katana)
![backend](https://img.shields.io/badge/katana-v1.9.0-green)
![protocol](https://img.shields.io/badge/LingoFuse-JSON%20v1-orange)
![client](https://img.shields.io/badge/Pascal-FPC%203.2.2%20%2F%20Delphi%2037-red)
![license](https://img.shields.io/badge/license-MIT-lightgrey)

## Why this project

[projectdiscovery/katana](https://github.com/projectdiscovery/katana) is a Go-based next-generation crawling and spidering framework (MIT, ~18k GitHub stars) known for **endpoint discovery, form extraction, technology fingerprinting, scope mapping and security surface auditing**. zKatana-LF wraps it as a language-neutral LingoFuse service: wrap once, use from any language. Pascal is the first official binding, not a hard-coded assumption.

- **Eight business APIs**: `crawl`, `endpoints`, `forms`, `tech`, `security`, `scope`, `sitemap`, `batch`, all sharing one JSON request/response envelope.
- **Zero-copy blobs**: `save_blob=true` spools the full normalized JSON or sitemap XML and returns path, size and SHA-256; Pascal maps it read-only through `TKatanaBlobView`.
- **20 real-world demos**: 1 CLI workbench, 18 Lazarus/FPC LCL desktop apps and 1 Delphi console app, all run against live public sites and producing business export files.
- **Ready for 30+ languages**: protocol, fields, units and error codes are explicit; a new binding only needs a JSON client and file reading.

## Architecture

```text
Pascal demos (LCL .lfm+.pas / CLI / Delphi)
        │  Katana.Facade / Katana.Client / Katana.Blob
        ▼
LingoFuse IPC  ipc:katana   JSON v1 request/response envelope
        ▼
zKatana-LF Python service  katana_lf_service.py
        │  validate params → katana.exe -jsonl -nc -silent → normalize → blob spool
        ▼
projectdiscovery/katana v1.9.0 (Go, MIT)  bin/katana.exe
```

## Service APIs

| API | Purpose | Key outputs |
| --- | --- | --- |
| `katana.info` / `katana.health` / `katana.ping` | Discovery and health check | backend version, parallelism, active jobs |
| `katana.crawl` | General crawl and endpoint inventory | `items[]`, `total`, `fetched`, `status_counts` |
| `katana.endpoints` | 13 endpoint categories (API/JS/docs/...) | `category_counts`, `query_param_count` |
| `katana.forms` | Form methods, enctypes and parameters | `forms[]`, `form_methods` |
| `katana.tech` | Technology fingerprinting | `techs[]`, `pages_with_tech` |
| `katana.security` | Sensitive surface and six security-header audit | `findings[]`, `header_findings[]`, `risk_score` |
| `katana.scope` | In-scope vs out-of-scope domains | `domains[]`, `in_scope_count`, `out_scope_count` |
| `katana.sitemap` | Standard sitemap.xml generation | `xml`, `urls[]`, `bytes` |
| `katana.batch` | Multi-target recon for 2-10 sites | `per_target[]`, `external_endpoints` |

See [docs/API.md](docs/API.md) for full parameters and fields.

## 20 real-world demos

| ID | Demo | Type | Use case | Live result |
| --- | --- | --- | --- | --- |
| 1541 | AllInOne | CLI | All 8 modes plus error-code coverage | 14/14 |
| 1542 | SiteInventory | LCL GUI | Site asset inventory ledger | 152 endpoints, 9 fetched |
| 1543 | ApiFinder | LCL GUI | API endpoint radar | 1 API endpoint |
| 1544 | JsScout | LCL GUI | Front-end JS asset audit | 3 JS files, 2.04 MB |
| 1545 | FormMapper | LCL GUI | Form and parameter inventory | 1 form / 12 params |
| 1546 | TechFingerprint | LCL GUI | Technology fingerprint report | React / Swagger UI / jQuery |
| 1547 | SecurityHeaderAudit | LCL GUI | Six security header coverage audit | 6/6 incomplete, risk 39 |
| 1548 | SensitiveSurfaceFinder | LCL GUI | Login/admin/docs exposure check | 2 login-page hits |
| 1549 | SitemapPublisher | LCL GUI | sitemap.xml + urls.txt release pack | 6 URLs / 650 bytes |
| 1550 | ScopeBoundaryAudit | LCL GUI | In-scope vs out-of-scope domains | 75 domains, 269 / 84 |
| 1551 | BatchRecon | LCL GUI | Two-target batch reconnaissance | 160 endpoints, 1 external |
| 1552 | DepthCompare | LCL GUI | depth=1 vs depth=2 experiment | 53 vs 8 under page budget |
| 1553 | RateLimitBench | LCL GUI | Conservative vs aggressive rate test | 14,391 ms vs 4,844 ms |
| 1554 | QueryParamAudit | LCL GUI | URLs carrying query parameters | 1 / 8 |
| 1555 | BlobArchive | LCL GUI | Zero-copy archive and manifest | 101,123 bytes, mapped |
| 1556 | SurfaceMixBoard | LCL GUI | Category mix and top-host board | 324 endpoints / 6 cats / 45 hosts |
| 1557 | RemediationPlanner | LCL GUI | Prioritized P1/P2/P3 security plan | P1 4 / P2 2 / P3 2 |
| 1558 | DelphiCompat | Delphi | Delphi 37 Win64 compatibility flow | 12/12 |
| 1592 | BrokenEndpointFinder | LCL GUI | Broken endpoint finder (4xx/5xx/fetch errors) | 10 fetched, 1 HTTP 404 anomaly |
| 1593 | HostBudgetPlanner | LCL GUI | Host aggregation and crawl budget planner | 45 hosts / 324 endpoints, top www.python.org |

Build/run instructions are in [demos/pascal/README.md](demos/pascal/README.md).

## Quick start

```powershell
python -X utf8 .\tests\katana_smoke_upstream.py    # upstream CLI smoke, 16 checks
python -X utf8 .\tests\lf_client_smoke.py          # LingoFuse protocol smoke, 20 checks
```

Start the service:

```powershell
python -X utf8 .\katana_lf_service.py
```

Call it from Pascal:

```pascal
uses Katana.Facade;

F := TKatanaFacade.Create(BaseDir, KATANA_DEFAULT_ENDPOINT, True);
try
  F.EnsureService;
  R := F.CrawlUrl('https://books.toscrape.com/', 1, 10);
  WriteLn(R.Summary.Text, ' total=', R.Total, ' fetched=', R.Fetched);
finally
  F.Free;
end;
```

## Repository layout

```text
katana_lf_service.py       LingoFuse service entry
src/katana/                validation, rules, engine, protocol bridge, normalization
config/service.json        service config (App Katana / ipc:katana)
clients/pascal/            official Pascal client (7 units + lf)
demos/pascal/              18 demos, Common, screenshots, LEDGER
deploy/                    place katana.exe and LingoFuse DLLs at build time (not committed)
docs/                      API, build/run, Pascal client and ecosystem notes
scripts/                   service start and upstream build helpers
tests/                     upstream smoke and LingoFuse smoke
```

## Documentation

- [docs/API.md](docs/API.md): envelope, parameter ranges, outputs and error codes
- [docs/BUILD_AND_RUN.md](docs/BUILD_AND_RUN.md): build katana, run service, smoke tests, demo build
- [docs/PASCAL_CLIENT.md](docs/PASCAL_CLIENT.md): seven client units and usage
- [docs/ECOSYSTEM.md](docs/ECOSYSTEM.md): position in the z-series crawler/extraction bridges
- [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md): third-party components and licenses

## License and acknowledgements

This project is MIT licensed. Core crawling comes from [projectdiscovery/katana](https://github.com/projectdiscovery/katana) (MIT), and cross-language invocation is powered by LingoFuse. Thanks to ProjectDiscovery and all upstream contributors.

## Responsible use

Only crawl, map or audit sites you own or are explicitly authorized to test. Default rate limits, page caps and time budgets are intentionally conservative; do not remove them in a way that burdens target sites.

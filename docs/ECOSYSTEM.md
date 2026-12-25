# Ecosystem Notes

zKatana-LF is the sixth entry in the author's z-series of crawler / extraction bridges. The goal is consistent: wrap a best-in-class crawler behind a language-neutral LingoFuse JSON v1 service, then ship a first-class Pascal client and a broad demo matrix, so future language bindings (30+ planned) only need to speak the same protocol.

## Position in the z-series

| Project | Upstream | Focus | Endpoint |
| --- | --- | --- | --- |
| zCrawl-LF | crawl4ai | browser crawling | `ipc:zcrawl` |
| zScrapling-LF | Scrapling | adaptive scraping | `ipc:scrapling` |
| zTrafilatura-LF | trafilatura 2.4.0 | article text | `ipc:trafilatura` |
| zYtDlp-LF | yt-dlp 2026.12.12 | video/audio media | `ipc:ytdlp` |
| zColly-LF | gocolly/colly v2.3.0 | general-purpose Go crawler | `ipc:colly` |
| **zKatana-LF** | **projectdiscovery/katana v1.9.0** | **URL discovery / endpoint surface mapping** | **`ipc:katana`** |

## Upstream

- projectdiscovery/katana (MIT, https://github.com/projectdiscovery/katana) is a next-generation crawling and spidering framework from ProjectDiscovery with roughly 18k GitHub stars. Version tested here: v1.9.0, built with Go 1.25.0 and `CGO_ENABLED=0`.
- Unlike a general fetch/extract crawler, katana excels at URL discovery, endpoint inventory, form extraction, technology fingerprinting, scope mapping and security surface auditing. zKatana-LF normalizes katana JSONL output into stable service objects so future language clients do not parse katana internals.

## Design choices

- **Language-neutral protocol first**: eight modes (`crawl`, `endpoints`, `forms`, `tech`, `security`, `scope`, `sitemap`, `batch`) share one JSON envelope; Pascal is the first binding, not a hard-coded assumption.
- **One process per job**: each job invokes `katana.exe` with `-jsonl -nc -silent`, isolates failures, and controls concurrency with a semaphore (default 3 jobs, 150 s timeout).
- **Zero-copy evidence**: `save_blob=true` writes the full normalized JSON (or sitemap XML with `blob_format=text`) to spool and returns `path/size/sha256/mime`; Pascal maps it read-only through `TKatanaBlobView`.
- **Practical demo matrix**: 18 demos (1 CLI + 16 LCL GUI + 1 Delphi) turn raw crawl data into inventory ledgers, API/JS/form/tech reports, security header audits, remediation plans, sitemap publisher packages, scope boundary reports, batch reconnaissance, rate/depth benchmarks and blob archiving.
- **Real sites only**: smoke tests and demos run against public sites including `books.toscrape.com`, `quotes.toscrape.com`, `httpbin.org`, `jsonplaceholder.typicode.com`, `petstore.swagger.io` and `python.org`; no mock data.

## Forward compatibility

The service protocol is explicit about units, limits and error codes. New language clients only need a JSON client and a zero-copy file reader for blobs; they do not need Go tooling or katana flags. The Pascal and Python naming (`Katana.*`, `katana.*`) keeps the future 30+ language bindings consistent with earlier z-series projects.
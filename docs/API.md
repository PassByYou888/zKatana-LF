# zKatana-LF Service API

App: `Katana`. Endpoint: `ipc:katana`. Protocol version: `1`. Backend: projectdiscovery/katana v1.9.0 (`katana.exe`).

Every call carries UTF-8 JSON text through LingoFuse string-bytes handles.

Request envelope:

```json
{"v": 1, "seq": 7, "data": {"url": "https://books.toscrape.com/"}}
```

Success response:

```json
{"ok": true, "v": 1, "api": "katana.crawl", "data": {}, "meta": {"elapsed_ms": 5200.0, "ts": 1766600000}}
```

Failure response:

```json
{"ok": false, "v": 1, "api": "katana.crawl", "error": {"code": "INVALID_URL", "message": "..."}, "meta": {}}
```

## Common parameters

- `url`: single HTTP/HTTPS URL (or 2-10 URLs via `urls` for `katana.batch`).
- `depth`: crawl depth, 1 to 4, default 1.
- `max_pages`: page limit, 1 to 100, default 20.
- `duration_s`: crawl time budget, 5 to 60 seconds, default 20.
- `concurrency`: katana `-c`, 1 to 10, default 5.
- `rate_limit`: katana `-rl`, 1 to 100 requests/second, default 25.
- `delay_s`: katana `-rd`, 0 to 2, default 0.
- `timeout_s`: katana `-timeout`, 2 to 30, default 10.
- `retries`: katana `-retry`, 0 to 2, default 1.
- `field_scope`: `rdn` (default), `fqdn`, or `dn`.
- `display_out_scope`: boolean; allow out-of-scope endpoints to be displayed (`-do`).
- `no_scope`: boolean; disable scope filtering (`-ns`).
- `js_crawl`: boolean; enable headless JS crawling (`-jc`).
- `jsluice`: boolean; extract URLs from JS (`-jsl`).
- `form_extraction`: boolean; forced true for `forms` mode and crawl.
- `xhr_extraction`: boolean; collect XHR requests (`-xhr`).
- `tech_detect`: boolean; forced true for `tech` mode.
- `known_files`: `all`, `robotstxt`, or `sitemapxml` (`-kf`).
- `match_regex`, `filter_regex`: optional regular expressions (`-mr` / `-fr`).
- `exclude_extensions`: optional list of up to 30 extensions (`-ef`).
- `category`: for `katana.endpoints`: `all` (default), `api`, `js`, `css`, `image`, `font`, `doc`, `archive`, `admin`, `sensitive`, `form`, `page`, `other`.
- `save_blob`: when true, result data is written to a spool file and returned as a `blob` reference.
- `blob_format`: `json` (default) or `text`; text prefers `.xml` when `data.xml` exists, then `.txt` for `text`, otherwise JSON text.

The service runs one katana process per job, caps concurrency with a semaphore (default 3 jobs), enforces job timeout (150 s), and cleans stale spool files.

## `katana.info`

Returns `service`, `version`, `app`, `endpoint`, `backend`, `backend_version`, `worker_exe`, `worker_available`, `apis`, `modes`, `max_parallel`, `spool_dir`.

## `katana.health`

Returns `status`, `backend_ready`, `active_jobs`, `jobs_total`, `jobs_ok`, `jobs_failed`, `uptime_s`.

## `katana.ping`

Returns `{pong: true, service: "zKatana-LF", version: "0.1.0"}`.

## `katana.crawl`

Runs a katana crawl from `url` and normalizes JSONL records into `items[]`. Each item has `url`, `method`, `status_code`, `content_length`, `content_type`, `tag`, `attribute`, `source`, `error`, `fetched`, `forms_count`, `xhr_count`, `technologies[]`, `category`, `host`, `path`, `query`, `query_params[]`.

Response `data`: `targets[]`, `stats`, `total` (unique endpoints), `fetched`, `unfetched`, `status_counts{}`, `methods{}`, `hosts_count`, `top_hosts[]`, `items[]`, `count`, `elapsed_ms`. With `save_blob=true` returns `blob` (`path`, `name`, `size`, `sha256`, `mime`).

## `katana.endpoints`

Same crawl pipeline, then declares endpoint categories. `category` filters returned `items[]`; `category_counts{}` always covers all discovered endpoints. Extra fields: `category`, `category_counts{}`, `query_param_count`. Response counters: `count` (selected), `total` (all unique), `fetched`, `unfetched`, `status_counts{}`, `hosts_count`.

## `katana.forms`

Extracts forms from crawled HTML. Response `data`: `forms[]` (`page`, `method`, `action`, `enctype`, `parameters[]`, `parameter_count`, `pages_count`), `count`, `pages_with_forms`, `form_methods{}`, `items[]` (pages carrying forms), plus crawl counters.

## `katana.tech`

Technology fingerprinting via `-td`. Response `data`: `techs[]` (`name`, `count`, `sample_pages[]`), `count`, `pages_with_tech`, `items[]` (per-page `url`, `status_code`, `technologies[]`), plus crawl counters.

## `katana.security`

Focused surface audit. Response `data` includes `items[]`, `findings[]` (`rule`, `severity`, `url`, `method`, `status_code`, `fetched`, `category`), `findings_count`, `severity_counts{}` (`high/medium/low/info`), `header_findings[]` (`header`, `severity`, `present_pages`, `missing_pages`, `coverage_pct`), `header_pages[]` (`url`, `status_code`, `headers_present`, `missing[]`), `pages_audited`, `risk_score` (0-100), `rating` (`low` / `medium` / `high`), plus crawl counters.

Sensitive rules cover login/admin/API docs/GraphQL/backup/config/secret path patterns. Header audit covers `strict-transport-security`, `content-security-policy`, `x-frame-options`, `x-content-type-options`, `referrer-policy`, and `permissions-policy`.

## `katana.scope`

Maps discovered hosts against target registrable domains. Response `data`: `roots[]`, `domains[]` (`domain`, `count`, `in_scope`), `domains_count`, `in_scope_count`, `out_scope_count`, `items[]` where each item adds `in_scope: bool`, plus crawl counters.

## `katana.sitemap`

Keeps fetched 2xx HTML/page endpoints (excluding static extensions), sorts and emits standard XML. Response `data`: `urls[]`, `url_count`, `count`, `bytes`, `xml`, `items[]`, plus crawl counters. With `save_blob=true, blob_format=text` the spool file is `.xml`.

## `katana.batch`

Multi-target reconnaissance. Requires `urls[]` with 2 to 10 targets. Response `data`: `items[]`, `count`, `per_target[]` (`target`, `root`, `endpoints`, `fetched`, `unfetched`, `status_counts{}`), `external_endpoints`, plus crawl counters.

## `katana.bye` and `katana.shutdown`

`bye` records a client goodbye; `shutdown` asks the service to exit gracefully.

## Error codes

`BAD_REQUEST`, `INVALID_URL`, `INVALID_RULE`, `BACKEND_UNAVAILABLE`, `JOB_TIMEOUT`, `JOB_FAILED`, `TOO_MANY_URLS`, `BUSY`, `INTERNAL`.
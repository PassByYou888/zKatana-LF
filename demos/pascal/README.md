# zKatana-LF Pascal Demos

18 real-world demos for the zKatana-LF service: 1 CLI workbench (1541), 16 Lazarus/FPC LCL GUI applications (1542-1557), and 1 Delphi compatibility demo (1558). Every mode of `projectdiscovery/katana` is exercised against live public sites: crawl, endpoints/categories, forms, tech fingerprint, security audit, scope, sitemap, batch, blobs, rate/depth tradeoffs, and remediation planning.

## Demo matrix

| ID | Demo | Application | API focus |
| --- | --- | --- | --- |
| 1541 | AllInOne | CLI | All 8 modes and error-code coverage | all + errors |
| 1542 | SiteInventory | Site asset inventory and CSV ledger | crawl |
| 1543 | ApiFinder | API endpoint radar | endpoints(api) |
| 1544 | JsScout | Front-end JS asset audit | endpoints(js) |
| 1545 | FormMapper | Form and parameter inventory | forms |
| 1546 | TechFingerprint | Technology fingerprint report | tech |
| 1547 | SecurityHeaderAudit | Six security headers coverage | security |
| 1548 | SensitiveSurfaceFinder | Login/admin/docs exposure check | security |
| 1549 | SitemapPublisher | sitemap.xml + urls.txt release pack | sitemap |
| 1550 | ScopeBoundaryAudit | In-scope vs out-of-scope domains | scope |
| 1551 | BatchRecon | Two-target reconnaissance | batch |
| 1552 | DepthCompare | depth=1 vs depth=2 experiment | crawl |
| 1553 | RateLimitBench | Conservative vs aggressive rate test | crawl |
| 1554 | QueryParamAudit | URLs carrying query parameters | endpoints |
| 1555 | BlobArchive | Zero-copy blob archive + manifest | crawl + blob |
| 1556 | SurfaceMixBoard | Category mix and top hosts | endpoints |
| 1557 | RemediationPlanner | Prioritized P1/P2/P3 security plan | security |
| 1558 | DelphiCompat | Delphi 37 Win64 compatibility flow | representative |

## Real run evidence

- 1541 CLI: `CLI_ALL 14/14`, `CLI_ALL_OK`.
- 1542-1557 LCL GUI: auto mode exit 0, every `result.json` has `ok: true`, every `run.log` ends with `DEMO_OK`, 16 real PNG screenshots under `screenshots/`.
- 1558 Delphi: `DELPHI_COMPAT 12/12`, `DELPHI_COMPAT_OK`.
- Business exports produced next to the executables include: `site_inventory.csv`, `api_endpoints.csv`, `js_assets.csv`, `forms_inventory.csv`, `tech_stack.csv`, `security_headers.csv`, `sensitive_findings.csv`, `sitemap_published.xml`, `sitemap_urls.txt`, `scope_domains.csv`, `batch_targets.csv`, `depth_compare.csv`, `rate_bench.csv`, `query_params.csv`, `archive_manifest.json`, `snapshot_*.json`, `surface_mix.csv`, `top_hosts.csv`, and `remediation_plan.csv`.

## Build and run

See repository `docs/BUILD_AND_RUN.md`. GUI demos accept:

```text
--auto --shot=<screen.png> --json=<result.json> --log=<run.log> --base=<repo-or-demo-root>
--url=<override URL> --extra=<second input>
```

CSV/XML/TXT/JSON business exports are written beside the executable. Sources are paired `.lfm` + `.pas` LCL forms; no UI is constructed entirely in code.


## 2026-12-25 补充实际应用 Demo（1592–1593，实跑与截图）

本次全部新增 Demo 均按知识库 UI 刚性红线用 `.lfm` + `.pas` 成对实现（`{$R *.lfm}`、`Application.Scaled := False`、正文 `Font.Height = -16`），全部经 `lazbuild` 编译并通过 `--auto` 实跑，日志末尾 `DEMO_OK`；截图为真实窗口 PNG（归档在 `screenshots\`），业务导出文件写在 Q 盘工作副本的 `Binary\`。

- **1592 `_1592_zKatana_BrokenEndpointFinder`** — 异常端点侦察器：筛出已抓取端点中的 4xx/5xx/抓取错误并导出修复清单；实跑：已抓取 10 个端点，发现 1 个异常端点（HTTP 404），导出 broken_endpoints.csv；截图 `screenshots\1592_zKatana_BrokenEndpointFinder.png`。
- **1593 `_1593_zKatana_HostBudgetPlanner`** — 主机预算规划器：按主机聚合端点并按占比估算抓取预算；实跑：主机 45 个 / 端点 324；预算 12 页，优先 www.python.org（149 端点），导出 host_budget.csv；截图 `screenshots\1593_zKatana_HostBudgetPlanner.png`。

常用运行方式（示例）：

```powershell
.\Binary\_1592_zKatana_BrokenEndpointFinder.exe --auto --base=<demo-dir> --json=result.json --log=run.log --shot=screen.png
```

每个新增 GUI Demo 都接受 `--auto --base=<demo-dir> --json=<result.json> --log=<run.log> --shot=<screen.png>`，并支持 `--url=` / `--input1=` / `--extra=` / `--input2=` 覆盖默认输入；默认值均指向可访问的真实公开站点，可直接点击窗口按钮复跑。

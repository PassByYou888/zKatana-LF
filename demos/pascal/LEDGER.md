# Demo Ledger - zKatana-LF

Backend: projectdiscovery/katana v1.9.0 (Go, MIT). Service: App `Katana`, endpoint `ipc:katana`, protocol v1.

| ID | Short name | Type | Result | Screenshot |
| --- | --- | --- | --- | --- |
| 1541 | AllInOne | CLI | 14/14, CLI_ALL_OK | - |
| 1542 | SiteInventory | LCL GUI | ok, 152 endpoints | 1542_zKatana_SiteInventory.png |
| 1543 | ApiFinder | LCL GUI | ok, 1 API endpoint | 1543_zKatana_ApiFinder.png |
| 1544 | JsScout | LCL GUI | ok, 3 JS assets | 1544_zKatana_JsScout.png |
| 1545 | FormMapper | LCL GUI | ok, 1 form / 12 params | 1545_zKatana_FormMapper.png |
| 1546 | TechFingerprint | LCL GUI | ok, 3 technologies | 1546_zKatana_TechFingerprint.png |
| 1547 | SecurityHeaderAudit | LCL GUI | ok, 6 headers audited | 1547_zKatana_SecurityHeaderAudit.png |
| 1548 | SensitiveSurfaceFinder | LCL GUI | ok, 2 findings | 1548_zKatana_SensitiveSurfaceFinder.png |
| 1549 | SitemapPublisher | LCL GUI | ok, 6 URLs / 650 bytes | 1549_zKatana_SitemapPublisher.png |
| 1550 | ScopeBoundaryAudit | LCL GUI | ok, 75 domains | 1550_zKatana_ScopeBoundaryAudit.png |
| 1551 | BatchRecon | LCL GUI | ok, 160 endpoints | 1551_zKatana_BatchRecon.png |
| 1552 | DepthCompare | LCL GUI | ok, depth 1 vs 2 | 1552_zKatana_DepthCompare.png |
| 1553 | RateLimitBench | LCL GUI | ok, conservative vs aggressive | 1553_zKatana_RateLimitBench.png |
| 1554 | QueryParamAudit | LCL GUI | ok, 1 query URL | 1554_zKatana_QueryParamAudit.png |
| 1555 | BlobArchive | LCL GUI | ok, mapped=True | 1555_zKatana_BlobArchive.png |
| 1556 | SurfaceMixBoard | LCL GUI | ok, 6 categories | 1556_zKatana_SurfaceMixBoard.png |
| 1557 | RemediationPlanner | LCL GUI | ok, P1 4 / P2 2 / P3 2 | 1557_zKatana_RemediationPlanner.png |
| 1558 | DelphiCompat | Delphi console | 12/12, DELPHI_COMPAT_OK | - |

## 补充 Demo 验收（2026-12-25，1592–1593）

- **1592 BrokenEndpointFinder**：异常端点侦察器：筛出已抓取端点中的 4xx/5xx/抓取错误并导出修复清单；实跑结果：已抓取 10 个端点，发现 1 个异常端点（HTTP 404），导出 broken_endpoints.csv；`DEMO_OK`；截图 `screenshots\1592_zKatana_BrokenEndpointFinder.png`。
- **1593 HostBudgetPlanner**：主机预算规划器：按主机聚合端点并按占比估算抓取预算；实跑结果：主机 45 个 / 端点 324；预算 12 页，优先 www.python.org（149 端点），导出 host_budget.csv；`DEMO_OK`；截图 `screenshots\1593_zKatana_HostBudgetPlanner.png`。

新增 GUI 均为 `.lfm` + `.pas` 成对实现并通过实机复验，源码与截图已同步到 `demos\pascal\`；Q 盘工作副本保留各自的 `result.json` 与 `run.log`。

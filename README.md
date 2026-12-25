# zKatana-LF

> **Z 系开源项目导航**：本项目属于 Z 系开源生态。项目入口 [zpascal.net](https://zpascal.net) · 能力与下载总览 [zpascal.net](https://zpascal.net/) · 桌面工作台 [Z-Studio](https://zpascal.net/zstudio.html) · 开源主页 [GitHub @PassByYou888](https://github.com/PassByYou888) · 问题反馈 [Issues](https://github.com/PassByYou888/zKatana-LF/issues)

> 中文版：[README.md](README.md) | English version: [README_en.md](README_en.md)

**把 projectdiscovery/katana v1.9.0 接入 LingoFuse 语言无关 JSON 协议，并配套完整 Pascal 客户端与 20 个真实应用 Demo 的爬虫/资产测绘引擎。**

[![GitHub stars](https://img.shields.io/badge/upstream-katana%20%E2%98%8518k-blue)](https://github.com/projectdiscovery/katana)
![backend](https://img.shields.io/badge/katana-v1.9.0-green)
![protocol](https://img.shields.io/badge/LingoFuse-JSON%20v1-orange)
![client](https://img.shields.io/badge/Pascal-FPC%203.2.2%20%2F%20Delphi%2037-red)
![license](https://img.shields.io/badge/license-MIT-lightgrey)

## 为什么做这个项目

[projectdiscovery/katana](https://github.com/projectdiscovery/katana) 是 Go 编写的下一代爬虫与 URL 发现框架（MIT，约 18k star），强项是**端点盘点、表单提取、技术指纹、范围测绘与安全表面审计**。zKatana-LF 把它封装成语言无关的 LingoFuse 服务：一次封装，任何语言都能用；Pascal 是第一个官方客户端，而不是写死的耦合。

- **8 个业务 API**：`crawl`、`endpoints`、`forms`、`tech`、`security`、`scope`、`sitemap`、`batch`，共享同一 JSON 请求/响应包络。
- **零拷贝大对象**：`save_blob=true` 把完整规范化 JSON 或 sitemap XML 落盘 spool，只回传路径、大小、SHA-256；Pascal 用 `TKatanaBlobView` 只读映射。
- **20 个真实应用 Demo**：1 个 CLI 工作台 + 18 个 Lazarus/FPC LCL 桌面程序 + 1 个 Delphi 控制台程序，全部对真实公网站点实跑并产出业务导出文件。
- **为 30+ 语言预留**：协议、字段、错误码与单位全部显式化，新增语言只需一个 JSON 客户端和文件读取能力。

## 架构

```text
Pascal Demo (LCL .lfm+.pas / CLI / Delphi)
        │  Katana.Facade / Katana.Client / Katana.Blob
        ▼
LingoFuse  IPC  ipc:katana   JSON v1 请求信封 / 响应信封
        ▼
zKatana-LF Python 服务  katana_lf_service.py
        │  参数校验 → katana.exe -jsonl -nc -silent → 规范化对象 → blob spool
        ▼
projectdiscovery/katana v1.9.0 (Go, MIT)  bin/katana.exe
```

## 服务 API 一览

| API | 作用 | 关键输出 |
| --- | --- | --- |
| `katana.info` / `katana.health` / `katana.ping` | 服务发现与健康检查 | 后端版本、并发、活跃任务 |
| `katana.crawl` | 通用抓取与端点清单 | `items[]`、`total`、`fetched`、`status_counts` |
| `katana.endpoints` | 端点分类（API/JS/CSS/文档/敏感等 13 类） | `category_counts`、`query_param_count` |
| `katana.forms` | 表单、方法、enctype 与参数提取 | `forms[]`、`form_methods` |
| `katana.tech` | 技术栈指纹 | `techs[]`、`pages_with_tech` |
| `katana.security` | 敏感面与 6 项安全响应头审计 | `findings[]`、`header_findings[]`、`risk_score` |
| `katana.scope` | 站内/站外域名边界 | `domains[]`、`in_scope_count`、`out_scope_count` |
| `katana.sitemap` | 生成标准 sitemap.xml | `xml`、`urls[]`、`bytes` |
| `katana.batch` | 2–10 个目标的批量侦察 | `per_target[]`、`external_endpoints` |

完整参数与字段见 [docs/API.md](docs/API.md)。

## 20 个真实应用 Demo

| 编号 | Demo | 类型 | 应用场景 | 实跑结果 |
| --- | --- | --- | --- | --- |
| 1541 | AllInOne | CLI | 8 个模式与错误码全覆盖工作台 | 14/14 |
| 1542 | SiteInventory | LCL GUI | 站点资产盘点台账 | 152 端点，已抓 9 |
| 1543 | ApiFinder | LCL GUI | API 端点雷达 | API 端点 1 |
| 1544 | JsScout | LCL GUI | 前端 JS 资产审计 | 3 个 JS，2.04 MB |
| 1545 | FormMapper | LCL GUI | 表单与提交参数清点 | 1 表单 / 12 参数 |
| 1546 | TechFingerprint | LCL GUI | 技术指纹识别 | React / Swagger UI / jQuery |
| 1547 | SecurityHeaderAudit | LCL GUI | 6 项安全响应头覆盖率审计 | 6/6 未全覆盖，风险 39 |
| 1548 | SensitiveSurfaceFinder | LCL GUI | 登录/后台/文档敏感面发现 | 命中 2 条 login-page |
| 1549 | SitemapPublisher | LCL GUI | 生成 sitemap.xml 与 urls.txt | 6 URL / 650 字节 |
| 1550 | ScopeBoundaryAudit | LCL GUI | 站内与站外域名边界 | 75 域，站内 269 / 站外 84 |
| 1551 | BatchRecon | LCL GUI | 多目标批量侦察 | 160 端点，域外 1 |
| 1552 | DepthCompare | LCL GUI | depth=1 与 depth=2 对照实验 | 53 vs 8（固定页数预算） |
| 1553 | RateLimitBench | LCL GUI | 保守与高速限速实测 | 14,391 ms vs 4,844 ms |
| 1554 | QueryParamAudit | LCL GUI | 带查询参数 URL 审计 | 1 / 8 |
| 1555 | BlobArchive | LCL GUI | 零拷贝归档与清单 | 101,123 字节，映射成功 |
| 1556 | SurfaceMixBoard | LCL GUI | 端点分类与主机分布看板 | 324 端点 / 6 类 / 45 主机 |
| 1557 | RemediationPlanner | LCL GUI | P1/P2/P3 修复优先级计划 | P1 4 / P2 2 / P3 2 |
| 1558 | DelphiCompat | Delphi | Delphi 37 Win64 兼容示例 | 12/12 |
| 1592 | BrokenEndpointFinder | LCL GUI | 异常端点侦察：4xx/5xx/抓取错误修复清单 | 抓取 10 端点，发现 1 个 HTTP 404 异常 |
| 1593 | HostBudgetPlanner | LCL GUI | 主机预算规划：端点聚合与抓取页数分配 | 45 主机 / 324 端点，优先 www.python.org |

构建与运行方式见 [demos/pascal/README.md](demos/pascal/README.md)。

## 快速开始

```powershell
python -X utf8 .\tests\katana_smoke_upstream.py    # 上游 CLI 冒烟，16 项
python -X utf8 .\tests\lf_client_smoke.py          # LingoFuse 协议冒烟，20 项
```

启动服务：

```powershell
python -X utf8 .\katana_lf_service.py
```

在 Pascal 中调用：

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

## 仓库结构

```text
katana_lf_service.py       LingoFuse 服务入口
src/katana/                参数校验、规则、引擎、协议桥、规范化
config/service.json        服务配置（App Katana / ipc:katana）
clients/pascal/            官方 Pascal 客户端（7 单元 + lf）
demos/pascal/              20 个 Demo 源码、Common、screenshots、LEDGER
deploy/                    构建时放入 katana.exe 与 LingoFuse DLL（不提交二进制）
docs/                      API、构建运行、Pascal 客户端、生态说明
scripts/                   服务启动与上游构建辅助脚本
tests/                     上游冒烟、LingoFuse 冒烟
```

## 文档导航

- [docs/API.md](docs/API.md)：协议信封、参数范围、各 API 输出字段与错误码
- [docs/BUILD_AND_RUN.md](docs/BUILD_AND_RUN.md)：katana 构建、服务启动、冒烟与 Demo 编译
- [docs/PASCAL_CLIENT.md](docs/PASCAL_CLIENT.md)：7 个客户端单元与调用示例
- [docs/ECOSYSTEM.md](docs/ECOSYSTEM.md)：在 z 系爬虫/抽取项目中的定位与演进
- [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)：第三方组件与许可证

## 许可证与致谢

本项目采用 MIT 许可证。核心爬虫能力来自 [projectdiscovery/katana](https://github.com/projectdiscovery/katana)（MIT），跨语言调用基于 LingoFuse。感谢 ProjectDiscovery 团队和所有上游贡献者。

## 安全与合规提示

请仅对自己拥有或获得明确授权的站点执行爬取、端点测绘与安全审计；默认限速、页数上限与时间预算均有意保持克制，请勿去掉限制对目标站点造成压力。

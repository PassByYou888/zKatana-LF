# zKatana-LF Pascal Client

`clients\pascal\` holds the official Pascal bridge: FPC 3.2.2 / Lazarus compatible and Delphi 37 Win64 compatible. It talks to the LingoFuse service through App `Katana`, endpoint `ipc:katana`, with UTF-8 JSON text envelopes.

## Units

- `Katana.Types.pas` — constants, API names, timeouts and typed records (`TKatanaBlobRef`, `TKatanaServiceInfo`, `TKatanaHealth`, universal `TKatanaResult` with `Summary`).
- `Katana.Json.pas` — non-mutating JSON lookups and fresh-root parsing; getters are type-tolerant and fall back to defaults when a key is missing.
- `Katana.Protocol.pas` — request builders (`KatanaBuildParamsRequest`, `KatanaBuildUrlParams`, `KatanaBuildUrlParamsEx`, `KatanaBuildCrawlParams`, `KatanaBuildCategoryParams`, `KatanaBuildBatchParams`) and response parsers.
- `Katana.Client.pas` — transport layer (mesh/refcount/LingoFuse call) plus per-API methods (`Crawl`, `Endpoints`, `Forms`, `Tech`, `Security`, `Scope`, `Sitemap`, `Batch`, `Bye`, `Shutdown`).
- `Katana.Blob.pas` — read-only Windows file mapping (`CreateFileMapping + MapViewOfFile`) for spool blobs.
- `Katana.Service.Manager.pas` — locates `katana_lf_service.py` and a Python interpreter, starts the service when needed and waits for readiness.
- `Katana.Facade.pas` — `TKatanaFacade`: automatic service ensure plus convenient `*Url` wrappers.
- `lf\lingofuse_import.pas`, `lf\lingofuse_helper.pas` — unmodified LingoFuse Pascal bindings (MIT).

## Typical use

```pascal
uses Katana.Types, Katana.Facade;

F := TKatanaFacade.Create(BaseDir, KATANA_DEFAULT_ENDPOINT, True);
try
  if not F.EnsureService then
    raise Exception.Create(F.LastMessage.Text);

  R := F.CrawlUrl('https://books.toscrape.com/', 1, 10);
  if R.Ok then
    WriteLn(R.Summary.Text, ' endpoints=', R.Total, ' fetched=', R.Fetched);

  R := F.EndpointsUrl('https://httpbin.org/', 'api', 1, 20);
  WriteLn('api endpoints=', R.Count);
finally
  F.Free;
end;
```

## Result fields

`TKatanaResult.DataJson` carries the complete `data` object as JSON text for per-item inspection. Convenience scalars are filled per API: `Total`, `Count`, `Fetched`, `Unfetched`, `HostsCount`, `QueryParamCount`, `PagesWithForms`, `PagesWithTech`, `PagesAudited`, `FindingsCount`, `RiskScore`, `InScopeCount`, `OutScopeCount`, `DomainsCount`, `UrlCount`, `Bytes`, `ExternalEndpoints`, `Category`, `Rating`, `Xml`, `Blob`, `ElapsedMs`.

## Notes

- Timeouts in `Katana.Types.pas`: info/health 15 s, crawl/endpoints/forms/tech/security/scope/sitemap 180 s, batch 220 s, startup 60 s.
- `TKatanaBlobView.OpenRef(R.Blob)` maps the spool file without copying it through LingoFuse; `AsString` copies only when explicitly requested (see demo 1555).
- Compile with `-Mdelphi` under FPC; add `clients\pascal`, `clients\pascal\lf` plus a folder holding Z core units to the unit search path.
- Delphi: add `clients\pascal` and `clients\pascal\lf` to the unit search path; `Katana.Blob.pas` uses Winapi mapping APIs.
- The service manager searches for `katana_lf_service.py` upward from the demo folder and through `KATANA_LF_ROOT`; `KATANA_LF_SERVICE_PYTHON` can point to a specific Python executable.
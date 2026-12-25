unit Katana.Protocol;
{ ============================================================================
  Katana.Protocol - JSON request builders and response parsers for zKatana-LF.
  Envelope v1 uses ok/v/api/data/meta fields; errors carry code/message/detail.
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json;

function KatanaJsonEscape(const S: string): string;
function KatanaQuote(const S: string): TPascalString;
function KatanaBuildParamsRequest(const ParamsJson: TPascalString; Seq: Integer = 0): TZ_JsonObject;
function KatanaBuildUrlParams(const Url: string): TPascalString;
function KatanaBuildUrlParamsEx(const Url: string; const ExtraJsonPairs: string = ''): TPascalString;
function KatanaBuildCrawlParams(const Url: string; Depth, MaxPages: Integer; SaveBlob: Boolean = False): TPascalString;
function KatanaBuildCategoryParams(const Url, Category: string; Depth, MaxPages: Integer): TPascalString;
function KatanaBuildBatchParams(const Urls: array of string; Depth, MaxPages: Integer): TPascalString;

function KatanaEnvelopeOk(root: TZ_JsonObject): Boolean;
procedure KatanaReadError(root: TZ_JsonObject; out Code, Msg: TPascalString);
procedure KatanaParseBlob(obj: TZ_JsonObject; out Blob: TKatanaBlobRef);
function KatanaParseInfo(root: TZ_JsonObject; const Raw: TPascalString): TKatanaServiceInfo;
function KatanaParseHealth(root: TZ_JsonObject; const Raw: TPascalString): TKatanaHealth;
function KatanaParseResult(const Api: string; root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TKatanaResult;

implementation

function KatanaJsonEscape(const S: string): string;
begin
  Result := StringReplace(S, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '\"', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '\r', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '\n', [rfReplaceAll]);
  Result := StringReplace(Result, #9, '\t', [rfReplaceAll]);
end;

function KatanaQuote(const S: string): TPascalString;
begin
  Result := TPascalString('"' + KatanaJsonEscape(S) + '"');
end;

function KatanaBuildParamsRequest(const ParamsJson: TPascalString; Seq: Integer): TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
  try
    if (ParamsJson <> '') and (Trim(ParamsJson.Text) <> '') then
      Result.ParseText(ParamsJson.Text, True);
  except
    { leave empty object; server will report BAD_REQUEST }
  end;
  Result.I['v'] := KATANA_PROTOCOL_VERSION;
  Result.I['seq'] := Seq;
end;

function KatanaBuildUrlParams(const Url: string): TPascalString;
begin
  Result := TPascalString('{"url":"' + KatanaJsonEscape(Url) + '"}');
end;

function KatanaBuildUrlParamsEx(const Url: string; const ExtraJsonPairs: string): TPascalString;
var
  s: string;
begin
  s := '{"url":"' + KatanaJsonEscape(Url) + '"';
  if Trim(ExtraJsonPairs) <> '' then
    s := s + ',' + ExtraJsonPairs;
  s := s + '}';
  Result := TPascalString(s);
end;

function KatanaBuildCrawlParams(const Url: string; Depth, MaxPages: Integer; SaveBlob: Boolean): TPascalString;
var
  s: string;
begin
  s := '{"url":"' + KatanaJsonEscape(Url) + '","depth":' + IntToStr(Depth) +
       ',"max_pages":' + IntToStr(MaxPages) + ',"duration_s":20,"concurrency":5,"rate_limit":25';
  if SaveBlob then
    s := s + ',"save_blob":true';
  s := s + '}';
  Result := TPascalString(s);
end;

function KatanaBuildCategoryParams(const Url, Category: string; Depth, MaxPages: Integer): TPascalString;
begin
  Result := KatanaBuildUrlParamsEx(Url,
    '"category":"' + KatanaJsonEscape(Category) + '","depth":' + IntToStr(Depth) +
    ',"max_pages":' + IntToStr(MaxPages) + ',"duration_s":20,"concurrency":5,"rate_limit":25');
end;

function KatanaBuildBatchParams(const Urls: array of string; Depth, MaxPages: Integer): TPascalString;
var
  i: Integer;
  s: string;
begin
  s := '{"urls":[';
  for i := Low(Urls) to High(Urls) do
    begin
      if i > Low(Urls) then
        s := s + ',';
      s := s + '"' + KatanaJsonEscape(Urls[i]) + '"';
    end;
  s := s + '],"depth":' + IntToStr(Depth) + ',"max_pages":' + IntToStr(MaxPages) +
       ',"duration_s":20,"concurrency":5,"rate_limit":25}';
  Result := TPascalString(s);
end;

function KatanaEnvelopeOk(root: TZ_JsonObject): Boolean;
begin
  Result := (root <> nil) and KatanaGetB(root, 'ok', False);
end;

procedure KatanaReadError(root: TZ_JsonObject; out Code, Msg: TPascalString);
var
  err: TZ_JsonObject;
  detail: TPascalString;
begin
  Code := '';
  Msg := '';
  if root = nil then
    Exit;
  err := KatanaObj(root, 'error');
  if err <> nil then
    begin
      Code := KatanaGetS(err, 'code');
      Msg := KatanaGetS(err, 'message');
      detail := KatanaGetS(err, 'detail');
      if detail <> '' then
        Msg := Msg + ' [' + Copy(detail.Text, 1, 400) + ']';
    end
  else
    Msg := KatanaGetS(root, 'message');
end;

procedure KatanaParseBlob(obj: TZ_JsonObject; out Blob: TKatanaBlobRef);
var
  b: TZ_JsonObject;
begin
  Blob.Present := False;
  Blob.Path := '';
  Blob.Name := '';
  Blob.Mime := '';
  Blob.Sha256 := '';
  Blob.Size := 0;
  if obj = nil then
    Exit;
  b := KatanaObj(obj, 'blob');
  if b = nil then
    Exit;
  Blob.Path := KatanaGetS(b, 'path');
  Blob.Name := KatanaGetS(b, 'name');
  Blob.Mime := KatanaGetS(b, 'mime');
  Blob.Sha256 := KatanaGetS(b, 'sha256');
  Blob.Size := KatanaGetI64(b, 'size', 0);
  Blob.Present := Blob.Path <> '';
end;

function KatanaParseInfo(root: TZ_JsonObject; const Raw: TPascalString): TKatanaServiceInfo;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := KatanaEnvelopeOk(root);
  if not Result.Ok then
    begin
      KatanaReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := KatanaObj(root, 'data');
  Result.Service := KatanaGetS(data, 'service');
  Result.Version := KatanaGetS(data, 'version');
  Result.App := KatanaGetS(data, 'app');
  Result.Endpoint := KatanaGetS(data, 'endpoint');
  Result.Backend := KatanaGetS(data, 'backend');
  Result.BackendVersion := KatanaGetS(data, 'backend_version');
  Result.WorkerExe := KatanaGetS(data, 'worker_exe');
  Result.WorkerAvailable := KatanaGetB(data, 'worker_available', False);
  Result.MaxParallel := KatanaGetI(data, 'max_parallel', 0);
  Result.Clients := KatanaGetI(data, 'clients', 0);
end;

function KatanaParseHealth(root: TZ_JsonObject; const Raw: TPascalString): TKatanaHealth;
var
  data: TZ_JsonObject;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.RawJSON := Raw;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := KatanaEnvelopeOk(root);
  if not Result.Ok then
    begin
      KatanaReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := KatanaObj(root, 'data');
  Result.Status := KatanaGetS(data, 'status');
  Result.BackendReady := KatanaGetB(data, 'backend_ready', False);
  Result.ActiveJobs := KatanaGetI(data, 'active_jobs', 0);
  Result.JobsTotal := KatanaGetI(data, 'jobs_total', 0);
  Result.JobsOk := KatanaGetI(data, 'jobs_ok', 0);
  Result.JobsFailed := KatanaGetI(data, 'jobs_failed', 0);
  Result.UptimeS := KatanaGetF(data, 'uptime_s', 0);
end;

function KatanaParseResult(const Api: string; root: TZ_JsonObject; WallMs: Double; const Raw: TPascalString): TKatanaResult;
var
  data: TZ_JsonObject;
  js: TZ_JsonString;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Api := Api;
  Result.RawJSON := Raw;
  Result.WallMs := WallMs;
  if root = nil then
    begin
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := Raw;
      Exit;
    end;
  Result.Ok := KatanaEnvelopeOk(root);
  if not Result.Ok then
    begin
      KatanaReadError(root, Result.ErrorCode, Result.ErrorMessage);
      Exit;
    end;
  data := KatanaObj(root, 'data');
  if data = nil then
    Exit;
  try
    js := data.ToJSONString(False);
    Result.DataJson := TPascalString(js.Text);
  except
    Result.DataJson := Raw;
  end;
  Result.JobId := KatanaGetS(data, 'job_id');
  Result.ElapsedMs := KatanaGetF(data, 'elapsed_ms', 0);
  Result.Category := KatanaGetS(data, 'category');
  Result.Rating := KatanaGetS(data, 'rating');
  Result.Xml := KatanaGetS(data, 'xml');
  Result.Total := KatanaGetI(data, 'total', 0);
  Result.Count := KatanaGetI(data, 'count', 0);
  Result.Fetched := KatanaGetI(data, 'fetched', 0);
  Result.Unfetched := KatanaGetI(data, 'unfetched', 0);
  Result.HostsCount := KatanaGetI(data, 'hosts_count', 0);
  Result.QueryParamCount := KatanaGetI(data, 'query_param_count', 0);
  Result.PagesWithForms := KatanaGetI(data, 'pages_with_forms', 0);
  Result.PagesWithTech := KatanaGetI(data, 'pages_with_tech', 0);
  Result.PagesAudited := KatanaGetI(data, 'pages_audited', 0);
  Result.FindingsCount := KatanaGetI(data, 'findings_count', 0);
  Result.RiskScore := KatanaGetI(data, 'risk_score', 0);
  Result.InScopeCount := KatanaGetI(data, 'in_scope_count', 0);
  Result.OutScopeCount := KatanaGetI(data, 'out_scope_count', 0);
  Result.DomainsCount := KatanaGetI(data, 'domains_count', 0);
  Result.UrlCount := KatanaGetI(data, 'url_count', 0);
  Result.Bytes := KatanaGetI64(data, 'bytes', 0);
  Result.ExternalEndpoints := KatanaGetI(data, 'external_endpoints', 0);
  KatanaParseBlob(data, Result.Blob);
end;

end.
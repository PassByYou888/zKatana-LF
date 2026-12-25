unit Katana.Types;
{ ============================================================================
  Katana.Types - value types shared by every unit of the zKatana-LF Pascal
  interface (App "Katana", endpoint ipc:katana, protocol v1,
  projectdiscovery/katana backend).

  katana is a next-generation crawling and spidering framework: URL discovery,
  endpoint inventory, form extraction, technology fingerprinting, scope mapping
  and security-focused surface auditing.  The record below keeps the commonly
  used scalar counters while DataJson preserves the complete response object.
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings;

const
  KATANA_DEFAULT_ENDPOINT   = 'ipc:katana';
  KATANA_SERVICE_APP_NAME   = 'Katana';
  KATANA_PROTOCOL_VERSION   = 1;
  KATANA_SERVICE_VERSION    = '0.1.0';

  KATANA_API_INFO     = 'katana.info';
  KATANA_API_HEALTH   = 'katana.health';
  KATANA_API_PING     = 'katana.ping';
  KATANA_API_CRAWL    = 'katana.crawl';
  KATANA_API_ENDPOINTS = 'katana.endpoints';
  KATANA_API_FORMS    = 'katana.forms';
  KATANA_API_TECH     = 'katana.tech';
  KATANA_API_SECURITY = 'katana.security';
  KATANA_API_SCOPE    = 'katana.scope';
  KATANA_API_SITEMAP  = 'katana.sitemap';
  KATANA_API_BATCH    = 'katana.batch';
  KATANA_API_BYE      = 'katana.bye';
  KATANA_API_SHUTDOWN = 'katana.shutdown';

  KATANA_TIMEOUT_FAST_MS     = 15000;
  KATANA_TIMEOUT_INFO_MS     = 15000;
  KATANA_TIMEOUT_CRAWL_MS    = 180000;
  KATANA_TIMEOUT_BATCH_MS    = 220000;
  KATANA_TIMEOUT_STARTUP_MS  = 60000;

  KATANA_EXIT_NOT_READY = 3;

type
  TKatanaBlobRef = record
    Present: Boolean;
    Path: TPascalString;
    Name: TPascalString;
    Mime: TPascalString;
    Sha256: TPascalString;
    Size: Int64;
    function Summary: TPascalString;
  end;

  TKatanaServiceInfo = record
    Ok: Boolean;
    Service: TPascalString;
    Version: TPascalString;
    App: TPascalString;
    Endpoint: TPascalString;
    Backend: TPascalString;
    BackendVersion: TPascalString;
    WorkerExe: TPascalString;
    WorkerAvailable: Boolean;
    MaxParallel: Integer;
    Clients: Integer;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TKatanaHealth = record
    Ok: Boolean;
    Status: TPascalString;
    BackendReady: Boolean;
    ActiveJobs: Integer;
    JobsTotal: Integer;
    JobsOk: Integer;
    JobsFailed: Integer;
    UptimeS: Double;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

  TKatanaResult = record
    Ok: Boolean;
    Api: TPascalString;
    Category: TPascalString;
    Rating: TPascalString;
    Xml: TPascalString;
    DataJson: TPascalString;
    Total: Integer;
    Count: Integer;
    Fetched: Integer;
    Unfetched: Integer;
    HostsCount: Integer;
    QueryParamCount: Integer;
    PagesWithForms: Integer;
    PagesWithTech: Integer;
    PagesAudited: Integer;
    FindingsCount: Integer;
    RiskScore: Integer;
    InScopeCount: Integer;
    OutScopeCount: Integer;
    DomainsCount: Integer;
    UrlCount: Integer;
    Bytes: Int64;
    ExternalEndpoints: Integer;
    Blob: TKatanaBlobRef;
    ElapsedMs: Double;
    WallMs: Double;
    JobId: TPascalString;
    ErrorCode: TPascalString;
    ErrorMessage: TPascalString;
    RawJSON: TPascalString;
    function Summary: TPascalString;
  end;

implementation

function TKatanaBlobRef.Summary: TPascalString;
begin
  if not Present then
    Result := 'no blob'
  else
    Result := Format('blob %s (%d bytes, %s)', [Name.Text, Size, Mime.Text]);
end;

function TKatanaServiceInfo.Summary: TPascalString;
begin
  if not Ok then
    Result := 'error ' + ErrorCode + ': ' + ErrorMessage
  else
    Result := Format('%s %s (App %s, endpoint %s, backend %s %s)', [Service.Text, Version.Text, App.Text, Endpoint.Text, Backend.Text, BackendVersion.Text]);
end;

function TKatanaHealth.Summary: TPascalString;
begin
  if not Ok then
    Result := 'error ' + ErrorCode + ': ' + ErrorMessage
  else
    Result := Format('status=%s ready=%s jobs=%d ok=%d failed=%d uptime=%.0fs', [Status.Text, BoolToStr(BackendReady, True), JobsTotal, JobsOk, JobsFailed, UptimeS]);
end;

function TKatanaResult.Summary: TPascalString;
begin
  if not Ok then
    Result := 'error ' + ErrorCode + ': ' + ErrorMessage
  else if Api = KATANA_API_CRAWL then
    Result := Format('endpoints=%d fetched=%d unfetched=%d hosts=%d', [Total, Fetched, Unfetched, HostsCount])
  else if Api = KATANA_API_ENDPOINTS then
    Result := Format('category=%s endpoints=%d fetched=%d query_params=%d', [Category.Text, Count, Fetched, QueryParamCount])
  else if Api = KATANA_API_FORMS then
    Result := Format('forms=%d on %d pages', [Count, PagesWithForms])
  else if Api = KATANA_API_TECH then
    Result := Format('techs=%d on %d pages', [Count, PagesWithTech])
  else if Api = KATANA_API_SECURITY then
    Result := Format('endpoints=%d audited=%d findings=%d risk=%d (%s)', [Total, PagesAudited, FindingsCount, RiskScore, Rating.Text])
  else if Api = KATANA_API_SCOPE then
    Result := Format('endpoints=%d in=%d out=%d domains=%d', [Total, InScopeCount, OutScopeCount, DomainsCount])
  else if Api = KATANA_API_SITEMAP then
    Result := Format('sitemap urls=%d bytes=%d', [UrlCount, Bytes])
  else if Api = KATANA_API_BATCH then
    Result := Format('endpoints=%d external=%d', [Total, ExternalEndpoints])
  else
    Result := Format('%s ok endpoints=%d count=%d', [Api.Text, Total, Count]);
  if Blob.Present then
    Result := Result + ' | ' + Blob.Summary;
  Result := Result + Format(' (%.0f ms)', [ElapsedMs]);
end;

end.
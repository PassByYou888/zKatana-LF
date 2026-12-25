unit Katana.Client;
{ ============================================================================
  Katana.Client - the Pascal side of the zKatana-LF crawling / endpoint /
  form / technology / security / scope service (App "Katana",
  endpoint ipc:katana).

      Client := TKatanaClient.Create(KATANA_DEFAULT_ENDPOINT, KATANA_SERVICE_APP_NAME);
      try
        if Client.Connect then
          R := Client.CrawlUrl('https://books.toscrape.com/', 1, 20);
      finally
        Client.Free;
      end;

  Transport mirrors the other *-LF bridges: process-wide ref-counted LingoFuse
  mesh, serialising critical section, UTF-8 JSON text through string-bytes handles.
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes, SyncObjs,
  {$IFDEF MSWINDOWS}
  {$IFDEF FPC}Windows{$ELSE}Winapi.Windows{$ENDIF},
  {$ENDIF}
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib, Z.ListEngine,
  lingofuse_import, lingofuse_helper,
  Katana.Types, Katana.Json, Katana.Protocol;

type
  TKatanaClient = class(TCore_Object)
  private
    FEndpoint: string;
    FServiceApp: string;
    FLock: TCritical;
    FConnected: Boolean;
    FPreparedAttempt: Boolean;
    FQuiet: Boolean;
    FWarm: Boolean;
    FSeq: Integer;
    FLastError: TPascalString;
    FLastRaw: TPascalString;
    FCallCount: Integer;
    FTimeoutCount: Integer;
    function NextSeq: Integer;
    function CallBytes(const Api: string; const ReqBytes: TBytes; TimeoutMs: UInt64): TPascalString;
  public
    constructor Create(const Endpoint: string = KATANA_DEFAULT_ENDPOINT;
      const ServiceApp: string = KATANA_SERVICE_APP_NAME);
    destructor Destroy; override;

    function Connect(SettleMs: Integer = 0): Boolean;
    procedure Sync;
    procedure Disconnect;
    function WaitForApi(const ApiName: string; TimeoutMs: Integer = 15000): Boolean;
    function ServicePresent(TimeoutMs: Integer = 800): Boolean;
    function Ping(TimeoutMs: UInt64 = KATANA_TIMEOUT_INFO_MS): Boolean;

    function CallRaw(const Api: string; Request: TZ_JsonObject;
      TimeoutMs: UInt64 = KATANA_TIMEOUT_CRAWL_MS): TPascalString;
    function CallRawText(const Api: string; const RequestJson: TPascalString;
      TimeoutMs: UInt64 = KATANA_TIMEOUT_CRAWL_MS): TPascalString;
    function CallRawParams(const Api: string; const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = KATANA_TIMEOUT_CRAWL_MS): TPascalString;

    function Info(TimeoutMs: UInt64 = KATANA_TIMEOUT_INFO_MS): TKatanaServiceInfo;
    function Health(TimeoutMs: UInt64 = KATANA_TIMEOUT_INFO_MS): TKatanaHealth;

    { Generic call: returns the full universal result plus DataJson. }
    function CallApi(const Api: string; const ParamsJson: TPascalString;
      TimeoutMs: UInt64 = KATANA_TIMEOUT_CRAWL_MS): TKatanaResult;

    function Crawl(const ParamsJson: TPascalString): TKatanaResult;
    function CrawlUrl(const Url: string; Depth: Integer = 1; MaxPages: Integer = 20): TKatanaResult;
    function Endpoints(const ParamsJson: TPascalString): TKatanaResult;
    function EndpointsUrl(const Url: string; const Category: string = 'all';
      Depth: Integer = 1; MaxPages: Integer = 20): TKatanaResult;
    function Forms(const ParamsJson: TPascalString): TKatanaResult;
    function FormsUrl(const Url: string; Depth: Integer = 1; MaxPages: Integer = 20): TKatanaResult;
    function Tech(const ParamsJson: TPascalString): TKatanaResult;
    function TechUrl(const Url: string; Depth: Integer = 1; MaxPages: Integer = 20): TKatanaResult;
    function Security(const ParamsJson: TPascalString): TKatanaResult;
    function SecurityUrl(const Url: string; Depth: Integer = 1; MaxPages: Integer = 8): TKatanaResult;
    function Scope(const ParamsJson: TPascalString): TKatanaResult;
    function ScopeUrl(const Url: string; Depth: Integer = 1; MaxPages: Integer = 12): TKatanaResult;
    function Sitemap(const ParamsJson: TPascalString): TKatanaResult;
    function SitemapUrl(const Url: string; Depth: Integer = 1; MaxPages: Integer = 20): TKatanaResult;
    function Batch(const ParamsJson: TPascalString): TKatanaResult;
    function BatchUrls(const Urls: array of string; Depth: Integer = 1; MaxPages: Integer = 12): TKatanaResult;

    function Bye(const Reason: string = 'client done'; TimeoutMs: UInt64 = KATANA_TIMEOUT_FAST_MS): Boolean;
    function Shutdown: Boolean;

    property Connected: Boolean read FConnected;
    property Endpoint: string read FEndpoint;
    property ServiceApp: string read FServiceApp;
    property LastError: TPascalString read FLastError;
    property LastRaw: TPascalString read FLastRaw;
    property CallCount: Integer read FCallCount;
    property TimeoutCount: Integer read FTimeoutCount;
  end;

var
  KatanaMeshPrepared: Boolean = False;
  KatanaMeshRefCount: Integer = 0;

implementation

const
  KATANA_CONNECT_WAIT_MS = 5000;
  KATANA_WARM_RETRIES = 24;
  KATANA_WARM_RETRY_DELAY_MS = 250;

function NowMs64: UInt64;
begin
{$IFDEF MSWINDOWS}
  Result := UInt64(GetTickCount64);
{$ELSE}
  Result := UInt64(Trunc(Now * 86400000));
{$ENDIF}
end;

constructor TKatanaClient.Create(const Endpoint, ServiceApp: string);
begin
  inherited Create;
  FEndpoint := Endpoint;
  FServiceApp := ServiceApp;
  FLock := TCritical.Create;
  FConnected := False;
  FPreparedAttempt := False;
  FQuiet := True;
  FWarm := True;
  FSeq := 0;
  FCallCount := 0;
  FTimeoutCount := 0;
end;

destructor TKatanaClient.Destroy;
begin
  if FConnected or FPreparedAttempt then
    Disconnect;
  DisposeObject(FLock);
  inherited Destroy;
end;

function TKatanaClient.NextSeq: Integer;
begin
  Inc(FSeq);
  Result := FSeq;
end;

function TKatanaClient.Connect(SettleMs: Integer): Boolean;
var
  t0: UInt64;
begin
  FLock.Acquire;
  try
    if FConnected then
      Exit(True);
    if KatanaMeshPrepared then
      begin
        Inc(KatanaMeshRefCount);
        FConnected := True;
        FWarm := False;
        Exit(True);
      end;
    LF.Set_Opt_Quiet(FQuiet);
    LF.Set_Opt_Wait_Connection_ReadyOk(False);
    LF.Set_Opt_Wait_Connection_Timeout(KATANA_CONNECT_WAIT_MS);
    LF.ResetPrepare;
    FPreparedAttempt := True;
    if LF.PrepareClient(FEndpoint, nil) < 0 then
      begin
        FLastError := 'LF_PrepareClient rejected the address: ' + FEndpoint;
        FPreparedAttempt := False;
        Exit(False);
      end;
    if not LF.PrepareDone then
      begin
        FLastError := 'LF_PrepareDone failed (service not running?): ' + FEndpoint;
        try
          LF.ExitMainThread;
        except
        end;
        try
          LF.Shutdown;
        except
        end;
        FPreparedAttempt := False;
        Exit(False);
      end;
    KatanaMeshPrepared := True;
    KatanaMeshRefCount := 1;
    if SettleMs > 0 then
      begin
        t0 := NowMs64;
        while (NowMs64 - t0) < UInt64(SettleMs) do
          begin
            LF.Sync;
            Sleep(20);
          end;
      end;
    FConnected := True;
    FWarm := True;
    FLastError := '';
    Result := True;
  finally
    FLock.Release;
  end;
end;

procedure TKatanaClient.Sync;
begin
  if FConnected then
    LF.Sync;
end;

procedure TKatanaClient.Disconnect;
begin
  FLock.Acquire;
  try
    if FConnected or FPreparedAttempt then
      begin
        if KatanaMeshRefCount > 1 then
          Dec(KatanaMeshRefCount)
        else
          begin
            try
              LF.ExitMainThread;
              LF.Shutdown;
            except
            end;
            KatanaMeshPrepared := False;
            KatanaMeshRefCount := 0;
          end;
        FConnected := False;
        FPreparedAttempt := False;
        FWarm := True;
      end;
  finally
    FLock.Release;
  end;
end;

function SafeCheckApi(const AppName, ApiName: string): Boolean;
var
  a, b: AnsiString;
begin
  a := UTF8Encode(AppName);
  b := UTF8Encode(ApiName);
  Result := lingofuse_import.LF_CheckApi(pansichar(a), pansichar(b)) <> 0;
end;

function TKatanaClient.WaitForApi(const ApiName: string; TimeoutMs: Integer): Boolean;
var
  t0: UInt64;
begin
  Result := False;
  if not Connect then
    Exit;
  t0 := NowMs64;
  repeat
    LF.Sync;
    if SafeCheckApi(FServiceApp, ApiName) then
      Exit(True);
    Sleep(50);
  until (NowMs64 - t0) >= UInt64(TimeoutMs);
end;

function TKatanaClient.ServicePresent(TimeoutMs: Integer): Boolean;
var
  t0: UInt64;
begin
  Result := False;
  if not Connect then
    Exit;
  t0 := NowMs64;
  repeat
    LF.Sync;
    if SafeCheckApi(FServiceApp, KATANA_API_INFO) then
      Exit(True);
    Sleep(40);
  until (NowMs64 - t0) >= UInt64(TimeoutMs);
end;

function TKatanaClient.Ping(TimeoutMs: UInt64): Boolean;
var
  r: TKatanaServiceInfo;
begin
  r := Info(TimeoutMs);
  Result := r.Ok;
end;

function TKatanaClient.CallBytes(const Api: string; const ReqBytes: TBytes;
  TimeoutMs: UInt64): TPascalString;
var
  hnd, res: LF.TDataHandle;
  resBytes: TBytes;
  attempt, attempts: Integer;
  isLeaving, gotIt: Boolean;
begin
  Result := '';
  if not Connect then
    Exit;

  isLeaving := SameText(Api, KATANA_API_SHUTDOWN);
  FLock.Acquire;
  try
    Inc(FCallCount);
    if FWarm and (not isLeaving) then
      attempts := KATANA_WARM_RETRIES
    else
      attempts := 1;
    gotIt := False;
    for attempt := 1 to attempts do
      begin
        if FWarm then
          LF.Sync;
        hnd := LF.TDataHandle.Create(Api);
        try
          hnd.WriteStringBytes(ReqBytes);
          res := LF.CallApp(FServiceApp, hnd, TimeoutMs);
          try
            if (res <> nil) and (res.Handle <> nil) then
              begin
                resBytes := res.ReadStringBytes();
                if Length(resBytes) > 0 then
                  begin
                    Result.Bytes := resBytes;
                    FLastRaw := Result;
                    FLastError := '';
                    gotIt := True;
                  end;
              end;
          finally
            if res <> nil then
              res.Free;
          end;
        finally
          hnd.Free;
        end;
        if gotIt then
          begin
            FWarm := False;
            Break;
          end;
        if attempt < attempts then
          Sleep(KATANA_WARM_RETRY_DELAY_MS);
      end;
    if not gotIt then
      begin
        Inc(FTimeoutCount);
        FLastError := 'call timed out or service vanished: ' + Api;
      end;
  finally
    FLock.Release;
  end;
end;

function TKatanaClient.CallRawText(const Api: string; const RequestJson: TPascalString;
  TimeoutMs: UInt64): TPascalString;
begin
  Result := CallBytes(Api, RequestJson.Bytes, TimeoutMs);
end;

function TKatanaClient.CallRaw(const Api: string; Request: TZ_JsonObject;
  TimeoutMs: UInt64): TPascalString;
begin
  Result := CallBytes(Api, KatanaJsonBytes(Request), TimeoutMs);
end;

function TKatanaClient.CallRawParams(const Api: string; const ParamsJson: TPascalString;
  TimeoutMs: UInt64): TPascalString;
var
  req: TZ_JsonObject;
begin
  req := KatanaBuildParamsRequest(ParamsJson, NextSeq);
  try
    Result := CallRaw(Api, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
end;

function TKatanaClient.Info(TimeoutMs: UInt64): TKatanaServiceInfo;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  req := KatanaNewObject;
  try
    raw := CallRaw(KATANA_API_INFO, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := KatanaParseText(raw);
  try
    Result := KatanaParseInfo(root, raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TKatanaClient.Health(TimeoutMs: UInt64): TKatanaHealth;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
begin
  req := KatanaNewObject;
  try
    raw := CallRaw(KATANA_API_HEALTH, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  root := KatanaParseText(raw);
  try
    Result := KatanaParseHealth(root, raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TKatanaClient.CallApi(const Api: string; const ParamsJson: TPascalString;
  TimeoutMs: UInt64): TKatanaResult;
var
  req: TZ_JsonObject;
  raw: TPascalString;
  root: TZ_JsonObject;
  t0: UInt64;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Api := Api;
  t0 := NowMs64;
  req := KatanaBuildParamsRequest(ParamsJson, NextSeq);
  try
    raw := CallRaw(Api, req, TimeoutMs);
  finally
    DisposeObject(req);
  end;
  if raw = '' then
    begin
      Result.RawJSON := '';
      Result.ErrorCode := 'NO_RESPONSE';
      Result.ErrorMessage := FLastError;
      Result.WallMs := Double(NowMs64 - t0);
      Exit;
    end;
  root := KatanaParseText(raw);
  try
    Result := KatanaParseResult(Api, root, Double(NowMs64 - t0), raw);
  finally
    if root <> nil then
      DisposeObject(root);
  end;
end;

function TKatanaClient.Crawl(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_CRAWL, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaClient.CrawlUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Crawl(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaClient.Endpoints(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_ENDPOINTS, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaClient.EndpointsUrl(const Url, Category: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Endpoints(KatanaBuildCategoryParams(Url, Category, Depth, MaxPages));
end;

function TKatanaClient.Forms(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_FORMS, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaClient.FormsUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Forms(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaClient.Tech(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_TECH, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaClient.TechUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Tech(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaClient.Security(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_SECURITY, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaClient.SecurityUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Security(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaClient.Scope(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_SCOPE, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaClient.ScopeUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Scope(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaClient.Sitemap(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_SITEMAP, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaClient.SitemapUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Sitemap(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaClient.Batch(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_BATCH, ParamsJson, KATANA_TIMEOUT_BATCH_MS);
end;

function TKatanaClient.BatchUrls(const Urls: array of string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Batch(KatanaBuildBatchParams(Urls, Depth, MaxPages));
end;

function TKatanaClient.Bye(const Reason: string; TimeoutMs: UInt64): Boolean;
var
  r: TPascalString;
begin
  r := CallRawParams(KATANA_API_BYE, TPascalString('{"reason":"' + KatanaJsonEscape(Reason) + '"}'), TimeoutMs);
  Result := Pos('"bye":true', r.Text) > 0;
end;

function TKatanaClient.Shutdown: Boolean;
var
  r: TPascalString;
begin
  r := CallRawParams(KATANA_API_SHUTDOWN, '{"reason":"pascal client"}', KATANA_TIMEOUT_FAST_MS);
  Result := Pos('"accepted":true', r.Text) > 0;
end;

end.
unit Katana.Facade;
{ ============================================================================
  Katana.Facade - the smallest entry point for Pascal callers of zKatana-LF.

      F := TKatanaFacade.Create(ExeDir, KATANA_DEFAULT_ENDPOINT, True);
      try
        if not F.EnsureService then ...
        R := F.CrawlUrl('https://books.toscrape.com/', 1, 20);
      finally
        F.Free;
      end;
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Client, Katana.Service.Manager;

type
  TKatanaFacade = class(TCore_Object)
  private
    FBaseDir: string;
    FEndpoint: string;
    FAutoStart: Boolean;
    FClient: TKatanaClient;
    FManager: TKatanaServiceManager;
    FLastMessage: TPascalString;
    FServiceEnsured: Boolean;
    function GetLastMessage: TPascalString;
    function EnsureChecked(out R: TKatanaResult; const Api: string): Boolean;
  public
    constructor Create(const BaseDir: string = ''; const Endpoint: string = KATANA_DEFAULT_ENDPOINT;
      AutoStart: Boolean = True);
    destructor Destroy; override;
    function EnsureService: Boolean;
    function ServiceAlive: Boolean;
    function Info: TKatanaServiceInfo;
    function Health: TKatanaHealth;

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
    function StopService: Boolean;

    property Endpoint: string read FEndpoint;
    property Client: TKatanaClient read FClient;
    property Manager: TKatanaServiceManager read FManager;
    property LastMessage: TPascalString read GetLastMessage;
  end;

implementation

constructor TKatanaFacade.Create(const BaseDir, Endpoint: string; AutoStart: Boolean);
begin
  inherited Create;
  if BaseDir <> '' then FBaseDir := BaseDir else FBaseDir := KatanaExeDir;
  FEndpoint := Endpoint;
  FAutoStart := AutoStart;
  FLastMessage := '';
  FServiceEnsured := False;
  FClient := TKatanaClient.Create(FEndpoint, KATANA_SERVICE_APP_NAME);
  FManager := nil;
end;

destructor TKatanaFacade.Destroy;
begin
  if FClient <> nil then DisposeObject(FClient);
  if FManager <> nil then DisposeObject(FManager);
  inherited Destroy;
end;

function TKatanaFacade.GetLastMessage: TPascalString;
begin
  if FLastMessage <> '' then Result := FLastMessage
  else if FClient <> nil then Result := FClient.LastError
  else Result := '';
end;

function TKatanaFacade.ServiceAlive: Boolean;
begin
  Result := (FClient <> nil) and FClient.ServicePresent(8000);
end;

function TKatanaFacade.EnsureService: Boolean;
var
  cfg: TKatanaServiceConfig;
  msg: TPascalString;
begin
  if FServiceEnsured then Exit(True);
  if ServiceAlive then
    begin
      FServiceEnsured := True;
      FLastMessage := 'zKatana-LF service already running at ' + FEndpoint;
      Exit(True);
    end;
  if not FAutoStart then
    begin
      FLastMessage := 'zKatana-LF service is not answering at ' + FEndpoint + ' (auto-start disabled)';
      Exit(False);
    end;
  cfg := KatanaDefaultServiceConfig(FBaseDir, FEndpoint, '');
  FManager := TKatanaServiceManager.Create(cfg);
  if not FManager.EnsureRunning(msg) then
    begin
      FLastMessage := msg;
      Exit(False);
    end;
  FLastMessage := msg;
  FServiceEnsured := True;
  Result := True;
end;

function TKatanaFacade.Info: TKatanaServiceInfo;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False; Result.ErrorCode := 'SERVICE_NOT_READY'; Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Info(KATANA_TIMEOUT_INFO_MS);
end;

function TKatanaFacade.Health: TKatanaHealth;
begin
  if not EnsureService then
    begin
      FillChar(Result, SizeOf(Result), 0);
      Result.Ok := False; Result.ErrorCode := 'SERVICE_NOT_READY'; Result.ErrorMessage := FLastMessage;
      Exit;
    end;
  Result := FClient.Health(KATANA_TIMEOUT_INFO_MS);
end;

function TKatanaFacade.EnsureChecked(out R: TKatanaResult; const Api: string): Boolean;
begin
  FillChar(R, SizeOf(R), 0);
  R.Api := Api;
  Result := EnsureService;
  if not Result then
    begin
      R.Ok := False; R.ErrorCode := 'SERVICE_NOT_READY'; R.ErrorMessage := FLastMessage;
    end;
end;

function TKatanaFacade.CallApi(const Api: string; const ParamsJson: TPascalString; TimeoutMs: UInt64): TKatanaResult;
begin
  if not EnsureChecked(Result, Api) then Exit;
  Result := FClient.CallApi(Api, ParamsJson, TimeoutMs);
end;

function TKatanaFacade.Crawl(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_CRAWL, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaFacade.CrawlUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Crawl(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaFacade.Endpoints(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_ENDPOINTS, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaFacade.EndpointsUrl(const Url, Category: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Endpoints(KatanaBuildCategoryParams(Url, Category, Depth, MaxPages));
end;

function TKatanaFacade.Forms(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_FORMS, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaFacade.FormsUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Forms(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaFacade.Tech(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_TECH, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaFacade.TechUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Tech(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaFacade.Security(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_SECURITY, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaFacade.SecurityUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Security(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaFacade.Scope(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_SCOPE, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaFacade.ScopeUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Scope(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaFacade.Sitemap(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_SITEMAP, ParamsJson, KATANA_TIMEOUT_CRAWL_MS);
end;

function TKatanaFacade.SitemapUrl(const Url: string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Sitemap(KatanaBuildCrawlParams(Url, Depth, MaxPages, False));
end;

function TKatanaFacade.Batch(const ParamsJson: TPascalString): TKatanaResult;
begin
  Result := CallApi(KATANA_API_BATCH, ParamsJson, KATANA_TIMEOUT_BATCH_MS);
end;

function TKatanaFacade.BatchUrls(const Urls: array of string; Depth, MaxPages: Integer): TKatanaResult;
begin
  Result := Batch(KatanaBuildBatchParams(Urls, Depth, MaxPages));
end;

function TKatanaFacade.StopService: Boolean;
begin
  Result := False;
  if FManager <> nil then Result := FManager.StopService(15000)
  else if FClient <> nil then Result := FClient.Shutdown;
end;

end.
program zKatana_AllInOne;
{ ============================================================================
  _1541_zKatana_AllInOne - console workbench for zKatana-LF
  (projectdiscovery/katana v1.9.0 backend).
  Runs all 8 worker modes plus protocol/error checks against the live service.

  Usage: zKatana_AllInOne.exe [--json=<out.json>] [--log=<run.log>]
         [--endpoint=ipc:katana] [--base=<repo dir>] [--no-start]
  ============================================================================ }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings,
  Katana.Types, Katana.Protocol, Katana.Facade;

const
  BOOKS_URL = 'https://books.toscrape.com/';
  HTTPBIN_URL = 'https://httpbin.org/';
  PYTHON_URL = 'https://www.python.org/';

var
  GPass, GTotal: Integer;
  GLog: TStringList;
  GJsonPath, GLogPath: string;

function Opt(const Name, Def: string): string;
var i: Integer; a, p: string;
begin
  Result := Def; p := '--' + LowerCase(Name) + '=';
  for i := 1 to ParamCount do
  begin
    a := ParamStr(i);
    if LowerCase(a) = '--' + LowerCase(Name) then Result := '1'
    else if Copy(LowerCase(a), 1, Length(p)) = p then Result := Copy(a, Length(p) + 1, MaxInt);
  end;
end;

function Flag(const Name: string): Boolean;
var i: Integer;
begin
  Result := False;
  for i := 1 to ParamCount do
    if LowerCase(ParamStr(i)) = '--' + LowerCase(Name) then Exit(True);
end;

procedure WriteUtf8(const Path, Content: string);
var fs: TFileStream; b: TBytes;
begin
  if Path = '' then Exit;
  fs := TFileStream.Create(Path, fmCreate);
  try
    b := TEncoding.UTF8.GetBytes(Content);
    if Length(b) > 0 then fs.WriteBuffer(b[0], Length(b));
  finally
    fs.Free;
  end;
end;

procedure Check(const Name: string; Cond: Boolean; const Detail: string);
begin
  Inc(GTotal);
  if Cond then Inc(GPass);
  if Cond then WriteLn(Format('[PASS] %s | %s', [Name, Detail]))
  else WriteLn(Format('[FAIL] %s | %s', [Name, Detail]));
  GLog.Add(Format('[%s] %s | %s', [BoolToStr(Cond, 'PASS', 'FAIL'), Name, Detail]));
end;

var
  F: TKatanaFacade;
  Info: TKatanaServiceInfo;
  H: TKatanaHealth;
  R: TKatanaResult;
  Base, Detail: string;
begin
  ExitCode := 1;
  GLog := TStringList.Create;
  GPass := 0; GTotal := 0;
  GJsonPath := Opt('json', '');
  GLogPath := Opt('log', '');
  Base := Opt('base', '');
  if Base = '' then Base := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  F := TKatanaFacade.Create(Base, Opt('endpoint', KATANA_DEFAULT_ENDPOINT), not Flag('no-start'));
  try
    WriteLn('zKatana-LF All-in-One | backend projectdiscovery/katana | endpoint=' + F.Endpoint);
    if not F.EnsureService then
    begin
      WriteLn('SERVICE_NOT_READY: ' + F.LastMessage.Text);
      Exit;
    end;

    Info := F.Info;
    Check('info', Info.Ok and (Pos('projectdiscovery/katana', Info.Backend.Text) > 0), Info.Summary.Text);

    H := F.Health;
    Check('health', H.Ok and H.BackendReady, H.Summary.Text);

    R := F.CrawlUrl(BOOKS_URL, 1, 10);
    Check('crawl_books', R.Ok and (R.Total >= 50) and (R.Fetched >= 4), R.Summary.Text);

    R := F.CallApi(KATANA_API_CRAWL, KatanaBuildCrawlParams(BOOKS_URL, 1, 8, True));
    Check('crawl_blob', R.Ok and R.Blob.Present and (R.Blob.Size > 500), R.Summary.Text);

    R := F.EndpointsUrl(HTTPBIN_URL, 'all', 1, 20);
    Check('endpoints_httpbin', R.Ok and (R.Count >= 6), R.Summary.Text);

    R := F.EndpointsUrl(HTTPBIN_URL, 'js', 1, 20);
    Check('endpoints_js', R.Ok and (R.Category = 'js') and (R.Count >= 2), R.Summary.Text);

    R := F.FormsUrl(HTTPBIN_URL, 1, 20);
    Check('forms_httpbin', R.Ok and (R.Count >= 1) and (R.PagesWithForms >= 1), R.Summary.Text);

    R := F.TechUrl(HTTPBIN_URL, 1, 20);
    Check('tech_httpbin', R.Ok and (R.Count >= 2) and (Pos('React', R.DataJson.Text) > 0), R.Summary.Text);

    R := F.SecurityUrl(PYTHON_URL, 1, 8);
    Check('security_python', R.Ok and (R.PagesAudited > 0) and (R.RiskScore > 0), R.Summary.Text);

    R := F.ScopeUrl(PYTHON_URL, 1, 8);
    Check('scope_python', R.Ok and (R.InScopeCount > 0) and (R.OutScopeCount > 0), R.Summary.Text);

    R := F.SitemapUrl(BOOKS_URL, 1, 10);
    Check('sitemap_books', R.Ok and (R.UrlCount > 0) and (Pos('<urlset', R.Xml.Text) > 0), R.Summary.Text);

    R := F.BatchUrls([BOOKS_URL, HTTPBIN_URL], 1, 8);
    Check('batch_targets', R.Ok and (Pos('"per_target"', R.DataJson.Text) > 0), R.Summary.Text);

    R := F.CrawlUrl('not-a-valid-url', 1, 5);
    Check('error_invalid_url', (not R.Ok) and (R.ErrorCode = 'INVALID_URL'), 'code=' + R.ErrorCode.Text + ' ' + R.ErrorMessage.Text);

    R := F.EndpointsUrl(BOOKS_URL, 'bogus', 1, 5);
    Check('error_bad_category', (not R.Ok) and (R.ErrorCode = 'BAD_REQUEST'), 'code=' + R.ErrorCode.Text + ' ' + R.ErrorMessage.Text);

    WriteLn(Format('CLI_ALL %d/%d', [GPass, GTotal]));
    if (GTotal > 0) and (GPass = GTotal) then
    begin
      WriteLn('CLI_ALL_OK');
      ExitCode := 0;
    end
    else
      WriteLn('CLI_ALL_FAILED');
    GLog.Add(Format('CLI_ALL %d/%d', [GPass, GTotal]));
    if GJsonPath <> '' then
    begin
      Detail := '{"ok":' + BoolToStr(GPass = GTotal, 'true', 'false') + ',"passed":' +
        IntToStr(GPass) + ',"total":' + IntToStr(GTotal) + ',"backend":"projectdiscovery/katana v1.9.0"}';
      WriteUtf8(GJsonPath, Detail);
    end;
    if GLogPath <> '' then GLog.SaveToFile(GLogPath);
  finally
    F.Free;
    GLog.Free;
  end;
end.
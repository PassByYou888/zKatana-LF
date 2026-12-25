program zKatana_Compat;
{ ============================================================================
  zKatana_Compat - lightweight Delphi compatibility demo for zKatana-LF.
  Representative flow: ensure service -> Info -> Health -> Crawl ->
  Endpoints(api/js) -> Forms -> Tech -> Security -> Scope -> Sitemap ->
  Batch -> error.  Lazarus/FPC demos 1541-1557 are the main set.
  ============================================================================ }
{$APPTYPE CONSOLE}

uses
  SysUtils,
  Katana.Types, Katana.Facade;

const
  BOOKS_URL = 'https://books.toscrape.com/';
  HTTPBIN_URL = 'https://httpbin.org/';
  PYTHON_URL = 'https://www.python.org/';

var
  F: TKatanaFacade;
  Info: TKatanaServiceInfo;
  H: TKatanaHealth;
  R: TKatanaResult;
  Base: string;
  Pass, Total: Integer;

procedure Check(const Name: string; Cond: Boolean; const Detail: string);
begin
  Inc(Total);
  if Cond then Inc(Pass);
  if Cond then WriteLn(Format('[PASS] %s | %s', [Name, Detail]))
  else WriteLn(Format('[FAIL] %s | %s', [Name, Detail]));
end;

begin
  ExitCode := 1;
  Pass := 0; Total := 0;
  Base := '';
  if ParamCount >= 1 then Base := ParamStr(1);
  F := TKatanaFacade.Create(Base, KATANA_DEFAULT_ENDPOINT, True);
  try
    if not F.EnsureService then
      begin
        WriteLn('SERVICE_NOT_READY: ', F.LastMessage.Text);
        Exit;
      end;

    Info := F.Info;
    Check('info', Info.Ok and (Pos('projectdiscovery/katana', Info.Backend.Text) > 0), Info.Summary.Text);

    H := F.Health;
    Check('health', H.Ok and H.BackendReady, H.Summary.Text);

    R := F.CrawlUrl(BOOKS_URL, 1, 10);
    Check('crawl_books', R.Ok and (R.Total >= 50) and (R.Fetched >= 4), R.Summary.Text);

    R := F.EndpointsUrl(HTTPBIN_URL, 'api', 1, 20);
    Check('endpoints_api', R.Ok and (R.Count >= 1), R.Summary.Text);

    R := F.EndpointsUrl(HTTPBIN_URL, 'js', 1, 20);
    Check('endpoints_js', R.Ok and (R.Count >= 2), R.Summary.Text);

    R := F.FormsUrl(HTTPBIN_URL, 1, 20);
    Check('forms_httpbin', R.Ok and (R.Count >= 1), R.Summary.Text);

    R := F.TechUrl(HTTPBIN_URL, 1, 20);
    Check('tech_httpbin', R.Ok and (R.Count >= 2), R.Summary.Text);

    R := F.SecurityUrl(PYTHON_URL, 1, 8);
    Check('security_python', R.Ok and (R.PagesAudited > 0) and (R.RiskScore > 0), R.Summary.Text);

    R := F.ScopeUrl(PYTHON_URL, 1, 8);
    Check('scope_python', R.Ok and (R.InScopeCount > 0), R.Summary.Text);

    R := F.SitemapUrl(BOOKS_URL, 1, 10);
    Check('sitemap_books', R.Ok and (R.UrlCount > 0) and (Pos('<urlset', R.Xml.Text) > 0), R.Summary.Text);

    R := F.BatchUrls([BOOKS_URL, HTTPBIN_URL], 1, 8);
    Check('batch_targets', R.Ok and (Pos('"per_target"', R.DataJson.Text) > 0), R.Summary.Text);

    R := F.CrawlUrl('not-a-valid-url', 1, 5);
    Check('error_invalid_url', (not R.Ok) and (R.ErrorCode = 'INVALID_URL'), 'code=' + R.ErrorCode.Text);

    WriteLn(Format('DELPHI_COMPAT %d/%d', [Pass, Total]));
    if (Total > 0) and (Pass = Total) then
      begin
        WriteLn('DELPHI_COMPAT_OK');
        ExitCode := 0;
      end
    else
      WriteLn('DELPHI_COMPAT_FAILED');
  finally
    F.Free;
  end;
end.
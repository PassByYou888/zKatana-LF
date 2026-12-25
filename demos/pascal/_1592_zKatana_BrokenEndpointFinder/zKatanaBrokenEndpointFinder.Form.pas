unit zKatanaBrokenEndpointFinder.Form;
{ 异常端点侦察器 - 异常端点侦察器：抓取站点并按抓取状态与 HTTP 状态码筛出 4xx/5xx/抓取错误端点，输出修复清单。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaBrokenEndpointFinder = class(TForm)
    pnlHeader: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblInput1: TLabel;
    edtInput1: TEdit;
    lblInput2: TLabel;
    edtInput2: TEdit;
    btnRun: TButton;
    lblHint: TLabel;
    lblStatus: TLabel;
    memLog: TMemo;
    tmrAuto: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnRunClick(Sender: TObject);
    procedure tmrAutoTimer(Sender: TObject);
  private
    FFacade: TKatanaFacade;
    FAuto, FRunning, FLastOk: Boolean;
    FBase, FJsonPath, FLogPath, FShotPath: string;
    FLog: TStringList;
    FLastSummary: string;
    procedure AppendLog(const S: string);
    procedure SetStatus(const S: string);
    function RunWork: Boolean;
    procedure SaveEvidence;
  end;

var
  frmKatanaBrokenEndpointFinder: TfrmKatanaBrokenEndpointFinder;

implementation

{$R *.lfm}

procedure TfrmKatanaBrokenEndpointFinder.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaBrokenEndpointFinder.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaBrokenEndpointFinder.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtInput1.Text := CmdValue('url', 'https://www.python.org/this-page-does-not-exist-demo-xyz/');
  edtInput2.Text := CmdValue('extra', '10');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TKatanaFacade.Create(FBase, KATANA_DEFAULT_ENDPOINT, True);
  AppendLog('异常端点侦察器 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址后开始扫描异常端点');
end;

procedure TfrmKatanaBrokenEndpointFinder.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaBrokenEndpointFinder.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaBrokenEndpointFinder.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaBrokenEndpointFinder.SaveEvidence;
var detail, json: string;
begin
  try
    if CapCaptureForm(Self, FShotPath, detail) then AppendLog('截图：' + FShotPath + ' [' + detail + ']')
    else AppendLog('截图失败：' + detail);
  except on e: Exception do AppendLog('截图异常：' + e.Message); end;
  json := '{"ok":' + BoolWord(FLastOk) + ',"url":' + JsonQuote(edtInput1.Text) +
    ',"extra":' + JsonQuote(edtInput2.Text) + ',"summary":' + JsonQuote(FLastSummary) +
    ',"screenshot":' + JsonQuote(FShotPath) +
    ',"ts":' + JsonQuote(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + '}';
  CapWriteText(FJsonPath, json);
  try FLog.SaveToFile(FLogPath); except end;
end;

function TfrmKatanaBrokenEndpointFinder.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root: TZ_JsonObject; arr: TZ_JsonArray; obj: TZ_JsonObject;
  i, maxp, fetched, broken, code: Integer;
  csv, u, host, err, cat, statusTag: string;
  isBad: Boolean;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 异常端点侦察器：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 10);
      if maxp < 1 then maxp := 1; if maxp > 30 then maxp := 30;
      AppendLog(Format('异常端点侦察：%s（最多 %d 页）', [url, maxp]));
      SetStatus('抓取站点并检查每个端点状态…');
      r := FFacade.CrawlUrl(url, 1, maxp);
      AppendLog('crawl：' + r.Summary);
      ok := r.Ok and (r.Count > 0) and (r.Fetched > 0);
      fetched := 0; broken := 0;
      if ok then
      begin
        root := KatanaParseText(r.DataJson);
        arr := root.A['items'];
        csv := 'url,host,status_code,is_broken,category,error'#13#10;
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
          begin
            obj := arr.O[i];
            if not KatanaGetB(obj, 'fetched', False) then Continue;
            Inc(fetched);
            u := KatanaGetS(obj, 'url', '').Text;
            host := KatanaGetS(obj, 'host', '').Text;
            code := KatanaGetI(obj, 'status_code', 0);
            err := KatanaGetS(obj, 'error', '').Text;
            cat := KatanaGetS(obj, 'category', '').Text;
            isBad := (code >= 400) or ((code = 0) and (Trim(err) <> '') and (Pos('max depth', LowerCase(err)) = 0));
            if isBad then Inc(broken);
            if isBad then statusTag := 'BROKEN' else statusTag := 'OK';
            if isBad then
            begin
              AppendLog(Format('异常  HTTP %d  %s  %s  %s', [code, host, u, err]));
              csv := csv + CsvQuote(u) + ',' + CsvQuote(host) + ',' + IntToStr(code) + ',true,' +
                CsvQuote(cat) + ',' + CsvQuote(err) + #13#10;
            end;
          end;
        if broken = 0 then
        begin
          AppendLog('本次已抓取的端点中未发现异常（可提高抓取页数或换入口再扫）。');
          csv := csv + '';
        end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'broken_endpoints.csv', csv);
        AppendLog('异常清单已写入：broken_endpoints.csv');
        if broken > 0 then
          FLastSummary := Format('已抓取 %d 个端点，发现 %d 个异常端点（详见 broken_endpoints.csv）', [fetched, broken])
        else
          FLastSummary := Format('已抓取 %d 个端点，未发现异常端点', [fetched]);
      end else FLastSummary := r.Summary.Text;
      FLastOk := ok;
      if ok then begin SetStatus('完成：' + FLastSummary); AppendLog('DEMO_OK'); end
      else begin SetStatus('失败：' + FLastSummary); AppendLog('DEMO_FAILED'); end;
      Result := ok;
    except
      on e: Exception do
        begin
          AppendLog('异常：' + e.Message);
          FLastSummary := '异常：' + e.Message;
          SetStatus('异常：' + e.Message);
        end;
    end;
  finally
    btnRun.Enabled := True; FRunning := False;
  end;
end;

end.

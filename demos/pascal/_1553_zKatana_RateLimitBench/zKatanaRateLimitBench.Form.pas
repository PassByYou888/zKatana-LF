unit zKatanaRateLimitBench.Form;
{ 限速与并发基准 - 限速与并发基准：对比低速保守配置与高速并发配置的耗时和产出稳定性。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaRateLimitBench = class(TForm)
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
  frmKatanaRateLimitBench: TfrmKatanaRateLimitBench;

implementation

{$R *.lfm}

procedure TfrmKatanaRateLimitBench.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaRateLimitBench.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaRateLimitBench.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtInput1.Text := CmdValue('url', 'https://books.toscrape.com/');
  edtInput2.Text := CmdValue('extra', '8');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TKatanaFacade.Create(FBase, KATANA_DEFAULT_ENDPOINT, True);
  AppendLog('限速与并发基准 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入实验站点后开始基准测试');
end;

procedure TfrmKatanaRateLimitBench.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaRateLimitBench.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaRateLimitBench.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaRateLimitBench.SaveEvidence;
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

function TfrmKatanaRateLimitBench.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  maxp, slowWall, fastWall: Integer; p1, p2, csv: string;
  r1, r2: TKatanaResult; t0, t1: QWord;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 限速与并发基准：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 8);
      if maxp < 1 then maxp := 1; if maxp > 12 then maxp := 12;
      p1 := '{"url":"' + KatanaJsonEscape(url) + '","depth":1,"max_pages":' + IntToStr(maxp) +
        ',"duration_s":20,"concurrency":2,"rate_limit":6}';
      p2 := '{"url":"' + KatanaJsonEscape(url) + '","depth":1,"max_pages":' + IntToStr(maxp) +
        ',"duration_s":20,"concurrency":5,"rate_limit":30}';
      AppendLog(Format('限速基准：%s（每轮最多 %d 页）', [url, maxp]));
      SetStatus('第 1 轮：保守配置 rate=6 / 并发 2…');
      t0 := GetTickCount64; r1 := FFacade.Crawl(p1); t1 := GetTickCount64;
      slowWall := Integer(t1 - t0);
      AppendLog(Format('保守：endpoints=%d fetched=%d elapsed=%.0fms wall=%dms', [r1.Total, r1.Fetched, r1.ElapsedMs, slowWall]));
      SetStatus('第 2 轮：高速配置 rate=30 / 并发 5…');
      t0 := GetTickCount64; r2 := FFacade.Crawl(p2); t1 := GetTickCount64;
      fastWall := Integer(t1 - t0);
      AppendLog(Format('高速：endpoints=%d fetched=%d elapsed=%.0fms wall=%dms', [r2.Total, r2.Fetched, r2.ElapsedMs, fastWall]));
      ok := r1.Ok and r2.Ok and (r1.Total > 0) and (r2.Total > 0);
      if ok then
      begin
        csv := 'profile,rate_limit,concurrency,endpoints,fetched,status_200,elapsed_ms,wall_ms'#13#10;
        csv := csv + Format('conservative,6,2,%d,%d,%d,%.0f,%d', [r1.Total, r1.Fetched, KatanaParseText(r1.DataJson).O['status_counts'].I['200'], r1.ElapsedMs, slowWall]) + #13#10;
        csv := csv + Format('aggressive,30,5,%d,%d,%d,%.0f,%d', [r2.Total, r2.Fetched, KatanaParseText(r2.DataJson).O['status_counts'].I['200'], r2.ElapsedMs, fastWall]) + #13#10;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'rate_bench.csv', csv);
        FLastSummary := Format('保守 %dms vs 高速 %dms；产出端点 %d vs %d', [slowWall, fastWall, r1.Total, r2.Total]);
        AppendLog('已导出 rate_bench.csv');
      end else FLastSummary := r1.Summary.Text + ' / ' + r2.Summary.Text;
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

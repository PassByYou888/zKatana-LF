unit zKatanaDepthCompare.Form;
{ 抓取深度对比 - 抓取深度对比：同一站点分别按深度 1 与深度 2 抓取，量化端点增量与耗时差异。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaDepthCompare = class(TForm)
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
  frmKatanaDepthCompare: TfrmKatanaDepthCompare;

implementation

{$R *.lfm}

procedure TfrmKatanaDepthCompare.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaDepthCompare.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaDepthCompare.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtInput1.Text := CmdValue('url', 'https://jsonplaceholder.typicode.com/');
  edtInput2.Text := CmdValue('extra', '10');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TKatanaFacade.Create(FBase, KATANA_DEFAULT_ENDPOINT, True);
  AppendLog('抓取深度对比 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入实验站点后开始对比');
end;

procedure TfrmKatanaDepthCompare.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaDepthCompare.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaDepthCompare.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaDepthCompare.SaveEvidence;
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

function TfrmKatanaDepthCompare.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root1, root2: TZ_JsonObject; maxp, s200a, s200b: Integer; csv: string;
  r1, r2: TKatanaResult;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 抓取深度对比：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 10);
      if maxp < 1 then maxp := 1; if maxp > 15 then maxp := 15;
      AppendLog(Format('抓取深度对比：%s（每轮最多 %d 页）', [url, maxp]));
      SetStatus('第 1 轮：depth=1…');
      r1 := FFacade.CrawlUrl(url, 1, maxp);
      AppendLog('depth=1：' + r1.Summary);
      SetStatus('第 2 轮：depth=2…');
      r2 := FFacade.CrawlUrl(url, 2, maxp);
      AppendLog('depth=2：' + r2.Summary);
      ok := r1.Ok and r2.Ok and (r1.Total > 0) and (r2.Total > 0);
      if ok then
      begin
        s200a := 0; s200b := 0;
        root1 := KatanaParseText(r1.DataJson);
        root2 := KatanaParseText(r2.DataJson);
        s200a := root1.O['status_counts'].I['200'];
        s200b := root2.O['status_counts'].I['200'];
        csv := 'depth,max_pages,endpoints,fetched,unfetched,status_200,hosts,elapsed_ms'#13#10;
        csv := csv + Format('1,%d,%d,%d,%d,%d,%d,%.0f', [maxp, r1.Total, r1.Fetched, r1.Unfetched, s200a, r1.HostsCount, r1.ElapsedMs]) + #13#10;
        csv := csv + Format('2,%d,%d,%d,%d,%d,%d,%.0f', [maxp, r2.Total, r2.Fetched, r2.Unfetched, s200b, r2.HostsCount, r2.ElapsedMs]) + #13#10;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'depth_compare.csv', csv);
        FLastSummary := Format('depth=1 端点 %d，depth=2 端点 %d；固定页数上限时深抓会把预算花在更深的页面', [r1.Total, r2.Total]);
        AppendLog('已导出 depth_compare.csv');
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

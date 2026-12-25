unit zKatanaSecurityHeaderAudit.Form;
{ 安全响应头审计 - 安全响应头审计：统计 HSTS/CSP/X-Frame 等 6 个安全头的覆盖率并给出风险评级。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaSecurityHeaderAudit = class(TForm)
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
  frmKatanaSecurityHeaderAudit: TfrmKatanaSecurityHeaderAudit;

implementation

{$R *.lfm}

procedure TfrmKatanaSecurityHeaderAudit.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaSecurityHeaderAudit.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaSecurityHeaderAudit.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtInput1.Text := CmdValue('url', 'https://www.python.org/');
  edtInput2.Text := CmdValue('extra', '8');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TKatanaFacade.Create(FBase, KATANA_DEFAULT_ENDPOINT, True);
  AppendLog('安全响应头审计 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址后开始审计响应头');
end;

procedure TfrmKatanaSecurityHeaderAudit.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaSecurityHeaderAudit.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaSecurityHeaderAudit.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaSecurityHeaderAudit.SaveEvidence;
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

function TfrmKatanaSecurityHeaderAudit.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root: TZ_JsonObject; arr: TZ_JsonArray; obj: TZ_JsonObject;
  i, maxp, missingHeaders: Integer; csv: string;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 安全响应头审计：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 8);
      if maxp < 1 then maxp := 1; if maxp > 10 then maxp := 10;
      AppendLog(Format('安全响应头审计：%s（最多 %d 页）', [url, maxp]));
      SetStatus('抓取页面并采样响应头…');
      r := FFacade.SecurityUrl(url, 1, maxp);
      AppendLog('security：' + r.Summary);
      ok := r.Ok and (r.PagesAudited > 0);
      missingHeaders := 0;
      if ok then
      begin
        root := KatanaParseText(r.DataJson);
        arr := root.A['header_findings'];
        csv := 'header,severity,present_pages,missing_pages,coverage_pct'#13#10;
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
          begin
            obj := arr.O[i];
            if obj.F['coverage_pct'] < 100.0 then Inc(missingHeaders);
            AppendLog(Format('%02d. %-30s %5.1f%% 缺失 %d/%d 页', [i + 1, obj.S['header'], obj.F['coverage_pct'], obj.I['missing_pages'], obj.I['present_pages'] + obj.I['missing_pages']]));
            csv := csv + CsvQuote(obj.S['header']) + ',' + CsvQuote(obj.S['severity']) + ',' +
              IntToStr(obj.I['present_pages']) + ',' + IntToStr(obj.I['missing_pages']) + ',' + FormatFloat('0.0', obj.F['coverage_pct']) + #13#10;
          end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'security_headers.csv', csv);
        FLastSummary := Format('审计 %d 页：风险 %d（%s），%d/6 个安全头未全覆盖', [r.PagesAudited, r.RiskScore, r.Rating.Text, missingHeaders]);
        AppendLog('已导出 security_headers.csv');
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

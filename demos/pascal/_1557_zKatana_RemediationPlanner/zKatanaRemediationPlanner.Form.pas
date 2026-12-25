unit zKatanaRemediationPlanner.Form;
{ 安全整改计划器 - 安全整改计划器：把缺失安全头与敏感端点命中整理成带优先级和动作建议的整改表。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaRemediationPlanner = class(TForm)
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
  frmKatanaRemediationPlanner: TfrmKatanaRemediationPlanner;

implementation

{$R *.lfm}

procedure TfrmKatanaRemediationPlanner.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaRemediationPlanner.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaRemediationPlanner.FormCreate(Sender: TObject);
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
  AppendLog('安全整改计划器 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址后生成整改计划');
end;

procedure TfrmKatanaRemediationPlanner.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaRemediationPlanner.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaRemediationPlanner.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaRemediationPlanner.SaveEvidence;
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

function TfrmKatanaRemediationPlanner.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root: TZ_JsonObject; arr: TZ_JsonArray; obj: TZ_JsonObject;
  i, j, maxp, p1, p2, p3: Integer; csv, pri, action, hname, metric: string; cov: Double;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 安全整改计划器：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 8);
      if maxp < 1 then maxp := 1; if maxp > 10 then maxp := 10;
      AppendLog(Format('安全整改计划：%s（最多 %d 页）', [url, maxp]));
      SetStatus('审计安全响应头与敏感端点…');
      r := FFacade.SecurityUrl(url, 1, maxp);
      AppendLog('security：' + r.Summary);
      ok := r.Ok and (r.PagesAudited > 0);
      p1 := 0; p2 := 0; p3 := 0;
      if ok then
      begin
        root := KatanaParseText(r.DataJson);
        csv := 'priority,type,target,severity,metric,action'#13#10;
        arr := root.A['header_findings'];
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
          begin
            obj := arr.O[i];
            cov := obj.F['coverage_pct'];
            if cov >= 100.0 then Continue;
            if cov < 50.0 then begin pri := 'P1'; Inc(p1); end
            else if cov < 90.0 then begin pri := 'P2'; Inc(p2); end
            else begin pri := 'P3'; Inc(p3); end;
            hname := LowerCase(obj.S['header']);
            if Pos('content-security-policy', hname) > 0 then action := '配置 CSP 响应头，限制脚本与样式来源'
            else if Pos('strict-transport-security', hname) > 0 then action := '启用 HSTS 并设置 max-age 不少于一年'
            else if Pos('x-frame-options', hname) > 0 then action := '设置 X-Frame-Options 或 CSP frame-ancestors'
            else if Pos('x-content-type-options', hname) > 0 then action := '设置 X-Content-Type-Options: nosniff'
            else if Pos('referrer-policy', hname) > 0 then action := '设置 Referrer-Policy 为严格策略'
            else action := '按最小权限原则补齐该安全响应头';
            metric := Format('覆盖率 %.1f%%，%d/%d 页缺失', [cov, obj.I['missing_pages'], obj.I['present_pages'] + obj.I['missing_pages']]);
            AppendLog(Format('%s [响应头] %s：%s', [pri, obj.S['header'], metric]));
            csv := csv + pri + ',header,' + CsvQuote(obj.S['header']) + ',' + CsvQuote(obj.S['severity']) + ',' + CsvQuote(metric) + ',' + CsvQuote(action) + #13#10;
          end;
        arr := root.A['findings'];
        if arr <> nil then
          for j := 0 to arr.Count - 1 do
          begin
            obj := arr.O[j];
            if obj.S['severity'] = 'high' then begin pri := 'P1'; Inc(p1); end
            else if obj.S['severity'] = 'medium' then begin pri := 'P2'; Inc(p2); end
            else begin pri := 'P3'; Inc(p3); end;
            metric := obj.S['method'] + ' HTTP ' + IntToStr(obj.I['status_code']) + ' 分类=' + obj.S['category'];
            action := '核查该端点访问控制与身份认证，确认是否应对外暴露';
            AppendLog(Format('%s [端点] %s %s', [pri, obj.S['rule'], obj.S['url']]));
            csv := csv + pri + ',endpoint,' + CsvQuote(obj.S['url']) + ',' + CsvQuote(obj.S['severity']) + ',' + CsvQuote(metric) + ',' + CsvQuote(action) + #13#10;
          end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'remediation_plan.csv', csv);
        FLastSummary := Format('整改项：P1 %d，P2 %d，P3 %d；风险 %d（%s）', [p1, p2, p3, r.RiskScore, r.Rating.Text]);
        AppendLog('已导出 remediation_plan.csv');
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

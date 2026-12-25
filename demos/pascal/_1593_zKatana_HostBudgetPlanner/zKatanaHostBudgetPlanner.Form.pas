unit zKatanaHostBudgetPlanner.Form;
{ 主机预算规划器 - 主机预算规划器：按主机聚合已发现端点，按端点占比估算下一轮抓取预算分配并输出优先级表。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaHostBudgetPlanner = class(TForm)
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
  frmKatanaHostBudgetPlanner: TfrmKatanaHostBudgetPlanner;

implementation

{$R *.lfm}

procedure TfrmKatanaHostBudgetPlanner.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaHostBudgetPlanner.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaHostBudgetPlanner.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtInput1.Text := CmdValue('url', 'https://www.python.org/');
  edtInput2.Text := CmdValue('extra', '12');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TKatanaFacade.Create(FBase, KATANA_DEFAULT_ENDPOINT, True);
  AppendLog('主机预算规划器 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址与预算后生成主机预算');
end;

procedure TfrmKatanaHostBudgetPlanner.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaHostBudgetPlanner.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaHostBudgetPlanner.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaHostBudgetPlanner.SaveEvidence;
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

function TfrmKatanaHostBudgetPlanner.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root: TZ_JsonObject; arr: TZ_JsonArray; obj: TZ_JsonObject;
  i, j, maxp, budget, totalEp, quota: Integer;
  csv, host, tmpS: string; tmpI: Integer;
  hosts: array of string; counts: array of Integer;
  sharePct: Double;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 主机预算规划器：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      budget := StrToIntDef(extra, 12);
      if budget < 1 then budget := 1; if budget > 30 then budget := 30;
      maxp := budget;
      AppendLog(Format('主机预算规划：%s（抓取页数上限/预算 %d 页）', [url, budget]));
      SetStatus('抓取站点并按主机聚合端点…');
      r := FFacade.CrawlUrl(url, 1, maxp);
      AppendLog('crawl：' + r.Summary);
      ok := r.Ok and (r.Count > 0);
      totalEp := 0;
      if ok then
      begin
        root := KatanaParseText(r.DataJson);
        arr := root.A['items'];
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
          begin
            host := KatanaGetS(arr.O[i], 'host', '').Text;
            if host = '' then host := '(unknown)';
            j := -1;
            for tmpI := 0 to High(hosts) do
              if hosts[tmpI] = host then begin j := tmpI; Break; end;
            if j < 0 then
            begin
              SetLength(hosts, Length(hosts) + 1);
              SetLength(counts, Length(counts) + 1);
              j := High(hosts);
              hosts[j] := host;
              counts[j] := 0;
            end;
            Inc(counts[j]);
            Inc(totalEp);
          end;
        if totalEp = 0 then
        begin
          ok := False;
          FLastSummary := '未发现任何端点';
        end
      end;
      if ok then
      begin
        // bubble sort by counts desc
        for i := 0 to High(hosts) - 1 do
          for j := i + 1 to High(hosts) do
            if counts[j] > counts[i] then
            begin
              tmpS := hosts[i]; hosts[i] := hosts[j]; hosts[j] := tmpS;
              tmpI := counts[i]; counts[i] := counts[j]; counts[j] := tmpI;
            end;
        csv := 'rank,host,endpoints,share_pct,recommended_pages'#13#10;
        AppendLog(Format('共发现 %d 个端点，分布在 %d 个主机；预算 %d 页', [totalEp, Length(hosts), budget]));
        for i := 0 to High(hosts) do
        begin
          sharePct := counts[i] * 100.0 / totalEp;
          quota := Round(budget * counts[i] / totalEp);
          if quota < 1 then quota := 1;
          if quota > budget then quota := budget;
          if i < 12 then
            AppendLog(Format('%02d. %-28s 端点 %4d  占比 %5.1f%%  建议 %d 页', [i + 1, hosts[i], counts[i], sharePct, quota]));
          csv := csv + IntToStr(i + 1) + ',' + CsvQuote(hosts[i]) + ',' + IntToStr(counts[i]) + ',' +
            FormatFloat('0.0', sharePct) + ',' + IntToStr(quota) + #13#10;
        end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'host_budget.csv', csv);
        AppendLog('主机预算表已写入：host_budget.csv');
        FLastSummary := Format('主机 %d 个 / 端点 %d；预算 %d 页，优先 %s（%d 端点）',
          [Length(hosts), totalEp, budget, hosts[0], counts[0]]);
      end else if FLastSummary = '' then FLastSummary := r.Summary.Text;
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

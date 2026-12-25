unit zKatanaSurfaceMixBoard.Form;
{ 站点攻击面构成看板 - 站点攻击面构成看板：统计端点分类占比与主要主机，为资产治理排优先级。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaSurfaceMixBoard = class(TForm)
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
  frmKatanaSurfaceMixBoard: TfrmKatanaSurfaceMixBoard;

implementation

{$R *.lfm}

procedure TfrmKatanaSurfaceMixBoard.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaSurfaceMixBoard.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaSurfaceMixBoard.FormCreate(Sender: TObject);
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
  AppendLog('站点攻击面构成看板 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址后生成看板');
end;

procedure TfrmKatanaSurfaceMixBoard.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaSurfaceMixBoard.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaSurfaceMixBoard.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaSurfaceMixBoard.SaveEvidence;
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

function TfrmKatanaSurfaceMixBoard.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root: TZ_JsonObject; cc, obj: TZ_JsonObject; arr: TZ_JsonArray;
  i, maxp, cnt, total: Integer; key, csv, csv2: string; share: Double;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 站点攻击面构成看板：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 12);
      if maxp < 1 then maxp := 1; if maxp > 20 then maxp := 20;
      AppendLog(Format('攻击面构成看板：%s（最多 %d 页）', [url, maxp]));
      SetStatus('枚举端点并统计分类/主机分布…');
      r := FFacade.EndpointsUrl(url, 'all', 1, maxp);
      AppendLog('endpoints(all)：' + r.Summary);
      total := r.Count;
      ok := r.Ok and (total > 0);
      if ok then
      begin
        root := KatanaParseText(r.DataJson);
        cc := root.O['category_counts'];
        csv := 'category,count,share_pct'#13#10;
        if (cc <> nil) and (cc.Count > 0) then
          for i := 0 to cc.Count - 1 do
          begin
            key := cc.Names[i];
            cnt := cc.I[key];
            share := 100.0 * cnt / total;
            AppendLog(Format('%02d. %-12s %4d 个端点  %5.1f%%', [i + 1, key, cnt, share]));
            csv := csv + CsvQuote(key) + ',' + IntToStr(cnt) + ',' + FormatFloat('0.0', share) + #13#10;
          end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'surface_mix.csv', csv);
        arr := root.A['top_hosts'];
        csv2 := 'host,count'#13#10;
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
          begin
            obj := arr.O[i];
            if i < 10 then AppendLog(Format('主 %02d. %s：%d 个端点', [i + 1, obj.S['host'], obj.I['count']]));
            csv2 := csv2 + CsvQuote(obj.S['host']) + ',' + IntToStr(obj.I['count']) + #13#10;
          end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'top_hosts.csv', csv2);
        FLastSummary := Format('端点 %d 个，%d 个分类，%d 个主机；已导出分类与主机 CSV', [total, cc.Count, r.HostsCount]);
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

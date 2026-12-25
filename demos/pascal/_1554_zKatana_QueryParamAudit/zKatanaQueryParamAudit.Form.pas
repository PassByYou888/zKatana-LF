unit zKatanaQueryParamAudit.Form;
{ URL 查询参数盘点 - URL 查询参数盘点：筛出带查询串的端点，列清参数名，便于参数注入面与缓存键治理。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaQueryParamAudit = class(TForm)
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
  frmKatanaQueryParamAudit: TfrmKatanaQueryParamAudit;

implementation

{$R *.lfm}

procedure TfrmKatanaQueryParamAudit.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaQueryParamAudit.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaQueryParamAudit.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtInput1.Text := CmdValue('url', 'https://httpbin.org/');
  edtInput2.Text := CmdValue('extra', '20');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TKatanaFacade.Create(FBase, KATANA_DEFAULT_ENDPOINT, True);
  AppendLog('URL 查询参数盘点 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址后开始盘点查询参数');
end;

procedure TfrmKatanaQueryParamAudit.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaQueryParamAudit.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaQueryParamAudit.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaQueryParamAudit.SaveEvidence;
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

function TfrmKatanaQueryParamAudit.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root: TZ_JsonObject; arr, pa: TZ_JsonArray; obj: TZ_JsonObject;
  i, j, maxp, qUrls: Integer; csv, params: string;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- URL 查询参数盘点：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 20);
      if maxp < 1 then maxp := 1; if maxp > 30 then maxp := 30;
      AppendLog(Format('URL 查询参数盘点：%s（最多 %d 页）', [url, maxp]));
      SetStatus('枚举端点并筛选带查询串的 URL…');
      r := FFacade.EndpointsUrl(url, 'all', 1, maxp);
      AppendLog('endpoints(all)：' + r.Summary);
      ok := r.Ok and (r.Count > 0);
      qUrls := 0;
      if ok then
      begin
        root := KatanaParseText(r.DataJson);
        arr := root.A['items'];
        csv := 'seq,endpoint,method,status_code,param_count,params'#13#10;
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
          begin
            obj := arr.O[i];
            pa := obj.A['query_params'];
            if (pa <> nil) and (pa.Count > 0) then
            begin
              Inc(qUrls);
              params := '';
              for j := 0 to pa.Count - 1 do
              begin
                if params <> '' then params := params + '|';
                params := params + pa.S[j];
              end;
              AppendLog(Format('%02d. %s [%s] %s', [qUrls, obj.S['url'], obj.S['method'], params]));
              csv := csv + IntToStr(qUrls) + ',' + CsvQuote(obj.S['url']) + ',' + CsvQuote(obj.S['method']) + ',' +
                IntToStr(obj.I['status_code']) + ',' + IntToStr(pa.Count) + ',' + CsvQuote(params) + #13#10;
            end;
          end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'query_params.csv', csv);
        FLastSummary := Format('端点 %d 个，其中 %d 个带查询参数（服务端统计 %d）', [r.Count, qUrls, r.QueryParamCount]);
        AppendLog('已导出 query_params.csv');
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

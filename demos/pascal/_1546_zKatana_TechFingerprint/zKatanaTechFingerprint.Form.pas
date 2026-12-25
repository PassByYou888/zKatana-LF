unit zKatanaTechFingerprint.Form;
{ 技术栈指纹识别 - 技术栈指纹识别：识别站点使用的框架、库与前端组件，导出技术栈清单。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaTechFingerprint = class(TForm)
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
  frmKatanaTechFingerprint: TfrmKatanaTechFingerprint;

implementation

{$R *.lfm}

procedure TfrmKatanaTechFingerprint.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaTechFingerprint.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaTechFingerprint.FormCreate(Sender: TObject);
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
  AppendLog('技术栈指纹识别 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址后开始识别技术栈');
end;

procedure TfrmKatanaTechFingerprint.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaTechFingerprint.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaTechFingerprint.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaTechFingerprint.SaveEvidence;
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

function TfrmKatanaTechFingerprint.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root: TZ_JsonObject; arr, sp: TZ_JsonArray; obj: TZ_JsonObject;
  i, maxp: Integer; csv, first, names: string;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 技术栈指纹识别：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 20);
      if maxp < 1 then maxp := 1; if maxp > 30 then maxp := 30;
      AppendLog(Format('技术栈识别：%s（最多 %d 页）', [url, maxp]));
      SetStatus('抓取页面并匹配技术指纹…');
      r := FFacade.TechUrl(url, 1, maxp);
      AppendLog('tech：' + r.Summary);
      ok := r.Ok and (r.Count > 0);
      names := '';
      if ok then
      begin
        root := KatanaParseText(r.DataJson);
        arr := root.A['techs'];
        csv := 'seq,technology,hit_pages,sample_page'#13#10;
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
          begin
            obj := arr.O[i];
            first := '';
            sp := obj.A['sample_pages'];
            if (sp <> nil) and (sp.Count > 0) then first := sp.S[0];
            AppendLog(Format('%02d. %s（%d 页）样例：%s', [i + 1, obj.S['name'], obj.I['count'], first]));
            if i < 6 then begin if names <> '' then names := names + ' / '; names := names + obj.S['name']; end;
            csv := csv + IntToStr(i + 1) + ',' + CsvQuote(obj.S['name']) + ',' + IntToStr(obj.I['count']) + ',' + CsvQuote(first) + #13#10;
          end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'tech_stack.csv', csv);
        FLastSummary := Format('识别技术 %d 项（%s），覆盖 %d 页', [r.Count, names, r.PagesWithTech]);
        AppendLog('已导出 tech_stack.csv');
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

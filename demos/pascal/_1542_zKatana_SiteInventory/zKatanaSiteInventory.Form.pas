unit zKatanaSiteInventory.Form;
{ 站点资产盘点 - 站点资产盘点：抓取站点入口并把每个端点的分类、状态、类型、大小导出为资产台账。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaSiteInventory = class(TForm)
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
  frmKatanaSiteInventory: TfrmKatanaSiteInventory;

implementation

{$R *.lfm}

procedure TfrmKatanaSiteInventory.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaSiteInventory.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaSiteInventory.FormCreate(Sender: TObject);
begin
  FAuto := HasCmd('auto'); FRunning := False; FLastOk := False; FLastSummary := '';
  FBase := CmdValue('base', '');
  FJsonPath := CmdValue('json', CapSideFile('result.json'));
  FLogPath := CmdValue('log', CapSideFile('run.log'));
  FShotPath := CmdValue('shot', CapSideFile('screen.png'));
  FLog := TStringList.Create;
  edtInput1.Text := CmdValue('url', 'https://books.toscrape.com/');
  edtInput2.Text := CmdValue('extra', '10');
  if FBase = '' then FBase := ExtractFileDir(ExtractFileDir(ParamStr(0)));
  FFacade := TKatanaFacade.Create(FBase, KATANA_DEFAULT_ENDPOINT, True);
  AppendLog('站点资产盘点 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址后开始盘点');
end;

procedure TfrmKatanaSiteInventory.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaSiteInventory.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaSiteInventory.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaSiteInventory.SaveEvidence;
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

function TfrmKatanaSiteInventory.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  root: TZ_JsonObject; arr: TZ_JsonArray; obj: TZ_JsonObject;
  i, maxp: Integer; csv: string;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 站点资产盘点：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 10);
      if maxp < 1 then maxp := 1; if maxp > 30 then maxp := 30;
      AppendLog(Format('站点资产盘点：%s（最多 %d 页）', [url, maxp]));
      SetStatus('抓取入口并盘点端点…');
      r := FFacade.CrawlUrl(url, 1, maxp);
      AppendLog('crawl：' + r.Summary);
      ok := r.Ok and (r.Count > 0);
      if ok then
      begin
        root := KatanaParseText(r.DataJson);
        arr := root.A['items'];
        csv := 'seq,url,host,method,status_code,fetched,category,content_type,content_length,forms,xhr'#13#10;
        if arr <> nil then
          for i := 0 to arr.Count - 1 do
          begin
            obj := arr.O[i];
            if i < 18 then
              AppendLog(Format('%02d. [%s] %d %s %s', [i + 1, obj.S['category'], obj.I['status_code'], obj.S['method'], obj.S['url']]));
            csv := csv + IntToStr(i + 1) + ',' + CsvQuote(obj.S['url']) + ',' + CsvQuote(obj.S['host']) + ',' +
              CsvQuote(obj.S['method']) + ',' + IntToStr(obj.I['status_code']) + ',' + BoolWord(obj.B['fetched']) + ',' +
              CsvQuote(obj.S['category']) + ',' + CsvQuote(obj.S['content_type']) + ',' +
              IntToStr(obj.I['content_length']) + ',' + IntToStr(obj.I['forms_count']) + ',' + IntToStr(obj.I['xhr_count']) + #13#10;
          end;
        CapWriteText(ExtractFilePath(ParamStr(0)) + 'site_inventory.csv', csv);
        FLastSummary := Format('盘点 %d 个端点：已抓取 %d，未抓取 %d，主机 %d', [r.Total, r.Fetched, r.Unfetched, r.HostsCount]);
        AppendLog('已导出 site_inventory.csv');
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

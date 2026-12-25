unit zKatanaBlobArchive.Form;
{ 零拷贝证据归档 - 零拷贝证据归档：抓取结果写 spool，Pascal 用内存映射打开文件并归档快照与清单。 }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Graphics, Dialogs,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib,
  Katana.Types, Katana.Json, Katana.Protocol, Katana.Facade, Katana.Blob, KatanaDemo.Kit;

type
  TfrmKatanaBlobArchive = class(TForm)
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
  frmKatanaBlobArchive: TfrmKatanaBlobArchive;

implementation

{$R *.lfm}

procedure TfrmKatanaBlobArchive.AppendLog(const S: string);
begin
  if memLog <> nil then memLog.Lines.Add(S);
  if FLog <> nil then begin
    FLog.Add(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + S);
    if FLogPath <> '' then try FLog.SaveToFile(FLogPath); except end;
  end;
end;

procedure TfrmKatanaBlobArchive.SetStatus(const S: string);
begin
  if lblStatus <> nil then lblStatus.Caption := S;
  Application.ProcessMessages;
end;

procedure TfrmKatanaBlobArchive.FormCreate(Sender: TObject);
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
  AppendLog('零拷贝证据归档 已启动；端点 ipc:katana；基目录 ' + FBase);
  if FAuto then begin tmrAuto.Enabled := True; SetStatus('自动模式：准备执行…'); end
  else SetStatus('就绪：输入站点地址后开始归档');
end;

procedure TfrmKatanaBlobArchive.FormDestroy(Sender: TObject);
begin
  if FFacade <> nil then FFacade.Free;
  if FLog <> nil then FLog.Free;
end;

procedure TfrmKatanaBlobArchive.tmrAutoTimer(Sender: TObject);
begin
  tmrAuto.Enabled := False;
  RunWork;
  Application.ProcessMessages; Sleep(500); Application.ProcessMessages;
  SaveEvidence;
  Close;
end;

procedure TfrmKatanaBlobArchive.btnRunClick(Sender: TObject);
begin
  if not FRunning then RunWork;
end;

procedure TfrmKatanaBlobArchive.SaveEvidence;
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

function TfrmKatanaBlobArchive.RunWork: Boolean;
var
  url, extra: string;
  r: TKatanaResult;
  ok: Boolean;
  bv: TKatanaBlobView; maxp: Integer; manifest, archPath, copied: string;
begin
  Result := False;
  if FRunning then Exit;
  FRunning := True; btnRun.Enabled := False;
  try
    try
      url := Trim(edtInput1.Text);
      extra := Trim(edtInput2.Text);
      FLastOk := False; FLastSummary := '';
      AppendLog('--- 零拷贝证据归档：' + url);
      SetStatus('连接 zKatana-LF 服务…');
      if not FFacade.EnsureService then
      begin
        AppendLog('服务不可用：' + FFacade.LastMessage.Text);
        FLastSummary := '服务不可用'; SetStatus('失败：服务不可用'); Exit;
      end;

      maxp := StrToIntDef(extra, 8);
      if maxp < 1 then maxp := 1; if maxp > 15 then maxp := 15;
      AppendLog(Format('零拷贝证据归档：%s（最多 %d 页）', [url, maxp]));
      SetStatus('抓取并把完整 JSON 写入 spool…');
      r := FFacade.CallApi(KATANA_API_CRAWL, KatanaBuildCrawlParams(url, 1, maxp, True));
      AppendLog('crawl(save_blob)：' + r.Summary);
      bv := TKatanaBlobView.Create;
      try
        ok := r.Ok and r.Blob.Present and bv.OpenRef(r.Blob);
        if ok then
        begin
          AppendLog(Format('零拷贝映射：mapped=%s size=%d 视图=%d', [BoolToStr(bv.IsMapped, True), r.Blob.Size, bv.Size]));
          archPath := ExtractFilePath(ParamStr(0)) + 'snapshot_' + r.Blob.Name.Text;
          copied := bv.AsString;
          CapWriteText(archPath, copied);
          manifest := '{' + #13#10 +
            '  "service": "zKatana-LF",' + #13#10 +
            '  "url": ' + JsonQuote(url) + ',' + #13#10 +
            '  "blob_name": ' + JsonQuote(r.Blob.Name.Text) + ',' + #13#10 +
            '  "blob_size": ' + IntToStr(r.Blob.Size) + ',' + #13#10 +
            '  "blob_sha256": ' + JsonQuote(r.Blob.Sha256.Text) + ',' + #13#10 +
            '  "mapped": ' + BoolWord(bv.IsMapped) + ',' + #13#10 +
            '  "endpoints": ' + IntToStr(r.Total) + ',' + #13#10 +
            '  "fetched": ' + IntToStr(r.Fetched) + ',' + #13#10 +
            '  "archive_file": ' + JsonQuote(ExtractFileName(archPath)) + #13#10 +
            '}'#13#10;
          CapWriteText(ExtractFilePath(ParamStr(0)) + 'archive_manifest.json', manifest);
          AppendLog('归档文件：' + ExtractFileName(archPath));
          AppendLog('SHA256：' + r.Blob.Sha256.Text);
          AppendLog('已导出 archive_manifest.json');
          FLastSummary := Format('归档 %d 字节（mapped=%s），端点 %d', [r.Blob.Size, BoolToStr(bv.IsMapped, True), r.Total]);
        end else FLastSummary := 'Blob 打开失败：' + r.Summary.Text;
      finally
        bv.Free;
      end;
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

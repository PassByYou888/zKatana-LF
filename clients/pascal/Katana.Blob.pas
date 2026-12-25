unit Katana.Blob;
{ ============================================================================
  Katana.Blob - zero-copy view over a blob file produced by the zKatana-LF
  service (Katana.extract / metadata / links / feeds / html2txt with save_blob=true).

  The service writes the large payload (extracted text, markdown, metadata or item JSON) to a
  spool file and returns only path/size/sha256.  On Windows the Pascal side
  opens that file with CreateFileMapping + MapViewOfFile and hands out a
  read-only PByte view: the payload is never copied over LingoFuse and never
  copied into a Pascal string unless the caller explicitly asks for AsString.

      View := TKatanaBlobView.Create;
      try
        if View.Open(R.Blob.Path) then
          WriteLn('mapped ', View.Size, ' bytes at ', PtrUInt(View.Data));
      finally
        View.Free;
      end;
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  {$IFDEF MSWINDOWS}
  {$IFDEF FPC}Windows{$ELSE}Winapi.Windows{$ENDIF},
  {$ENDIF}
  Katana.Types;

type
  TKatanaBlobView = class
  private
    FPath: string;
    {$IFDEF MSWINDOWS}
    FFile: THandle;
    FMap: THandle;
    {$ENDIF}
    FData: PByte;
    FSize: Int64;
    FMapped: Boolean;
    FBuffer: TBytes;
    function GetAsString: string;
    function GetBytes: TBytes;
    function GetIsMapped: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function Open(const Path: string): Boolean;
    function OpenRef(const Blob: TKatanaBlobRef): Boolean;
    procedure Close;
    property Path: string read FPath;
    property Data: PByte read FData;
    property Size: Int64 read FSize;
    property IsMapped: Boolean read GetIsMapped;
    property AsString: string read GetAsString;
    property Bytes: TBytes read GetBytes;
  end;

implementation

constructor TKatanaBlobView.Create;
begin
  inherited Create;
  FPath := '';
  {$IFDEF MSWINDOWS}
  FFile := INVALID_HANDLE_VALUE;
  FMap := 0;
  {$ENDIF}
  FData := nil;
  FSize := 0;
  FMapped := False;
  SetLength(FBuffer, 0);
end;

destructor TKatanaBlobView.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TKatanaBlobView.Close;
begin
  {$IFDEF MSWINDOWS}
  if FData <> nil then
    begin
      try
        UnmapViewOfFile(FData);
      except
      end;
      FData := nil;
    end;
  if (FMap <> 0) and (FMap <> INVALID_HANDLE_VALUE) then
    begin
      try
        CloseHandle(FMap);
      except
      end;
      FMap := 0;
    end;
  if (FFile <> INVALID_HANDLE_VALUE) and (FFile <> 0) then
    begin
      try
        CloseHandle(FFile);
      except
      end;
      FFile := INVALID_HANDLE_VALUE;
    end;
  {$ENDIF}
  FData := nil;
  FSize := 0;
  FMapped := False;
  FPath := '';
  SetLength(FBuffer, 0);
end;

function TKatanaBlobView.Open(const Path: string): Boolean;
{$IFDEF MSWINDOWS}
var
  ws: WideString;
  fh, mh: THandle;
  sz: Int64;
  hi, lo: DWORD;
  view: Pointer;
begin
  Close;
  Result := False;
  if (Path = '') or (not FileExists(Path)) then
    Exit;
  {$IFDEF FPC}
  ws := UTF8Decode(Path);
  {$ELSE}
  ws := Path;
  {$ENDIF}
  fh := CreateFileW(PWideChar(ws), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN, 0);
  if fh = INVALID_HANDLE_VALUE then
    Exit;
  hi := 0;
  lo := GetFileSize(fh, @hi);
  if (lo = $FFFFFFFF) and (GetLastError <> 0) then
    begin
      CloseHandle(fh);
      Exit;
    end;
  sz := (Int64(hi) shl 32) or Int64(lo);
  if sz = 0 then
    begin
      FPath := Path;
      FFile := fh;
      FSize := 0;
      FData := nil;
      FMapped := False;
      Exit(True);
    end;
  mh := CreateFileMappingW(fh, nil, PAGE_READONLY, 0, 0, nil);
  if (mh = 0) or (mh = INVALID_HANDLE_VALUE) then
    begin
      CloseHandle(fh);
      Exit;
    end;
  view := MapViewOfFile(mh, FILE_MAP_READ, 0, 0, 0);
  if view = nil then
    begin
      CloseHandle(mh);
      CloseHandle(fh);
      Exit;
    end;
  FPath := Path;
  FFile := fh;
  FMap := mh;
  FData := PByte(view);
  FSize := sz;
  FMapped := True;
  Result := True;
end;
{$ELSE}
var
  fs: TFileStream;
begin
  Close;
  Result := False;
  if (Path = '') or (not FileExists(Path)) then
    Exit;
  try
    fs := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
    try
      FSize := fs.Size;
      SetLength(FBuffer, FSize);
      if FSize > 0 then
        fs.ReadBuffer(FBuffer[0], FSize);
      FData := @FBuffer[0];
    finally
      fs.Free;
    end;
    FPath := Path;
    FMapped := False;
    Result := True;
  except
    Result := False;
  end;
end;
{$ENDIF}

function TKatanaBlobView.OpenRef(const Blob: TKatanaBlobRef): Boolean;
begin
  if not Blob.Present then
    Exit(False);
  Result := Open(Blob.Path.Text);
end;

function TKatanaBlobView.GetIsMapped: Boolean;
begin
  Result := FMapped;
end;

function TKatanaBlobView.GetBytes: TBytes;
begin
  Result := nil;
  if FSize <= 0 then
    Exit;
  if FData = nil then
    Exit;
  SetLength(Result, FSize);
  Move(FData^, Result[0], FSize);
end;

function TKatanaBlobView.GetAsString: string;
var
  b: TBytes;
begin
  Result := '';
  if FSize <= 0 then
    Exit;
  b := GetBytes;
  SetLength(Result, Length(b));
  if Length(b) > 0 then
    Move(b[0], Result[1], Length(b));
end;

end.



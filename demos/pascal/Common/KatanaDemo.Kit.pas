unit KatanaDemo.Kit;
{ Shared LCL helpers for the zKatana-LF Pascal demos.

  * --name=value switches and side-file naming next to the exe
  * PrintWindow(PW_RENDERFULLCONTENT) window capture to PNG (no mouse cursor)
  * UTF-8 file/JSON helpers }
{$mode delphi}{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, Windows, Graphics;

function CapExeDir: string;
function CapExeBase: string;
function CapSideFile(const Suffix: string): string;
function CmdValue(const AName, ADefault: string): string;
function CmdInt(const AName: string; const ADefault: Integer): Integer;
function HasCmd(const AName: string): Boolean;
function BoolWord(const V: Boolean): string;
function JsonQuote(const S: string): string;
function CsvQuote(const S: string): string;
procedure CapWriteText(const Path, Content: string);
function CapCaptureForm(AForm: TForm; const AFileName: string; out ADetail: string): Boolean;

implementation

function PrintWindow(hWnd: HWND; hdcBlt: HDC; nFlags: Cardinal): BOOL; stdcall;
  external 'user32.dll' name 'PrintWindow';

const
  C_PW_RENDERFULLCONTENT = 2;

function CapExeDir: string;
begin
  Result := ExtractFilePath(ParamStr(0));
end;

function CapExeBase: string;
begin
  Result := ChangeFileExt(ExtractFileName(ParamStr(0)), '');
end;

function CapSideFile(const Suffix: string): string;
begin
  if (Suffix = '') or (Suffix[1] = '_') then
    Result := CapExeDir + CapExeBase + Suffix
  else
    Result := CapExeDir + CapExeBase + '_' + Suffix;
end;

function CmdValue(const AName, ADefault: string): string;
var
  i: Integer;
  a, prefix, value: string;
begin
  Result := ADefault;
  prefix := '--' + LowerCase(AName) + '=';
  for i := 1 to ParamCount do
    begin
      a := ParamStr(i);
      if LowerCase(a) = '--' + LowerCase(AName) then
        begin
          if (i < ParamCount) and (Copy(ParamStr(i + 1), 1, 2) <> '--') then
            Exit(ParamStr(i + 1));
          Exit('1');
        end;
      if Copy(LowerCase(a), 1, Length(prefix)) = prefix then
        begin
          value := Copy(a, Length(prefix) + 1, MaxInt);
          Exit(value);
        end;
    end;
end;

function CmdInt(const AName: string; const ADefault: Integer): Integer;
begin
  Result := StrToIntDef(CmdValue(AName, IntToStr(ADefault)), ADefault);
end;

function HasCmd(const AName: string): Boolean;
var
  i: Integer;
  a, low: string;
begin
  Result := False;
  low := LowerCase(AName);
  for i := 1 to ParamCount do
    begin
      a := ParamStr(i);
      if (LowerCase(a) = '--' + low) or
         (Copy(LowerCase(a), 1, Length(low) + 3) = '--' + low + '=') then
        Exit(True);
    end;
end;

function BoolWord(const V: Boolean): string;
begin
  if V then
    Result := 'true'
  else
    Result := 'false';
end;

function JsonQuote(const S: string): string;
begin
  Result := '"' + StringReplace(StringReplace(StringReplace(S, '\', '\\', [rfReplaceAll]),
    '"', '\"', [rfReplaceAll]), #13#10, '\n', [rfReplaceAll]) + '"';
end;

function CsvQuote(const S: string): string;
begin
  Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
end;

procedure CapWriteText(const Path, Content: string);
var
  fs: TFileStream;
  b: TBytes;
begin
  if Path = '' then
    Exit;
  fs := TFileStream.Create(Path, fmCreate);
  try
    b := TEncoding.UTF8.GetBytes(Content);
    if Length(b) > 0 then
      fs.WriteBuffer(b[0], Length(b));
  finally
    fs.Free;
  end;
end;

function CapCaptureForm(AForm: TForm; const AFileName: string; out ADetail: string): Boolean;
var
  wr: TRect;
  w, h: Integer;
  bmp: TBitmap;
  png: TPortableNetworkGraphic;
  screenDC: HDC;
  printed: Boolean;
begin
  Result := False;
  ADetail := '';
  if (AForm = nil) or (not AForm.HandleAllocated) then
    begin
      ADetail := 'form has no window handle';
      Exit;
    end;
  if not GetWindowRect(AForm.Handle, wr) then
    begin
      ADetail := 'GetWindowRect failed';
      Exit;
    end;
  w := wr.Right - wr.Left;
  h := wr.Bottom - wr.Top;
  if (w <= 0) or (h <= 0) then
    begin
      ADetail := 'form has no area';
      Exit;
    end;
  bmp := TBitmap.Create;
  try
    bmp.PixelFormat := pf32bit;
    bmp.Transparent := False;
    bmp.SetSize(w, h);
    bmp.Canvas.Brush.Color := clWhite;
    bmp.Canvas.FillRect(0, 0, w, h);
    printed := PrintWindow(AForm.Handle, bmp.Canvas.Handle, C_PW_RENDERFULLCONTENT);
    if not printed then
      begin
        screenDC := GetDC(0);
        try
          BitBlt(bmp.Canvas.Handle, 0, 0, w, h, screenDC, wr.Left, wr.Top, SRCCOPY);
        finally
          ReleaseDC(0, screenDC);
        end;
      end;
    ADetail := Format('%s %dx%d', [BoolToStr(printed, True), w, h]);
    png := TPortableNetworkGraphic.Create;
    try
      png.Assign(bmp);
      png.SaveToFile(AFileName);
      Result := True;
    except
      on e: Exception do
        ADetail := ADetail + ' save failed: ' + e.Message;
    end;
    png.Free;
  finally
    bmp.Free;
  end;
end;

end.

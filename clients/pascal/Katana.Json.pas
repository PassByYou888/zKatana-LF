unit Katana.Json;
{ ============================================================================
  Katana.Json - the only place in the zKatana-LF Pascal bridge that touches JSON
  internals (non-mutating lookups, fresh-root parsing, UTF-8 bytes on wire).
  ============================================================================ }
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF FPC}

interface

uses
  SysUtils, Classes,
  Z.Core, Z.PascalStrings, Z.UPascalStrings, Z.Json, Z.UnicodeMixedLib, Z.ListEngine,
  Katana.Types;

function KatanaParseBytes(const buff: TBytes): TZ_JsonObject;
function KatanaParseText(const s: TPascalString): TZ_JsonObject;
function KatanaJsonBytes(root: TZ_JsonObject): TBytes;

function KatanaGetS(root: TZ_JsonObject; const Name: string): TPascalString; overload;
function KatanaGetS(root: TZ_JsonObject; const Name: string; const Def: TPascalString): TPascalString; overload;
function KatanaGetF(root: TZ_JsonObject; const Name: string; Def: Double = 0): Double;
function KatanaGetI(root: TZ_JsonObject; const Name: string; Def: Integer = 0): Integer;
function KatanaGetI64(root: TZ_JsonObject; const Name: string; Def: Int64 = 0): Int64;
function KatanaGetB(root: TZ_JsonObject; const Name: string; Def: Boolean = False): Boolean;

function KatanaObj(root: TZ_JsonObject; const Name: string): TZ_JsonObject;
function KatanaArr(root: TZ_JsonObject; const Name: string): TZ_JsonArray;
function KatanaJsonArrayText(arr: TZ_JsonArray): TPascalString;

function KatanaNewObject: TZ_JsonObject;
procedure KatanaSetS(root: TZ_JsonObject; const Name: string; const Value: TPascalString); overload;
procedure KatanaSetS(root: TZ_JsonObject; const Name: string; const Value: string); overload;
procedure KatanaSetI(root: TZ_JsonObject; const Name: string; Value: Integer);
procedure KatanaSetB(root: TZ_JsonObject; const Name: string; Value: Boolean);
procedure KatanaSetF(root: TZ_JsonObject; const Name: string; Value: Double);

implementation

function KatanaParseBytes(const buff: TBytes): TZ_JsonObject;
begin
  Result := nil;
  if Length(buff) = 0 then
    Exit;
  Result := TZ_JsonObject.Create;
  try
    Result.Parae(buff);
    if Result.Count < 0 then
      FreeAndNil(Result);
  except
    FreeAndNil(Result);
  end;
end;

function KatanaParseText(const s: TPascalString): TZ_JsonObject;
begin
  Result := KatanaParseBytes(s.Bytes);
end;

function KatanaJsonBytes(root: TZ_JsonObject): TBytes;
var
  js: TZ_JsonString;
begin
  Result := nil;
  if root = nil then
    Exit;
  js := root.ToJSONString(False);
  Result := js.Bytes;
end;

function KatanaGetS(root: TZ_JsonObject; const Name: string): TPascalString;
begin
  Result := KatanaGetS(root, Name, '');
end;

function KatanaGetS(root: TZ_JsonObject; const Name: string; const Def: TPascalString): TPascalString;
begin
  Result := Def;
  if (root <> nil) and root.Exists(Name) then
    try
      Result := TPascalString(root.S[Name]);
    except
      Result := Def;
    end;
end;

function KatanaGetF(root: TZ_JsonObject; const Name: string; Def: Double): Double;
begin
  Result := Def;
  if (root <> nil) and root.Exists(Name) then
    try
      Result := root.F[Name];
    except
      Result := Def;
    end;
end;

function KatanaGetI(root: TZ_JsonObject; const Name: string; Def: Integer): Integer;
begin
  Result := Def;
  if (root <> nil) and root.Exists(Name) then
    try
      Result := root.I[Name];
    except
      Result := Def;
    end;
end;

function KatanaGetI64(root: TZ_JsonObject; const Name: string; Def: Int64): Int64;
begin
  Result := Def;
  if (root <> nil) and root.Exists(Name) then
    try
      Result := root.L[Name];
    except
      Result := Def;
    end;
end;

function KatanaGetB(root: TZ_JsonObject; const Name: string; Def: Boolean): Boolean;
begin
  Result := Def;
  if (root <> nil) and root.Exists(Name) then
    try
      Result := root.B[Name];
    except
      Result := Def;
    end;
end;

function KatanaObj(root: TZ_JsonObject; const Name: string): TZ_JsonObject;
begin
  Result := nil;
  if (root = nil) or (not root.Exists(Name)) then
    Exit;
  try
    Result := root.O[Name];
  except
    Result := nil;
  end;
end;

function KatanaArr(root: TZ_JsonObject; const Name: string): TZ_JsonArray;
begin
  Result := nil;
  if (root = nil) or (not root.Exists(Name)) then
    Exit;
  try
    Result := root.A[Name];
  except
    Result := nil;
  end;
end;

function KatanaJsonArrayText(arr: TZ_JsonArray): TPascalString;
var
  i: Integer;
  item: TZ_JsonObject;
  s: string;
begin
  Result := '';
  if arr = nil then
    Exit;
  s := '[';
  for i := 0 to arr.Count - 1 do
    begin
      item := arr.O[i];
      if i > 0 then
        s := s + ',';
      if item <> nil then
        s := s + item.ToJSONString(False).Text
      else
        s := s + 'null';
    end;
  s := s + ']';
  Result := TPascalString(s);
end;

function KatanaNewObject: TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
end;

procedure KatanaSetS(root: TZ_JsonObject; const Name: string; const Value: TPascalString);
begin
  if root <> nil then
    root.S[Name] := Value.Text;
end;

procedure KatanaSetS(root: TZ_JsonObject; const Name: string; const Value: string);
begin
  if root <> nil then
    root.S[Name] := Value;
end;

procedure KatanaSetI(root: TZ_JsonObject; const Name: string; Value: Integer);
begin
  if root <> nil then
    root.I[Name] := Value;
end;

procedure KatanaSetB(root: TZ_JsonObject; const Name: string; Value: Boolean);
begin
  if root <> nil then
    root.B[Name] := Value;
end;

procedure KatanaSetF(root: TZ_JsonObject; const Name: string; Value: Double);
begin
  if root <> nil then
    root.F[Name] := Value;
end;

end.


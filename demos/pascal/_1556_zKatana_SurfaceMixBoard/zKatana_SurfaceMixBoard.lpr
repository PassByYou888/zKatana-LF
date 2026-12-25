program zKatana_SurfaceMixBoard;
{ _1556_zKatana_SurfaceMixBoard - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaSurfaceMixBoard.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Surface Mix Board';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaSurfaceMixBoard, frmKatanaSurfaceMixBoard);
  Application.Run;
end.

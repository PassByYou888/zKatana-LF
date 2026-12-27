program zKatana_SurfaceMixBoard;
{ _1556_zKatana_SurfaceMixBoard - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaSurfaceMixBoard.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Surface Mix Board';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaSurfaceMixBoard, frmKatanaSurfaceMixBoard);
  Application.Run;
end.

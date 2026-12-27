program zKatana_SensitiveSurfaceFinder;
{ _1548_zKatana_SensitiveSurfaceFinder - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaSensitiveSurfaceFinder.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Sensitive Surface Finder';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaSensitiveSurfaceFinder, frmKatanaSensitiveSurfaceFinder);
  Application.Run;
end.

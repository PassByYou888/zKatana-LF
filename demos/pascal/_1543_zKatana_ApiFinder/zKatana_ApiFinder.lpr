program zKatana_ApiFinder;
{ _1543_zKatana_ApiFinder - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaApiFinder.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF API Finder';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaApiFinder, frmKatanaApiFinder);
  Application.Run;
end.

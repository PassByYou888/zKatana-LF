program zKatana_JsScout;
{ _1544_zKatana_JsScout - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaJsScout.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF JS Asset Scout';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaJsScout, frmKatanaJsScout);
  Application.Run;
end.

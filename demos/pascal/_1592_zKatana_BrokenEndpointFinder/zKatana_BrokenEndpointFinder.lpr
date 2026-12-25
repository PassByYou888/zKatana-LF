program zKatana_BrokenEndpointFinder;
{ _1592_zKatana_BrokenEndpointFinder - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaBrokenEndpointFinder.Form;

begin
  Application.Scaled := False;
  Application.Title := 'zKatana-LF Broken Endpoint Finder';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaBrokenEndpointFinder, frmKatanaBrokenEndpointFinder);
  Application.Run;
end.

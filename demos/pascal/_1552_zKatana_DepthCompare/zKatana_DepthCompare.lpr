program zKatana_DepthCompare;
{ _1552_zKatana_DepthCompare - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaDepthCompare.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Depth Compare';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaDepthCompare, frmKatanaDepthCompare);
  Application.Run;
end.

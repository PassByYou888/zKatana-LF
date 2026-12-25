program zKatana_BatchRecon;
{ _1551_zKatana_BatchRecon - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaBatchRecon.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Batch Recon';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaBatchRecon, frmKatanaBatchRecon);
  Application.Run;
end.

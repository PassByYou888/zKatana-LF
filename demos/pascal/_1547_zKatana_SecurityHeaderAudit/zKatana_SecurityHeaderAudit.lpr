program zKatana_SecurityHeaderAudit;
{ _1547_zKatana_SecurityHeaderAudit - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaSecurityHeaderAudit.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Security Header Audit';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaSecurityHeaderAudit, frmKatanaSecurityHeaderAudit);
  Application.Run;
end.

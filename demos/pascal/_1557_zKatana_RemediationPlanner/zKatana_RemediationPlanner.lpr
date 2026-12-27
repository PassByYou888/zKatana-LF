program zKatana_RemediationPlanner;
{ _1557_zKatana_RemediationPlanner - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaRemediationPlanner.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Remediation Planner';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaRemediationPlanner, frmKatanaRemediationPlanner);
  Application.Run;
end.

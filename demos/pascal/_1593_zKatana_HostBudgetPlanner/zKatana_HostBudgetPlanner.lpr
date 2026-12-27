program zKatana_HostBudgetPlanner;
{ _1593_zKatana_HostBudgetPlanner - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaHostBudgetPlanner.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Host Budget Planner';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaHostBudgetPlanner, frmKatanaHostBudgetPlanner);
  Application.Run;
end.

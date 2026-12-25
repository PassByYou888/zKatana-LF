program zKatana_HostBudgetPlanner;
{ _1593_zKatana_HostBudgetPlanner - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaHostBudgetPlanner.Form;

begin
  Application.Scaled := False;
  Application.Title := 'zKatana-LF Host Budget Planner';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaHostBudgetPlanner, frmKatanaHostBudgetPlanner);
  Application.Run;
end.

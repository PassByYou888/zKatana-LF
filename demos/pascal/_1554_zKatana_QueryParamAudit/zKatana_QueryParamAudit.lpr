program zKatana_QueryParamAudit;
{ _1554_zKatana_QueryParamAudit - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaQueryParamAudit.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Query Param Audit';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaQueryParamAudit, frmKatanaQueryParamAudit);
  Application.Run;
end.

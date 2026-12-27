program zKatana_ScopeBoundaryAudit;
{ _1550_zKatana_ScopeBoundaryAudit - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaScopeBoundaryAudit.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Scope Boundary Audit';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaScopeBoundaryAudit, frmKatanaScopeBoundaryAudit);
  Application.Run;
end.

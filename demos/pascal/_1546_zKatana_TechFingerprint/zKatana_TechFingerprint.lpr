program zKatana_TechFingerprint;
{ _1546_zKatana_TechFingerprint - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaTechFingerprint.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Tech Fingerprint';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaTechFingerprint, frmKatanaTechFingerprint);
  Application.Run;
end.

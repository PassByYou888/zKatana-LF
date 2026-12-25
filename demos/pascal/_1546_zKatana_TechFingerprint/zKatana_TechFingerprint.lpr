program zKatana_TechFingerprint;
{ _1546_zKatana_TechFingerprint - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaTechFingerprint.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Tech Fingerprint';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaTechFingerprint, frmKatanaTechFingerprint);
  Application.Run;
end.

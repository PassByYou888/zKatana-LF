program zKatana_RateLimitBench;
{ _1553_zKatana_RateLimitBench - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaRateLimitBench.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Rate Limit Bench';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaRateLimitBench, frmKatanaRateLimitBench);
  Application.Run;
end.

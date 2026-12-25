program zKatana_SiteInventory;
{ _1542_zKatana_SiteInventory - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaSiteInventory.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Site Inventory';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaSiteInventory, frmKatanaSiteInventory);
  Application.Run;
end.

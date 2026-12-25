program zKatana_SitemapPublisher;
{ _1549_zKatana_SitemapPublisher - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaSitemapPublisher.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Sitemap Publisher';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaSitemapPublisher, frmKatanaSitemapPublisher);
  Application.Run;
end.

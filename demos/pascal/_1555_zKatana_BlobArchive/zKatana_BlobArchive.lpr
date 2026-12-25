program zKatana_BlobArchive;
{ _1555_zKatana_BlobArchive - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaBlobArchive.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Blob Archive';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaBlobArchive, frmKatanaBlobArchive);
  Application.Run;
end.

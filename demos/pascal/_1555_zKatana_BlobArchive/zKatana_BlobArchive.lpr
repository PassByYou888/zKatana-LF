program zKatana_BlobArchive;
{ _1555_zKatana_BlobArchive - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaBlobArchive.Form;
{$R *.res}

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Blob Archive';
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.CreateForm(TfrmKatanaBlobArchive, frmKatanaBlobArchive);
  Application.Run;
end.

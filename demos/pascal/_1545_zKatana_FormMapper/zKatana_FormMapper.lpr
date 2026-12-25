program zKatana_FormMapper;
{ _1545_zKatana_FormMapper - LCL GUI application demo for zKatana-LF. }
{$mode delphi}{$H+}{$CODEPAGE UTF8}

uses
  Interfaces, Forms, zKatanaFormMapper.Form;

begin
  Application.Scaled := True;
  Application.Title := 'zKatana-LF Form Mapper';
  Application.Initialize;
  Application.CreateForm(TfrmKatanaFormMapper, frmKatanaFormMapper);
  Application.Run;
end.

program ClawChat;

{  用 Delphi 打开 ClawChat.dproj（或本文件），选择目标平台后编译运行即可。
  主窗体的控件保存在 ClawMain.fmx（设计期可见）；应用图标由 ClawChat.dproj 里的
  Icon_MainIcon（Windows 32/64 位）和 Icns_MainIcns（macOS）指向 ClawChat.ico / ClawChat.icns。 }

uses
  System.StartUpCopy,
  FMX.Forms,
  ClawTheme in 'ClawTheme.pas',
  ClawLogo in 'ClawLogo.pas',
  ClawIcons in 'ClawIcons.pas',
  ClawText in 'ClawText.pas',
  ClawMarkdown in 'ClawMarkdown.pas',
  ClawModel in 'ClawModel.pas',
  ClawTools in 'ClawTools.pas',
  ClawAgent in 'ClawAgent.pas',
  ClawApi in 'ClawApi.pas',
  ClawUI in 'ClawUI.pas',
  ClawComposer in 'ClawComposer.pas',
  ClawWin in 'ClawWin.pas',
  ClawMain in 'ClawMain.pas' {ClawMainForm};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TClawMainForm, ClawMainForm);
  Application.Run;
end.

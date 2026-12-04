unit ClawReg;

{ 设计期注册：把自绘控件放进 IDE 的控件面板（“Claw Chat”页），这样打开 ClawMain.fmx 时设计器能识别它们。
  只被 ClawChatDesign.dpk 使用，不属于 ClawChat.dpr。 }

interface

procedure Register;

implementation

uses
  System.Classes, ClawUI, ClawComposer;

procedure Register;
begin
  RegisterComponents('Claw Chat', [TClawBox, TClawThumb, TClawCtxMenu, TClawComposer]);
end;

end.

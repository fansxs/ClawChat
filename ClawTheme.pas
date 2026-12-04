unit ClawTheme;

{ 调色板与字体 —— 数值取自 clay-chat 的 src/styles.css（浅色 :root / 深色 :root.dark） }

interface

uses
  System.UITypes, System.SysUtils, System.Math;

type
  TClawPalette = record
    Canvas, Sidebar, Surface, SurfaceHover: TAlphaColor;
    Text, TextSecondary, Muted: TAlphaColor;
    Line, LineStrong, Accent, AccentHover, AccentSoft, AccentText: TAlphaColor;
    Sage, SageSoft, Danger: TAlphaColor;
    NewChatBorder, ProfileBg, ProfileFg: TAlphaColor;
    Terracotta, TerracottaBg, SageIc, SageIcBg, Ochre, OchreBg, Slate, SlateBg: TAlphaColor;
    IsDark: Boolean;
  end;

var
  // 代码块配色：随浅色 / 深色主题切换（由 ApplyTheme 设置）
  CODE_BG, CODE_FG, CODE_HEAD, CODE_LINE: TAlphaColor;
  Pal: TClawPalette;
  FontBody, FontSerif, FontMono: string;

procedure ApplyTheme(ADark: Boolean);
function Mix(A, B: TAlphaColor; T: Single): TAlphaColor;   // T=0 -> A, T=1 -> B
function WithAlpha(C: TAlphaColor; A: Single): TAlphaColor;
procedure InitFonts;

implementation

{$IFDEF MSWINDOWS}
uses
  Winapi.Windows;
{$ENDIF}

function Mix(A, B: TAlphaColor; T: Single): TAlphaColor;
var
  ca, cb: TAlphaColorRec;
  r: TAlphaColorRec;
begin
  ca := TAlphaColorRec(A);
  cb := TAlphaColorRec(B);
  r.A := Round(ca.A + (cb.A - ca.A) * T);
  r.R := Round(ca.R + (cb.R - ca.R) * T);
  r.G := Round(ca.G + (cb.G - ca.G) * T);
  r.B := Round(ca.B + (cb.B - ca.B) * T);
  Result := TAlphaColor(r);
end;

function WithAlpha(C: TAlphaColor; A: Single): TAlphaColor;
var
  r: TAlphaColorRec;
begin
  r := TAlphaColorRec(C);
  r.A := Round(255 * Max(0, Min(1, A)));
  Result := TAlphaColor(r);
end;

procedure ApplyTheme(ADark: Boolean);
begin
  Pal.IsDark := ADark;
  if not ADark then
  begin
    Pal.Canvas := $FFFBFAF7;  Pal.Sidebar := $FFF1F0EB;  Pal.Surface := $FFFFFEFA;  Pal.SurfaceHover := $FFEEEDE7;
    Pal.Text := $FF34362F;  Pal.TextSecondary := $FF787A70;  Pal.Muted := $FFA2A297;
    Pal.Line := $FFE5E4DD;  Pal.LineStrong := $FFD5D4CB;
    Pal.Accent := $FFBF7359;  Pal.AccentHover := $FFAA614A;  Pal.AccentSoft := $FFF1E5DC;  Pal.AccentText := $FFA46046;
    Pal.Sage := $FF6D816B;  Pal.SageSoft := $FFE8ECE3;  Pal.Danger := $FFBE5148;
    Pal.NewChatBorder := $FFDFCBBD;  Pal.ProfileBg := $FFE4E2D7;  Pal.ProfileFg := $FF77776B;
    Pal.Terracotta := $FFAD735E;  Pal.TerracottaBg := $FFF2E9E0;
    Pal.SageIc := $FF7B8A6A;  Pal.SageIcBg := $FFEAF0E4;
    Pal.Ochre := $FFAF9161;  Pal.OchreBg := $FFF1ECDF;
    Pal.Slate := $FF758696;  Pal.SlateBg := $FFE7ECED;
    CODE_BG := $FFF3F2EC;  CODE_FG := $FF34362F;  CODE_HEAD := $FF8A8C80;  CODE_LINE := $FFE0DFD7;
  end
  else
  begin
    Pal.Canvas := $FF232420;  Pal.Sidebar := $FF1D1E1A;  Pal.Surface := $FF2B2C27;  Pal.SurfaceHover := $FF34352E;
    Pal.Text := $FFE5E4DC;  Pal.TextSecondary := $FFA2A397;  Pal.Muted := $FF73756B;
    Pal.Line := $FF383A32;  Pal.LineStrong := $FF4B4C42;
    Pal.Accent := $FFD28C6E;  Pal.AccentHover := $FFE29D80;  Pal.AccentSoft := $FF3D3027;  Pal.AccentText := $FFD89B7E;
    Pal.Sage := $FFA0AF90;  Pal.SageSoft := $FF30382B;  Pal.Danger := $FFE78A7E;
    Pal.NewChatBorder := $FF5D4738;  Pal.ProfileBg := $FF34352E;  Pal.ProfileFg := $FFA2A397;
    Pal.Terracotta := $FFCE9B7D;  Pal.TerracottaBg := $FF43332A;
    Pal.SageIc := $FFACBC93;  Pal.SageIcBg := $FF333E2C;
    Pal.Ochre := $FFC7AF7D;  Pal.OchreBg := $FF423B2B;
    Pal.Slate := $FF9AAFB9;  Pal.SlateBg := $FF2D3940;
    CODE_BG := $FF242620;  CODE_FG := $FFDEDFD4;  CODE_HEAD := $FFA1A698;  CODE_LINE := $12FFFFFF;
  end;
end;

{$IFDEF MSWINDOWS}
function FontInstalled(const AName: string): Boolean;
var
  dc: HDC;
  f, old: HFONT;
  buf: array[0..LF_FACESIZE] of Char;
begin
  Result := False;
  dc := GetDC(0);
  try
    f := CreateFont(-12, 0, 0, 0, 400, 0, 0, 0, DEFAULT_CHARSET, 0, 0, 0, 0, PChar(AName));
    old := SelectObject(dc, f);
    FillChar(buf, SizeOf(buf), 0);
    GetTextFace(dc, LF_FACESIZE, buf);
    Result := SameText(string(buf), AName);
    SelectObject(dc, old);
    DeleteObject(f);
  finally
    ReleaseDC(0, dc);
  end;
end;
{$ELSE}
function FontInstalled(const AName: string): Boolean;
begin
  Result := True;
end;
{$ENDIF}

procedure InitFonts;
begin
  // 与网页 CSS 一致：正文 Segoe UI / 微软雅黑；标题衬线 Georgia + Noto Serif SC / 宋体
  FontBody := 'Microsoft YaHei UI';
  if not FontInstalled(FontBody) then FontBody := 'Segoe UI';
  if FontInstalled('Noto Serif SC') then FontSerif := 'Noto Serif SC'
  else if FontInstalled('Source Han Serif SC') then FontSerif := 'Source Han Serif SC'
  else if FontInstalled('SimSun') then FontSerif := 'SimSun'
  else FontSerif := 'Georgia';
  if FontInstalled('Cascadia Code') then FontMono := 'Cascadia Code' else FontMono := 'Consolas';
end;

initialization
  ApplyTheme(False);
  FontBody := 'Segoe UI';
  FontSerif := 'Georgia';
  FontMono := 'Consolas';

end.

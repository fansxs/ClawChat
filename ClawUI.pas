unit ClawUI;

{ 自绘控件：通用绘制盒 TClawBox、对话消息视图 TClawMsgView、覆盖式细滚动条 TClawThumb，以及绘制辅助函数。 }

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math, System.Generics.Collections,
  System.Rtti, System.DateUtils,
  FMX.Types, FMX.Controls, FMX.Graphics, FMX.Platform, FMX.Forms, FMX.Layouts, FMX.Memo, FMX.Edit, FMX.Menus,
  ClawTheme, ClawIcons, ClawText, ClawMarkdown, ClawModel;

var
  AnimMs: Double;     // 全局动画时钟（毫秒），由主窗体定时器推进

const
  KAPPA = 0.5522847498;

procedure RoundPath(P: TPathData; const R: TRectF; ATL, ATR, ABR, ABL: Single);
procedure FillRR(C: TCanvas; const R: TRectF; ARad: Single; ACol: TAlphaColor; AOp: Single = 1);
procedure StrokeRR(C: TCanvas; const R: TRectF; ARad: Single; ACol: TAlphaColor; ATh: Single = 1);
procedure FillDot(C: TCanvas; ACx, ACy, ARad: Single; ACol: TAlphaColor; AOp: Single = 1);
procedure SoftShadow(C: TCanvas; const R: TRectF; ARad, ABlur, ADy: Single; ACol: TAlphaColor);
procedure HLine(C: TCanvas; X1, X2, Y: Single; ACol: TAlphaColor; ATh: Single = 1);
procedure DrawDesignHint(C: TCanvas; const R: TRectF; const AName, AClass: string);
procedure EnsureMemoLine(M: TMemo);
procedure CopyToClipboard(const S: string);
procedure OpenUrl(const U: string);
function Breathe(APeriodMs, ADelayMs: Single): Single;
function PickC(ACond: Boolean; A, B: TAlphaColor): TAlphaColor;
function ClipboardHasText: Boolean;

type
  // 改为 of object：这样 OnDraw 可以在对象检查器里挂接，并保存进 .fmx
  TDrawEvent = procedure(ACanvas: TCanvas; const R: TRectF; AHover, ADown: Boolean) of object;

  TClawBox = class(TControl)
  private
    FHover, FDown: Boolean;
    FOnDraw: TDrawEvent;
    FOnAction: TNotifyEvent;
    FDisabled: Boolean;
    FData: string;
    FMouseX, FMouseY: Single;
    FTrack: Boolean;
    procedure SetDisabled(const Value: Boolean);
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure DoMouseEnter; override;
    procedure DoMouseLeave; override;
  public
    constructor Create(AOwner: TComponent); override;
    property Hover: Boolean read FHover;
    property MouseX: Single read FMouseX;
    property MouseY: Single read FMouseY;
  published
    property OnDraw: TDrawEvent read FOnDraw write FOnDraw;
    property OnAction: TNotifyEvent read FOnAction write FOnAction;
    property Disabled: Boolean read FDisabled write SetDisabled default False;
    property Data: string read FData write FData;
    property TrackMouse: Boolean read FTrack write FTrack default False;
    { TControl 本身不发布这些属性；自绘控件必须自己发布，.fmx 才能读写 Position / Size 等 }
    property Align;
    property Anchors;
    property ClipChildren;
    property Cursor;
    property Enabled;
    property Height;
    property HitTest;
    property Locked;
    property Margins;
    property Opacity;
    property Padding;
    property Position;
    property Size;
    property Tag;
    property Visible;
    property Width;
    property OnClick;
    property OnMouseDown;
    property OnMouseUp;
    property OnMouseMove;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnResize;
  end;

  { 文本框右键菜单：与界面同色、中文。TClawEditMenuHook 截获文本框右键并通知主窗体，
    TClawCtxMenu 是盖在窗体上的自绘菜单。 }
  TEditMenuRequest = reference to procedure(ATarget: TControl; const AFormPt: TPointF);

  TClawEditMenuHook = class(TComponent)
  private
    FCtl: TControl;
    FMenu: TPopupMenu;
    FOnRequest: TEditMenuRequest;
    FLast: TDateTime;
    procedure Fire(const AFormPt: TPointF);
    procedure DoPopup(Sender: TObject);
    procedure DoMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
  public
    constructor Create(AControl: TControl; ARequest: TEditMenuRequest); reintroduce;
  end;

  TClawCtxMenu = class(TControl)
  private
    FTarget: TControl;
    FPt: TPointF;
    FHot: Integer;
    FOn: array[0..3] of Boolean;
    function MenuRect: TRectF;
    function ItemRect(I: Integer): TRectF;
    function ItemAt(X, Y: Single): Integer;
    procedure Exec(ACmd: Integer);
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure DoMouseLeave; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowAt(ATarget: TControl; const AFormPt: TPointF);
    procedure Dismiss;
  published
    { TControl 本身不发布这些属性；自绘控件必须自己发布，.fmx 才能读写 Position / Size 等 }
    property Align;
    property Anchors;
    property ClipChildren;
    property Cursor;
    property Enabled;
    property Height;
    property HitTest;
    property Locked;
    property Margins;
    property Opacity;
    property Padding;
    property Position;
    property Size;
    property Tag;
    property Visible;
    property Width;
    property OnClick;
    property OnMouseDown;
    property OnMouseUp;
    property OnMouseMove;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnResize;
  end;

  TClawThumb = class(TControl)
  private
    FBox: TVertScrollBox;
  protected
    procedure Paint; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Box: TVertScrollBox read FBox write FBox;
    { TControl 本身不发布这些属性；自绘控件必须自己发布，.fmx 才能读写 Position / Size 等 }
    property Align;
    property Anchors;
    property ClipChildren;
    property Cursor;
    property Enabled;
    property Height;
    property HitTest;
    property Locked;
    property Margins;
    property Opacity;
    property Padding;
    property Position;
    property Size;
    property Tag;
    property Visible;
    property Width;
    property OnClick;
    property OnMouseDown;
    property OnMouseUp;
    property OnMouseMove;
    property OnMouseEnter;
    property OnMouseLeave;
    property OnResize;
  end;

  TMvHitKind = (hkCopyCode, hkCopyMsg, hkRetry, hkLink);
  TMvHit = record
    R: TRectF;
    Kind: TMvHitKind;
    S: string;
  end;

  TMvKind = (mkFlow, mkDisc, mkNumber, mkQuoteBg, mkCode, mkHr, mkCell, mkBubble, mkLabel, mkError, mkStopped,
    mkThinking, mkActions);

  TMvItem = class
  public
    Kind: TMvKind;
    R: TRectF;
    Flow: TFlowText;
    S: string;
    N: Integer;
    B: Boolean;
    destructor Destroy; override;
  end;

  TStrEvent = reference to procedure(const S: string);

  TClawMsgView = class(TControl)
  private
    FMsg: TClawMessage;
    FItems: TObjectList<TMvItem>;
    FHits: TList<TMvHit>;
    FHoverHit: Integer;
    FLast: Boolean;
    FBusy: Boolean;
    FWidth: Single;
    FOnCopy, FOnCopyCode: TStrEvent;
    FOnRetry: TNotifyEvent;
    procedure LayoutUser(W: Single);
    procedure LayoutAssistant(W: Single);
    function NewFlow(ASize, ALineH: Single; ACol: TAlphaColor): TFlowText;
    procedure Add(AKind: TMvKind; const R: TRectF; AFlow: TFlowText = nil; const S: string = ''; N: Integer = 0);
    function HitAt(X, Y: Single): Integer;
    function LinkAt(X, Y: Single): string;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure DoMouseLeave; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Bind(AMsg: TClawMessage; ALast, ABusy: Boolean);
    procedure Relayout(AWidth: Single);
    property Msg: TClawMessage read FMsg;
    property OnCopy: TStrEvent read FOnCopy write FOnCopy;
    property OnCopyCode: TStrEvent read FOnCopyCode write FOnCopyCode;
    property OnRetry: TNotifyEvent read FOnRetry write FOnRetry;
  end;

const
  ASSIST_INSET = 16;   // 助手回复与左侧的边距（与输入框内文字左缘对齐）

implementation

{$IF (defined(MACOS) and not defined(IOS)) or defined(LINUX)}
uses
  Posix.Stdlib;
{$ENDIF}

{$IFDEF MSWINDOWS}
uses
  Winapi.Windows, Winapi.ShellAPI;
{$ENDIF}

{ ---------- 绘制辅助 ---------- }

procedure RoundPath(P: TPathData; const R: TRectF; ATL, ATR, ABR, ABL: Single);
begin
  P.MoveTo(PointF(R.Left + ATL, R.Top));
  P.LineTo(PointF(R.Right - ATR, R.Top));
  P.CurveTo(PointF(R.Right - ATR + ATR * KAPPA, R.Top), PointF(R.Right, R.Top + ATR - ATR * KAPPA), PointF(R.Right, R.Top + ATR));
  P.LineTo(PointF(R.Right, R.Bottom - ABR));
  P.CurveTo(PointF(R.Right, R.Bottom - ABR + ABR * KAPPA), PointF(R.Right - ABR + ABR * KAPPA, R.Bottom), PointF(R.Right - ABR, R.Bottom));
  P.LineTo(PointF(R.Left + ABL, R.Bottom));
  P.CurveTo(PointF(R.Left + ABL - ABL * KAPPA, R.Bottom), PointF(R.Left, R.Bottom - ABL + ABL * KAPPA), PointF(R.Left, R.Bottom - ABL));
  P.LineTo(PointF(R.Left, R.Top + ATL));
  P.CurveTo(PointF(R.Left, R.Top + ATL - ATL * KAPPA), PointF(R.Left + ATL - ATL * KAPPA, R.Top), PointF(R.Left + ATL, R.Top));
  P.ClosePath;
end;

procedure FillRR(C: TCanvas; const R: TRectF; ARad: Single; ACol: TAlphaColor; AOp: Single);
begin
  C.Fill.Kind := TBrushKind.Solid;
  C.Fill.Color := ACol;
  C.FillRect(R, ARad, ARad, AllCorners, AOp);
end;

procedure StrokeRR(C: TCanvas; const R: TRectF; ARad: Single; ACol: TAlphaColor; ATh: Single);
var
  q: TRectF;
begin
  C.Stroke.Kind := TBrushKind.Solid;
  C.Stroke.Color := ACol;
  C.Stroke.Thickness := ATh;
  C.Stroke.Dash := TStrokeDash.Solid;
  q := RectF(R.Left + ATh / 2, R.Top + ATh / 2, R.Right - ATh / 2, R.Bottom - ATh / 2);
  C.DrawRect(q, Max(0, ARad - ATh / 2), Max(0, ARad - ATh / 2), AllCorners, 1);
end;

procedure FillDot(C: TCanvas; ACx, ACy, ARad: Single; ACol: TAlphaColor; AOp: Single);
begin
  C.Fill.Kind := TBrushKind.Solid;
  C.Fill.Color := ACol;
  C.FillEllipse(RectF(ACx - ARad, ACy - ARad, ACx + ARad, ACy + ARad), AOp);
end;

procedure SoftShadow(C: TCanvas; const R: TRectF; ARad, ABlur, ADy: Single; ACol: TAlphaColor);
const
  N = 8;
var
  i: Integer;
  e, a: Single;
  q: TRectF;
begin
  a := TAlphaColorRec(ACol).A / 255;
  for i := N downto 1 do
  begin
    e := ABlur * i / N;
    q := RectF(R.Left - e, R.Top - e + ADy, R.Right + e, R.Bottom + e + ADy);
    FillRR(C, q, ARad + e, ACol or $FF000000, a * 0.9 / N * (1 - (i - 1) / N) * 1.6);
  end;
end;

procedure HLine(C: TCanvas; X1, X2, Y: Single; ACol: TAlphaColor; ATh: Single);
begin
  C.Stroke.Kind := TBrushKind.Solid;
  C.Stroke.Color := ACol;
  C.Stroke.Thickness := ATh;
  C.Stroke.Dash := TStrokeDash.Solid;
  C.DrawLine(PointF(X1, Y), PointF(X2, Y), 1);
end;

procedure CopyToClipboard(const S: string);
var
  svc: IFMXClipboardService;
begin
  if TPlatformServices.Current.SupportsPlatformService(IFMXClipboardService, svc) then
    svc.SetClipboard(S);
end;

{$IF (defined(MACOS) and not defined(IOS)) or defined(LINUX)}
// macOS 用 open、Linux 用 xdg-open 命令打开链接；只放行 URL 常见字符，避免命令注入
procedure SafeOpenPosix(const U: string);
var
  i: Integer;
  cmd: AnsiString;
begin
  for i := 1 to Length(U) do
    if not CharInSet(U[i], ['A'..'Z', 'a'..'z', '0'..'9', ':', '/', '.', '-', '_', '~', '?', '=', '&', '%', '#', '+', '@', ',', ';']) then
      Exit;
{$IFDEF LINUX}
  cmd := AnsiString('xdg-open "' + U + '" >/dev/null 2>&1 &');
{$ELSE}
  cmd := AnsiString('open "' + U + '" >/dev/null 2>&1 &');
{$ENDIF}
  _system(PAnsiChar(cmd));
end;
{$ENDIF}

procedure OpenUrl(const U: string);
begin
{$IFDEF MSWINDOWS}
  if SameText(Copy(U, 1, 7), 'http://') or SameText(Copy(U, 1, 8), 'https://') then
    ShellExecute(0, 'open', PChar(U), nil, nil, SW_SHOWNORMAL);
{$ENDIF}
{$IF (defined(MACOS) and not defined(IOS)) or defined(LINUX)}
  if SameText(Copy(U, 1, 7), 'http://') or SameText(Copy(U, 1, 8), 'https://') then
    SafeOpenPosix(U);
{$ENDIF}
end;

function PickC(ACond: Boolean; A, B: TAlphaColor): TAlphaColor;
begin
  if ACond then Result := A else Result := B;
end;

{ ---------- 文本框右键菜单 ---------- }

const
  CTX_W = 176;
  CTX_PAD = 6;
  CTX_ITEM = 30;
  CTX_SEP = 9;
  CTX_LABELS: array[0..3] of string = ('剪切', '复制', '粘贴', '全选');
  CTX_KEYS: array[0..3] of string = ('Ctrl+X', 'Ctrl+C', 'Ctrl+V', 'Ctrl+A');

function ClipboardHasText: Boolean;
var
  svc: IFMXClipboardService;
  v: TValue;
begin
  Result := False;
  if TPlatformServices.Current.SupportsPlatformService(IFMXClipboardService, svc) then
  begin
    v := svc.GetClipboard;
    Result := (not v.IsEmpty) and v.IsType<string> and (v.AsString <> '');
  end;
end;

function CtlSelLength(C: TControl): Integer;
begin
  if C is TMemo then Result := TMemo(C).SelLength
  else if C is TEdit then Result := TEdit(C).SelLength
  else Result := 0;
end;

function CtlReadOnly(C: TControl): Boolean;
begin
  if C is TMemo then Result := TMemo(C).ReadOnly
  else if C is TEdit then Result := TEdit(C).ReadOnly
  else Result := True;
end;

function CtlPassword(C: TControl): Boolean;
begin
  Result := (C is TEdit) and TEdit(C).Password;
end;

function CtlHasText(C: TControl): Boolean;
begin
  if C is TMemo then Result := TMemo(C).Text <> ''
  else if C is TEdit then Result := TEdit(C).Text <> ''
  else Result := False;
end;

{ 设计期占位：自绘控件在 IDE 里没有 OnDraw 可调用，画出虚线框和名字，让它在设计器里看得见、点得中 }
procedure DrawDesignHint(C: TCanvas; const R: TRectF; const AName, AClass: string);
var
  rr: TRectF;
begin
  rr := RectF(R.Left + 0.5, R.Top + 0.5, R.Right - 0.5, R.Bottom - 0.5);
  C.Fill.Kind := TBrushKind.Solid;
  C.Fill.Color := $14BF7359;
  C.FillRect(rr, 0, 0, [], 1);
  C.Stroke.Kind := TBrushKind.Solid;
  C.Stroke.Color := $A0BF7359;
  C.Stroke.Thickness := 1;
  C.Stroke.Dash := TStrokeDash.Dash;
  C.DrawRect(rr, 0, 0, [], 1);
  C.Stroke.Dash := TStrokeDash.Solid;
  if (R.Width >= 60) and (R.Height >= 18) then
  begin
    C.Fill.Color := $FF8A5440;
    C.Font.Size := 11;
    C.FillText(RectF(R.Left + 6, R.Top + 2, R.Right - 4, R.Bottom - 2), AName + ' : ' + AClass, False, 1, [],
      TTextAlign.Leading, TTextAlign.Leading);
  end;
end;

{ macOS 上 TMemo 的 Lines 为空时（Text := '' 之后），点击 / 取光标会访问 Lines[0] 而抛
  “List index out of bounds (0). TMemoLines is empty”。始终保证至少有一个空行。 }
procedure EnsureMemoLine(M: TMemo);
begin
  if M = nil then Exit;
  try
    if M.Lines.Count = 0 then M.Lines.Add('');
  except
  end;
end;

{ TClawEditMenuHook }

constructor TClawEditMenuHook.Create(AControl: TControl; ARequest: TEditMenuRequest);
begin
  inherited Create(AControl);
  FCtl := AControl;
  FOnRequest := ARequest;
  FLast := 0;
  // 一个没有菜单项的 TPopupMenu：顶掉 FMX 自带的英文菜单，只借它的 OnPopup 当触发器
  FMenu := TPopupMenu.Create(Self);
  FMenu.OnPopup := DoPopup;
  if FCtl is TMemo then
  begin
    TMemo(FCtl).PopupMenu := FMenu;
    TMemo(FCtl).OnMouseDown := DoMouseDown;
  end
  else if FCtl is TEdit then
  begin
    TEdit(FCtl).PopupMenu := FMenu;
    TEdit(FCtl).OnMouseDown := DoMouseDown;
  end;
end;

procedure TClawEditMenuHook.Fire(const AFormPt: TPointF);
begin
  if not Assigned(FOnRequest) then Exit;
  // 右键会同时触发 MouseDown 和 OnPopup 两条路径，400ms 内只响应一次
  if (FLast <> 0) and (MilliSecondsBetween(Now, FLast) < 400) then Exit;
  FLast := Now;
  FOnRequest(FCtl, AFormPt);
end;

procedure TClawEditMenuHook.DoMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  if FCtl is TMemo then EnsureMemoLine(TMemo(FCtl));
  if Button = TMouseButton.mbRight then
    Fire(FCtl.LocalToAbsolute(PointF(X, Y)));
end;

procedure TClawEditMenuHook.DoPopup(Sender: TObject);
var
  f: TCommonCustomForm;
begin
  if (FCtl.Root <> nil) and (FCtl.Root.GetObject is TCommonCustomForm) then
  begin
    f := TCommonCustomForm(FCtl.Root.GetObject);
    Fire(f.ScreenToClient(Screen.MousePos));
  end;
end;

{ TClawCtxMenu }

constructor TClawCtxMenu.Create(AOwner: TComponent);
begin
  inherited;
  HitTest := True;
  CanFocus := False;
  Visible := False;
  FHot := -1;
end;

function TClawCtxMenu.MenuRect: TRectF;
begin
  Result := RectF(FPt.X, FPt.Y, FPt.X + CTX_W, FPt.Y + CTX_PAD * 2 + CTX_ITEM * 4 + CTX_SEP);
end;

function TClawCtxMenu.ItemRect(I: Integer): TRectF;
var
  y: Single;
begin
  y := FPt.Y + CTX_PAD + I * CTX_ITEM;
  if I >= 3 then y := y + CTX_SEP;
  Result := RectF(FPt.X + CTX_PAD, y, FPt.X + CTX_W - CTX_PAD, y + CTX_ITEM);
end;

function TClawCtxMenu.ItemAt(X, Y: Single): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to 3 do
    if ItemRect(i).Contains(PointF(X, Y)) then Exit(i);
end;

procedure TClawCtxMenu.ShowAt(ATarget: TControl; const AFormPt: TPointF);
var
  w, h, x, y: Single;
  ro, pw, sel: Boolean;
begin
  if (ATarget = nil) or (Parent = nil) then Exit;
  FTarget := ATarget;
  if Owner is TCommonCustomForm then
    SetBounds(0, 0, TCommonCustomForm(Owner).ClientWidth, TCommonCustomForm(Owner).ClientHeight);
  ro := CtlReadOnly(ATarget);
  pw := CtlPassword(ATarget);
  sel := CtlSelLength(ATarget) > 0;
  FOn[0] := sel and (not ro) and (not pw);
  FOn[1] := sel and (not pw);
  FOn[2] := (not ro) and ClipboardHasText;
  FOn[3] := CtlHasText(ATarget);
  w := CTX_W;
  h := CTX_PAD * 2 + CTX_ITEM * 4 + CTX_SEP;
  x := AFormPt.X;
  y := AFormPt.Y;
  if x + w > Width - 8 then x := Max(8, x - w);
  if y + h > Height - 8 then y := Max(8, y - h);
  FPt := PointF(x, y);
  FHot := -1;
  Visible := True;
  BringToFront;
  Repaint;
end;

procedure TClawCtxMenu.Dismiss;
begin
  if Visible then
  begin
    Visible := False;
    FHot := -1;
  end;
end;

procedure TClawCtxMenu.Exec(ACmd: Integer);
var
  m: TMemo;
  e: TEdit;
begin
  if FTarget = nil then Exit;
  // 菜单盖在窗体上，焦点可能不在文本框里，先还给它再执行
  if FTarget.CanFocus and (not FTarget.IsFocused) then FTarget.SetFocus;
  if FTarget is TMemo then
  begin
    m := TMemo(FTarget);
    case ACmd of
      0: m.CutToClipboard;
      1: m.CopyToClipboard;
      2: m.PasteFromClipboard;
      3: m.SelectAll;
    end;
  end
  else if FTarget is TEdit then
  begin
    e := TEdit(FTarget);
    case ACmd of
      0: e.CutToClipboard;
      1: e.CopyToClipboard;
      2: e.PasteFromClipboard;
      3: e.SelectAll;
    end;
  end;
end;

procedure TClawCtxMenu.Paint;
var
  c: TCanvas;
  m, r: TRectF;
  i: Integer;
  op: Single;
  col: TAlphaColor;
begin
  c := Canvas;
  m := MenuRect;
  SoftShadow(c, m, 10, 22, 6, WithAlpha(Pal.Text, 0.16));
  FillRR(c, m, 10, Pal.Surface);
  StrokeRR(c, m, 10, Pal.LineStrong);
  r := ItemRect(2);
  HLine(c, m.Left + 10, m.Right - 10, r.Bottom + CTX_SEP / 2, Pal.Line);
  for i := 0 to 3 do
  begin
    r := ItemRect(i);
    if FOn[i] then op := 1 else op := 0.45;
    if FOn[i] and (i = FHot) then FillRR(c, r, 6, Pal.SurfaceHover);
    col := Pal.Text;
    DrawStr(c, CTX_LABELS[i], RectF(r.Left + 10, r.Top, r.Right - 70, r.Bottom), FontBody, 11, col, False,
      TTextAlign.Leading, TTextAlign.Center, op);
    DrawStr(c, CTX_KEYS[i], RectF(r.Right - 74, r.Top, r.Right - 10, r.Bottom), FontBody, 9, Pal.Muted, False,
      TTextAlign.Trailing, TTextAlign.Center, op);
  end;
end;

procedure TClawCtxMenu.MouseMove(Shift: TShiftState; X, Y: Single);
var
  i: Integer;
begin
  inherited;
  i := ItemAt(X, Y);
  if (i >= 0) and (not FOn[i]) then i := -1;
  if i <> FHot then
  begin
    FHot := i;
    Repaint;
  end;
  if i >= 0 then Cursor := crHandPoint else Cursor := crDefault;
end;

procedure TClawCtxMenu.DoMouseLeave;
begin
  inherited;
  if FHot <> -1 then
  begin
    FHot := -1;
    Repaint;
  end;
end;

procedure TClawCtxMenu.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  i: Integer;
begin
  inherited;
  i := ItemAt(X, Y);
  Dismiss;
  if (Button = TMouseButton.mbLeft) and (i >= 0) and FOn[i] then Exec(i);
end;


function Breathe(APeriodMs, ADelayMs: Single): Single;
var
  t: Double;
begin
  t := Frac((AnimMs - ADelayMs) / APeriodMs);
  if t < 0 then t := t + 1;
  // opacity: .35 -> 1 -> .35
  Result := 0.35 + 0.65 * (0.5 - 0.5 * Cos(2 * Pi * t));
end;

{ ---------- TClawBox ---------- }

constructor TClawBox.Create(AOwner: TComponent);
begin
  inherited;
  HitTest := True;
  AutoCapture := True;
  CanFocus := False;
end;

procedure TClawBox.SetDisabled(const Value: Boolean);
begin
  FDisabled := Value;
  if Value then Cursor := crDefault else if Assigned(FOnAction) then Cursor := crHandPoint;
  Repaint;
end;

procedure TClawBox.Paint;
begin
  if csDesigning in ComponentState then
  begin
    DrawDesignHint(Canvas, LocalRect, Name, 'TClawBox');
    Exit;
  end;
  if Assigned(FOnDraw) then FOnDraw(Canvas, LocalRect, FHover and not FDisabled, FDown and not FDisabled);
end;

procedure TClawBox.DoMouseEnter;
begin
  inherited;
  FHover := True;
  if Assigned(FOnAction) and not FDisabled then Cursor := crHandPoint;
  Repaint;
end;

procedure TClawBox.DoMouseLeave;
begin
  inherited;
  FHover := False;
  FDown := False;
  Repaint;
end;

procedure TClawBox.MouseMove(Shift: TShiftState; X, Y: Single);
begin
  inherited;
  FMouseX := X;
  FMouseY := Y;
  if FTrack then Repaint;
end;

procedure TClawBox.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited;
  FMouseX := X;
  FMouseY := Y;
  if Button = TMouseButton.mbLeft then
  begin
    FDown := True;
    Repaint;
  end;
end;

procedure TClawBox.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  fire: Boolean;
begin
  inherited;
  FMouseX := X;
  FMouseY := Y;
  fire := FDown and (Button = TMouseButton.mbLeft) and (X >= 0) and (Y >= 0) and (X <= Width) and (Y <= Height);
  FDown := False;
  Repaint;
  if fire and (not FDisabled) and Assigned(FOnAction) then FOnAction(Self);
end;

{ ---------- TClawThumb：覆盖式 5px 细滚动条（仅显示） ---------- }

constructor TClawThumb.Create(AOwner: TComponent);
begin
  inherited;
  HitTest := False;
end;

procedure TClawThumb.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FBox) then FBox := nil;
end;

procedure TClawThumb.Paint;
var
  viewH, contentH, th, y, maxPos: Single;
begin
  if csDesigning in ComponentState then
  begin
    DrawDesignHint(Canvas, LocalRect, Name, 'TClawThumb');
    Exit;
  end;
  if FBox = nil then Exit;
  viewH := Height;
  contentH := FBox.ContentBounds.Height;
  if contentH <= viewH + 1 then Exit;
  th := Max(30, viewH * viewH / contentH);
  maxPos := contentH - viewH;
  y := (FBox.ViewportPosition.Y / maxPos) * (viewH - th);
  y := Max(0, Min(viewH - th, y));
  FillRR(Canvas, RectF(Width - 5 - 1, y, Width - 1, y + th), 2.5, Pal.LineStrong);
end;

{ ---------- TMvItem ---------- }

destructor TMvItem.Destroy;
begin
  Flow.Free;
  inherited;
end;

{ ---------- TClawMsgView ---------- }

constructor TClawMsgView.Create(AOwner: TComponent);
begin
  inherited;
  FItems := TObjectList<TMvItem>.Create(True);
  FHits := TList<TMvHit>.Create;
  FHoverHit := -1;
  HitTest := True;
  // 位置由 RestackChat 手动排布。不能用 Align=Top：FMX 对齐时按 Position.Y 排序，
  // 重建（如切换主题）时新建的视图 Y 都是 0，顺序会被打乱。
  Align := TAlignLayout.None;
end;

destructor TClawMsgView.Destroy;
begin
  FItems.Free;
  FHits.Free;
  inherited;
end;

procedure TClawMsgView.Bind(AMsg: TClawMessage; ALast, ABusy: Boolean);
begin
  FMsg := AMsg;
  FLast := ALast;
  FBusy := ABusy;
  if FWidth > 0 then Relayout(FWidth);
end;

function TClawMsgView.NewFlow(ASize, ALineH: Single; ACol: TAlphaColor): TFlowText;
begin
  Result := TFlowText.Create;
  Result.FontSize := ASize;
  Result.LineHeight := ALineH;
  Result.Color := ACol;
  Result.Family := FontBody;
end;

procedure TClawMsgView.Add(AKind: TMvKind; const R: TRectF; AFlow: TFlowText; const S: string; N: Integer);
var
  it: TMvItem;
begin
  it := TMvItem.Create;
  it.Kind := AKind;
  it.R := R;
  it.Flow := AFlow;
  it.S := S;
  it.N := N;
  FItems.Add(it);
end;

procedure TClawMsgView.Relayout(AWidth: Single);
begin
  if FMsg = nil then Exit;
  FWidth := AWidth;
  FItems.Clear;
  FHits.Clear;
  if FMsg.IsUser then LayoutUser(AWidth) else LayoutAssistant(AWidth);
  Repaint;
end;

procedure TClawMsgView.LayoutUser(W: Single);
var
  f: TFlowText;
  bw, bh, y, maxW: Single;
  a: TAttachment;
  tw: Single;
  bubble: TRectF;
begin
  maxW := W * 0.88 - 36;
  y := 13;
  bw := 0;
  if FMsg.Content <> '' then
  begin
    f := NewFlow(13, 23.4, Pal.Text);
    f.Build(PlainRuns(FMsg.Content), maxW);
    bw := Max(bw, f.MaxLineWidth);
    y := y + f.Height;
  end
  else
    f := nil;
  for a in FMsg.Attachments do
  begin
    tw := MeasureStr(a.Name, FontBody, 11) + 20;
    bw := Max(bw, Min(tw, maxW));
    y := y + 7 + 16.5;
  end;
  bh := y + 13;
  bubble := RectF(W - (bw + 36), 0, W, bh);
  Add(mkBubble, bubble);
  if f <> nil then
  begin
    Add(mkFlow, RectF(bubble.Left + 18, bubble.Top + 13, bubble.Right - 18, bubble.Top + 13 + f.Height), f);
    y := 13 + f.Height;
  end
  else
    y := 13;
  for a in FMsg.Attachments do
  begin
    Add(mkLabel, RectF(bubble.Left + 18, bubble.Top + y + 7, bubble.Right - 18, bubble.Top + y + 23.5), nil, a.Name, 1);
    y := y + 23.5;
  end;
  Height := bh + 28;
end;

procedure TClawMsgView.LayoutAssistant(W: Single);
var
  blocks: TObjectList<TMdBlock>;
  b: TMdBlock;
  y, prevMB, mt, mb: Single;
  first: Boolean;
  f: TFlowText;
  i, k, ci, ri, r, c, cols: Integer;
  fs, lh: Single;
  it: TListItemRec;
  indent: Single;
  cr: TRectF;
  codeFlow: TFlowText;
  colW, rowH, cellH, x0: Single;
  h: TMvHit;
  nm: string;
  rowsH: TArray<Single>;
  flows: TArray<TArray<TFlowText>>;
  qh, qy: Single;
  qf: TArray<TFlowText>;
  tagW: Single;
  mi: TMvItem;
  hx: Integer;
  hh: TMvHit;
begin
  // 左侧留出边距：先按缩小后的宽度排版，结束时整体右移
  W := W - ASSIST_INSET;
  // 标签行
  Add(mkLabel, RectF(0, 0, W, 25), nil, 'Claw', 0);
  y := 25 + 15;
  prevMB := 0;
  first := True;
  blocks := ParseMarkdown(FMsg.Content);
  try
    for b in blocks do
    begin
      case b.Kind of
        bkPara: begin mt := 12; mb := 12; end;
        bkHeading: begin mt := 23; mb := 10; end;
        bkList: begin mt := 12; mb := 12; end;
        bkQuote: begin mt := 18; mb := 18; end;
        bkCode: begin mt := 17; mb := 17; end;
        bkHr: begin mt := 24; mb := 24; end;
      else
        begin mt := 16; mb := 16; end;
      end;
      if not first then y := y + Max(prevMB, mt);
      first := False;
      prevMB := mb;
      case b.Kind of
        bkPara:
          begin
            f := NewFlow(13, 24.7, Pal.Text);
            f.Build(b.Runs, W);
            Add(mkFlow, RectF(0, y, W, y + f.Height), f);
            y := y + f.Height;
          end;
        bkHeading:
          begin
            case b.Level of
              1: fs := 23;
              2: fs := 18;
            else
              fs := 15;
            end;
            f := NewFlow(fs, fs * 1.6, Pal.Text);
            f.Bold := True;
            f.Build(b.Runs, W);
            Add(mkFlow, RectF(0, y, W, y + f.Height), f);
            y := y + f.Height;
          end;
        bkList:
          begin
            for i := 0 to High(b.Items) do
            begin
              it := b.Items[i];
              indent := 26 + it.Level * 23;
              f := NewFlow(13, 24.7, Pal.Text);
              f.Build(it.Runs, W - indent);
              if i > 0 then y := y + 4;
              Add(mkFlow, RectF(indent, y, W, y + f.Height), f);
              if it.Number = 0 then
                Add(mkDisc, RectF(indent - 12, y, indent - 4, y + 24.7), nil, '', it.Level)
              else
                Add(mkNumber, RectF(indent - 40, y, indent - 3, y + 24.7), nil, IntToStr(it.Number) + '.');
              y := y + f.Height;
            end;
          end;
        bkQuote:
          begin
            SetLength(qf, Length(b.Paras));
            qh := 2 + 12;
            for i := 0 to High(b.Paras) do
            begin
              qf[i] := NewFlow(12, 22.8, Pal.TextSecondary);
              qf[i].Build(b.Paras[i], W - 17 - 15);
              qh := qh + qf[i].Height;
              if i < High(b.Paras) then qh := qh + 12;
            end;
            qh := qh + 12 + 2;
            Add(mkQuoteBg, RectF(0, y, W, y + qh));
            qy := y + 14;
            for i := 0 to High(b.Paras) do
            begin
              Add(mkFlow, RectF(17, qy, W - 15, qy + qf[i].Height), qf[i]);
              qy := qy + qf[i].Height + 12;
            end;
            y := y + qh;
          end;
        bkCode:
          begin
            codeFlow := TFlowText.Create;
            codeFlow.Family := FontMono;
            codeFlow.FontSize := 12;
            codeFlow.LineHeight := 21.6;
            codeFlow.Color := CODE_FG;
            codeFlow.Pre := True;
            codeFlow.Build(PlainRuns(b.Code), W - 34);
            cr := RectF(0, y, W, y + 33 + 34 + codeFlow.Height);
            Add(mkCode, cr, codeFlow, b.Code);
            h.R := RectF(W - 110, y, W, y + 33);
            h.Kind := hkCopyCode;
            h.S := b.Code;
            FHits.Add(h);
            y := cr.Bottom;
          end;
        bkHr:
          begin
            Add(mkHr, RectF(0, y, W, y + 1));
            y := y + 1;
          end;
        bkTable:
          begin
            cols := 0;
            for r := 0 to High(b.Rows) do cols := Max(cols, Length(b.Rows[r]));
            if cols = 0 then cols := 1;
            colW := W / cols;
            SetLength(flows, Length(b.Rows));
            SetLength(rowsH, Length(b.Rows));
            for r := 0 to High(b.Rows) do
            begin
              SetLength(flows[r], cols);
              rowH := 0;
              for c := 0 to cols - 1 do
              begin
                f := NewFlow(13, 24.7, Pal.Text);
                f.Bold := (r = 0);
                if c < Length(b.Rows[r]) then f.Build(b.Rows[r][c], colW - 25)
                else f.Build(PlainRuns(''), colW - 25);
                flows[r][c] := f;
                rowH := Max(rowH, f.Height + 17);
              end;
              rowsH[r] := rowH;
            end;
            for r := 0 to High(b.Rows) do
            begin
              for c := 0 to cols - 1 do
              begin
                cr := RectF(c * colW, y, (c + 1) * colW, y + rowsH[r]);
                Add(mkCell, cr, flows[r][c], '', 0);
              end;
              y := y + rowsH[r] - 1;
            end;
            y := y + 1;
          end;
      end;
    end;
  finally
    blocks.Free;
  end;
  if (FMsg.Content = '') and (FMsg.Status = msStreaming) then
  begin
    y := y + 7;
    Add(mkThinking, RectF(0, y, 40, y + 5));
    y := y + 5 + 7;
  end;
  // 错误 / 已停止
  if FMsg.ErrorText <> '' then
  begin
    f := NewFlow(12, 18, Pal.Danger);
    f.Build(PlainRuns(FMsg.ErrorText), W - 26 - 22);
    y := y + 13;
    Add(mkError, RectF(0, y, W, y + f.Height + 22), f, FMsg.ErrorText);
    y := y + f.Height + 22;
  end;
  if FMsg.Status = msStopped then
  begin
    y := y + 10;
    Add(mkStopped, RectF(0, y, W, y + 15));
    y := y + 15 + 10;
  end;
  // 操作按钮
  if FMsg.Status <> msStreaming then
  begin
    y := y + Max(prevMB, 10);
    Add(mkActions, RectF(0, y, 60, y + 28));
    if FMsg.Content <> '' then
    begin
      h.R := RectF(0, y, 28, y + 28);
      h.Kind := hkCopyMsg;
      h.S := '';
      FHits.Add(h);
    end;
    if FLast then
    begin
      h.R := RectF(30, y, 58, y + 28);
      h.Kind := hkRetry;
      h.S := '';
      FHits.Add(h);
    end;
    y := y + 28;
  end;
  // 整体右移 ASSIST_INSET（排版项与点击区域一起移动）
  for mi in FItems do
    mi.R := RectF(mi.R.Left + ASSIST_INSET, mi.R.Top, mi.R.Right + ASSIST_INSET, mi.R.Bottom);
  for hx := 0 to FHits.Count - 1 do
  begin
    hh := FHits[hx];
    hh.R := RectF(hh.R.Left + ASSIST_INSET, hh.R.Top, hh.R.Right + ASSIST_INSET, hh.R.Bottom);
    FHits[hx] := hh;
  end;
  Height := y + 28;
end;

procedure TClawMsgView.Paint;
var
  it: TMvItem;
  c: TCanvas;
  p: TPathData;
  i: Integer;
  r: TRectF;
  op: Single;
  tagW, nameW, x: Single;
  hit: TMvHit;
begin
  c := Canvas;
  if FMsg = nil then Exit;
  for it in FItems do
  begin
    r := it.R;
    case it.Kind of
      mkBubble:
        begin
          p := TPathData.Create;
          try
            RoundPath(p, r, 18, 18, 5, 18);
            c.Fill.Kind := TBrushKind.Solid;
            c.Fill.Color := Pal.SurfaceHover;
            c.FillPath(p, 1);
          finally
            p.Free;
          end;
        end;
      mkFlow:
        it.Flow.Paint(c, r.Left, r.Top);
      mkDisc:
        FillDot(c, r.Right - 3, r.Top + 12.4, 2.5, Pal.Text);
      mkNumber:
        DrawStr(c, it.S, r, FontBody, 13, Pal.Text, False, TTextAlign.Trailing, TTextAlign.Center);
      mkQuoteBg:
        begin
          FillRR(c, r, 6, WithAlpha(Pal.AccentSoft, 0.34));
          c.Fill.Color := Pal.Accent;
          c.FillRect(RectF(r.Left, r.Top, r.Left + 2, r.Bottom), 0, 0, [], 1);
        end;
      mkHr:
        HLine(c, r.Left, r.Right, r.Top + 0.5, Pal.Line);
      mkCell:
        begin
          c.Stroke.Kind := TBrushKind.Solid;
          c.Stroke.Color := Pal.Line;
          c.Stroke.Thickness := 1;
          c.DrawRect(RectF(r.Left + 0.5, r.Top + 0.5, r.Right - 0.5, r.Bottom - 0.5), 0, 0, [], 1);
          it.Flow.Paint(c, r.Left + 12, r.Top + 8.5);
        end;
      mkCode:
        begin
          FillRR(c, r, 10, CODE_BG);
          if not Pal.IsDark then StrokeRR(c, r, 10, Pal.Line);
          HLine(c, r.Left, r.Right, r.Top + 32.5, CODE_LINE);
          ClawIcons.DrawIcon(c, icCode, RectF(r.Left + 14, r.Top + 10, r.Left + 27, r.Top + 23), CODE_HEAD);
          DrawSpaced(c, 'CODE', r.Left + 33, r.Top, 33, FontBody, 9, 1, CODE_HEAD);
          ClawIcons.DrawIcon(c, icCopy, RectF(r.Right - 14 - 13 - 6 - MeasureStr('复制代码', FontBody, 10), r.Top + 10,
            r.Right - 14 - 6 - MeasureStr('复制代码', FontBody, 10), r.Top + 23), CODE_HEAD);
          DrawStr(c, '复制代码', RectF(r.Right - 14 - 70, r.Top, r.Right - 14, r.Top + 33), FontBody, 10, CODE_HEAD, False,
            TTextAlign.Trailing, TTextAlign.Center);
          it.Flow.Paint(c, r.Left + 17, r.Top + 33 + 17);
        end;
      mkLabel:
        if FMsg.IsUser then
        begin
          ClawIcons.DrawIcon(c, icFileText, RectF(r.Left, r.Top + 1, r.Left + 14, r.Top + 15), Pal.TextSecondary);
          DrawStr(c, it.S, RectF(r.Left + 20, r.Top, r.Right, r.Bottom), FontBody, 11, Pal.TextSecondary);
        end
        else
        begin
          ClawIcons.DrawIcon(c, icClaw, RectF(r.Left, r.Top, r.Left + 25, r.Top + 25), Pal.Accent);
          nameW := MeasureStr('Claw', 'Georgia', 16);
          DrawStr(c, 'Claw', RectF(r.Left + 32, r.Top, r.Left + 32 + nameW + 4, r.Top + 25), 'Georgia', 16, Pal.Text);
          x := r.Left + 32 + nameW + 7;
          if FMsg.Demo then
          begin
            tagW := MeasureStr('演示', FontBody, 9) + 12;
            StrokeRR(c, RectF(x, r.Top + 5, x + tagW, r.Top + 20), 4, Pal.Line);
            DrawStr(c, '演示', RectF(x, r.Top + 5, x + tagW, r.Top + 20), FontBody, 9, Pal.Muted, False,
              TTextAlign.Center, TTextAlign.Center);
          end;
          if FMsg.Status = msStreaming then
          begin
            DrawStr(c, '正在回复', RectF(r.Right - 11 - 60, r.Top, r.Right - 11, r.Bottom), FontBody, 10, Pal.Muted, False,
              TTextAlign.Trailing, TTextAlign.Center);
            FillDot(c, r.Right - 2.5, r.Top + 12.5, 2.5, Pal.Accent, Breathe(2400, 0));
          end;
        end;
      mkThinking:
        for i := 0 to 2 do
          FillDot(c, r.Left + 2.5 + i * 10, r.Top + 2.5, 2.5, Pal.Accent, Breathe(1200, i * 150));
      mkError:
        begin
          FillRR(c, r, 8, WithAlpha(Pal.Danger, 0.07));
          ClawIcons.DrawIcon(c, icAlert, RectF(r.Left + 13, r.Top + 11 + 2, r.Left + 28, r.Top + 26), Pal.Danger);
          it.Flow.Paint(c, r.Left + 13 + 15 + 7, r.Top + 11);
        end;
      mkStopped:
        DrawStr(c, '已停止生成', r, FontBody, 10, Pal.Muted);
      mkActions:
        begin
          for i := 0 to FHits.Count - 1 do
          begin
            hit := FHits[i];
            if hit.Kind = hkCopyMsg then
            begin
              if i = FHoverHit then FillRR(c, hit.R, 8, Pal.SurfaceHover);
              ClawIcons.DrawIcon(c, icCopy, RectF(hit.R.Left + 7, hit.R.Top + 7, hit.R.Left + 21, hit.R.Top + 21),
                PickC(i = FHoverHit, Pal.Text, Pal.Muted));
            end
            else if hit.Kind = hkRetry then
            begin
              if FBusy then op := 0.4 else op := 1;
              if (i = FHoverHit) and not FBusy then FillRR(c, hit.R, 8, Pal.SurfaceHover);
              ClawIcons.DrawIcon(c, icRotate, RectF(hit.R.Left + 7, hit.R.Top + 7, hit.R.Left + 21, hit.R.Top + 21),
                PickC((i = FHoverHit) and not FBusy, Pal.Text, Pal.Muted), op);
            end;
          end;
        end;
    end;
  end;
end;

function TClawMsgView.HitAt(X, Y: Single): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := 0 to FHits.Count - 1 do
    if FHits[i].R.Contains(PointF(X, Y)) then Exit(i);
end;

function TClawMsgView.LinkAt(X, Y: Single): string;
var
  it: TMvItem;
begin
  Result := '';
  for it in FItems do
    if (it.Flow <> nil) and (it.Kind = mkFlow) and it.R.Contains(PointF(X, Y)) then
    begin
      Result := it.Flow.UrlAt(X - it.R.Left, Y - it.R.Top);
      if Result <> '' then Exit;
    end;
end;

procedure TClawMsgView.MouseMove(Shift: TShiftState; X, Y: Single);
var
  h: Integer;
begin
  inherited;
  h := HitAt(X, Y);
  if h <> FHoverHit then
  begin
    FHoverHit := h;
    Repaint;
  end;
  if (h >= 0) or (LinkAt(X, Y) <> '') then Cursor := crHandPoint else Cursor := crDefault;
end;

procedure TClawMsgView.DoMouseLeave;
begin
  inherited;
  if FHoverHit <> -1 then
  begin
    FHoverHit := -1;
    Repaint;
  end;
end;

procedure TClawMsgView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  h: Integer;
  u: string;
begin
  inherited;
  if Button <> TMouseButton.mbLeft then Exit;
  h := HitAt(X, Y);
  if h >= 0 then
  begin
    case FHits[h].Kind of
      hkCopyCode: if Assigned(FOnCopyCode) then FOnCopyCode(FHits[h].S);
      hkCopyMsg: if Assigned(FOnCopy) and (FMsg <> nil) then FOnCopy(FMsg.Content);
      hkRetry: if (not FBusy) and Assigned(FOnRetry) then FOnRetry(Self);
    end;
    Exit;
  end;
  u := LinkAt(X, Y);
  if u <> '' then OpenUrl(u);
end;

initialization
  // 让 .fmx 在运行时能按类名还原这些自绘控件（设计期由 ClawReg.pas 注册到控件面板）
  RegisterFmxClasses([TClawBox, TClawThumb, TClawCtxMenu]);

end.

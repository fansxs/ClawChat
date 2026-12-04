unit ClawMain;

{ 主窗体：控件保存在 ClawMain.fmx（设计期可见），这里只放绘制和业务代码，对应原项目 App.tsx + styles.css。
  布局数值取自 styles.css（桌面端 1320x880，标题栏 36px，侧栏 252px，页头 71px，页脚 37px）。 }

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math, System.Math.Vectors,
  System.Generics.Collections, System.Generics.Defaults, System.IOUtils, System.RegularExpressions,
  System.Diagnostics,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Layouts, FMX.StdCtrls, FMX.Edit, FMX.Memo,
  FMX.Memo.Types, FMX.ScrollBox, FMX.Controls.Presentation, FMX.Dialogs,
  ClawTheme, ClawIcons, ClawText, ClawMarkdown, ClawModel, ClawApi, ClawUI, ClawComposer, ClawWin;

type
  TZoneKind = (zkNone, zkBrand, zkCollapse, zkNew, zkSearch, zkAll, zkPinned, zkConv, zkConvStar, zkConvDel,
    zkConnect, zkSettings, zkTheme, zkExpand, zkBadge, zkHdrStar, zkHdrExport, zkSuggest, zkClose, zkProv,
    zkTb, zkSave, zkEye, zkAdv, zkAgent, zkResult, zkKeep, zkDelete, zkWinMin, zkWinMax, zkWinClose);

  TZ = record
    R: TRectF;
    K: TZoneKind;
    I: Integer;
    S: string;
  end;
  TZones = TList<TZ>;

  TWL = record
    Left, CW, Kicker, MarkTop, MarkSz, H1, FS, Desc, Comp, Head, Grid, CardW, CardH, Foot: Single;
    Compact: Boolean;
  end;

  TClawMainForm = class(TForm)
    { 以下控件全部在 ClawMain.fmx 里（设计期可见）；字段名必须与 .fmx 里的控件名一致 }
    TitleBox: TClawBox;            // 标题栏
    SideBox: TClawBox;             // 侧栏
    HeaderBox: TClawBox;           // 页头
    WelcomeBox: TClawBox;          // 欢迎页
    FooterBox: TClawBox;           // 页脚
    VerBox: TClawBox;              // 右下角版本号
    ChatScroll: TVertScrollBox;    // 对话滚动区
    ChatSpacer: TLayout;
    ChatThumb: TClawThumb;         // 覆盖式细滚动条
    ComposerWelcome: TClawComposer;  // 欢迎页输入框
    ComposerChat: TClawComposer;     // 对话页输入框
    JumpBox: TClawBox;             // “回到最新”
    GripLeft: TClawBox;            // 八向缩放手柄（非 Windows 使用）
    GripTop: TClawBox;
    GripRight: TClawBox;
    GripBottom: TClawBox;
    GripTopLeft: TClawBox;
    GripTopRight: TClawBox;
    GripBottomLeft: TClawBox;
    GripBottomRight: TClawBox;
    OverlayBox: TClawBox;          // 弹窗层（设置 / 搜索 / 删除）
    EdUrl: TEdit;
    EdModel: TEdit;
    EdKey: TEdit;
    EdDir: TEdit;
    EdSearch: TEdit;
    MemoSys: TMemo;
    ToastBox: TClawBox;            // 提示条
    CtxMenu: TClawCtxMenu;         // 文本框右键菜单
    ToastTimer: TTimer;
    AnimTimer: TTimer;
    { 事件处理方法：必须在 published 区，.fmx 才能按名字绑定 }
    procedure EditStyle(Sender: TObject);
    procedure BoxMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
    procedure DrawTitle(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure DrawSidebar(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure DrawHeader(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure DrawWelcome(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure DrawFooter(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure DrawVer(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure VerClick(Sender: TObject);
    procedure DrawOverlay(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure DrawToast(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure DrawJump(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure DrawGrip(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
    procedure TitleClick(Sender: TObject);
    procedure SideClick(Sender: TObject);
    procedure HeaderClick(Sender: TObject);
    procedure WelcomeClick(Sender: TObject);
    procedure OverlayClick(Sender: TObject);
    procedure JumpClick(Sender: TObject);
    procedure TitleMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure TitleMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
    procedure TitleMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure GripDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure GripMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
    procedure GripUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure FormResized(Sender: TObject);
    procedure FormKey(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
    procedure FormWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
    procedure FormClosing(Sender: TObject; var Action: TCloseAction);
    procedure FormShown(Sender: TObject);
    procedure TickTimer(Sender: TObject);
    procedure ToastTimerTick(Sender: TObject);
    procedure ScrollChanged(Sender: TObject; const OldViewportPosition, NewViewportPosition: TPointF;
      const ContentSizeChanged: Boolean);
    procedure SearchChanged(Sender: TObject);
    procedure OverlayDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure OverlayUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
  private
    FWs: TClawWorkspace;
    FSw: TStopwatch;
    FGrips: array[0..7] of TClawBox;   // 无边框窗口的八向缩放手柄（非 Windows）：左/上/右/下 + 四角
    FZT, FZS, FZH, FZW, FZO: TZones;
    FViews: TList<TClawMsgView>;
    FCollapsed: Boolean;
    FFilter: Integer;
    FListScroll: Single;
    FStreamer: TChatStreamer;
    FStreamingId: string;
    FStreamMsg: TClawMessage;
    FModal: Integer;            // 0 无 1 设置 2 搜索 3 删除
    FDraft: TClawSettings;
    FDraftKey: string;
    FDraftTb: string;
    FShowKey, FAdv: Boolean;
    FError: string;
    FCardTop, FCardH: Single;
    FModalScroll, FModalMax: Single;   // 设置弹窗的滚动偏移 / 最大偏移
    FSbDrag, FSbSwallow: Boolean;      // 正在拖动滚动条 / 吞掉拖动结束时的点击
    FSbGrab: Single;
    FDeleteId: string;
    FResults: TList<TClawConversation>;
    FToastText: string;
    FLastCompW, FLastCompC: Single;
    FLastAutoSave: Int64;
    FLastTitleDown: Int64;      // 标题栏上一次按下的时间（毫秒），用于手动识别双击
    FLastTitleX, FLastTitleY: Single;
    FTitlePress: Boolean;       // 标题栏左键按下且尚未开始拖动
    FPinned: Boolean;
    FGripStart: TPointF;
    FGripRect: TRectF;          // 按下手柄时窗口的位置和大小（逻辑坐标）
    FGripOn: Boolean;
    FBuilding: Boolean;
    procedure EditMenuRequest(ATarget: TControl; const AFormPt: TPointF);
    function ZoneAt(L: TZones; B: TClawBox): Integer;
    function ActiveConv: TClawConversation;
    function IsDemo: Boolean;
    function ModelText: string;
    function TitlebarIsMac: Boolean;
    function BuildList: TList<TClawConversation>;
    function CalcWelcome: TWL;
    { 绘制 }
    function WalkSettings(C: TCanvas; ADraw, APlace: Boolean; ATop: Single): Single;
    function WalkSearch(C: TCanvas; ADraw, APlace: Boolean; ATop: Single): Single;
    function WalkDelete(C: TCanvas; ADraw: Boolean; ATop: Single): Single;
    { 事件 }
    procedure StopClick(Sender: TObject);
    procedure SettingsClick(Sender: TObject);
    function TitleCaptionHit(X, Y: Single): Boolean;
    procedure FitToWorkArea;
    { 业务 }
    procedure DoLayout;
    procedure DoNewChat;
    procedure DoSend(const AText: string; const AFiles: TArray<TAttachment>);
    procedure Generate(AConv: TClawConversation);
    procedure StopStream;
    procedure DoRetry(Sender: TObject);
    procedure SetBusyAll;
    procedure ToggleTheme;
    procedure SafeSave;
    procedure ApplyThemeAll;
    procedure ConfigureComposers;
    procedure RebuildChat;
    procedure RestackChat(AStick: Boolean);
    procedure UpdateLastView;
    procedure TogglePin(const AId: string);
    procedure SelectConv(const AId: string);
    procedure ExportActive;
    procedure AskDelete(const AId: string);
    procedure ConfirmDelete;
    procedure Toast(const AMsg: string);
    procedure OpenModal(AKind: Integer);
    procedure CloseModal;
    procedure PlanModal;
    function ModalCardRect: TRectF;
    function SbThumb(out ATrack: TRectF): TRectF;
    procedure ScrollModalTo(AValue: Single);
    procedure ScrollModalByThumb(AThumbTop: Single);
    procedure ApplyModalClip;
    procedure DrawModalScrollbar(C: TCanvas);
    procedure RefreshSearch;
    procedure SetProvider(AProv: TProvider);
    procedure SaveSettings;
    procedure SetTitlebar(const AValue: string);
    procedure PickSuggestion(AIdx: Integer);
    procedure DoWindowControl(AKind: TZoneKind);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  ClawMainForm: TClawMainForm;

implementation

{$R *.fmx}

const
  SW = 252;            // 侧栏宽
  TB_H = 36;           // 标题栏
  HDR_H = 71;          // 页头
  FTR_H = 37;          // 页脚
  SIDE_BOTTOM = 242;   // 侧栏底部区高度（连接卡 + 设置行 + 个人档案）

type
  TSug = record
    Ic: TClawIcon;
    Lbl, Sub, Prompt: string;
    Kind: Integer;
  end;

var
  Sugs: array[0..3] of TSug;

procedure InitSugs;
begin
  Sugs[0].Ic := icFeather;   Sugs[0].Lbl := '写得更好';       Sugs[0].Sub := '让表达更清晰，也更动人';
  Sugs[0].Prompt := '帮我润色一段文字，让表达更清晰自然。请先问我文字的内容、读者和期望的语气。';  Sugs[0].Kind := 0;
  Sugs[1].Ic := icCode;      Sugs[1].Lbl := '把想法变成代码'; Sugs[1].Sub := '从一个小想法开始构建';
  Sugs[1].Prompt := '我想开发一个小工具，请先帮我梳理需求，再制定一个最小可行版本的开发计划。';  Sugs[1].Kind := 1;
  Sugs[2].Ic := icLightbulb; Sugs[2].Lbl := '理清思路';       Sugs[2].Sub := '拆解问题，找到下一步';
  Sugs[2].Prompt := '我有一个还不够清晰的想法，想请你通过提问帮我梳理目标、约束和下一步行动。';  Sugs[2].Kind := 2;
  Sugs[3].Ic := icBook;      Sugs[3].Lbl := '一起学点新东西'; Sugs[3].Sub := '把复杂的知识讲简单';
  Sugs[3].Prompt := '我想学习一个新领域。请先问我的学习主题和基础，再用通俗的例子帮我入门。';  Sugs[3].Kind := 3;
end;

{ ---------- 辅助 ---------- }

procedure AddZ(L: TZones; const R: TRectF; K: TZoneKind; I: Integer = 0; const S: string = '');
var
  z: TZ;
begin
  z.R := R;
  z.K := K;
  z.I := I;
  z.S := S;
  L.Add(z);
end;

function Hov(B: TClawBox; const R: TRectF): Boolean;
begin
  Result := B.Hover and R.Contains(PointF(B.MouseX, B.MouseY));
end;

function Ellipsize(const S, Fam: string; Sz, MaxW: Single): string;
var
  i: Integer;
begin
  if MeasureStr(S, Fam, Sz) <= MaxW then Exit(S);
  for i := Length(S) - 1 downto 1 do
    if MeasureStr(Copy(S, 1, i) + '…', Fam, Sz) <= MaxW then Exit(Copy(S, 1, i) + '…');
  Result := '…';
end;

procedure DrawCentered(C: TCanvas; const S: string; ACenterX, AY, AH: Single; const AFam: string; ASize, ASpacing: Single;
  ACol: TAlphaColor; ABold: Boolean = False);
var
  w: Single;
begin
  w := SpacedWidth(S, AFam, ASize, ASpacing);
  DrawSpaced(C, S, ACenterX - w / 2, AY, AH, AFam, ASize, ASpacing, ACol, ABold);
end;

procedure DrawRotatedIcon(C: TCanvas; AIcon: TClawIcon; const R: TRectF; ACol: TAlphaColor; ADeg: Single;
  AOpacity: Single = 1);
var
  sv: TCanvasSaveState;
  m: TMatrix;
  cx, cy: Single;
begin
  cx := (R.Left + R.Right) / 2;
  cy := (R.Top + R.Bottom) / 2;
  sv := C.SaveState;
  try
    m := TMatrix.CreateTranslation(-cx, -cy) * TMatrix.CreateRotation(DegToRad(ADeg)) * TMatrix.CreateTranslation(cx, cy);
    C.SetMatrix(m * C.Matrix);
    DrawIcon(C, AIcon, R, ACol, AOpacity);
  finally
    C.RestoreState(sv);
  end;
end;

procedure VLine(C: TCanvas; X, Y1, Y2: Single; ACol: TAlphaColor);
begin
  C.Stroke.Kind := TBrushKind.Solid;
  C.Stroke.Color := ACol;
  C.Stroke.Thickness := 1;
  C.DrawLine(PointF(X, Y1), PointF(X, Y2), 1);
end;

{ ---------- 构造 / 析构 ---------- }

constructor TClawMainForm.Create(AOwner: TComponent);
var
  eds: array[0..4] of TEdit;
  e: TEdit;
begin
  FBuilding := True;           // 载入 .fmx 的过程中不要触发布局
  inherited Create(AOwner);    // 从 ClawMain.fmx 还原窗体和全部控件
  FSw := TStopwatch.StartNew;
  InitFonts;
  InitSugs;
  FWs := TClawWorkspace.Create;
  FWs.Load;
  ApplyTheme(FWs.Dark);
  FZT := TZones.Create;
  FZS := TZones.Create;
  FZH := TZones.Create;
  FZW := TZones.Create;
  FZO := TZones.Create;
  FViews := TList<TClawMsgView>.Create;
  FResults := TList<TClawConversation>.Create;
  FFilter := 0;

  { 主题相关、平台相关的属性无法在设计期固定，仍在运行时设置 }
  Fill.Color := Pal.Canvas;
  ChatScroll.AniCalculations.TouchTracking := [];
  ChatThumb.Box := ChatScroll;

  { 缩放手柄放进数组，方向写在 .fmx 的 Tag 里：1=左 2=上 4=右 8=下（可组合成四角） }
  FGrips[0] := GripLeft;
  FGrips[1] := GripTop;
  FGrips[2] := GripRight;
  FGrips[3] := GripBottom;
  FGrips[4] := GripTopLeft;
  FGrips[5] := GripTopRight;
  FGrips[6] := GripBottomLeft;
  FGrips[7] := GripBottomRight;

  { 匿名方法类型的事件不能存进 .fmx，在这里挂接 }
  ComposerWelcome.OnSend := DoSend;
  ComposerWelcome.OnStop := StopClick;
  ComposerWelcome.OnSettings := SettingsClick;
  ComposerWelcome.OnNotice := Toast;
  ComposerWelcome.AttachMenu(EditMenuRequest);
  ComposerChat.OnSend := DoSend;
  ComposerChat.OnStop := StopClick;
  ComposerChat.OnSettings := SettingsClick;
  ComposerChat.OnNotice := Toast;
  ComposerChat.AttachMenu(EditMenuRequest);

  { 文本框：字体与颜色随平台 / 主题，右键菜单换成自绘菜单 }
  eds[0] := EdUrl;
  eds[1] := EdModel;
  eds[2] := EdKey;
  eds[3] := EdDir;
  eds[4] := EdSearch;
  for e in eds do
  begin
    e.TextSettings.Font.Family := FontBody;
    e.TextSettings.FontColor := Pal.Text;
    TClawEditMenuHook.Create(e, EditMenuRequest);
  end;
  MemoSys.TextSettings.Font.Family := FontBody;
  MemoSys.TextSettings.FontColor := Pal.Text;
  EnsureMemoLine(MemoSys);
  TClawEditMenuHook.Create(MemoSys, EditMenuRequest);

  FBuilding := False;
  ConfigureComposers;
  DoLayout;
  RebuildChat;
  AnimTimer.Enabled := True;
end;

destructor TClawMainForm.Destroy;
begin
  FStreamMsg := nil;
  if FStreamer <> nil then
  begin
    FStreamer.Cancel;
    FStreamer := nil;
  end;
  AnimTimer.Enabled := False;
  SafeSave;
  FZT.Free;
  FZS.Free;
  FZH.Free;
  FZW.Free;
  FZO.Free;
  FViews.Free;
  FResults.Free;
  FWs.Free;
  inherited;
end;

procedure TClawMainForm.EditMenuRequest(ATarget: TControl; const AFormPt: TPointF);
begin
  if CtxMenu <> nil then CtxMenu.ShowAt(ATarget, AFormPt);
end;

procedure TClawMainForm.EditStyle(Sender: TObject);
begin
  if Sender is TStyledControl then FlatStyleHook(TStyledControl(Sender));
end;

procedure TClawMainForm.BoxMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
var
  b: TClawBox;
  L: TZones;
  i: Integer;
begin
  b := TClawBox(Sender);
  if (b = OverlayBox) and FSbDrag then
  begin
    ScrollModalByThumb(Y - FSbGrab);
    Exit;
  end;
  if (b = OverlayBox) and (FModal = 1) and (not ModalCardRect.Contains(PointF(X, Y))) then
  begin
    b.Cursor := crDefault;
    Exit;
  end;
  if b = TitleBox then L := FZT
  else if b = SideBox then L := FZS
  else if b = HeaderBox then L := FZH
  else if b = WelcomeBox then L := FZW
  else if b = OverlayBox then L := FZO
  else Exit;
  b.Cursor := crDefault;
  for i := L.Count - 1 downto 0 do
    if L[i].R.Contains(PointF(X, Y)) then
    begin
      b.Cursor := crHandPoint;
      Break;
    end;
end;

function TClawMainForm.ZoneAt(L: TZones; B: TClawBox): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := L.Count - 1 downto 0 do
    if L[i].R.Contains(PointF(B.MouseX, B.MouseY)) then Exit(i);
end;

function TClawMainForm.ActiveConv: TClawConversation;
begin
  if FWs.ActiveId = '' then Exit(nil);
  Result := FWs.Find(FWs.ActiveId);
end;

function TClawMainForm.IsDemo: Boolean;
begin
  Result := FWs.Settings.Provider = pvDemo;
end;

function TClawMainForm.ModelText: string;
begin
  if IsDemo then Result := '演示助手'
  else if FWs.Settings.Model <> '' then Result := FWs.Settings.Model
  else Result := '选择模型';
end;

function TClawMainForm.TitlebarIsMac: Boolean;
begin
  Result := FWs.Titlebar = 'macos';
end;

function TClawMainForm.BuildList: TList<TClawConversation>;
var
  c: TClawConversation;
begin
  Result := TList<TClawConversation>.Create;
  for c in FWs.Conversations do
    if (FFilter = 0) or c.Pinned then Result.Add(c);
  Result.Sort(TComparer<TClawConversation>.Construct(
    function(const A, B: TClawConversation): Integer
    begin
      if A.Pinned <> B.Pinned then
      begin
        if A.Pinned then Exit(-1) else Exit(1);
      end;
      if A.UpdatedAt > B.UpdatedAt then Result := -1
      else if A.UpdatedAt < B.UpdatedAt then Result := 1
      else Result := 0;
    end));
end;

{ ---------- 标题栏 ---------- }

procedure TClawMainForm.DrawTitle(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
var
  mac: Boolean;
  x, tw, total: Single;
  i: Integer;
  cols: array[0..2] of TAlphaColor;
  kinds: array[0..2] of TZoneKind;
  icons: array[0..2] of TClawIcon;
  rr: TRectF;
  grp: Boolean;
begin
  FZT.Clear;
  FillRR(C, R, 0, Pal.Sidebar);
  HLine(C, 0, R.Right, R.Bottom - 0.5, Pal.Line);
  mac := TitlebarIsMac;
  if mac then
  begin
    cols[0] := $FFFF5F57;  cols[1] := $FFFEBC2E;  cols[2] := $FF28C840;
    kinds[0] := zkWinClose;  kinds[1] := zkWinMin;  kinds[2] := zkWinMax;
    icons[0] := icX;  icons[1] := icMinus;  icons[2] := icPlus;
    grp := Hov(TitleBox, RectF(10, 6, 80, 30));
    x := 14;
    for i := 0 to 2 do
    begin
      FillDot(C, x + 6, 18, 6, cols[i]);
      if grp then DrawIcon(C, icons[i], RectF(x + 2, 14, x + 10, 22), $A0000000);
      AddZ(FZT, RectF(x - 2, 6, x + 14, 30), kinds[i]);
      x := x + 20;
    end;
    tw := MeasureStr('Claw Chat', FontBody, 10);
    total := 16 + 7 + tw;
    x := (R.Width - total) / 2;
    DrawIcon(C, icClaw, RectF(x, 10, x + 16, 26), Pal.Accent);
    DrawStr(C, 'Claw Chat', RectF(x + 23, 0, x + 23 + tw + 4, 35), FontBody, 10, Pal.TextSecondary);
  end
  else
  begin
    DrawIcon(C, icClaw, RectF(14, 10, 30, 26), Pal.Accent);
    DrawStr(C, 'Claw Chat', RectF(37, 0, 160, 35), FontBody, 10, Pal.TextSecondary);
    kinds[0] := zkWinMin;  kinds[1] := zkWinMax;  kinds[2] := zkWinClose;
    icons[0] := icMinus;  icons[1] := icMaximize;  icons[2] := icX;
    for i := 0 to 2 do
    begin
      rr := RectF(R.Right - 46 * (3 - i), 0, R.Right - 46 * (2 - i), 35);
      if Hov(TitleBox, rr) then
      begin
        if i = 2 then FillRR(C, rr, 0, $FFC75345) else FillRR(C, rr, 0, Pal.SurfaceHover);
      end;
      if (i = 2) and Hov(TitleBox, rr) then
        DrawIcon(C, icons[i], RectF(rr.Left + 15, 9.5, rr.Left + 31, 25.5), $FFFFFFFF)
      else if i = 1 then
        DrawIcon(C, icons[i], RectF(rr.Left + 16.5, 11, rr.Left + 29.5, 24), Pal.TextSecondary)
      else if i = 0 then
        DrawIcon(C, icons[i], RectF(rr.Left + 15.5, 10, rr.Left + 30.5, 25), Pal.TextSecondary)
      else
        DrawIcon(C, icons[i], RectF(rr.Left + 15, 9.5, rr.Left + 31, 25.5), Pal.TextSecondary);
      AddZ(FZT, rr, kinds[i]);
    end;
  end;
end;

procedure TClawMainForm.DoWindowControl(AKind: TZoneKind);
begin
  case AKind of
    zkWinClose: Close;
    zkWinMin: MinimizeWindow(Self);
    zkWinMax: ToggleMaximize(Self);
  end;
end;

procedure TClawMainForm.TitleClick(Sender: TObject);
var
  z: Integer;
begin
  z := ZoneAt(FZT, TitleBox);
  if z >= 0 then DoWindowControl(FZT[z].K);
end;

procedure TClawMainForm.TitleMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
const
  DBL_MS = 500;
var
  i: Integer;
  nowMs: Int64;
begin
  if Button <> TMouseButton.mbLeft then Exit;
  for i := 0 to FZT.Count - 1 do
    if FZT[i].R.Contains(PointF(X, Y)) then Exit;
  { 第一次按下会进入系统的“拖动窗口”循环，鼠标抬起事件被它吞掉，FMX 就收不到 OnDblClick。
    所以不依赖 OnDblClick / ssDouble，自己按“两次按下的间隔和位置”判断双击，效果与点最大化按钮一致。 }
  nowMs := FSw.ElapsedMilliseconds;
  if (FLastTitleDown > 0) and (nowMs - FLastTitleDown <= DBL_MS) and
    (Abs(X - FLastTitleX) <= 8) and (Abs(Y - FLastTitleY) <= 8) then
  begin
    FLastTitleDown := 0;
    FTitlePress := False;
    DoWindowControl(zkWinMax);
    Exit;
  end;
  FLastTitleDown := nowMs;
  FLastTitleX := X;
  FLastTitleY := Y;
  { 不在按下时立刻进入系统拖动循环（它会吞掉鼠标抬起，导致第二次点击识别不到双击）；
    等鼠标真正移动超过几个像素再开始拖动。 }
  FTitlePress := True;
end;

procedure TClawMainForm.TitleMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
begin
  BoxMove(Sender, Shift, X, Y);
  if FTitlePress and (ssLeft in Shift) and
    ((Abs(X - FLastTitleX) > 3) or (Abs(Y - FLastTitleY) > 3)) then
  begin
    FTitlePress := False;
    FLastTitleDown := 0;
    StartWindowDrag;
  end;
end;

procedure TClawMainForm.TitleMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  FTitlePress := False;
end;

{ ---------- 缩放手柄（无边框窗口） ---------- }

procedure TClawMainForm.DrawGrip(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
begin
end;

procedure TClawMainForm.GripDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  if Button <> TMouseButton.mbLeft then Exit;
  FGripOn := True;
  FGripStart := Screen.MousePos;
  FGripRect := RectF(Left, Top, Left + Width, Top + Height);
end;

procedure TClawMainForm.GripMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
var
  p: TPointF;
  dx, dy, l, t, r, b: Single;
  d: Integer;
begin
  if not FGripOn then Exit;
  if not (ssLeft in Shift) then
  begin
    FGripOn := False;
    Exit;
  end;
  d := TComponent(Sender).Tag;
  p := Screen.MousePos;
  dx := p.X - FGripStart.X;
  dy := p.Y - FGripStart.Y;
  l := FGripRect.Left;
  t := FGripRect.Top;
  r := FGripRect.Right;
  b := FGripRect.Bottom;
  // 拖哪条边就移动哪条边，对边保持不动；到最小尺寸后不再继续收缩
  if (d and 1) <> 0 then l := Min(l + dx, r - Constraints.MinWidth);
  if (d and 4) <> 0 then r := Max(r + dx, l + Constraints.MinWidth);
  if (d and 2) <> 0 then t := Min(t + dy, b - Constraints.MinHeight);
  if (d and 8) <> 0 then b := Max(b + dy, t + Constraints.MinHeight);
  SetBounds(Round(l), Round(t), Round(r - l), Round(b - t));
end;

procedure TClawMainForm.GripUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  FGripOn := False;
end;

{ Windows：标题栏空白处（不含最小化/最大化/关闭按钮）交给系统当作标题栏。
  X、Y 是窗口客户区内的逻辑坐标。 }
function TClawMainForm.TitleCaptionHit(X, Y: Single): Boolean;
var
  i: Integer;
begin
  Result := False;
  if FModal > 0 then Exit;
  if (Y < 0) or (Y >= TB_H) or (X < 0) or (X >= ClientWidth) then Exit;
  for i := 0 to FZT.Count - 1 do
    if FZT[i].R.Contains(PointF(X, Y)) then Exit;
  Result := True;
end;

{ 窗口比所在显示器的可用区域还大时（笔记本屏幕常见），底边和右边会跑到屏幕外，够不着缩放手柄。
  启动时把窗口收进可用区域。 }
procedure TClawMainForm.FitToWorkArea;
var
  WA: TRectF;
  w, h, l, t: Single;
begin
  WA := Screen.DisplayFromForm(Self).Workarea;
  if (WA.Width < 100) or (WA.Height < 100) then Exit;
  w := Min(Single(Width), WA.Width);
  h := Min(Single(Height), WA.Height);
  l := Max(WA.Left, Min(Single(Left), WA.Right - w));
  t := Max(WA.Top, Min(Single(Top), WA.Bottom - h));
  if (Round(w) <> Width) or (Round(h) <> Height) or (Round(l) <> Left) or (Round(t) <> Top) then
    SetBounds(Round(l), Round(t), Round(w), Round(h));
end;

{ ---------- 侧边栏 ---------- }

procedure TClawMainForm.DrawSidebar(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
var
  H, tw, y, by, lt, lb: Single;
  rr, rc, rs, rd: TRectF;
  i, n: Integer;
  list: TList<TClawConversation>;
  cv: TClawConversation;
  sv: TCanvasSaveState;
  navIc: array[0..2] of TClawIcon;
  navTx: array[0..2] of string;
  navK: array[0..2] of TZoneKind;
  navR: array[0..2] of string;
  hv, sel: Boolean;
  tcol: TAlphaColor;
  txtR: Single;
begin
  FZS.Clear;
  H := R.Height;
  FillRR(C, R, 0, Pal.Sidebar);
  VLine(C, R.Right - 0.5, 0, H, Pal.Line);

  { 品牌行 }
  DrawIcon(C, icClaw, RectF(22, 28, 56, 62), Pal.Accent);
  tw := MeasureStr('claw', 'Georgia', 27, True) - 3;
  DrawStr(C, 'claw', RectF(66, 28, 66 + tw + 6, 62), 'Georgia', 27, Pal.Text, True);
  DrawStr(C, ' chat', RectF(66 + tw, 28, 66 + tw + 120, 62), 'Georgia', 27, Pal.TextSecondary);
  AddZ(FZS, RectF(18, 28, 190, 62), zkBrand);
  rr := RectF(207, 31.5, 234, 58.5);
  if Hov(SideBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
  DrawIcon(C, icPanelClose, RectF(212, 36, 229, 53), Pal.TextSecondary, 0.65);
  AddZ(FZS, rr, zkCollapse);

  DrawSpaced(C, 'PERSONAL WORKSPACE', 27, 91, 13, FontBody, 9, 1.65, Pal.Muted);

  { 新对话 }
  rr := RectF(18, 117, 234, 160);
  if Hov(SideBox, rr) then SoftShadow(C, rr, 9, 9, 2, WithAlpha($FF3D3027, 0.10));
  FillRR(C, rr, 9, Pal.AccentSoft);
  StrokeRR(C, rr, 9, Pal.NewChatBorder);
  DrawIcon(C, icPlus, RectF(30, 129.5, 48, 147.5), Pal.AccentText);
  DrawStr(C, '开启新对话', RectF(57, 117, 190, 160), FontBody, 12, Pal.AccentText, True);
  DrawStr(C, 'Ctrl N', RectF(rr.Right - 12 - 80, 117, rr.Right - 12, 160), FontBody, 10, Pal.AccentText, False,
    TTextAlign.Trailing, TTextAlign.Center, 0.65);
  AddZ(FZS, rr, zkNew);

  { 主导航 }
  navIc[0] := icSearch;   navTx[0] := '搜索对话';  navK[0] := zkSearch;  navR[0] := 'Ctrl K';
  navIc[1] := icMessage;  navTx[1] := '所有对话';  navK[1] := zkAll;     navR[1] := IntToStr(FWs.Conversations.Count);
  navIc[2] := icStar;     navTx[2] := '我的收藏';  navK[2] := zkPinned;  navR[2] := '';
  n := 0;
  for cv in FWs.Conversations do if cv.Pinned then Inc(n);
  if n > 0 then navR[2] := IntToStr(n);
  y := 181;
  for i := 0 to 2 do
  begin
    rr := RectF(18, y, 234, y + 38);
    sel := ((i = 1) and (FFilter = 0)) or ((i = 2) and (FFilter = 1));
    hv := Hov(SideBox, rr);
    if hv or sel then FillRR(C, rr, 7, Pal.SurfaceHover);
    if hv or sel then tcol := Pal.Text else tcol := Pal.TextSecondary;
    DrawIcon(C, navIc[i], RectF(29, y + 10.5, 46, y + 27.5), tcol);
    DrawStr(C, navTx[i], RectF(57, y, 170, y + 38), FontBody, 12, tcol);
    if navR[i] <> '' then
      DrawStr(C, navR[i], RectF(rr.Right - 11 - 70, y, rr.Right - 11, y + 38), FontBody, 10, Pal.Muted, False, TTextAlign.Trailing);
    AddZ(FZS, rr, navK[i]);
    y := y + 42;
  end;

  { 列表标题 }
  list := BuildList;
  try
    if FFilter = 1 then DrawStr(C, '收藏的对话', RectF(28, 327, 150, 342), FontBody, 10, Pal.Muted)
    else DrawStr(C, '最近对话', RectF(28, 327, 150, 342), FontBody, 10, Pal.Muted);
    if list.Count > 0 then
      DrawStr(C, '仅存于本地', RectF(150, 327, 224, 342), FontBody, 9, Pal.Muted, False, TTextAlign.Trailing, TTextAlign.Center, 0.8);

    lt := 352;
    lb := H - SIDE_BOTTOM;
    if lb < lt + 40 then lb := lt + 40;
    sv := C.SaveState;
    try
      C.IntersectClipRect(RectF(18, lt, 234, lb));
      if list.Count = 0 then
      begin
        C.Fill.Kind := TBrushKind.Solid;
        HLine(C, 112.5, 139.5, lt + 29, Pal.LineStrong);
        if FFilter = 1 then
        begin
          DrawStr(C, '把值得留住的想法收藏起来', RectF(18, lt + 37, 234, lt + 55), FontBody, 11, Pal.TextSecondary, False, TTextAlign.Center);
          DrawStr(C, '点击对话旁的星标即可收藏', RectF(18, lt + 60, 234, lt + 76), FontBody, 10, Pal.Muted, False, TTextAlign.Center);
        end
        else
        begin
          DrawStr(C, '好想法，总有一个开始。', RectF(18, lt + 37, 234, lt + 55), FontBody, 11, Pal.TextSecondary, False, TTextAlign.Center);
          DrawStr(C, '你的对话会出现在这里', RectF(18, lt + 60, 234, lt + 76), FontBody, 10, Pal.Muted, False, TTextAlign.Center);
        end;
      end
      else
      begin
        FListScroll := Max(0, Min(FListScroll, list.Count * 40 - (lb - lt)));
        for i := 0 to list.Count - 1 do
        begin
          cv := list[i];
          y := lt - FListScroll + i * 40;
          if (y + 37 < lt) or (y > lb) then Continue;
          rr := RectF(18, y, 234, y + 37);
          sel := cv.Id = FWs.ActiveId;
          hv := Hov(SideBox, rr) and (SideBox.MouseY >= lt) and (SideBox.MouseY <= lb);
          if hv or sel then FillRR(C, rr, 7, Pal.SurfaceHover);
          if cv.Id = FStreamingId then
            FillDot(C, 28 + 6.5, y + 18.5, 2.5, Pal.Accent, Breathe(2400, 0))
          else if cv.Pinned then
            DrawIcon(C, icStar, RectF(28, y + 12, 41, y + 25), Pal.Accent, 1, True)
          else
            DrawIcon(C, icMessage, RectF(28, y + 12, 41, y + 25), Pal.TextSecondary, 0.6);
          if sel then tcol := Pal.Text else tcol := Pal.TextSecondary;
          if hv then txtR := rr.Right - 62 else txtR := rr.Right - 10;
          DrawStr(C, Ellipsize(cv.Title, FontBody, 11, txtR - 50), RectF(50, y, txtR, y + 37), FontBody, 11, tcol);
          if (hv or False) and (y >= lt - 1) then
          begin
            FillRR(C, RectF(rr.Right - 3 - 58, y + 5, rr.Right - 3, y + 31), 6, Pal.SurfaceHover);
            rs := RectF(rr.Right - 3 - 52, y + 5, rr.Right - 3 - 26, y + 31);
            rd := RectF(rr.Right - 3 - 26, y + 5, rr.Right - 3, y + 31);
            if Hov(SideBox, rs) then
            begin
              FillRR(C, rs, 8, Pal.Line);
              DrawIcon(C, icStar, RectF(rs.Left + 6.5, rs.Top + 6.5, rs.Left + 19.5, rs.Top + 19.5), Pal.Text, 1, cv.Pinned);
            end
            else
              DrawIcon(C, icStar, RectF(rs.Left + 6.5, rs.Top + 6.5, rs.Left + 19.5, rs.Top + 19.5), Pal.TextSecondary, 1, cv.Pinned);
            if Hov(SideBox, rd) then
            begin
              FillRR(C, rd, 8, Pal.Line);
              DrawIcon(C, icTrash, RectF(rd.Left + 6.5, rd.Top + 6.5, rd.Left + 19.5, rd.Top + 19.5), Pal.Text);
            end
            else
              DrawIcon(C, icTrash, RectF(rd.Left + 6.5, rd.Top + 6.5, rd.Left + 19.5, rd.Top + 19.5), Pal.TextSecondary);
            AddZ(FZS, rr, zkConv, 0, cv.Id);
            AddZ(FZS, rs, zkConvStar, 0, cv.Id);
            AddZ(FZS, rd, zkConvDel, 0, cv.Id);
          end
          else
            AddZ(FZS, rr, zkConv, 0, cv.Id);
        end;
      end;
    finally
      C.RestoreState(sv);
    end;
  finally
    list.Free;
  end;

  { 底部区域 }
  by := H - SIDE_BOTTOM;
  rc := RectF(18, by + 18, 234, by + 114.5);
  if Hov(SideBox, rc) then FillRR(C, rc, 10, Pal.Canvas)
  else FillRR(C, rc, 10, WithAlpha(Pal.Canvas, 0.5));
  StrokeRR(C, rc, 10, Pal.Line);
  DrawStr(C, '你的模型，你的空间', RectF(31, rc.Top + 16, 190, rc.Top + 32.5), FontBody, 11, Pal.Text);
  DrawIcon(C, icSprout, RectF(rc.Right - 12 - 19, rc.Top + 14, rc.Right - 12, rc.Top + 33), Pal.Sage);
  DrawStr(C, '连接熟悉的 AI，开始新的可能。', RectF(31, rc.Top + 39.5, 225, rc.Top + 54.5), FontBody, 10, Pal.TextSecondary);
  tw := MeasureStr('设置模型连接', FontBody, 10);
  DrawStr(C, '设置模型连接', RectF(31, rc.Top + 67.5, 31 + tw + 4, rc.Top + 82.5), FontBody, 10, Pal.AccentText);
  DrawIcon(C, icArrowRight, RectF(31 + tw + 6, rc.Top + 68.5, 31 + tw + 19, rc.Top + 81.5), Pal.AccentText);
  AddZ(FZS, rc, zkConnect);

  rr := RectF(23, H - 112, 100, H - 80);
  if Hov(SideBox, rr) then tcol := Pal.Text else tcol := Pal.TextSecondary;
  DrawIcon(C, icSettings, RectF(28, H - 104.5, 45, H - 87.5), tcol);
  DrawStr(C, '设置', RectF(55, H - 112, 100, H - 80), FontBody, 12, tcol);
  AddZ(FZS, rr, zkSettings);
  rr := RectF(197, H - 112, 229, H - 80);
  if Hov(SideBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
  if Pal.IsDark then
    DrawIcon(C, icSun, RectF(204.5, H - 104.5, 221.5, H - 87.5), Pal.TextSecondary)
  else
    DrawIcon(C, icMoon, RectF(204.5, H - 104.5, 221.5, H - 87.5), Pal.TextSecondary);
  AddZ(FZS, rr, zkTheme);

  HLine(C, 18, 234, H - 68, Pal.Line);
  FillDot(C, 36.5, H - 35.5, 15.5, Pal.ProfileBg);
  DrawStr(C, 'C', RectF(21, H - 51, 52, H - 20), 'Georgia', 15, Pal.ProfileFg, False, TTextAlign.Center);
  DrawStr(C, '本地工作空间', RectF(62, H - 51, 200, H - 36), FontBody, 10, Pal.Text);
  DrawStr(C, '留一点空间，给下一个想法', RectF(62, H - 32, 226, H - 18.5), FontBody, 9, Pal.Muted);
  FillDot(C, 234 - 3 - 2.5, H - 35.5, 2.5, Pal.Sage);
end;

procedure TClawMainForm.SideClick(Sender: TObject);
var
  z: Integer;
  zn: TZ;
begin
  z := ZoneAt(FZS, SideBox);
  if z < 0 then Exit;
  zn := FZS[z];
  case zn.K of
    zkBrand, zkNew: DoNewChat;
    zkCollapse:
      begin
        FCollapsed := True;
        DoLayout;
      end;
    zkSearch: OpenModal(2);
    zkAll:
      begin
        FFilter := 0;
        FListScroll := 0;
        SideBox.Repaint;
      end;
    zkPinned:
      begin
        FFilter := 1;
        FListScroll := 0;
        SideBox.Repaint;
      end;
    zkConv: SelectConv(zn.S);
    zkConvStar: TogglePin(zn.S);
    zkConvDel: AskDelete(zn.S);
    zkConnect, zkSettings: OpenModal(1);
    zkTheme: ToggleTheme;
  end;
end;

{ ---------- 页头 ---------- }

procedure TClawMainForm.DrawHeader(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
var
  x, tw, bw, rx: Single;
  rr: TRectF;
  conv: TClawConversation;
  title, bt: string;
  dot: TAlphaColor;
begin
  FZH.Clear;
  conv := ActiveConv;
  { 页面背景径向渐变的近似：右上方一层极淡的陶土色 }
  FillRR(C, R, 0, Pal.Canvas);
  x := 34;
  if FCollapsed then
  begin
    rr := RectF(x, 19.5, x + 32, 51.5);
    if Hov(HeaderBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
    DrawIcon(C, icPanelOpen, RectF(x + 7, 27.5, x + 25, 45.5), Pal.TextSecondary);
    AddZ(FZH, rr, zkExpand);
    x := x + 32 + 12;
  end;
  tw := MeasureStr('个人空间', FontBody, 11);
  DrawStr(C, '个人空间', RectF(x, 0, x + tw + 4, R.Height), FontBody, 11, Pal.Muted);
  x := x + tw + 12;
  DrawStr(C, '/', RectF(x, 0, x + 10, R.Height), FontBody, 11, Pal.Muted, False, TTextAlign.Leading, TTextAlign.Center, 0.55);
  x := x + MeasureStr('/', FontBody, 11) + 12;
  if conv <> nil then title := conv.Title else title := '新对话';
  DrawStr(C, Ellipsize(title, FontBody, 11, 300), RectF(x, 0, x + 304, R.Height), FontBody, 11, Pal.TextSecondary);

  rx := R.Right - 34;
  if conv <> nil then
  begin
    rr := RectF(rx - 32, 19.5, rx, 51.5);
    if Hov(HeaderBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
    if Hov(HeaderBox, rr) then dot := Pal.Text else dot := Pal.TextSecondary;
    DrawIcon(C, icDownload, RectF(rr.Left + 7.5, rr.Top + 7.5, rr.Left + 24.5, rr.Top + 24.5), dot);
    AddZ(FZH, rr, zkHdrExport);
    rx := rx - 32 - 9;
    rr := RectF(rx - 32, 19.5, rx, 51.5);
    if Hov(HeaderBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
    if Hov(HeaderBox, rr) then dot := Pal.Text else dot := Pal.TextSecondary;
    DrawIcon(C, icStar, RectF(rr.Left + 8, rr.Top + 8, rr.Left + 24, rr.Top + 24), dot, 1, conv.Pinned);
    AddZ(FZH, rr, zkHdrStar);
    rx := rx - 32 - 9;
  end;
  if IsDemo then
  begin
    bt := '演示模式';
    dot := Pal.Accent;
  end
  else
  begin
    bt := '模型已配置';
    dot := Pal.Sage;
  end;
  bw := 1 + 9 + 4 + 6 + MeasureStr(bt, FontBody, 9) + 9 + 1;
  rr := RectF(rx - bw, 22.5, rx, 48.5);
  if Hov(HeaderBox, rr) then FillRR(C, rr, 5, WithAlpha(Pal.SurfaceHover, 0.6));
  StrokeRR(C, rr, 5, Pal.Line);
  FillDot(C, rr.Left + 10 + 2, 35.5, 2, dot);
  DrawStr(C, bt, RectF(rr.Left + 10 + 4 + 6, 22.5, rr.Right - 4, 48.5), FontBody, 9, Pal.TextSecondary);
  AddZ(FZH, rr, zkBadge);
end;

procedure TClawMainForm.HeaderClick(Sender: TObject);
var
  z: Integer;
  conv: TClawConversation;
begin
  z := ZoneAt(FZH, HeaderBox);
  if z < 0 then Exit;
  conv := ActiveConv;
  case FZH[z].K of
    zkExpand:
      begin
        FCollapsed := False;
        DoLayout;
      end;
    zkBadge: OpenModal(1);
    zkHdrStar: if conv <> nil then TogglePin(conv.Id);
    zkHdrExport: ExportActive;
  end;
end;

{ ---------- 欢迎页 ---------- }

function TClawMainForm.CalcWelcome: TWL;
var
  vh, vw, y, lh, compH: Single;
begin
  vh := ClientHeight - TB_H;
  vw := ClientWidth;
  Result.Compact := vh <= 800;
  Result.CW := Min(740, WelcomeBox.Width - 64);
  Result.Left := (WelcomeBox.Width - Result.CW) / 2;
  if Result.Compact then y := 10 else y := Max(18, Min(63, vh * 0.05));
  Result.Kicker := y;
  y := y + 14;
  if Result.Compact then
  begin
    Result.MarkTop := y + 17;
    Result.MarkSz := 39;
    y := Result.MarkTop + 39 + 9;
  end
  else
  begin
    Result.MarkTop := y + 25;
    Result.MarkSz := 48;
    y := Result.MarkTop + 48 + 15;
  end;
  Result.H1 := y;
  if Result.Compact then Result.FS := 40 else Result.FS := Min(51, Max(36, vw * 0.036));
  lh := Result.FS * 1.43;
  y := y + 2 * lh;
  if Result.Compact then Result.Desc := y + 13 else Result.Desc := y + 18;
  y := Result.Desc + 41.8;
  if Result.Compact then y := y + 22 else y := y + 31;
  Result.Comp := y;
  compH := Max(0, ComposerWelcome.Height - TClawComposer.Pad);
  y := y + compH;
  if Result.Compact then y := y + 22 else y := y + 31;
  Result.Head := y;
  y := y + 14.4 + 14;
  Result.Grid := y;
  Result.CardW := (Result.CW - 10) / 2;
  Result.CardH := 67;
  y := y + 2 * Result.CardH + 10;
  if Result.Compact then Result.Foot := y + 19 else Result.Foot := y + 28;
end;

procedure TClawMainForm.DrawWelcome(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
var
  wl: TWL;
  cx, tw, x, y, lh, w1, w2: Single;
  i: Integer;
  rr, ib: TRectF;
  hv: Boolean;
  ic, bg: TAlphaColor;
  txt1, txt2: string;
begin
  FZW.Clear;
  wl := CalcWelcome;
  FillRR(C, R, 0, Pal.Canvas);
  cx := R.Width / 2;

  { kicker }
  txt1 := 'A LITTLE SPACE FOR BIG IDEAS';
  tw := SpacedWidth(txt1, 'Georgia', 9, 1.55);
  x := cx - (28 + 11 + tw + 11 + 28) / 2;
  HLine(C, x, x + 28, wl.Kicker + 7, Pal.LineStrong);
  DrawSpaced(C, txt1, x + 39, wl.Kicker, 14, 'Georgia', 9, 1.55, Pal.Muted);
  HLine(C, x + 39 + tw + 11, x + 39 + tw + 11 + 28, wl.Kicker + 7, Pal.LineStrong);

  { 标志 }
  DrawRotatedIcon(C, icClaw, RectF(cx - wl.MarkSz / 2, wl.MarkTop, cx + wl.MarkSz / 2, wl.MarkTop + wl.MarkSz), Pal.Accent, -7);

  { 标题 }
  lh := wl.FS * 1.43;
  DrawCentered(C, '给想法一点', cx, wl.H1, lh, FontSerif, wl.FS, 2, Pal.Text);
  w1 := SpacedWidth('生长的空间', FontSerif, wl.FS, 2);
  w2 := SpacedWidth('。', FontSerif, wl.FS, 2) - 2;
  x := cx - (w1 + w2) / 2;
  DrawSpaced(C, '生长的空间', x, wl.H1 + lh, lh, FontSerif, wl.FS, 2, Pal.Text);
  DrawSpaced(C, '。', x + w1 - 2, wl.H1 + lh, lh, FontSerif, wl.FS, 2, Pal.Accent);

  { 说明 }
  DrawCentered(C, '写作、编程、思考，或者只是聊聊。', cx, wl.Desc, 20.9, FontBody, 11, 0.25, Pal.TextSecondary);
  DrawCentered(C, '每个好想法，都值得被认真对待。', cx, wl.Desc + 20.9, 20.9, FontBody, 11, 0.25, Pal.TextSecondary);

  { 灵感标题 }
  txt1 := '从一点灵感开始';
  txt2 := '或写下任何你想聊的';
  x := wl.Left;
  DrawStr(C, txt1, RectF(x, wl.Head, x + 200, wl.Head + 14.4), FontBody, 9, Pal.TextSecondary);
  w1 := MeasureStr(txt1, FontBody, 9);
  w2 := MeasureStr(txt2, FontBody, 9);
  HLine(C, x + w1 + 12, x + wl.CW - w2 - 12, wl.Head + 7.2, Pal.Line);
  DrawStr(C, txt2, RectF(x + wl.CW - w2 - 4, wl.Head, x + wl.CW, wl.Head + 14.4), FontBody, 9, Pal.Muted, False, TTextAlign.Trailing);

  { 灵感卡片 }
  for i := 0 to 3 do
  begin
    x := wl.Left + (i mod 2) * (wl.CardW + 10);
    y := wl.Grid + (i div 2) * (wl.CardH + 10);
    rr := RectF(x, y, x + wl.CardW, y + wl.CardH);
    hv := Hov(WelcomeBox, rr);
    if hv then
    begin
      SoftShadow(C, rr, 10, 8, 3, WithAlpha($FF42331E, 0.06));
      FillRR(C, rr, 10, Pal.Surface);
      StrokeRR(C, rr, 10, Pal.LineStrong);
    end
    else
      StrokeRR(C, rr, 10, Pal.Line);
    case Sugs[i].Kind of
      0: begin ic := Pal.Terracotta; bg := Pal.TerracottaBg; end;
      1: begin ic := Pal.SageIc; bg := Pal.SageIcBg; end;
      2: begin ic := Pal.Ochre; bg := Pal.OchreBg; end;
    else
      begin ic := Pal.Slate; bg := Pal.SlateBg; end;
    end;
    ib := RectF(x + 15, y + 16, x + 50, y + 51);
    FillRR(C, ib, 10, bg);
    DrawIcon(C, Sugs[i].Ic, RectF(ib.Left + 7.5, ib.Top + 7.5, ib.Left + 27.5, ib.Top + 27.5), ic, 1, False, 0.8);
    DrawStr(C, Sugs[i].Lbl, RectF(x + 62, y + 16, rr.Right - 30, y + 32.5), FontBody, 11, Pal.Text);
    DrawStr(C, Sugs[i].Sub, RectF(x + 62, y + 37.5, rr.Right - 30, y + 51), FontBody, 9, Pal.Muted);
    if hv then DrawRotatedIcon(C, icArrowUp, RectF(rr.Right - 14 - 15, y + 26, rr.Right - 14, y + 41), Pal.Muted, 45);
    AddZ(FZW, rr, zkSuggest, i);
  end;

  { 脚注 }
  txt1 := '少一点干扰，多一点专注。';
  tw := SpacedWidth(txt1, FontBody, 9, 1) + 16;
  x := cx - tw / 2;
  DrawStr(C, '✳', RectF(x, wl.Foot, x + 14, wl.Foot + 14.4), 'Segoe UI Symbol', 12, Pal.Accent);
  DrawSpaced(C, txt1, x + 16, wl.Foot, 14.4, FontBody, 9, 1, Pal.Muted);
end;

procedure TClawMainForm.WelcomeClick(Sender: TObject);
var
  z: Integer;
begin
  z := ZoneAt(FZW, WelcomeBox);
  if (z >= 0) and (FZW[z].K = zkSuggest) then PickSuggestion(FZW[z].I);
end;

procedure TClawMainForm.PickSuggestion(AIdx: Integer);
begin
  ComposerWelcome.SetText(Sugs[AIdx].Prompt);
  ComposerWelcome.FocusInput;
end;

{ ---------- 页脚 / 回到最新 / Toast ---------- }

procedure TClawMainForm.DrawFooter(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
var
  tw, vw, xv, xt, cy: Single;
begin
  cy := R.Height / 2;
  FillDot(C, 36, cy, 2, Pal.Sage);
  DrawSpaced(C, '为专注而设计', 44, 0, R.Height, FontBody, 8, 0.1, Pal.Muted);
  vw := MeasureStr('v0.1', FontBody, 8);
  tw := SpacedWidth('DESKTOP', FontBody, 8, 1);
  xv := R.Right - 34 - vw;
  xt := xv - 8 - tw;
  DrawSpaced(C, 'DESKTOP', xt, 0, R.Height, FontBody, 8, 1, Pal.Muted);
  DrawIcon(C, icMonitor, RectF(xt - 6 - 12, cy - 6, xt - 6, cy + 6), Pal.Muted);
end;

procedure TClawMainForm.DrawVer(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
var
  vw: Single;
  col: TAlphaColor;
begin
  vw := MeasureStr('v0.1', FontBody, 8);
  if AHover then col := Pal.Accent else col := Pal.Muted;
  DrawStr(C, 'v0.1', RectF(0, 0, vw + 4, R.Height), FontBody, 8, col, False, TTextAlign.Leading,
    TTextAlign.Center, IfThen(AHover, 1.0, 0.7));
  if AHover then HLine(C, 0, vw, R.Height / 2 + 7, col, 1);   // 悬停时加下划线，类似 LinkLabel
end;

procedure TClawMainForm.VerClick(Sender: TObject);
begin
  OpenUrl('https://github.com/fansxs/glcl/clawchat');
end;

procedure TClawMainForm.DrawJump(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
var
  rr: TRectF;
begin
  rr := RectF(1, 1, R.Right - 1, R.Bottom - 1);
  SoftShadow(C, rr, 16, 16, 5, WithAlpha(Pal.Text, 0.07));
  FillRR(C, rr, 16, Pal.Surface);
  StrokeRR(C, rr, 16, Pal.Line);
  DrawIcon(C, icArrowDown, RectF(14, 9, 29, 24), Pal.TextSecondary);
  DrawStr(C, '回到最新', RectF(35, 0, R.Right - 10, R.Bottom), FontBody, 10, Pal.TextSecondary);
end;

procedure TClawMainForm.StopClick(Sender: TObject);
begin
  StopStream;
end;

procedure TClawMainForm.SettingsClick(Sender: TObject);
begin
  OpenModal(1);
end;

procedure TClawMainForm.JumpClick(Sender: TObject);
begin
  RestackChat(True);
end;

procedure TClawMainForm.DrawToast(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
var
  rr: TRectF;
begin
  rr := RectF(1, 1, R.Right - 1, R.Bottom - 1);
  SoftShadow(C, rr, 10, 14, 5, WithAlpha(Pal.Text, 0.12));
  FillRR(C, rr, 10, Pal.Text);
  DrawIcon(C, icCheck, RectF(19, R.Height / 2 - 8, 35, R.Height / 2 + 8), Pal.Canvas);
  DrawStr(C, FToastText, RectF(44, 0, R.Right - 10, R.Height), FontBody, 12, Pal.Canvas);
end;

procedure TClawMainForm.Toast(const AMsg: string);
var
  w: Single;
begin
  FToastText := AMsg;
  w := Min(ClientWidth - 24, 18 + 16 + 9 + MeasureStr(AMsg, FontBody, 12) + 18 + 6);
  ToastBox.SetBounds((ClientWidth - w) / 2, ClientHeight - 28 - 42, w, 42);
  ToastBox.Visible := True;
  ToastBox.BringToFront;
  ToastBox.Repaint;
  ToastTimer.Enabled := False;
  ToastTimer.Enabled := True;
end;

procedure TClawMainForm.ToastTimerTick(Sender: TObject);
begin
  ToastTimer.Enabled := False;
  ToastBox.Visible := False;
end;

{ ---------- 布局 ---------- }

procedure TClawMainForm.DoLayout;
var
  mx, mw, cw, colW, compH, chatH: Single;
  conv: TClawConversation;
  wl: TWL;
  CH_, CW_, vw_: Single;
  i: Integer;
begin
  if FBuilding then Exit;
  CW_ := ClientWidth;
  CH_ := ClientHeight;
  if FCollapsed then mx := 0 else mx := SW;
  mw := CW_ - mx;
  TitleBox.SetBounds(0, 0, CW_, TB_H);
  SideBox.Visible := not FCollapsed;
  SideBox.SetBounds(0, TB_H, SW, CH_ - TB_H);
  HeaderBox.SetBounds(mx, TB_H, mw, HDR_H);
  FooterBox.SetBounds(mx, CH_ - FTR_H, mw, FTR_H);
  vw_ := MeasureStr('v0.1', FontBody, 8);
  VerBox.SetBounds(mx + mw - 34 - vw_, CH_ - FTR_H, vw_ + 4, FTR_H);
  VerBox.BringToFront;
  conv := ActiveConv;
  WelcomeBox.Visible := conv = nil;
  ComposerWelcome.Visible := conv = nil;
  ChatScroll.Visible := conv <> nil;
  ChatThumb.Visible := conv <> nil;
  ComposerChat.Visible := conv <> nil;
  if conv = nil then
  begin
    JumpBox.Visible := False;
    WelcomeBox.SetBounds(mx, TB_H + HDR_H, mw, CH_ - TB_H - HDR_H - FTR_H);
    wl := CalcWelcome;
    ComposerWelcome.Place(mx + wl.Left, TB_H + HDR_H + wl.Comp, wl.CW);
    WelcomeBox.Repaint;
  end
  else
  begin
    colW := Min(740, mw - 64);
    cw := mx + (mw - colW) / 2;
    ComposerChat.Place(cw, 0, colW);
    compH := ComposerChat.Height - TClawComposer.Pad;
    chatH := CH_ - TB_H - HDR_H - FTR_H - (8 + compH + 4);
    ChatScroll.SetBounds(mx, TB_H + HDR_H, mw, chatH);
    ChatThumb.SetBounds(mx, TB_H + HDR_H, mw, chatH);
    ComposerChat.Place(cw, TB_H + HDR_H + chatH + 8, colW);
    JumpBox.SetBounds(mx + (mw - 100) / 2, TB_H + HDR_H + chatH - 160 + (8 + compH + 4) - 33 + 0, 100, 33);
    ComposerChat.BringToFront;
    ChatThumb.BringToFront;
    RestackChat(False);
  end;
  FGrips[0].SetBounds(0, 12, 6, CH_ - 24);
  FGrips[1].SetBounds(12, 0, CW_ - 24, 5);
  FGrips[2].SetBounds(CW_ - 6, 12, 6, CH_ - 24);
  FGrips[3].SetBounds(12, CH_ - 6, CW_ - 24, 6);
  FGrips[4].SetBounds(0, 0, 12, 12);
  FGrips[5].SetBounds(CW_ - 12, 0, 12, 12);
  FGrips[6].SetBounds(0, CH_ - 12, 12, 12);
  FGrips[7].SetBounds(CW_ - 12, CH_ - 12, 12, 12);
  for i := 0 to 7 do FGrips[i].BringToFront;
  OverlayBox.SetBounds(0, 0, CW_, CH_);
  if FModal > 0 then
  begin
    PlanModal;
    OverlayBox.BringToFront;
  end;
  if ToastBox.Visible then ToastBox.BringToFront;
  FLastCompW := ComposerWelcome.Height;
  FLastCompC := ComposerChat.Height;
  TitleBox.Repaint;
  SideBox.Repaint;
  HeaderBox.Repaint;
  FooterBox.Repaint;
end;

procedure TClawMainForm.FormResized(Sender: TObject);
begin
  if CtxMenu <> nil then CtxMenu.Dismiss;
  DoLayout;
end;

procedure TClawMainForm.ConfigureComposers;
begin
  ComposerWelcome.Configure(IsDemo, ModelText, 66);
  ComposerChat.Configure(IsDemo, ModelText, 53);
end;

{ ---------- 对话区 ---------- }

procedure TClawMainForm.RebuildChat;
var
  conv: TClawConversation;
  i: Integer;
  v: TClawMsgView;
begin
  for v in FViews do v.Free;
  FViews.Clear;
  ChatSpacer.SetBounds(0, 0, 1, 24);
  conv := ActiveConv;
  if conv = nil then Exit;
  for i := 0 to conv.Messages.Count - 1 do
  begin
    v := TClawMsgView.Create(ChatScroll);
    v.Parent := ChatScroll;
    v.OnCopy := procedure(const S: string) begin CopyToClipboard(S); Toast('已复制到剪贴板'); end;
    v.OnCopyCode := procedure(const S: string) begin CopyToClipboard(S); end;
    v.OnRetry := DoRetry;
    v.Bind(conv.Messages[i], i = conv.Messages.Count - 1, FStreamer <> nil);
    FViews.Add(v);
  end;
  RestackChat(True);
end;

procedure TClawMainForm.RestackChat(AStick: Boolean);
var
  mw, colW, left, y, maxY, contentH: Single;
  v: TClawMsgView;
  stick: Boolean;
begin
  if (ChatScroll = nil) or (not ChatScroll.Visible) then Exit;
  mw := ChatScroll.Width;
  colW := Min(740, mw - 64);
  left := (mw - colW) / 2;
  contentH := ChatSpacer.Position.Y + 24;
  stick := AStick or (ChatScroll.ViewportPosition.Y >= contentH - ChatScroll.Height - 40);
  y := 20;
  for v in FViews do
  begin
    v.Relayout(colW);
    v.SetBounds(left, y, colW, v.Height);
    y := y + v.Height;
  end;
  ChatSpacer.SetBounds(0, y, 1, 24);
  contentH := y + 24;
  if stick then
  begin
    maxY := Max(0, contentH - ChatScroll.Height);
    ChatScroll.ViewportPosition := PointF(0, maxY);
  end;
  ChatThumb.Repaint;
  JumpBox.Visible := (not stick) and (contentH - ChatScroll.Height - ChatScroll.ViewportPosition.Y > 80);
  FPinned := stick;
end;

procedure TClawMainForm.UpdateLastView;
var
  v: TClawMsgView;
  stick: Boolean;
  y, maxY, contentH: Single;
  colW, left: Single;
begin
  if (FViews.Count = 0) or (not ChatScroll.Visible) then Exit;
  v := FViews.Last;
  colW := Min(740, ChatScroll.Width - 64);
  left := (ChatScroll.Width - colW) / 2;
  contentH := ChatSpacer.Position.Y + 24;
  stick := ChatScroll.ViewportPosition.Y >= contentH - ChatScroll.Height - 40;
  v.Relayout(colW);
  y := v.Position.Y;
  v.SetBounds(left, y, colW, v.Height);
  ChatSpacer.SetBounds(0, y + v.Height, 1, 24);
  contentH := y + v.Height + 24;
  if stick then
  begin
    maxY := Max(0, contentH - ChatScroll.Height);
    ChatScroll.ViewportPosition := PointF(0, maxY);
  end;
  ChatThumb.Repaint;
end;

procedure TClawMainForm.ScrollChanged(Sender: TObject; const OldViewportPosition, NewViewportPosition: TPointF;
  const ContentSizeChanged: Boolean);
var
  contentH: Single;
begin
  if FBuilding or (ChatThumb = nil) then Exit;
  ChatThumb.Repaint;
  contentH := ChatSpacer.Position.Y + 24;
  JumpBox.Visible := ChatScroll.Visible and (contentH - ChatScroll.Height - NewViewportPosition.Y > 80);
  if JumpBox.Visible then JumpBox.BringToFront;
end;

{ ---------- 业务：新对话 / 发送 / 流式生成 ---------- }

procedure TClawMainForm.DoNewChat;
begin
  StopStream;
  FWs.ActiveId := '';
  FFilter := 0;
  DoLayout;
  RebuildChat;
  ComposerWelcome.FocusInput;
end;

procedure TClawMainForm.SelectConv(const AId: string);
begin
  if FModal <> 0 then CloseModal;
  FWs.ActiveId := AId;
  DoLayout;
  RebuildChat;
  ComposerChat.FocusInput;
end;

procedure TClawMainForm.DoSend(const AText: string; const AFiles: TArray<TAttachment>);
var
  conv: TClawConversation;
  m: TClawMessage;
  t: string;
begin
  if FStreamer <> nil then Exit;
  conv := ActiveConv;
  m := TClawMessage.Create;
  m.Id := NewId;
  m.IsUser := True;
  m.Content := AText;
  m.Attachments := AFiles;
  m.CreatedAt := NowMs;
  m.Status := msComplete;
  if conv = nil then
  begin
    conv := TClawConversation.Create;
    conv.Id := NewId;
    t := AText;
    if t = '' then
    begin
      if Length(AFiles) > 0 then t := AFiles[0].Name else t := '新对话';
    end;
    t := TRegEx.Replace(t, '\s+', ' ');
    conv.Title := Copy(t, 1, 28);
    FWs.Conversations.Insert(0, conv);
    FWs.ActiveId := conv.Id;
  end;
  conv.Messages.Add(m);
  conv.UpdatedAt := NowMs;
  SafeSave;   // 先落盘：即使生成中途退出，问题也不会丢
  DoLayout;
  Generate(conv);
end;

procedure TClawMainForm.Generate(AConv: TClawConversation);
var
  asst: TClawMessage;
  m: TClawMessage;
  cm: TChatMsg;
  list: TList<TChatMsg>;
  msgs: TArray<TChatMsg>;
  th: TChatStreamer;
begin
  if FStreamer <> nil then Exit;
  list := TList<TChatMsg>.Create;
  try
    for m in AConv.Messages do
    begin
      if (not m.IsUser) and (m.Status = msError) then Continue;
      cm.IsUser := m.IsUser;
      if m.IsUser then cm.Text := m.FullContent else cm.Text := m.Content;
      list.Add(cm);
    end;
    msgs := list.ToArray;
  finally
    list.Free;
  end;
  asst := TClawMessage.Create;
  asst.Id := NewId;
  asst.IsUser := False;
  asst.Content := '';
  asst.CreatedAt := NowMs;
  asst.Status := msStreaming;
  asst.Demo := IsDemo;
  AConv.Messages.Add(asst);
  AConv.UpdatedAt := NowMs;
  FStreamMsg := asst;
  FStreamingId := AConv.Id;
  th := TChatStreamer.Create(FWs.Settings, FWs.ApiKey, msgs,
    procedure(const T: string)
    begin
      if FStreamMsg <> asst then Exit;
      asst.Content := asst.Content + T;
      UpdateLastView;
    end,
    procedure(const Err: string; Aborted: Boolean)
    begin
      if FStreamMsg <> asst then Exit;
      if Err <> '' then
      begin
        asst.Status := msError;
        asst.ErrorText := Err;
      end
      else if Aborted then asst.Status := msStopped
      else asst.Status := msComplete;
      FStreamMsg := nil;
      FStreamingId := '';
      FStreamer := nil;
      SetBusyAll;
      FWs.Save;
      if (FViews.Count > 0) and (FViews.Last.Msg = asst) then
      begin
        FViews.Last.Bind(asst, True, False);
        UpdateLastView;
      end;
      SideBox.Repaint;
    end);
  FStreamer := th;
  SetBusyAll;
  RebuildChat;
  SideBox.Repaint;
  th.Start;
end;

procedure TClawMainForm.StopStream;
begin
  if FStreamer <> nil then FStreamer.Cancel;
end;

procedure TClawMainForm.DoRetry(Sender: TObject);
var
  conv: TClawConversation;
  i, lastUser: Integer;
begin
  conv := ActiveConv;
  if (conv = nil) or (FStreamer <> nil) then Exit;
  lastUser := -1;
  for i := conv.Messages.Count - 1 downto 0 do
    if conv.Messages[i].IsUser then
    begin
      lastUser := i;
      Break;
    end;
  if lastUser < 0 then Exit;
  for i := conv.Messages.Count - 1 downto lastUser + 1 do
    conv.Messages.Delete(i);
  RebuildChat;
  Generate(conv);
end;

procedure TClawMainForm.SetBusyAll;
begin
  ComposerWelcome.SetBusy(FStreamer <> nil);
  ComposerChat.SetBusy(FStreamer <> nil);
end;

{ ---------- 主题 / 收藏 / 导出 / 删除 ---------- }

procedure TClawMainForm.SafeSave;
begin
  // 保存失败（文件被占用等）不能打断界面流程，更不能让后面的清理步骤被跳过
  try
    FWs.Save;
  except
    on E: Exception do LogError('保存对话失败：' + E.ClassName + ' ' + E.Message);
  end;
  FLastAutoSave := FSw.ElapsedMilliseconds;
end;

procedure TClawMainForm.ToggleTheme;
begin
  FWs.Dark := not FWs.Dark;
  ApplyThemeAll;
  SafeSave;
end;

procedure TClawMainForm.ApplyThemeAll;
begin
  ApplyTheme(FWs.Dark);
  Fill.Color := Pal.Canvas;
  ConfigureComposers;
  EdUrl.TextSettings.FontColor := Pal.Text;
  EdModel.TextSettings.FontColor := Pal.Text;
  EdKey.TextSettings.FontColor := Pal.Text;
  EdDir.TextSettings.FontColor := Pal.Text;
  EdSearch.TextSettings.FontColor := Pal.Text;
  MemoSys.TextSettings.FontColor := Pal.Text;
  RebuildChat;
  TitleBox.Repaint;
  SideBox.Repaint;
  HeaderBox.Repaint;
  WelcomeBox.Repaint;
  FooterBox.Repaint;
  ComposerWelcome.Repaint;
  ComposerChat.Repaint;
  OverlayBox.Repaint;
  Invalidate;
end;

procedure TClawMainForm.TogglePin(const AId: string);
var
  c: TClawConversation;
begin
  c := FWs.Find(AId);
  if c = nil then Exit;
  c.Pinned := not c.Pinned;
  FWs.Save;
  SideBox.Repaint;
  HeaderBox.Repaint;
end;

procedure TClawMainForm.ExportActive;
var
  conv: TClawConversation;
  dlg: TSaveDialog;
  name: string;
  ch: Char;
begin
  conv := ActiveConv;
  if conv = nil then Exit;
  name := conv.Title;
  for ch in '<>:"/\|?*' do name := name.Replace(ch, '_');
  dlg := TSaveDialog.Create(nil);
  try
    dlg.Filter := 'Markdown 文件|*.md';
    dlg.DefaultExt := 'md';
    dlg.FileName := name + '.md';
    if dlg.Execute then
    begin
      try
        TFile.WriteAllText(dlg.FileName, ExportMarkdown(conv), TEncoding.UTF8);
        Toast('对话已导出');
      except
        Toast('导出失败，请重试。');
      end;
    end;
  finally
    dlg.Free;
  end;
end;

procedure TClawMainForm.AskDelete(const AId: string);
begin
  FDeleteId := AId;
  OpenModal(3);
end;

procedure TClawMainForm.ConfirmDelete;
var
  c: TClawConversation;
begin
  c := FWs.Find(FDeleteId);
  CloseModal;
  if c = nil then Exit;
  if FDeleteId = FStreamingId then
  begin
    if FStreamer <> nil then FStreamer.Cancel;
    FStreamMsg := nil;
    FStreamer := nil;
    FStreamingId := '';
    SetBusyAll;
  end;
  if FWs.ActiveId = FDeleteId then
  begin
    FWs.ActiveId := '';
    RebuildChat;
  end;
  FWs.Conversations.Remove(c);
  FWs.Save;
  DoLayout;
  Toast('对话已删除');
end;

{ ---------- 弹窗 ---------- }

procedure TClawMainForm.OpenModal(AKind: Integer);
begin
  FModal := AKind;
  FModalScroll := 0;
  FModalMax := 0;
  FSbDrag := False;
  FSbSwallow := False;
  if AKind = 1 then
  begin
    FDraft := FWs.Settings;
    FDraftKey := FWs.ApiKey;
    FDraftTb := FWs.Titlebar;
    FShowKey := False;
    FAdv := False;
    FError := '';
    EdUrl.Text := FDraft.BaseUrl;
    EdModel.Text := FDraft.Model;
    EdKey.Text := FDraftKey;
    EdKey.Password := True;
    EdDir.Text := FDraft.AgentDir;
    MemoSys.Text := FDraft.SystemPrompt;
    EnsureMemoLine(MemoSys);
  end
  else if AKind = 2 then
  begin
    EdSearch.Text := '';
    RefreshSearch;
  end;
  OverlayBox.Visible := True;
  OverlayBox.BringToFront;
  PlanModal;
  if ToastBox.Visible then ToastBox.BringToFront;
  if AKind = 2 then EdSearch.SetFocus;
end;

procedure TClawMainForm.CloseModal;
begin
  FModal := 0;
  OverlayBox.Visible := False;
  EdUrl.Visible := False;
  EdModel.Visible := False;
  EdKey.Visible := False;
  EdDir.Visible := False;
  EdSearch.Visible := False;
  MemoSys.Visible := False;
  Focused := nil;
end;

procedure TClawMainForm.PlanModal;
var
  h, maxH: Single;
begin
  EdUrl.Visible := False;
  EdModel.Visible := False;
  EdKey.Visible := False;
  EdDir.Visible := False;
  // 搜索框正在输入时不能隐藏再显示，否则会丢失焦点（每输一个字光标就消失）
  if FModal <> 2 then EdSearch.Visible := False;
  MemoSys.Visible := False;
  case FModal of
    1:
      begin
        // 卡片高度不超过窗口高度（上下各留 24），内容更长时用滚动条
        h := WalkSettings(nil, False, False, 0);
        maxH := ClientHeight - 48;
        if maxH < 160 then maxH := 160;
        if h > maxH then FCardH := maxH else FCardH := h;
        FModalMax := h - FCardH;
        if FModalMax < 0 then FModalMax := 0;
        if FModalScroll > FModalMax then FModalScroll := FModalMax;
        if FModalScroll < 0 then FModalScroll := 0;
        FCardTop := Max(24, (ClientHeight - FCardH) / 2);
        WalkSettings(nil, False, True, FCardTop - FModalScroll);
        ApplyModalClip;
      end;
    2:
      begin
        FModalMax := 0;
        h := WalkSearch(nil, False, False, 0);
        FCardH := h;
        FCardTop := Max(24, (ClientHeight - h) / 2);
        WalkSearch(nil, False, True, FCardTop);
      end;
    3:
      begin
        h := WalkDelete(nil, False, 0);
        FCardH := h;
        FCardTop := Max(24, (ClientHeight - h) / 2);
      end;
  end;
  OverlayBox.Repaint;
end;

function TClawMainForm.ModalCardRect: TRectF;
var
  cw: Single;
begin
  cw := Min(570, ClientWidth - 32);
  Result := RectF((ClientWidth - cw) / 2, FCardTop, (ClientWidth + cw) / 2, FCardTop + FCardH);
end;

// 滚动条滑块（在卡片右侧内缘）；ATrack 返回轨道
function TClawMainForm.SbThumb(out ATrack: TRectF): TRectF;
var
  cr: TRectF;
  th, y: Single;
begin
  cr := ModalCardRect;
  ATrack := RectF(cr.Right - 12, cr.Top + 16, cr.Right - 6, cr.Bottom - 16);
  if FModalMax <= 0 then
  begin
    Result := ATrack;
    Exit;
  end;
  th := ATrack.Height * FCardH / (FCardH + FModalMax);
  if th < 36 then th := 36;
  y := ATrack.Top + (ATrack.Height - th) * (FModalScroll / FModalMax);
  Result := RectF(ATrack.Left, y, ATrack.Right, y + th);
end;

// 编辑框只有完整落在卡片可见区域内才显示，滚出去的先隐藏（FMX 的子控件不能被自绘内容裁剪）
procedure TClawMainForm.ApplyModalClip;
var
  vt, vb: Single;

  procedure Chk(AC: TControl);
  begin
    if AC.Visible and ((AC.Position.Y < vt) or (AC.Position.Y + AC.Height > vb)) then
      AC.Visible := False;
  end;

begin
  if FModal <> 1 then Exit;
  vt := FCardTop + 2;
  vb := FCardTop + FCardH - 2;
  Chk(EdUrl);
  Chk(EdModel);
  Chk(EdKey);
  Chk(EdDir);
  Chk(MemoSys);
end;

procedure TClawMainForm.ScrollModalTo(AValue: Single);
begin
  if AValue > FModalMax then AValue := FModalMax;
  if AValue < 0 then AValue := 0;
  if Abs(AValue - FModalScroll) < 0.01 then Exit;
  FModalScroll := AValue;
  WalkSettings(nil, False, True, FCardTop - FModalScroll);
  ApplyModalClip;
  OverlayBox.Repaint;
end;

procedure TClawMainForm.ScrollModalByThumb(AThumbTop: Single);
var
  trk: TRectF;
  th: TRectF;
  range: Single;
begin
  th := SbThumb(trk);
  range := trk.Height - th.Height;
  if (range <= 0) or (FModalMax <= 0) then Exit;
  ScrollModalTo((AThumbTop - trk.Top) / range * FModalMax);
end;

procedure TClawMainForm.DrawModalScrollbar(C: TCanvas);
var
  trk, th: TRectF;
  col: TAlphaColor;
begin
  if (FModal <> 1) or (FModalMax <= 0) then Exit;
  th := SbThumb(trk);
  if FSbDrag or OverlayBox.Hover and RectF(th.Left - 6, th.Top, th.Right + 4, th.Bottom).Contains(PointF(OverlayBox.MouseX, OverlayBox.MouseY)) then
    col := Pal.Muted
  else
    col := Pal.LineStrong;
  FillRR(C, th, 3, col);
end;

procedure TClawMainForm.OverlayDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  trk, th, hit: TRectF;
begin
  FSbSwallow := False;
  if (FModal <> 1) or (FModalMax <= 0) or (Button <> TMouseButton.mbLeft) then Exit;
  th := SbThumb(trk);
  hit := RectF(trk.Left - 6, trk.Top, trk.Right + 4, trk.Bottom);
  if not hit.Contains(PointF(X, Y)) then Exit;
  FSbSwallow := True;
  FSbDrag := True;
  if Y >= th.Top - 2 then
    if Y <= th.Bottom + 2 then
      FSbGrab := Y - th.Top
    else
      FSbGrab := th.Height / 2
  else
    FSbGrab := th.Height / 2;
  // 点在轨道空白处：滑块直接跳到点击位置
  if (Y < th.Top) or (Y > th.Bottom) then ScrollModalByThumb(Y - FSbGrab);
end;

procedure TClawMainForm.OverlayUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  FSbDrag := False;
  OverlayBox.Repaint;
end;

procedure TClawMainForm.DrawOverlay(C: TCanvas; const R: TRectF; AHover, ADown: Boolean);
begin
  FZO.Clear;
  FillRR(C, R, 0, WithAlpha($FF1D1E19, 0.32));
  case FModal of
    1:
      begin
        WalkSettings(C, True, False, FCardTop - FModalScroll);
        DrawModalScrollbar(C);
      end;
    2: WalkSearch(C, True, False, FCardTop);
    3: WalkDelete(C, True, FCardTop);
  end;
end;

procedure TClawMainForm.OverlayClick(Sender: TObject);
var
  z: Integer;
  zn: TZ;
  cw: Single;
  card: TRectF;
begin
  if FSbSwallow then
  begin
    FSbSwallow := False;   // 拖动滚动条后松开鼠标，不当作点击
    Exit;
  end;
  z := ZoneAt(FZO, OverlayBox);
  // 滚出卡片可见区域的控件不响应点击
  if (z >= 0) and (FModal = 1) and (not ModalCardRect.Contains(PointF(OverlayBox.MouseX, OverlayBox.MouseY))) then z := -1;
  if z < 0 then
  begin
    if FModal = 3 then cw := Min(400, ClientWidth - 32) else cw := Min(570, ClientWidth - 32);
    card := RectF((ClientWidth - cw) / 2, FCardTop, (ClientWidth + cw) / 2, FCardTop + FCardH);
    if not card.Contains(PointF(OverlayBox.MouseX, OverlayBox.MouseY)) then CloseModal;
    Exit;
  end;
  zn := FZO[z];
  case zn.K of
    zkClose, zkKeep: CloseModal;
    zkProv: SetProvider(TProvider(zn.I));
    zkTb:
      case zn.I of
        0: SetTitlebar('auto');
        1: SetTitlebar('windows');
      else
        SetTitlebar('macos');
      end;
    zkSave: SaveSettings;
    zkEye:
      begin
        FShowKey := not FShowKey;
        EdKey.Password := not FShowKey;
        OverlayBox.Repaint;
      end;
    zkAdv:
      begin
        FAdv := not FAdv;
        PlanModal;
      end;
    zkAgent:
      begin
        FDraft.AgentDir := EdDir.Text;
        FDraft.AgentEnabled := not FDraft.AgentEnabled;
        PlanModal;
      end;
    zkResult: SelectConv(zn.S);
    zkDelete: ConfirmDelete;
  end;
end;

procedure TClawMainForm.SetProvider(AProv: TProvider);
begin
  FDraft.BaseUrl := EdUrl.Text;
  FDraft.Model := EdModel.Text;
  FDraft.SystemPrompt := MemoSys.Text;
  FDraft.AgentDir := EdDir.Text;
  FDraftKey := EdKey.Text;
  if AProv = FWs.Settings.Provider then
  begin
    FDraft.Model := FWs.Settings.Model;
    FDraft.BaseUrl := FWs.Settings.BaseUrl;
  end
  else
  begin
    FDraft.Model := '';
    if AProv = pvAnthropic then FDraft.BaseUrl := 'https://api.anthropic.com/v1'
    else FDraft.BaseUrl := 'https://api.openai.com/v1';
    if AProv <> pvDemo then FDraftKey := '';
  end;
  FDraft.Provider := AProv;
  EdUrl.Text := FDraft.BaseUrl;
  EdModel.Text := FDraft.Model;
  EdKey.Text := FDraftKey;
  FError := '';
  PlanModal;
end;

procedure TClawMainForm.SetTitlebar(const AValue: string);
begin
  FDraftTb := AValue;
  FWs.Titlebar := AValue;
  FWs.Save;
  TitleBox.Repaint;
  OverlayBox.Repaint;
end;

procedure TClawMainForm.SaveSettings;
var
  u: string;
begin
  FDraft.BaseUrl := Trim(EdUrl.Text);
  FDraft.Model := Trim(EdModel.Text);
  FDraft.SystemPrompt := MemoSys.Text;
  FDraft.AgentDir := Trim(EdDir.Text);
  FDraftKey := Trim(EdKey.Text);
  if FDraft.Provider <> pvDemo then
  begin
    u := FDraft.BaseUrl;
    if not (SameText(Copy(u, 1, 7), 'http://') or SameText(Copy(u, 1, 8), 'https://')) then
      FError := '请填写有效的 HTTP 或 HTTPS 接口地址。'
    else if FDraft.Model = '' then
      FError := '请填写服务商提供的模型 ID。'
    else if (FDraft.Provider = pvAnthropic) and (FDraftKey = '') then
      FError := 'Claude API 需要 API Key。'
    else
      FError := '';
    if FError <> '' then
    begin
      PlanModal;
      Exit;
    end;
  end;
  FWs.Settings := FDraft;
  FWs.ApiKey := FDraftKey;
  FWs.Titlebar := FDraftTb;
  FWs.Save;
  ConfigureComposers;
  CloseModal;
  if FWs.Settings.Provider = pvDemo then Toast('已切换到演示模式')
  else if FWs.Settings.AgentEnabled then Toast('设置已保存，Agent 模式已开启')
  else Toast('模型设置已保存，可以开始对话');
  HeaderBox.Repaint;
  WelcomeBox.Repaint;
  TitleBox.Repaint;
end;

procedure TClawMainForm.SearchChanged(Sender: TObject);
begin
  RefreshSearch;
  PlanModal;
end;

procedure TClawMainForm.RefreshSearch;
var
  q: string;
  c: TClawConversation;
  m: TClawMessage;
  hit: Boolean;
begin
  FResults.Clear;
  q := LowerCase(EdSearch.Text);
  for c in FWs.Conversations do
  begin
    hit := (q = '') or (Pos(q, LowerCase(c.Title)) > 0);
    if not hit then
      for m in c.Messages do
        if Pos(q, LowerCase(m.Content)) > 0 then
        begin
          hit := True;
          Break;
        end;
    if hit then FResults.Add(c);
  end;
  FResults.Sort(TComparer<TClawConversation>.Construct(
    function(const A, B: TClawConversation): Integer
    begin
      if A.UpdatedAt > B.UpdatedAt then Result := -1
      else if A.UpdatedAt < B.UpdatedAt then Result := 1
      else Result := 0;
    end));
end;

{ ---------- 设置弹窗 ---------- }

function TClawMainForm.WalkSettings(C: TCanvas; ADraw, APlace: Boolean; ATop: Single): Single;
var
  cw, x0, ix, iw, y, tw, bw, bh: Single;
  rr: TRectF;
  demo: Boolean;
  f: TFlowText;
  tbIdx: Integer;
  trk, knob: TRectF;
  sv: TCanvasSaveState;
  clipped: Boolean;

  procedure Lbl(const S, Extra: string);
  begin
    if ADraw then
    begin
      DrawStr(C, S, RectF(ix, y, ix + 200, y + 16), FontBody, 11, Pal.Text);
      if Extra <> '' then
        DrawStr(C, Extra, RectF(ix + MeasureStr(S, FontBody, 11) + 5, y, ix + 320, y + 16), FontBody, 10, Pal.Muted);
    end;
    y := y + 16 + 8;
  end;

  procedure Hint(const S: string);
  begin
    y := y + 6;
    if ADraw then DrawStr(C, S, RectF(ix, y, ix + iw, y + 15.3), FontBody, 9, Pal.Muted);
    y := y + 15.3;
  end;

  procedure Input(AEd: TEdit; AEye: Boolean);
  var
    r2, eye: TRectF;
    isv: TCanvasSaveState;
  begin
    r2 := RectF(ix, y, ix + iw, y + 40);
    if ADraw then
    begin
      FillRR(C, r2, 7, Pal.Surface);
      if AEd.IsFocused then StrokeRR(C, r2, 7, Pal.Accent) else StrokeRR(C, r2, 7, Pal.LineStrong);
      if not AEd.Visible then
      begin
        // 编辑框被滚动到可见区域边缘时先隐藏，这里用自绘文字代替，避免内容突然消失
        isv := C.SaveState;
        try
          C.IntersectClipRect(RectF(ix + 12, y + 8, ix + iw - 12 - Ord(AEye) * 34, y + 32));
          if AEd.Text = '' then
            DrawStr(C, AEd.TextPrompt, RectF(ix + 12, y + 8, ix + iw - 12, y + 32), FontBody, 12, Pal.Muted)
          else if AEd.Password and (not FShowKey) then
            DrawStr(C, StringOfChar(#$2022, Length(AEd.Text)), RectF(ix + 12, y + 8, ix + iw - 12, y + 32), FontBody, 12, Pal.Text)
          else
            DrawStr(C, AEd.Text, RectF(ix + 12, y + 8, ix + iw - 12, y + 32), FontBody, 12, Pal.Text);
        finally
          C.RestoreState(isv);
        end;
      end;
      if AEye then
      begin
        eye := RectF(r2.Right - 5 - 32, y + 4, r2.Right - 5, y + 36);
        if Hov(OverlayBox, eye) then FillRR(C, eye, 8, Pal.SurfaceHover);
        if FShowKey then
          DrawIcon(C, icEyeOff, RectF(eye.Left + 8, eye.Top + 8, eye.Left + 24, eye.Top + 24), Pal.TextSecondary)
        else
          DrawIcon(C, icEye, RectF(eye.Left + 8, eye.Top + 8, eye.Left + 24, eye.Top + 24), Pal.TextSecondary);
        AddZ(FZO, eye, zkEye);
      end;
    end;
    if APlace then
    begin
      if AEye then AEd.SetBounds(ix + 12, y + 8, iw - 24 - 34, 24)
      else AEd.SetBounds(ix + 12, y + 8, iw - 24, 24);
      AEd.Visible := True;
    end;
    y := y + 40;
  end;

  procedure OptRow(AKind: TZoneKind; ASel: Integer; const ALabels: array of string; const AIcons: array of TClawIcon);
  var
    i: Integer;
    bw2, tw2, gx, ox: Single;
    r2: TRectF;
    sel: Boolean;
    col: TAlphaColor;
  begin
    bw2 := (iw - 16) / 3;
    if ADraw then
      for i := 0 to 2 do
      begin
        ox := ix + i * (bw2 + 8);
        r2 := RectF(ox, y, ox + bw2, y + 43);
        sel := i = ASel;
        if sel then FillRR(C, r2, 8, Pal.AccentSoft)
        else if Hov(OverlayBox, r2) then FillRR(C, r2, 8, WithAlpha(Pal.SurfaceHover, 0.5));
        if sel then StrokeRR(C, r2, 8, Mix(Pal.Line, Pal.Accent, 0.5)) else StrokeRR(C, r2, 8, Pal.Line);
        if sel then col := Pal.AccentText else col := Pal.TextSecondary;
        tw2 := MeasureStr(ALabels[i], FontBody, 10);
        gx := 17 + 7 + tw2;
        if sel then gx := gx + 7 + 14;
        gx := r2.Left + (bw2 - gx) / 2;
        DrawIcon(C, AIcons[i], RectF(gx, y + 13, gx + 17, y + 30), col);
        DrawStr(C, ALabels[i], RectF(gx + 24, y, gx + 24 + tw2 + 4, y + 43), FontBody, 10, col);
        if sel then DrawIcon(C, icCheck, RectF(gx + 24 + tw2 + 7, y + 14.5, gx + 24 + tw2 + 21, y + 28.5), col);
        AddZ(FZO, r2, AKind, i);
      end;
    y := y + 43;
  end;

begin
  cw := Min(570, ClientWidth - 32);
  x0 := (ClientWidth - cw) / 2;
  ix := x0 + 29;
  iw := cw - 58;
  y := ATop + 29;
  demo := FDraft.Provider = pvDemo;
  clipped := False;
  sv := nil;
  if ADraw then
  begin
    // 卡片本身固定在 FCardTop；内容随滚动偏移（ATop = FCardTop - 滚动量），并裁剪在卡片内
    rr := RectF(x0, FCardTop, x0 + cw, FCardTop + FCardH);
    SoftShadow(C, rr, 18, 40, 20, $26000000);
    FillRR(C, rr, 18, Pal.Canvas);
    StrokeRR(C, rr, 18, Pal.Line);
    sv := C.SaveState;
    clipped := True;
    C.IntersectClipRect(RectF(x0 + 1, FCardTop + 1, x0 + cw - 1, FCardTop + FCardH - 1));
    DrawSpaced(C, 'MAKE IT YOURS', ix, y, 13.5, FontBody, 9, 1.7, Pal.AccentText);
    DrawSpaced(C, '让 Claw 连接你的模型', ix, y + 22.5, 36, FontSerif, 24, 0.5, Pal.Text);
  end;
  y := y + 58.5;
  if ADraw then
    DrawStr(C, '选择熟悉的模型服务，把你的想法带到更远的地方。', RectF(ix, y + 9, ix + iw, y + 29.9), FontBody, 11, Pal.TextSecondary);
  y := y + 29.9 + 27;
  Lbl('连接方式', '');
  OptRow(zkProv, Ord(FDraft.Provider), ['演示助手', 'OpenAI 兼容', 'Claude API'], [icSprout, icGlobe, icClaudeApi]);

  if demo then
  begin
    y := y + 24;
    f := TFlowText.Create;
    try
      f.FontSize := 11;
      f.LineHeight := 20.9;
      f.Color := Pal.TextSecondary;
      f.Family := FontBody;
      f.Build(PlainRuns('演示模式在本地播放预设回复，方便体验界面、会话和 Markdown。真实 AI 对话需要连接模型服务。'), iw - 34 - 33);
      bh := 21 * 2 + 18 + 7 + f.Height;
      if ADraw then
      begin
        FillRR(C, RectF(ix, y, ix + iw, y + bh), 10, Pal.SageSoft);
        DrawIcon(C, icLightbulb, RectF(ix + 17, y + 21, ix + 37, y + 41), Pal.Sage);
        DrawStr(C, '先体验，再连接', RectF(ix + 50, y + 21, ix + iw - 17, y + 39), FontBody, 12, Pal.Sage);
        f.Paint(C, ix + 50, y + 21 + 18 + 7);
      end;
      y := y + bh + 24;
    finally
      f.Free;
    end;
  end
  else
  begin
    y := y + 19;
    Lbl('接口地址', 'Base URL');
    Input(EdUrl, False);
    Hint('支持服务商的 API 地址，也支持本地 Ollama 等兼容服务。');
    y := y + 19;
    Lbl('模型 ID', '');
    Input(EdModel, False);
    y := y + 19;
    if FDraft.Provider = pvOpenAI then Lbl('API Key', '本地服务可留空') else Lbl('API Key', '');
    Input(EdKey, True);
    Hint('Key 仅保存在此设备本地。');
    y := y + 21;
    rr := RectF(ix, y, ix + iw, y + 16.5);
    if ADraw then
    begin
      if Hov(OverlayBox, rr) then tw := 1 else tw := 0.85;
      DrawStr(C, '系统提示词', RectF(ix, y, ix + 200, y + 16.5), FontBody, 11, Pal.TextSecondary, False, TTextAlign.Leading,
        TTextAlign.Center, tw);
      if FAdv then
        DrawRotatedIcon(C, icChevronDown, RectF(ix + iw - 14, y + 1.25, ix + iw, y + 15.25), Pal.TextSecondary, 180)
      else
        DrawIcon(C, icChevronDown, RectF(ix + iw - 14, y + 1.25, ix + iw, y + 15.25), Pal.TextSecondary);
      AddZ(FZO, rr, zkAdv);
    end;
    y := y + 16.5;
    if FAdv then
    begin
      y := y + 9;
      if ADraw then
      begin
        rr := RectF(ix, y, ix + iw, y + 105);
        FillRR(C, rr, 7, Pal.Surface);
        StrokeRR(C, rr, 7, Pal.LineStrong);
      end;
      if APlace then
      begin
        MemoSys.SetBounds(ix + 12, y + 11, iw - 24, 83);
        MemoSys.Visible := True;
      end;
      y := y + 105;
    end;

    { Agent 模式：让模型在本机读写文件、执行命令 }
    y := y + 19;
    Lbl('Agent 模式', '可选');
    rr := RectF(ix, y, ix + iw, y + 48);
    if ADraw then
    begin
      if Hov(OverlayBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover) else FillRR(C, rr, 8, Pal.Surface);
      if FDraft.AgentEnabled then StrokeRR(C, rr, 8, Mix(Pal.Line, Pal.Accent, 0.5)) else StrokeRR(C, rr, 8, Pal.Line);
      DrawStr(C, '允许 AI 执行任务（读写文件、运行命令）', RectF(ix + 16, y, ix + iw - 70, y + 48), FontBody, 11, Pal.Text);
      trk := RectF(rr.Right - 16 - 38, y + 14, rr.Right - 16, y + 34);
      if FDraft.AgentEnabled then
      begin
        FillRR(C, trk, 10, Pal.Accent);
        knob := RectF(trk.Right - 18, trk.Top + 2, trk.Right - 2, trk.Bottom - 2);
      end
      else
      begin
        FillRR(C, trk, 10, Pal.LineStrong);
        knob := RectF(trk.Left + 2, trk.Top + 2, trk.Left + 18, trk.Bottom - 2);
      end;
      FillRR(C, knob, 8, $FFFFFFFF);
      AddZ(FZO, rr, zkAgent);
    end;
    y := y + 48;
    if FDraft.AgentEnabled then
    begin
      Hint('开启后 AI 会在本机执行命令、修改文件，请只搭配可信的模型使用。');
      y := y + 19;
      Lbl('工作目录', '命令在此目录下执行');
      Input(EdDir, False);
    end
    else
      Hint('开启后 AI 不再只是聊天，还能在本机读写文件、执行命令。');
  end;

  { 窗口标题栏 }
  y := y + 19;
  Lbl('窗口标题栏', '');
  if FDraftTb = 'windows' then tbIdx := 1 else if FDraftTb = 'macos' then tbIdx := 2 else tbIdx := 0;
  OptRow(zkTb, tbIdx, ['跟随系统', 'Windows', 'macOS'], [icMonitor, icAppWin, icAppMac]);
  Hint('仅影响桌面窗口的标题栏样式，切换立即生效。');

  if FError <> '' then
  begin
    y := y + 14;
    if ADraw then
    begin
      DrawIcon(C, icAlert, RectF(ix, y, ix + 15, y + 15), Pal.Danger);
      DrawStr(C, FError, RectF(ix + 22, y, ix + iw, y + 15), FontBody, 11, Pal.Danger);
    end;
    y := y + 15;
  end;

  { 操作行 }
  y := y + 25;
  if ADraw then HLine(C, ix, ix + iw, y, Pal.Line);
  y := y + 1 + 20;
  tw := MeasureStr('保存设置', FontBody, 12);
  bw := 16 * 2 + tw + 10 + 16;
  if ADraw then
  begin
    DrawIcon(C, icMonitor, RectF(ix, y + 13, ix + 14, y + 27), Pal.Muted);
    DrawStr(C, '网页与桌面，共用体验', RectF(ix + 19, y, ix + 260, y + 40), FontBody, 9, Pal.Muted);
    rr := RectF(ix + iw - bw, y, ix + iw, y + 40);
    if Hov(OverlayBox, rr) then FillRR(C, rr, 8, Pal.AccentHover) else FillRR(C, rr, 8, Pal.Accent);
    DrawStr(C, '保存设置', RectF(rr.Left + 16, y, rr.Left + 16 + tw + 4, y + 40), FontBody, 12, $FFFFFFFF, True);
    DrawIcon(C, icArrowRight, RectF(rr.Right - 16 - 16, y + 12, rr.Right - 16, y + 28), $FFFFFFFF);
    AddZ(FZO, rr, zkSave);
  end;
  y := y + 40;
  Result := y + 29 - ATop;
  if clipped then
  begin
    C.RestoreState(sv);
    // 关闭按钮固定在卡片右上角，不随内容滚动
    rr := RectF(ix + iw + 9 - 32, FCardTop + 29 - 5, ix + iw + 9, FCardTop + 29 + 27);
    if FModalScroll > 1 then FillRR(C, rr, 8, Pal.Canvas);
    if Hov(OverlayBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
    DrawIcon(C, icX, RectF(rr.Left + 7, rr.Top + 7, rr.Left + 25, rr.Top + 25), Pal.TextSecondary);
    AddZ(FZO, rr, zkClose);
  end;
end;

{ ---------- 搜索弹窗 ---------- }

function TClawMainForm.WalkSearch(C: TCanvas; ADraw, APlace: Boolean; ATop: Single): Single;
var
  cw, x0, ix, iw, y, ry: Single;
  rr: TRectF;
  i, n: Integer;
  conv: TClawConversation;
  snip: string;
  m: TClawMessage;
begin
  cw := Min(570, ClientWidth - 32);
  x0 := (ClientWidth - cw) / 2;
  ix := x0 + 29;
  iw := cw - 58;
  y := ATop + 29;
  if ADraw then
  begin
    rr := RectF(x0, ATop, x0 + cw, ATop + FCardH);
    SoftShadow(C, rr, 18, 40, 20, $26000000);
    FillRR(C, rr, 18, Pal.Canvas);
    StrokeRR(C, rr, 18, Pal.Line);
    DrawSpaced(C, 'SEARCH YOUR SPACE', ix, y, 13.5, FontBody, 9, 1.7, Pal.AccentText);
    DrawSpaced(C, '找到那个想法', ix, y + 22.5, 36, FontSerif, 24, 0.5, Pal.Text);
    rr := RectF(ix + iw + 9 - 32, y - 5, ix + iw + 9, y + 27);
    if Hov(OverlayBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
    DrawIcon(C, icX, RectF(rr.Left + 7, rr.Top + 7, rr.Left + 25, rr.Top + 25), Pal.TextSecondary);
    AddZ(FZO, rr, zkClose);
  end;
  y := y + 58.5 + 25;
  if ADraw then
  begin
    rr := RectF(ix, y, ix + iw, y + 45);
    FillRR(C, rr, 8, Pal.Surface);
    StrokeRR(C, rr, 8, Pal.LineStrong);
    DrawIcon(C, icSearch, RectF(ix + 14, y + 13, ix + 33, y + 32), Pal.Muted);
  end;
  if APlace then
  begin
    EdSearch.SetBounds(ix + 14 + 19 + 11, y + 10, iw - 14 - 19 - 11 - 14, 25);
    EdSearch.Visible := True;
  end;
  y := y + 45 + 13;
  n := Min(5, FResults.Count);
  if n = 0 then
  begin
    if ADraw then
    begin
      DrawIcon(C, icSearch, RectF(ix + iw / 2 - 12.5, y + 32, ix + iw / 2 + 12.5, y + 57), Pal.Muted);
      if EdSearch.Text <> '' then snip := '没有找到相关对话，换个关键词试试。'
      else snip := '开始第一段对话后，就能在这里找到它。';
      DrawStr(C, snip, RectF(ix, y + 74, ix + iw, y + 90), FontBody, 11, Pal.Muted, False, TTextAlign.Center);
    end;
    y := y + 122;
  end
  else
  begin
    for i := 0 to n - 1 do
    begin
      conv := FResults[i];
      ry := y + i * 64;
      rr := RectF(ix, ry, ix + iw, ry + 64);
      if ADraw then
      begin
        if Hov(OverlayBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
        DrawIcon(C, icMessage, RectF(ix + 10, ry + 23.5, ix + 27, ry + 40.5), Pal.TextSecondary);
        DrawStr(C, Ellipsize(conv.Title, FontBody, 12, iw - 100), RectF(ix + 39, ry + 13, ix + iw - 40, ry + 31), FontBody, 12, Pal.Text);
        snip := '文本附件对话';
        for m in conv.Messages do
          if m.IsUser then
          begin
            snip := Copy(StringReplace(StringReplace(m.Content, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]), 1, 90);
            Break;
          end;
        DrawStr(C, Ellipsize(snip, FontBody, 10, iw - 100), RectF(ix + 39, ry + 36, ix + iw - 40, ry + 51), FontBody, 10, Pal.Muted);
        DrawIcon(C, icArrowRight, RectF(ix + iw - 10 - 15, ry + 24.5, ix + iw - 10, ry + 39.5), Pal.TextSecondary);
        AddZ(FZO, rr, zkResult, 0, conv.Id);
      end;
    end;
    y := y + n * 64;
  end;
  Result := y + 29 - ATop;
end;

{ ---------- 删除确认弹窗 ---------- }

function TClawMainForm.WalkDelete(C: TCanvas; ADraw: Boolean; ATop: Single): Single;
var
  cw, x0, ix, iw, y, w1, w2: Single;
  rr, r1, r2: TRectF;
begin
  cw := Min(400, ClientWidth - 32);
  x0 := (ClientWidth - cw) / 2;
  ix := x0 + 29;
  iw := cw - 58;
  y := ATop + 29;
  if ADraw then
  begin
    rr := RectF(x0, ATop, x0 + cw, ATop + FCardH);
    SoftShadow(C, rr, 18, 40, 20, $26000000);
    FillRR(C, rr, 18, Pal.Canvas);
    StrokeRR(C, rr, 18, Pal.Line);
    DrawStr(C, '删除这段对话？', RectF(ix, y, ix + iw - 30, y + 28.5), FontBody, 19, Pal.Text);
    rr := RectF(ix + iw + 9 - 32, y - 5, ix + iw + 9, y + 27);
    if Hov(OverlayBox, rr) then FillRR(C, rr, 8, Pal.SurfaceHover);
    DrawIcon(C, icX, RectF(rr.Left + 7, rr.Top + 7, rr.Left + 25, rr.Top + 25), Pal.TextSecondary);
    AddZ(FZO, rr, zkClose);
  end;
  y := y + 28.5 + 9;
  if ADraw then
    DrawStr(C, '对话将从此设备移除。需要保留的内容，可以先导出。', RectF(ix, y, ix + iw, y + 20.9), FontBody, 11, Pal.TextSecondary);
  y := y + 20.9 + 27;
  w1 := 14 * 2 + MeasureStr('保留对话', FontBody, 14);
  w2 := 14 * 2 + MeasureStr('删除对话', FontBody, 14);
  if ADraw then
  begin
    r2 := RectF(ix + iw - w2, y, ix + iw, y + 32);
    r1 := RectF(r2.Left - 9 - w1, y, r2.Left - 9, y + 32);
    if Hov(OverlayBox, r1) then FillRR(C, r1, 8, WithAlpha(PickC(Pal.IsDark, $FFFFFFFF, $FF000000), 0.10))
    else FillRR(C, r1, 8, WithAlpha(PickC(Pal.IsDark, $FFFFFFFF, $FF000000), 0.06));
    DrawStr(C, '保留对话', r1, FontBody, 14, Pal.Text, False, TTextAlign.Center);
    AddZ(FZO, r1, zkKeep);
    if Hov(OverlayBox, r2) then FillRR(C, r2, 8, $FFB91C1C) else FillRR(C, r2, 8, $FFDC2626);
    DrawStr(C, '删除对话', r2, FontBody, 14, $FFFFFFFF, True, TTextAlign.Center);
    AddZ(FZO, r2, zkDelete);
  end;
  y := y + 32;
  Result := y + 29 - ATop;
end;

{ ---------- 键盘 / 滚轮 / 定时器 / 关闭 ---------- }

procedure TClawMainForm.FormKey(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
begin
  if (Key = vkEscape) and (CtxMenu <> nil) and CtxMenu.Visible then
  begin
    CtxMenu.Dismiss;
    Key := 0;
    Exit;
  end;
  if (Key = vkEscape) and (FModal > 0) then
  begin
    CloseModal;
    Key := 0;
    Exit;
  end;
  if (ssCtrl in Shift) and (Key = vkK) then
  begin
    if FModal = 2 then CloseModal else OpenModal(2);
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = vkN) then
  begin
    DoNewChat;
    Key := 0;
  end;
end;

procedure TClawMainForm.FormWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
  if FModal = 1 then
  begin
    if FModalMax > 0 then ScrollModalTo(FModalScroll - WheelDelta / 2);
    Handled := True;
    Exit;
  end;
  if (FModal = 0) and SideBox.Visible and SideBox.Hover and (SideBox.MouseY > 352) and (SideBox.MouseY < SideBox.Height - SIDE_BOTTOM) then
  begin
    FListScroll := Max(0, FListScroll - WheelDelta / 3);
    SideBox.Repaint;
    Handled := True;
  end;
end;

procedure TClawMainForm.TickTimer(Sender: TObject);
begin
  AnimMs := FSw.ElapsedMilliseconds;
  if FStreamer <> nil then
  begin
    if FSw.ElapsedMilliseconds - FLastAutoSave > 3000 then SafeSave;   // 流式输出期间定时保存
    SideBox.Repaint;
    if (FViews.Count > 0) and ChatScroll.Visible then FViews.Last.Repaint;
  end;
  if ComposerWelcome.Visible and (ComposerWelcome.Height <> FLastCompW) then
  begin
    FLastCompW := ComposerWelcome.Height;
    WelcomeBox.Repaint;
  end;
  if ComposerChat.Visible and (ComposerChat.Height <> FLastCompC) then DoLayout;
end;

procedure TClawMainForm.FormShown(Sender: TObject);
var
  i: Integer;
begin
  SetCaptionHitTest(TitleCaptionHit);
  if EnableNativeResize(Self) then
  begin
    // 系统原生边缘缩放已生效，隐藏自制手柄
    for i := 0 to 7 do FGrips[i].Visible := False;
  end
  else
    FitToWorkArea;
end;

procedure TClawMainForm.FormClosing(Sender: TObject; var Action: TCloseAction);
begin
  AnimTimer.Enabled := False;
  // 先保存（含正在生成的半截回复，按“已停止”存），再停流；取消过程出任何问题都不影响已落盘的数据
  if FStreamMsg <> nil then
    if FStreamMsg.Status = msStreaming then FStreamMsg.Status := msStopped;
  SafeSave;
  FStreamMsg := nil;
  if FStreamer <> nil then
  begin
    try
      FStreamer.Cancel;
    except
    end;
    FStreamer := nil;
  end;
  SafeSave;
end;

end.

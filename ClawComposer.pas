unit ClawComposer;

{ 输入框：圆角 18 的卡片，内含 TMemo（外观隐藏，由本控件自绘边框/占位符/工具栏/发送按钮），
  对应原项目 App.tsx 的 Composer。 }

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math, System.Generics.Collections,
  System.IOUtils, FMX.Types, FMX.Controls, FMX.Graphics, FMX.StdCtrls, FMX.Memo, FMX.ScrollBox,
  FMX.Controls.Presentation, FMX.Dialogs, FMX.Forms, FMX.Memo.Types,
  ClawTheme, ClawIcons, ClawText, ClawModel, ClawUI;

type
  TSendEvent = reference to procedure(const AText: string; const AFiles: TArray<TAttachment>);
  TNoticeEvent = reference to procedure(const AMsg: string);

  TZoneId = (zNone, zPlus, zModel, zSend, zChipX, zLink);
  TZone = record
    R: TRectF;
    Id: TZoneId;
    Idx: Integer;
  end;

  TClawComposer = class(TControl)
  public
    const Pad = 24;
  private
    FMemo: TMemo;
    FAtts: TList<TAttachment>;
    FBusy, FFocused, FDemo: Boolean;
    FModelText: string;
    FMinText: Single;
    FInnerH: Single;
    FZones: TList<TZone>;
    FHoverZone: Integer;
    FOnSend: TSendEvent;
    FOnStop, FOnSettings: TNotifyEvent;
    FOnNotice: TNoticeEvent;
    procedure MemoApplyStyle(Sender: TObject);
    procedure MemoChange(Sender: TObject);
    procedure MemoKeyDown(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
    procedure MemoEnter(Sender: TObject);
    procedure MemoExit(Sender: TObject);
    function CanSend: Boolean;
    procedure DoSend;
    procedure AddFiles;
    function ChipsH: Single;
    function TextH: Single;
    procedure UpdateGeometry;
    function ZoneAt(X, Y: Single): Integer;
    procedure AddZone(const R: TRectF; AId: TZoneId; AIdx: Integer = 0);
  protected
    procedure Paint; override;
    procedure Loaded; override;
    procedure Resize; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure DoMouseLeave; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { 把输入卡片的“可见区域”放在 ALeft/ATop/AWidth；返回可见区域总高度（输入卡 + 说明行） }
    function Place(ALeft, ATop, AWidth: Single): Single;
    procedure Configure(ADemo: Boolean; const AModelText: string; AMinText: Single);
    procedure SetBusy(AValue: Boolean);
    procedure SetText(const S: string);
    procedure FocusInput;
    procedure AttachMenu(ARequest: TEditMenuRequest);
    property OnSend: TSendEvent read FOnSend write FOnSend;
    property OnStop: TNotifyEvent read FOnStop write FOnStop;
    property OnSettings: TNotifyEvent read FOnSettings write FOnSettings;
    property OnNotice: TNoticeEvent read FOnNotice write FOnNotice;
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

procedure FlatStyleHook(AControl: TStyledControl);

implementation

const
  MEMO_TEXT_INSET = 3;   // TMemo 样式自带的顶部内边距（文字第一行距 TMemo 上沿的距离）
  PLACEHOLDER_DY = 0;    // 占位符微调：运行后若占位符仍比光标低/高，只改这里（正数向下，负数向上）

function OpacityOf(AOn: Boolean): Single;
begin
  if AOn then Result := 1 else Result := 0.45;
end;

procedure FlatStyleHook(AControl: TStyledControl);
var
  o: TFmxObject;
  names: TArray<string>;
  n: string;
begin
  names := TArray<string>.Create('background', 'bg', 'rect', 'focusedBackground');
  for n in names do
  begin
    o := AControl.FindStyleResource(n);
    if o is TControl then
    begin
      TControl(o).Opacity := 0;
      TControl(o).Visible := False;
    end;
  end;
end;

constructor TClawComposer.Create(AOwner: TComponent);
begin
  inherited;
  FAtts := TList<TAttachment>.Create;
  FZones := TList<TZone>.Create;
  FHoverZone := -1;
  FMinText := 66;
  HitTest := True;
  FMemo := TMemo.Create(Self);
  FMemo.Parent := Self;
  FMemo.Stored := False;   // 内部子控件由本控件自己创建，不写进 .fmx
  FMemo.Visible := not (csDesigning in ComponentState);   // 设计期只看自绘外观，不盖一个裸 TMemo
  FMemo.StyledSettings := [];
  FMemo.TextSettings.Font.Family := FontBody;
  FMemo.TextSettings.Font.Size := 13;
  FMemo.TextSettings.FontColor := Pal.Text;
  FMemo.WordWrap := True;
  FMemo.ShowScrollBars := False;
  FMemo.MaxLength := 150000;
  FMemo.OnApplyStyleLookup := MemoApplyStyle;
  FMemo.OnChangeTracking := MemoChange;
  FMemo.OnKeyDown := MemoKeyDown;
  FMemo.OnEnter := MemoEnter;
  FMemo.OnExit := MemoExit;
  EnsureMemoLine(FMemo);
end;

destructor TClawComposer.Destroy;
begin
  FAtts.Free;
  FZones.Free;
  inherited;
end;

procedure TClawComposer.Loaded;
begin
  inherited;
  UpdateGeometry;   // 从 .fmx 载入后（含设计期）按当前宽度算出输入卡片的高度
end;

procedure TClawComposer.Resize;
begin
  inherited;
  if csDesigning in ComponentState then UpdateGeometry;   // 设计期拖动宽度时，高度跟着变
end;

procedure TClawComposer.MemoApplyStyle(Sender: TObject);
begin
  FlatStyleHook(FMemo);
end;

procedure TClawComposer.MemoChange(Sender: TObject);
begin
  UpdateGeometry;
  Repaint;
end;

procedure TClawComposer.MemoEnter(Sender: TObject);
begin
  EnsureMemoLine(FMemo);
  FFocused := True;
  Repaint;
end;

procedure TClawComposer.MemoExit(Sender: TObject);
begin
  FFocused := False;
  Repaint;
end;

procedure TClawComposer.MemoKeyDown(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
begin
  if (Key = vkReturn) and (not (ssShift in Shift)) and (not (ssCtrl in Shift)) then
  begin
    Key := 0;
    KeyChar := #0;
    DoSend;
  end;
end;

function TClawComposer.CanSend: Boolean;
begin
  Result := (Trim(FMemo.Text) <> '') or (FAtts.Count > 0);
end;

procedure TClawComposer.DoSend;
var
  t: string;
  arr: TArray<TAttachment>;
begin
  if FBusy or (not CanSend) then Exit;
  t := Trim(FMemo.Text);
  arr := FAtts.ToArray;
  FMemo.Text := '';
  EnsureMemoLine(FMemo);
  FAtts.Clear;
  UpdateGeometry;
  Repaint;
  if Assigned(FOnSend) then FOnSend(t, arr);
end;

procedure TClawComposer.AddFiles;
var
  dlg: TOpenDialog;
  i: Integer;
  fn, txt: string;
  a: TAttachment;
begin
  dlg := TOpenDialog.Create(nil);
  try
    dlg.Options := [TOpenOption.ofAllowMultiSelect, TOpenOption.ofFileMustExist];
    dlg.Filter := '文本与源码文件|*.txt;*.md;*.json;*.csv;*.js;*.jsx;*.ts;*.tsx;*.py;*.html;*.css;*.xml;*.yaml;*.yml;*.log;*.sql;*.sh;*.rs;*.go;*.java;*.c;*.cpp;*.pas;*.dpr|所有文件|*.*';
    if not dlg.Execute then Exit;
    for i := 0 to dlg.Files.Count - 1 do
    begin
      fn := dlg.Files[i];
      if FAtts.Count >= 4 then
      begin
        if Assigned(FOnNotice) then FOnNotice('每条消息最多添加 4 个文本附件。');
        Break;
      end;
      if TFile.GetSize(fn) > 200000 then
      begin
        if Assigned(FOnNotice) then FOnNotice(ExtractFileName(fn) + ' 超过 200 KB，请选择更小的文本文件。');
        Continue;
      end;
      try
        txt := TFile.ReadAllText(fn, TEncoding.UTF8);
        if Pos(#0, txt) > 0 then
        begin
          if Assigned(FOnNotice) then FOnNotice(ExtractFileName(fn) + ' 不是可读取的文本文件。');
          Continue;
        end;
        a.Id := NewId;
        a.Name := ExtractFileName(fn);
        a.Text := txt;
        a.Size := TFile.GetSize(fn);
        FAtts.Add(a);
      except
        if Assigned(FOnNotice) then FOnNotice('无法读取 ' + ExtractFileName(fn) + '。');
      end;
    end;
  finally
    dlg.Free;
  end;
  UpdateGeometry;
  Repaint;
end;

function TClawComposer.ChipsH: Single;
begin
  if FAtts.Count > 0 then Result := 26 + 10 else Result := 0;
end;

function TClawComposer.TextH: Single;
var
  ch: Single;
begin
  ch := 0;
  try
    ch := FMemo.ContentBounds.Height;
  except
    ch := 0;
  end;
  Result := Min(180, Max(FMinText, ch + 16));
end;

procedure TClawComposer.UpdateGeometry;
var
  th, w: Single;
begin
  w := Width - 2 * Pad;
  if w <= 0 then Exit;
  th := TextH;
  FInnerH := 17 + ChipsH + th + 5 + 32 + 11 + 2;
  FMemo.SetBounds(Pad + 16, Pad + 17 + ChipsH, w - 32, th - 8);
  Height := Pad + FInnerH + 11 + 15;
end;

function TClawComposer.Place(ALeft, ATop, AWidth: Single): Single;
begin
  SetBounds(ALeft - Pad, ATop - Pad, AWidth + 2 * Pad, 100);
  UpdateGeometry;
  Result := FInnerH + 11 + 15;
end;

procedure TClawComposer.Configure(ADemo: Boolean; const AModelText: string; AMinText: Single);
begin
  FDemo := ADemo;
  FModelText := AModelText;
  FMinText := AMinText;
  FMemo.TextSettings.FontColor := Pal.Text;
  UpdateGeometry;
  Repaint;
end;

procedure TClawComposer.SetBusy(AValue: Boolean);
begin
  FBusy := AValue;
  FMemo.Enabled := not AValue;
  Repaint;
end;

procedure TClawComposer.SetText(const S: string);
begin
  FMemo.Text := S;
  EnsureMemoLine(FMemo);
  UpdateGeometry;
  Repaint;
end;

procedure TClawComposer.AttachMenu(ARequest: TEditMenuRequest);
begin
  TClawEditMenuHook.Create(FMemo, ARequest);
end;

procedure TClawComposer.FocusInput;
begin
  if FMemo.CanFocus then FMemo.SetFocus;
end;

procedure TClawComposer.AddZone(const R: TRectF; AId: TZoneId; AIdx: Integer);
var
  z: TZone;
begin
  z.R := R;
  z.Id := AId;
  z.Idx := AIdx;
  FZones.Add(z);
end;

procedure TClawComposer.Paint;
var
  c: TCanvas;
  inner, r, btn, mb: TRectF;
  x, y, w, tw, hintW: Single;
  i: Integer;
  a: TAttachment;
  ring: TAlphaColor;
  capY, lineH, phY: Single;
  sendOn: Boolean;
  hov: TZoneId;
  p1, p2: string;
begin
  c := Canvas;
  FZones.Clear;
  inner := RectF(Pad, Pad, Width - Pad, Pad + FInnerH);
  SoftShadow(c, inner, 18, 24, 6, WithAlpha(Pal.Text, 0.07));
  FillRR(c, inner, 18, Pal.Surface);
  if FFocused then
  begin
    FillRR(c, RectF(inner.Left - 3, inner.Top - 3, inner.Right + 3, inner.Bottom + 3), 21, WithAlpha(Pal.AccentSoft, 0.5), 0.0);
    c.Stroke.Kind := TBrushKind.Solid;
    c.Stroke.Color := WithAlpha(Pal.AccentSoft, 0.5);
    c.Stroke.Thickness := 3;
    c.DrawRect(RectF(inner.Left - 1.5, inner.Top - 1.5, inner.Right + 1.5, inner.Bottom + 1.5), 19.5, 19.5, AllCorners, 1);
    ring := Mix(Pal.Line, Pal.Accent, 0.5);
  end
  else
    ring := Pal.LineStrong;
  StrokeRR(c, inner, 18, ring);

  // 附件 chips
  if FAtts.Count > 0 then
  begin
    x := inner.Left + 16;
    y := inner.Top + 17;
    for i := 0 to FAtts.Count - 1 do
    begin
      a := FAtts[i];
      tw := Min(180, MeasureStr(a.Name, FontBody, 10));
      r := RectF(x, y, x + 8 + 14 + 6 + tw + 6 + 12 + 8, y + 26);
      FillRR(c, r, 6, Pal.SurfaceHover);
      DrawIcon(c, icFileText, RectF(r.Left + 8, r.Top + 6, r.Left + 22, r.Top + 20), Pal.TextSecondary);
      DrawStr(c, a.Name, RectF(r.Left + 28, r.Top, r.Left + 28 + tw, r.Bottom), FontBody, 10, Pal.TextSecondary);
      DrawIcon(c, icX, RectF(r.Right - 8 - 12, r.Top + 7, r.Right - 8, r.Top + 19), Pal.Muted);
      AddZone(RectF(r.Right - 22, r.Top, r.Right, r.Bottom), zChipX, i);
      x := r.Right + 6;
    end;
  end;

  // 占位符：TMemo 第一行文字的行高是字体自然行高（不是网页里的 23.4px），
  // 所以占位符也按同样的行高、从 TMemo 文字起点处绘制，才能和光标垂直对齐。
  if Trim(FMemo.Text) = '' then
  begin
    c.Font.Family := FontBody;
    c.Font.Size := 13;
    lineH := c.TextHeight('国Ag');
    phY := FMemo.Position.Y + MEMO_TEXT_INSET + PLACEHOLDER_DY;
    DrawStr(c, '有什么想法？从这里开始…', RectF(FMemo.Position.X + 5, phY, inner.Right - 16, phY + lineH),
      FontBody, 13, Pal.Muted);
  end;

  // 工具栏
  y := inner.Bottom - 2 - 11 - 32;
  hov := zNone;
  if (FHoverZone >= 0) and (FHoverZone < FZones.Count) then hov := FZones[FHoverZone].Id;
  btn := RectF(inner.Left + 16, y + 2, inner.Left + 16 + 28, y + 30);
  AddZone(btn, zPlus);
  if FBusy then
    DrawIcon(c, icPlus, RectF(btn.Left + 4, btn.Top + 4, btn.Right - 4, btn.Bottom - 4), Pal.TextSecondary, 0.4)
  else
  begin
    if FHoverZone = FZones.Count - 1 then FillRR(c, btn, 8, Pal.SurfaceHover);
    DrawIcon(c, icPlus, RectF(btn.Left + 4, btn.Top + 4, btn.Right - 4, btn.Bottom - 4), Pal.TextSecondary);
  end;
  c.Stroke.Kind := TBrushKind.Solid;
  c.Stroke.Color := Pal.Line;
  c.Stroke.Thickness := 1;
  c.DrawLine(PointF(btn.Right + 9.5, y + 9.5), PointF(btn.Right + 9.5, y + 22.5), 1);
  x := btn.Right + 9 + 1 + 9;
  tw := Min(240, MeasureStr(FModelText, FontBody, 10));
  mb := RectF(x, y + 3, x + 7 + 5 + 7 + tw + 7 + 13 + 7, y + 29);
  AddZone(mb, zModel);
  if (not FBusy) and (FHoverZone = FZones.Count - 1) then FillRR(c, mb, 6, Pal.SurfaceHover);
  if FDemo then FillDot(c, mb.Left + 7 + 2.5, mb.Top + 13, 2.5, Pal.Accent)
  else FillDot(c, mb.Left + 7 + 2.5, mb.Top + 13, 2.5, Pal.Sage);
  DrawStr(c, FModelText, RectF(mb.Left + 19, mb.Top, mb.Left + 19 + tw + 4, mb.Bottom), FontBody, 10, Pal.TextSecondary);
  DrawIcon(c, icChevronDown, RectF(mb.Right - 7 - 13, mb.Top + 6.5, mb.Right - 7, mb.Top + 19.5), Pal.TextSecondary);

  // 发送 / 停止
  btn := RectF(inner.Right - 16 - 32, y, inner.Right - 16, y + 32);
  AddZone(btn, zSend);
  sendOn := FBusy or CanSend;
  if FBusy then
  begin
    FillRR(c, btn, 10, WithAlpha(Pal.Text, 0.10));
    DrawIcon(c, icSquare, RectF(btn.Left + 8.5, btn.Top + 8.5, btn.Right - 8.5, btn.Bottom - 8.5), Pal.Text, 1, True);
  end
  else
  begin
    if sendOn and (FHoverZone = FZones.Count - 1) then FillRR(c, btn, 10, Pal.AccentHover)
    else FillRR(c, btn, 10, Pal.Accent, OpacityOf(sendOn));
    DrawIcon(c, icArrowUp, RectF(btn.Left + 6.5, btn.Top + 6.5, btn.Right - 6.5, btn.Bottom - 6.5), $FFFFF9F1,
      OpacityOf(sendOn), False, 2.3 / 2);
  end;
  hintW := MeasureStr('发送', FontBody, 9) + 4 + 12;
  DrawIcon(c, icCornerDownLeft, RectF(btn.Left - 9 - hintW, y + 10, btn.Left - 9 - hintW + 12, y + 22), Pal.Muted);
  DrawStr(c, '发送', RectF(btn.Left - 9 - hintW + 16, y, btn.Left - 9, y + 32), FontBody, 9, Pal.Muted);

  // 说明行
  capY := inner.Bottom + 11;
  x := inner.Left + 3;
  if FDemo then
  begin
    p1 := '当前为离线演示。';
    DrawStr(c, p1, RectF(x, capY, x + 200, capY + 14), FontBody, 9, Pal.Muted);
    x := x + MeasureStr(p1, FontBody, 9) + 3;
    p2 := '连接你的模型';
    tw := MeasureStr(p2, FontBody, 9);
    DrawStr(c, p2, RectF(x, capY, x + tw + 4, capY + 14), FontBody, 9, Pal.AccentText);
    DrawIcon(c, icArrowRight, RectF(x + tw + 3, capY + 1.5, x + tw + 14, capY + 12.5), Pal.AccentText);
    AddZone(RectF(x - 2, capY - 2, x + tw + 16, capY + 16), zLink);
  end
  else
    DrawStr(c, 'AI 的回答可能有误，请核实重要信息。', RectF(x, capY, x + 400, capY + 14), FontBody, 9, Pal.Muted);
  DrawStr(c, 'Shift + Enter 换行', RectF(inner.Right - 3 - 200, capY, inner.Right - 3, capY + 14), FontBody, 9, Pal.Muted,
    False, TTextAlign.Trailing, TTextAlign.Center, 0.8);
end;

function TClawComposer.ZoneAt(X, Y: Single): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := FZones.Count - 1 downto 0 do
    if FZones[i].R.Contains(PointF(X, Y)) then Exit(i);
end;

procedure TClawComposer.MouseMove(Shift: TShiftState; X, Y: Single);
var
  z: Integer;
begin
  inherited;
  z := ZoneAt(X, Y);
  if z <> FHoverZone then
  begin
    FHoverZone := z;
    Repaint;
  end;
  if z >= 0 then Cursor := crHandPoint else Cursor := crDefault;
end;

procedure TClawComposer.DoMouseLeave;
begin
  inherited;
  FHoverZone := -1;
  Repaint;
end;

procedure TClawComposer.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  z: Integer;
  zn: TZone;
begin
  inherited;
  if Button <> TMouseButton.mbLeft then Exit;
  z := ZoneAt(X, Y);
  if z < 0 then
  begin
    FocusInput;
    Exit;
  end;
  zn := FZones[z];
  case zn.Id of
    zPlus: if not FBusy then AddFiles;
    zModel: if (not FBusy) and Assigned(FOnSettings) then FOnSettings(Self);
    zLink: if Assigned(FOnSettings) then FOnSettings(Self);
    zSend:
      if FBusy then
      begin
        if Assigned(FOnStop) then FOnStop(Self);
      end
      else
        DoSend;
    zChipX:
      begin
        FAtts.Delete(zn.Idx);
        UpdateGeometry;
        Repaint;
      end;
  end;
end;

initialization
  RegisterFmxClasses([TClawComposer]);

end.

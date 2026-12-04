unit ClawIcons;

{ Lucide 图标（与原项目使用的 lucide-react 同款路径）+ Claw 太阳花标记。
  内置一个 SVG path 解析器（M L H V C S Q A Z 及相对命令），直接绘制到 FMX Canvas。 }

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Math, FMX.Graphics;

type
  TClawIcon = (icPlus, icSearch, icMessage, icStar, icSettings, icMoon, icSun, icPanelClose, icPanelOpen,
    icArrowUp, icArrowRight, icArrowDown, icChevronDown, icCopy, icRotate, icDownload, icCode, icLightbulb,
    icBook, icFeather, icSprout, icCornerDownLeft, icTrash, icX, icCheck, icSquare, icFileText, icMonitor,
    icMinus, icMaximize, icEye, icEyeOff, icGlobe, icAlert, icClaw, icAppWin, icAppMac, icClaudeApi);

procedure DrawIcon(ACanvas: TCanvas; AIcon: TClawIcon; const ARect: TRectF; AColor: TAlphaColor;
  AOpacity: Single = 1; AFilled: Boolean = False; AStrokeScale: Single = 1);

implementation

uses
  ClawLogo;

type
  TIconSpec = record
    Path: string;
    VB: Single;
    SW: Single;
  end;

function Spec(AIcon: TClawIcon): TIconSpec;
begin
  Result.VB := 24;
  Result.SW := 2;
  case AIcon of
    icPlus: Result.Path := 'M5 12h14 M12 5v14';
    icSearch: Result.Path := 'O11 11 8 M21 21l-4.3-4.3';
    icMessage: Result.Path := 'M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z';
    icStar: Result.Path := 'M12 2.3l3.09 6.26 6.91 1.01-5 4.87 1.18 6.88L12 17.77l-6.18 3.25L7 14.14 2 9.27l6.91-1.01z';
    icSettings: Result.Path := 'M20 7h-9 M14 17H5 O17 17 3 O7 7 3';
    icMoon: Result.Path := 'M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z';
    icSun: Result.Path := 'O12 12 4 M12 2v2 M12 20v2 M4.93 4.93l1.41 1.41 M17.66 17.66l1.41 1.41 M2 12h2 M20 12h2 M6.34 17.66l-1.41 1.41 M19.07 4.93l-1.41 1.41';
    icPanelClose: Result.Path := 'B3 3 18 18 2 M9 3v18 M16 15l-3-3 3-3';
    icPanelOpen: Result.Path := 'B3 3 18 18 2 M9 3v18 M14 9l3 3-3 3';
    icArrowUp: Result.Path := 'M5 12l7-7 7 7 M12 19V5';
    icArrowDown: Result.Path := 'M12 5v14 M19 12l-7 7-7-7';
    icArrowRight: Result.Path := 'M5 12h14 M12 5l7 7-7 7';
    icChevronDown: Result.Path := 'M6 9l6 6 6-6';
    icCopy: Result.Path := 'B8 8 14 14 2 M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2';
    icRotate: Result.Path := 'M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8 M3 3v5h5';
    icDownload: Result.Path := 'M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4 M7 10l5 5 5-5 M12 15V3';
    icCode: Result.Path := 'M16 18l6-6-6-6 M8 6l-6 6 6 6';
    icLightbulb: Result.Path := 'M15 14c.2-1 .7-1.7 1.5-2.5 1-.9 1.5-2.2 1.5-3.5A6 6 0 0 0 6 8c0 1 .2 2.2 1.5 3.5.7.7 1.3 1.5 1.5 2.5 M9 18h6 M10 22h4';
    icBook: Result.Path := 'M12 7v14 M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z';
    icFeather: Result.Path := 'M12.67 19a2 2 0 0 0 1.416-.588l6.154-6.172a6 6 0 0 0-8.49-8.49L5.586 9.914A2 2 0 0 0 5 11.328V18a1 1 0 0 0 1 1z M16 8L2 22 M17.5 15H9';
    icSprout: Result.Path := 'M7 20h10 M10 20c5.5-2.5.8-6.4 3-10 M9.5 9.4c1.1.8 1.8 2.2 2.3 3.7-2 .4-3.5.4-4.8-.3-1.2-.6-2.3-1.9-3-4.2 2.8-.5 4.4 0 5.5.8z M14.1 6a7 7 0 0 0-1.1 4c1.9-.1 3.3-.6 4.3-1.4 1-1 1.6-2.3 1.7-4.6-2.7.1-4 1-4.9 2z';
    icCornerDownLeft: Result.Path := 'M20 4v7a4 4 0 0 1-4 4H4 M9 10l-5 5 5 5';
    icTrash: Result.Path := 'M3 6h18 M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6 M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2';
    icX: Result.Path := 'M18 6L6 18 M6 6l12 12';
    icCheck: Result.Path := 'M20 6L9 17l-5-5';
    icSquare: Result.Path := 'B4 4 16 16 3';
    icFileText: Result.Path := 'M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z M14 2v4a2 2 0 0 0 2 2h4 M10 9H8 M16 13H8 M16 17H8';
    icMonitor: Result.Path := 'B2 3 20 14 2 M8 21h8 M12 17v4';
    icMinus: Result.Path := 'M5 12h14';
    icMaximize: Result.Path := 'M15 3h6v6 M9 21H3v-6 M21 3l-7 7 M3 21l7-7';
    icEye: Result.Path := 'M2 12s3-7 10-7 10 7 10 7-3 7-10 7-10-7-10-7Z O12 12 3';
    icEyeOff: Result.Path := 'M2 12s3-7 10-7 10 7 10 7-3 7-10 7-10-7-10-7Z O12 12 3 M3 3l18 18';
    icGlobe: Result.Path := 'O12 12 10 M12 2a14.5 14.5 0 0 0 0 20 14.5 14.5 0 0 0 0-20 M2 12h20';
    icAlert: Result.Path := 'O12 12 10 M12 8v4 M12 16h.01';
    icAppWin: Result.Path := 'B2 4 20 16 2 M10 4v4 M2 8h20 M6 4v4';
    icAppMac: Result.Path := 'B2 4 20 16 2 M6 8h.01 M10 8h.01 M14 8h.01';
    icClaw:
      begin
        Result.VB := 64;
        Result.SW := 3.2;
        Result.Path := 'M32 8v48M8 32h48M15 15l34 34M15 49l34-34M22.8 9.8l18.4 44.4M9.8 22.8l44.4 18.4M9.8 41.2l44.4-18.4M22.8 54.2l18.4-44.4';
      end;
  end;
end;

type
  TBuilder = class
  private
    FPath: TPathData;
    FOx, FOy, FS: Single;
  public
    constructor Create(APath: TPathData; AOx, AOy, AScale: Single);
    function P(x, y: Single): TPointF;
    procedure MoveTo(x, y: Single);
    procedure LineTo(x, y: Single);
    procedure CubicTo(x1, y1, x2, y2, x, y: Single);
    procedure ArcTo(x1, y1, rx, ry, phi: Single; fa, fs: Boolean; x2, y2: Single);
    procedure Close;
  end;

constructor TBuilder.Create(APath: TPathData; AOx, AOy, AScale: Single);
begin
  FPath := APath;
  FOx := AOx;
  FOy := AOy;
  FS := AScale;
end;

function TBuilder.P(x, y: Single): TPointF;
begin
  Result := PointF(FOx + x * FS, FOy + y * FS);
end;

procedure TBuilder.MoveTo(x, y: Single);
begin
  FPath.MoveTo(P(x, y));
end;

procedure TBuilder.LineTo(x, y: Single);
begin
  FPath.LineTo(P(x, y));
end;

procedure TBuilder.CubicTo(x1, y1, x2, y2, x, y: Single);
begin
  FPath.CurveTo(P(x1, y1), P(x2, y2), P(x, y));
end;

procedure TBuilder.Close;
begin
  FPath.ClosePath;
end;

procedure TBuilder.ArcTo(x1, y1, rx, ry, phi: Single; fa, fs: Boolean; x2, y2: Single);
var
  cs, sn, dx2, dy2, x1p, y1p, lam, num, den, co, cxp, cyp, cx, cy: Double;
  th1, dth, delta, t, a, ca, sa, cb, sb: Double;
  n, i: Integer;
  ux, uy, vx, vy: Double;
  function Rot(px, py: Double): TPointF;
  begin
    Result := P(cs * px - sn * py + cx, sn * px + cs * py + cy);
  end;
begin
  if (rx = 0) or (ry = 0) then
  begin
    LineTo(x2, y2);
    Exit;
  end;
  rx := Abs(rx);
  ry := Abs(ry);
  cs := Cos(DegToRad(phi));
  sn := Sin(DegToRad(phi));
  dx2 := (x1 - x2) / 2;
  dy2 := (y1 - y2) / 2;
  x1p := cs * dx2 + sn * dy2;
  y1p := -sn * dx2 + cs * dy2;
  lam := (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry);
  if lam > 1 then
  begin
    rx := rx * Sqrt(lam);
    ry := ry * Sqrt(lam);
  end;
  num := rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p;
  den := rx * rx * y1p * y1p + ry * ry * x1p * x1p;
  if den = 0 then
  begin
    LineTo(x2, y2);
    Exit;
  end;
  co := Sqrt(Max(0, num / den));
  if fa = fs then co := -co;
  cxp := co * rx * y1p / ry;
  cyp := -co * ry * x1p / rx;
  cx := cs * cxp - sn * cyp + (x1 + x2) / 2;
  cy := sn * cxp + cs * cyp + (y1 + y2) / 2;
  ux := (x1p - cxp) / rx;
  uy := (y1p - cyp) / ry;
  vx := (-x1p - cxp) / rx;
  vy := (-y1p - cyp) / ry;
  th1 := ArcTan2(uy, ux);
  dth := ArcTan2(ux * vy - uy * vx, ux * vx + uy * vy);
  if (not fs) and (dth > 0) then dth := dth - 2 * Pi;
  if fs and (dth < 0) then dth := dth + 2 * Pi;
  // cx, cy 已含平移，下面的 Rot 需要相对椭圆中心的坐标，因此单独处理
  n := Max(1, Ceil(Abs(dth) / (Pi / 2) - 0.0001));
  delta := dth / n;
  t := 4 / 3 * Tan(delta / 4);
  a := th1;
  for i := 1 to n do
  begin
    ca := Cos(a);
    sa := Sin(a);
    cb := Cos(a + delta);
    sb := Sin(a + delta);
    FPath.CurveTo(
      Rot(rx * (ca - t * sa), ry * (sa + t * ca)),
      Rot(rx * (cb + t * sb), ry * (sb - t * cb)),
      Rot(rx * cb, ry * sb));
    a := a + delta;
  end;
end;

procedure BuildPath(const ASpec: string; ABuilder: TBuilder);
var
  i, L: Integer;
  cmd: Char;
  cx, cy, sx, sy, lcx, lcy: Single;   // 当前点、子路径起点、上一控制点
  prev: Char;

  procedure SkipSep;
  begin
    while (i <= L) and CharInSet(ASpec[i], [' ', ',', #9, #10, #13]) do Inc(i);
  end;

  function HasNum: Boolean;
  begin
    SkipSep;
    Result := (i <= L) and CharInSet(ASpec[i], ['0'..'9', '-', '+', '.']);
  end;

  function Num: Single;
  var
    s, st: Integer;
    seenDot, seenExp: Boolean;
  begin
    SkipSep;
    st := i;
    seenDot := False;
    seenExp := False;
    if (i <= L) and CharInSet(ASpec[i], ['-', '+']) then Inc(i);
    while i <= L do
    begin
      if CharInSet(ASpec[i], ['0'..'9']) then Inc(i)
      else if (ASpec[i] = '.') and (not seenDot) and (not seenExp) then
      begin
        seenDot := True;
        Inc(i);
      end
      else if CharInSet(ASpec[i], ['e', 'E']) and (not seenExp) then
      begin
        seenExp := True;
        Inc(i);
        if (i <= L) and CharInSet(ASpec[i], ['-', '+']) then Inc(i);
      end
      else Break;
    end;
    s := st;
    Result := StrToFloat(Copy(ASpec, s, i - s), TFormatSettings.Invariant);
  end;

  function Flag: Boolean;
  begin
    SkipSep;
    Result := (i <= L) and (ASpec[i] = '1');
    Inc(i);
  end;

var
  rel: Boolean;
  x1, y1, x2, y2, x, y, rx, ry, rot: Single;
  fa, fs: Boolean;
  ox, oy: Single;
begin
  L := Length(ASpec);
  i := 1;
  cx := 0; cy := 0; sx := 0; sy := 0; lcx := 0; lcy := 0;
  cmd := ' ';
  prev := ' ';
  while True do
  begin
    SkipSep;
    if i > L then Break;
    if CharInSet(ASpec[i], ['A'..'Z', 'a'..'z']) then
    begin
      cmd := ASpec[i];
      Inc(i);
      if CharInSet(cmd, ['Z', 'z']) then
      begin
        ABuilder.Close;
        cx := sx; cy := sy;
        prev := 'Z';
        Continue;
      end;
    end
    else if not HasNum then
      Break;

    rel := CharInSet(cmd, ['a'..'z']);
    if rel then begin ox := cx; oy := cy; end else begin ox := 0; oy := 0; end;
    case UpCase(cmd) of
      'M':
        begin
          x := Num + ox; y := Num + oy;
          ABuilder.MoveTo(x, y);
          cx := x; cy := y; sx := x; sy := y;
          if rel then cmd := 'l' else cmd := 'L';
          prev := 'M';
        end;
      'L':
        begin
          x := Num + ox; y := Num + oy;
          ABuilder.LineTo(x, y);
          cx := x; cy := y; prev := 'L';
        end;
      'H':
        begin
          x := Num + ox;
          ABuilder.LineTo(x, cy);
          cx := x; prev := 'L';
        end;
      'V':
        begin
          y := Num + oy;
          ABuilder.LineTo(cx, y);
          cy := y; prev := 'L';
        end;
      'C':
        begin
          x1 := Num + ox; y1 := Num + oy; x2 := Num + ox; y2 := Num + oy; x := Num + ox; y := Num + oy;
          ABuilder.CubicTo(x1, y1, x2, y2, x, y);
          lcx := x2; lcy := y2; cx := x; cy := y; prev := 'C';
        end;
      'S':
        begin
          if prev = 'C' then begin x1 := 2 * cx - lcx; y1 := 2 * cy - lcy; end
          else begin x1 := cx; y1 := cy; end;
          x2 := Num + ox; y2 := Num + oy; x := Num + ox; y := Num + oy;
          ABuilder.CubicTo(x1, y1, x2, y2, x, y);
          lcx := x2; lcy := y2; cx := x; cy := y; prev := 'C';
        end;
      'Q':
        begin
          x1 := Num + ox; y1 := Num + oy; x := Num + ox; y := Num + oy;
          ABuilder.CubicTo(cx + 2 / 3 * (x1 - cx), cy + 2 / 3 * (y1 - cy),
            x + 2 / 3 * (x1 - x), y + 2 / 3 * (y1 - y), x, y);
          cx := x; cy := y; prev := 'Q';
        end;
      'A':
        begin
          rx := Num; ry := Num; rot := Num; fa := Flag; fs := Flag;
          x := Num + ox; y := Num + oy;
          ABuilder.ArcTo(cx, cy, rx, ry, rot, fa, fs, x, y);
          cx := x; cy := y; prev := 'A';
        end;
      'O':  // 自定义：圆 O cx cy r
        begin
          x := Num; y := Num; rx := Num;
          ABuilder.MoveTo(x + rx, y);
          ABuilder.ArcTo(x + rx, y, rx, rx, 0, True, True, x - rx, y);
          ABuilder.ArcTo(x - rx, y, rx, rx, 0, True, True, x + rx, y);
          ABuilder.Close;
          cx := x + rx; cy := y; sx := cx; sy := cy; prev := 'Z';
        end;
      'B':  // 自定义：圆角矩形 B x y w h r
        begin
          x := Num; y := Num; x2 := Num; y2 := Num; rx := Num;
          ABuilder.MoveTo(x + rx, y);
          ABuilder.LineTo(x + x2 - rx, y);
          ABuilder.ArcTo(x + x2 - rx, y, rx, rx, 0, False, True, x + x2, y + rx);
          ABuilder.LineTo(x + x2, y + y2 - rx);
          ABuilder.ArcTo(x + x2, y + y2 - rx, rx, rx, 0, False, True, x + x2 - rx, y + y2);
          ABuilder.LineTo(x + rx, y + y2);
          ABuilder.ArcTo(x + rx, y + y2, rx, rx, 0, False, True, x, y + y2 - rx);
          ABuilder.LineTo(x, y + rx);
          ABuilder.ArcTo(x, y + rx, rx, rx, 0, False, True, x + rx, y);
          ABuilder.Close;
          cx := x + rx; cy := y; sx := cx; sy := cy; prev := 'Z';
        end;
    else
      Break;
    end;
  end;
end;

procedure DrawIcon(ACanvas: TCanvas; AIcon: TClawIcon; const ARect: TRectF; AColor: TAlphaColor;
  AOpacity: Single; AFilled: Boolean; AStrokeScale: Single);
var
  sp: TIconSpec;
  path: TPathData;
  b: TBuilder;
  sc, side: Single;
  bmp: TBitmap;
  dst: TRectF;
begin
  if AIcon = icClaudeApi then
  begin
    // 设置页“Claude API”选项：Claude.ico 位图，保持原色
    bmp := ClaudeApiBitmap;
    side := Min(ARect.Width, ARect.Height);
    dst := RectF(ARect.Left + (ARect.Width - side) / 2, ARect.Top + (ARect.Height - side) / 2,
      ARect.Left + (ARect.Width + side) / 2, ARect.Top + (ARect.Height + side) / 2);
    ACanvas.DrawBitmap(bmp, RectF(0, 0, bmp.Width, bmp.Height), dst, AOpacity);
    Exit;
  end;
  if AIcon = icClaw then
  begin
    // 品牌标志：直接绘制 a.ico 去掉白底后的位图（保持原色，忽略传入的颜色）
    bmp := LogoBitmap;
    side := Min(ARect.Width, ARect.Height);
    dst := RectF(ARect.Left + (ARect.Width - side) / 2, ARect.Top + (ARect.Height - side) / 2,
      ARect.Left + (ARect.Width + side) / 2, ARect.Top + (ARect.Height + side) / 2);
    ACanvas.DrawBitmap(bmp, RectF(0, 0, bmp.Width, bmp.Height), dst, AOpacity);
    Exit;
  end;
  sp := Spec(AIcon);
  side := Min(ARect.Width, ARect.Height);
  sc := side / sp.VB;
  path := TPathData.Create;
  b := TBuilder.Create(path, ARect.Left + (ARect.Width - side) / 2, ARect.Top + (ARect.Height - side) / 2, sc);
  try
    BuildPath(sp.Path, b);
    if AFilled then
    begin
      ACanvas.Fill.Kind := TBrushKind.Solid;
      ACanvas.Fill.Color := AColor;
      ACanvas.FillPath(path, AOpacity);
    end;
    ACanvas.Stroke.Kind := TBrushKind.Solid;
    ACanvas.Stroke.Color := AColor;
    ACanvas.Stroke.Thickness := sp.SW * sc * AStrokeScale;
    ACanvas.Stroke.Cap := TStrokeCap.Round;
    ACanvas.Stroke.Join := TStrokeJoin.Round;
    ACanvas.Stroke.Dash := TStrokeDash.Solid;
    ACanvas.DrawPath(path, AOpacity);
  finally
    b.Free;
    path.Free;
  end;
end;

end.

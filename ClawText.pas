unit ClawText;

{ 自研的富文本流式排版：支持 CJK 逐字换行、避头尾标点、粗体/斜体/行内代码/链接，
  以及 CSS 风格的 line-height（FMX 自带 TTextLayout 无行距控制，所以自己排）。 }

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math, System.Generics.Collections,
  FMX.Graphics, FMX.Types, ClawTheme;

type
  TInlineStyle = (isBold, isItalic, isCode, isLink, isStrike);
  TInlineStyles = set of TInlineStyle;

  TInlineRun = record
    Text: string;
    Styles: TInlineStyles;
    Url: string;
  end;
  TInlineRuns = TArray<TInlineRun>;

  TFlowSeg = record
    Text: string;
    Styles: TInlineStyles;
    Url: string;
    X, W: Single;
    Line: Integer;
    PadL, PadR: Single;
  end;

  TFlowText = class
  private
    FSegs: TList<TFlowSeg>;
    FLineCount: Integer;
    FHeight, FMaxLineW: Single;
    FLineH: Single;
  public
    FontSize: Single;
    LineHeight: Single;      // px
    Color: TAlphaColor;
    Bold: Boolean;           // 整段加粗（标题）
    Pre: Boolean;            // 代码：保留空白，逐字符断行
    Family: string;
    constructor Create;
    destructor Destroy; override;
    procedure Build(const ARuns: TInlineRuns; AWidth: Single);
    procedure Paint(ACanvas: TCanvas; X, Y: Single; AOpacity: Single = 1);
    function UrlAt(X, Y: Single): string;
    property Height: Single read FHeight;
    property MaxLineWidth: Single read FMaxLineW;
    property LineCount: Integer read FLineCount;
  end;

function PlainRuns(const S: string): TInlineRuns;
function MeasureStr(const S, AFamily: string; ASize: Single; ABold: Boolean = False; AItalic: Boolean = False): Single;
procedure DrawStr(ACanvas: TCanvas; const S: string; const R: TRectF; AFamily: string; ASize: Single; AColor: TAlphaColor;
  ABold: Boolean = False; AH: TTextAlign = TTextAlign.Leading; AV: TTextAlign = TTextAlign.Center; AOpacity: Single = 1);
procedure DrawSpaced(ACanvas: TCanvas; const S: string; X, Y, H: Single; AFamily: string; ASize, ASpacing: Single;
  AColor: TAlphaColor; ABold: Boolean = False);
function SpacedWidth(const S, AFamily: string; ASize, ASpacing: Single): Single;

implementation

var
  WidthCache: TDictionary<string, Single>;

function ApplyFont(ACanvas: TCanvas; const AFamily: string; ASize: Single; ABold, AItalic: Boolean): TFont;
var
  st: TFontStyles;
begin
  st := [];
  if ABold then Include(st, TFontStyle.fsBold);
  if AItalic then Include(st, TFontStyle.fsItalic);
  ACanvas.Font.Family := AFamily;
  ACanvas.Font.Size := ASize;
  ACanvas.Font.Style := st;
  Result := ACanvas.Font;
end;

function MeasureStr(const S, AFamily: string; ASize: Single; ABold, AItalic: Boolean): Single;
var
  key: string;
begin
  if S = '' then Exit(0);
  key := AFamily + '|' + FloatToStr(ASize) + '|' + BoolToStr(ABold) + BoolToStr(AItalic) + '|' + S;
  if WidthCache.TryGetValue(key, Result) then Exit;
  ApplyFont(TCanvasManager.MeasureCanvas, AFamily, ASize, ABold, AItalic);
  Result := TCanvasManager.MeasureCanvas.TextWidth(S);
  if (Result <= 0) and (Trim(S) = '') then Result := ASize * 0.3 * Length(S);
  if WidthCache.Count > 20000 then WidthCache.Clear;
  WidthCache.Add(key, Result);
end;

procedure DrawStr(ACanvas: TCanvas; const S: string; const R: TRectF; AFamily: string; ASize: Single; AColor: TAlphaColor;
  ABold: Boolean; AH: TTextAlign; AV: TTextAlign; AOpacity: Single);
begin
  if S = '' then Exit;
  ApplyFont(ACanvas, AFamily, ASize, ABold, False);
  ACanvas.Fill.Kind := TBrushKind.Solid;
  ACanvas.Fill.Color := AColor;
  ACanvas.FillText(R, S, False, AOpacity, [], AH, AV);
end;

function SpacedWidth(const S, AFamily: string; ASize, ASpacing: Single): Single;
begin
  Result := MeasureStr(S, AFamily, ASize) + ASpacing * Length(S);
end;

procedure DrawSpaced(ACanvas: TCanvas; const S: string; X, Y, H: Single; AFamily: string; ASize, ASpacing: Single;
  AColor: TAlphaColor; ABold: Boolean);
var
  i: Integer;
  ch: string;
  w: Single;
begin
  for i := 1 to Length(S) do
  begin
    ch := S[i];
    w := MeasureStr(ch, AFamily, ASize, ABold);
    DrawStr(ACanvas, ch, RectF(X, Y, X + w + 8, Y + H), AFamily, ASize, AColor, ABold);
    X := X + w + ASpacing;
  end;
end;

function PlainRuns(const S: string): TInlineRuns;
begin
  SetLength(Result, 1);
  Result[0].Text := S;
  Result[0].Styles := [];
  Result[0].Url := '';
end;

function IsWide(C: Char): Boolean;
var
  o: Integer;
begin
  o := Ord(C);
  Result := ((o >= $2E80) and (o <= $9FFF)) or ((o >= $F900) and (o <= $FAFF)) or ((o >= $FF00) and (o <= $FFEF)) or
    ((o >= $3000) and (o <= $303F)) or (o = $2014) or (o = $2026) or (o = $2018) or (o = $2019) or (o = $201C) or
    (o = $201D) or (o = $00B7) or (o = $2192) or (o >= $D800) and (o <= $DFFF) or ((o >= $AC00) and (o <= $D7AF));
end;

function IsClosing(C: Char): Boolean;
begin
  Result := Pos(C, '，。、；：！？）》」』】”’…·,.;:!?)]}%') > 0;
end;

function IsOpening(C: Char): Boolean;
begin
  Result := Pos(C, '（《「『【“‘([{') > 0;
end;

type
  TTok = record
    Text: string;
    Styles: TInlineStyles;
    Url: string;
    W: Single;
    Space, Hard: Boolean;
    PadL, PadR: Single;
  end;

constructor TFlowText.Create;
begin
  FSegs := TList<TFlowSeg>.Create;
  FontSize := 13;
  Pre := False;
  LineHeight := 24.7;
  Color := Pal.Text;
  Family := FontBody;
end;

destructor TFlowText.Destroy;
begin
  FSegs.Free;
  inherited;
end;

procedure TFlowText.Build(const ARuns: TInlineRuns; AWidth: Single);
var
  toks: TList<TTok>;
  r: Integer;
  i, n: Integer;
  run: TInlineRun;
  cur: string;
  codeSize: Single;

  function FamFor(St: TInlineStyles): string;
  begin
    if isCode in St then Result := FontMono else Result := Family;
  end;
  function SizeFor(St: TInlineStyles): Single;
  begin
    if isCode in St then Result := FontSize * 0.9 else Result := FontSize;
  end;

  procedure AddTok(const T: string; const St: TInlineStyles; const U: string; ASpace, AHard: Boolean);
  var
    k: TTok;
  begin
    k.Text := T;
    k.Styles := St;
    k.Url := U;
    k.Space := ASpace;
    k.Hard := AHard;
    k.PadL := 0;
    k.PadR := 0;
    if AHard then k.W := 0
    else k.W := MeasureStr(T, FamFor(St), SizeFor(St), Bold or (isBold in St), isItalic in St);
    toks.Add(k);
  end;

  procedure Flush(const St: TInlineStyles; const U: string);
  begin
    if cur <> '' then AddTok(cur, St, U, False, False);
    cur := '';
  end;

var
  firstIdx, lastIdx: Integer;
  t, nt: TTok;
  x, avail: Single;
  line: Integer;
  seg: TFlowSeg;
  prevOpening, allowBreak: Boolean;
  j: Integer;
  parts: TList<TTok>;
  piece: string;
begin
  FSegs.Clear;
  FLineCount := 1;
  FMaxLineW := 0;
  FLineH := LineHeight;
  toks := TList<TTok>.Create;
  try
    for r := 0 to High(ARuns) do
    begin
      run := ARuns[r];
      cur := '';
      firstIdx := toks.Count;
      i := 1;
      n := Length(run.Text);
      while i <= n do
      begin
        if run.Text[i] = #10 then
        begin
          Flush(run.Styles, run.Url);
          AddTok('', run.Styles, run.Url, False, True);
        end
        else if Pre then
        begin
          Flush(run.Styles, run.Url);
          if run.Text[i] = #9 then piece := '  ' else piece := run.Text[i];
          if (Ord(run.Text[i]) >= $D800) and (Ord(run.Text[i]) <= $DBFF) and (i < n) then
          begin
            Inc(i);
            piece := piece + run.Text[i];
          end;
          AddTok(piece, run.Styles, run.Url, False, False);
        end
        else if (run.Text[i] = ' ') or (run.Text[i] = #9) then
        begin
          Flush(run.Styles, run.Url);
          AddTok(' ', run.Styles, run.Url, True, False);
        end
        else if IsWide(run.Text[i]) then
        begin
          Flush(run.Styles, run.Url);
          piece := run.Text[i];
          if (Ord(run.Text[i]) >= $D800) and (Ord(run.Text[i]) <= $DBFF) and (i < n) then
          begin
            Inc(i);
            piece := piece + run.Text[i];
          end;
          AddTok(piece, run.Styles, run.Url, False, False);
        end
        else
          cur := cur + run.Text[i];
        Inc(i);
      end;
      Flush(run.Styles, run.Url);
      if (isCode in run.Styles) and (toks.Count > firstIdx) then
      begin
        lastIdx := toks.Count - 1;
        t := toks[firstIdx]; t.PadL := 5; t.W := t.W + 5; toks[firstIdx] := t;
        t := toks[lastIdx]; t.PadR := 5; t.W := t.W + 5; toks[lastIdx] := t;
      end;
    end;

    // 过长的西文单词：按字符断开
    parts := TList<TTok>.Create;
    try
      avail := Max(AWidth, 20);
      for j := 0 to toks.Count - 1 do
      begin
        t := toks[j];
        if (not t.Hard) and (not t.Space) and (t.W > avail) and (Length(t.Text) > 1) then
        begin
          for i := 1 to Length(t.Text) do
          begin
            nt := t;
            nt.Text := t.Text[i];
            nt.PadL := 0;
            nt.PadR := 0;
            nt.W := MeasureStr(nt.Text, FamFor(nt.Styles), SizeFor(nt.Styles), Bold or (isBold in nt.Styles), isItalic in nt.Styles);
            parts.Add(nt);
          end;
        end
        else
          parts.Add(t);
      end;
      toks.Clear;
      toks.AddRange(parts);
    finally
      parts.Free;
    end;

    // 贪心断行
    x := 0;
    line := 0;
    prevOpening := False;
    for j := 0 to toks.Count - 1 do
    begin
      t := toks[j];
      if t.Hard then
      begin
        FMaxLineW := Max(FMaxLineW, x);
        Inc(line);
        x := 0;
        prevOpening := False;
        Continue;
      end;
      if t.Space and (x = 0) then Continue;   // 行首空格丢弃
      allowBreak := (not t.Space) and (not IsClosing(t.Text[1])) and (not prevOpening);
      if (x > 0) and (x + t.W > avail + 0.01) and allowBreak then
      begin
        FMaxLineW := Max(FMaxLineW, x);
        Inc(line);
        x := 0;
      end;
      seg.Text := t.Text;
      seg.Styles := t.Styles;
      seg.Url := t.Url;
      seg.X := x;
      seg.W := t.W;
      seg.Line := line;
      seg.PadL := t.PadL;
      seg.PadR := t.PadR;
      // 与同行前一段合并（同样式，且不是代码 padding 边界）
      if (FSegs.Count > 0) and (FSegs[FSegs.Count - 1].Line = line) and (FSegs[FSegs.Count - 1].Styles = seg.Styles) and
        (FSegs[FSegs.Count - 1].Url = seg.Url) and (FSegs[FSegs.Count - 1].PadR = 0) and (seg.PadL = 0) then
      begin
        seg := FSegs[FSegs.Count - 1];
        seg.Text := seg.Text + t.Text;
        seg.W := seg.W + t.W;
        seg.PadR := t.PadR;
        FSegs[FSegs.Count - 1] := seg;
      end
      else
        FSegs.Add(seg);
      x := x + t.W;
      prevOpening := (not t.Space) and IsOpening(t.Text[Length(t.Text)]);
    end;
    FMaxLineW := Max(FMaxLineW, x);
    FLineCount := line + 1;
    FHeight := FLineCount * LineHeight;
  finally
    toks.Free;
  end;
end;

procedure TFlowText.Paint(ACanvas: TCanvas; X, Y: Single; AOpacity: Single);
var
  s: TFlowSeg;
  col: TAlphaColor;
  fam: string;
  sz, ty, tx: Single;
  rr: TRectF;
begin
  for s in FSegs do
  begin
    ty := Y + s.Line * LineHeight;
    tx := X + s.X;
    col := Color;
    fam := Family;
    sz := FontSize;
    if isCode in s.Styles then
    begin
      fam := FontMono;
      sz := FontSize * 0.9;
      rr := RectF(tx, ty + (LineHeight - sz * 1.55) / 2, tx + s.W, ty + (LineHeight + sz * 1.55) / 2);
      ACanvas.Fill.Kind := TBrushKind.Solid;
      ACanvas.Fill.Color := Pal.SurfaceHover;
      ACanvas.FillRect(rr, 4, 4, AllCorners, AOpacity);
      tx := tx + s.PadL;
    end;
    if isLink in s.Styles then col := Pal.AccentText;
    DrawStr(ACanvas, s.Text, RectF(tx, ty, tx + s.W + 6, ty + LineHeight), fam, sz, col,
      Bold or (isBold in s.Styles), TTextAlign.Leading, TTextAlign.Center, AOpacity);
    if (isLink in s.Styles) or (isStrike in s.Styles) then
    begin
      ACanvas.Stroke.Kind := TBrushKind.Solid;
      ACanvas.Stroke.Color := col;
      ACanvas.Stroke.Thickness := 1;
      if isStrike in s.Styles then
        ACanvas.DrawLine(PointF(tx, ty + LineHeight / 2), PointF(tx + s.W - s.PadL - s.PadR, ty + LineHeight / 2), AOpacity)
      else
        ACanvas.DrawLine(PointF(tx, ty + LineHeight / 2 + sz * 0.62), PointF(tx + s.W - s.PadL - s.PadR, ty + LineHeight / 2 + sz * 0.62), AOpacity);
    end;
  end;
end;

function TFlowText.UrlAt(X, Y: Single): string;
var
  s: TFlowSeg;
begin
  Result := '';
  for s in FSegs do
    if (s.Url <> '') and (Y >= s.Line * LineHeight) and (Y < (s.Line + 1) * LineHeight) and (X >= s.X) and (X <= s.X + s.W) then
      Exit(s.Url);
end;

initialization
  WidthCache := TDictionary<string, Single>.Create;

finalization
  WidthCache.Free;

end.

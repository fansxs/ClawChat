unit ClawMarkdown;

{ 轻量 Markdown(GFM 子集) 解析：标题 / 段落 / 有序无序列表 / 引用 / 围栏代码 / 分割线 / 表格；
  行内：粗体 斜体 删除线 行内代码 链接。对应原项目 react-markdown + remark-gfm（不执行 HTML）。 }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.StrUtils, ClawText;

type
  TBlockKind = (bkPara, bkHeading, bkList, bkQuote, bkCode, bkHr, bkTable);

  TListItemRec = record
    Runs: TInlineRuns;
    Level: Integer;
    Number: Integer;     // 0 = 无序
  end;

  TMdBlock = class
  public
    Kind: TBlockKind;
    Level: Integer;
    Runs: TInlineRuns;
    Items: TArray<TListItemRec>;
    Paras: TArray<TInlineRuns>;
    Code: string;
    Rows: TArray<TArray<TInlineRuns>>;
  end;

function ParseMarkdown(const S: string): TObjectList<TMdBlock>;
function ParseInline(const S: string): TInlineRuns;

implementation

function ParseInline(const S: string): TInlineRuns;
var
  L: TList<TInlineRun>;

  procedure Emit(const T: string; St: TInlineStyles; const U: string);
  var
    r: TInlineRun;
  begin
    if T = '' then Exit;
    r.Text := T;
    r.Styles := St;
    r.Url := U;
    L.Add(r);
  end;

  procedure Go(const Txt: string; St: TInlineStyles; const U: string);
  var
    i, j, n: Integer;
    buf: string;
    c: Char;
    inner: string;
    isDouble: Boolean;
    q, k: Integer;

    procedure Flush;
    begin
      Emit(buf, St, U);
      buf := '';
    end;
  begin
    buf := '';
    n := Length(Txt);
    i := 1;
    while i <= n do
    begin
      c := Txt[i];
      if (c = '\') and (i < n) and (Pos(Txt[i + 1], '\`*_{}[]()#+-.!~>|') > 0) then
      begin
        buf := buf + Txt[i + 1];
        Inc(i, 2);
        Continue;
      end;
      if c = '`' then
      begin
        j := PosEx('`', Txt, i + 1);
        if j > i + 1 then
        begin
          Flush;
          Emit(Copy(Txt, i + 1, j - i - 1), St + [isCode], U);
          i := j + 1;
          Continue;
        end;
      end
      else if (c = '*') or (c = '_') then
      begin
        isDouble := (i < n) and (Txt[i + 1] = c);
        if isDouble then
        begin
          j := PosEx(c + c, Txt, i + 2);
          if j > i + 2 then
          begin
            Flush;
            Go(Copy(Txt, i + 2, j - i - 2), St + [isBold], U);
            i := j + 2;
            Continue;
          end;
        end
        else if not ((c = '_') and (i > 1) and CharInSet(Txt[i - 1], ['0'..'9', 'a'..'z', 'A'..'Z'])) then
        begin
          j := PosEx(c, Txt, i + 1);
          if (j > i + 1) and (Txt[i + 1] <> ' ') then
          begin
            Flush;
            Go(Copy(Txt, i + 1, j - i - 1), St + [isItalic], U);
            i := j + 1;
            Continue;
          end;
        end;
      end
      else if (c = '~') and (i < n) and (Txt[i + 1] = '~') then
      begin
        j := PosEx('~~', Txt, i + 2);
        if j > i + 2 then
        begin
          Flush;
          Go(Copy(Txt, i + 2, j - i - 2), St + [isStrike], U);
          i := j + 2;
          Continue;
        end;
      end
      else if c = '[' then
      begin
        j := PosEx('](', Txt, i + 1);
        if j > 0 then
        begin
          k := PosEx(')', Txt, j + 2);
          if k > 0 then
          begin
            Flush;
            inner := Copy(Txt, i + 1, j - i - 1);
            q := k;
            Go(inner, St + [isLink], Copy(Txt, j + 2, q - j - 2));
            i := k + 1;
            Continue;
          end;
        end;
      end;
      buf := buf + c;
      Inc(i);
    end;
    Flush;
  end;

begin
  L := TList<TInlineRun>.Create;
  try
    Go(S, [], '');
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

function IsFence(const T: string): Boolean;
begin
  Result := T.TrimLeft.StartsWith('```');
end;

function IsHr(const T: string): Boolean;
var
  s: string;
begin
  s := StringReplace(Trim(T), ' ', '', [rfReplaceAll]);
  Result := (Length(s) >= 3) and ((s = StringOfChar('-', Length(s))) or (s = StringOfChar('*', Length(s))) or
    (s = StringOfChar('_', Length(s))));
end;

function HeadingLevel(const T: string): Integer;
var
  i: Integer;
begin
  Result := 0;
  i := 1;
  while (i <= Length(T)) and (T[i] = '#') do Inc(i);
  if (i > 1) and (i <= 7) and (i <= Length(T)) and (T[i] = ' ') then Result := i - 1;
end;

function ListMarker(const T: string; out Level, Num: Integer; out Content: string): Boolean;
var
  i, indent, st: Integer;
  digits: string;
begin
  Result := False;
  indent := 0;
  i := 1;
  while (i <= Length(T)) and ((T[i] = ' ') or (T[i] = #9)) do
  begin
    if T[i] = #9 then Inc(indent, 4) else Inc(indent);
    Inc(i);
  end;
  if i > Length(T) then Exit;
  Level := indent div 2;
  if Level > 3 then Level := 3;
  if CharInSet(T[i], ['-', '*', '+']) and (i < Length(T)) and (T[i + 1] = ' ') then
  begin
    Num := 0;
    Content := Trim(Copy(T, i + 2, MaxInt));
    Exit(True);
  end;
  st := i;
  while (i <= Length(T)) and CharInSet(T[i], ['0'..'9']) do Inc(i);
  if (i > st) and (i < Length(T)) and CharInSet(T[i], ['.', ')']) and (T[i + 1] = ' ') then
  begin
    digits := Copy(T, st, i - st);
    Num := StrToIntDef(digits, 1);
    Content := Trim(Copy(T, i + 2, MaxInt));
    Result := True;
  end;
end;

function SplitRow(const T: string): TArray<string>;
var
  s: string;
  parts: TArray<string>;
  i: Integer;
begin
  s := Trim(T);
  if s.StartsWith('|') then s := Copy(s, 2, MaxInt);
  if s.EndsWith('|') then s := Copy(s, 1, Length(s) - 1);
  parts := s.Split(['|']);
  for i := 0 to High(parts) do parts[i] := Trim(parts[i]);
  Result := parts;
end;

function IsTableSep(const T: string): Boolean;
var
  s: string;
  c: Char;
begin
  s := Trim(T);
  if (s = '') or (Pos('-', s) = 0) or (Pos('|', s) = 0) then Exit(False);
  for c in s do
    if not CharInSet(c, ['|', '-', ':', ' ']) then Exit(False);
  Result := True;
end;

function ParseMarkdown(const S: string): TObjectList<TMdBlock>;
var
  lines: TArray<string>;
  i, n, lvl, num, hl: Integer;
  ln, content, para: string;
  b: TMdBlock;
  code: TStringBuilder;
  items: TList<TListItemRec>;
  it: TListItemRec;
  paras: TList<TInlineRuns>;
  rows: TList<TArray<TInlineRuns>>;
  cells: TArray<string>;
  row: TArray<TInlineRuns>;
  k: Integer;
  pb: string;

  function StartsBlock(const T: string): Boolean;
  var
    a, bb: Integer;
    c: string;
  begin
    Result := (Trim(T) = '') or IsFence(T) or (HeadingLevel(Trim(T)) > 0) or IsHr(T) or T.TrimLeft.StartsWith('>') or
      ListMarker(T, a, bb, c);
  end;

begin
  Result := TObjectList<TMdBlock>.Create(True);
  lines := S.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  n := Length(lines);
  i := 0;
  while i < n do
  begin
    ln := lines[i];
    if Trim(ln) = '' then begin Inc(i); Continue; end;

    if IsFence(ln) then
    begin
      code := TStringBuilder.Create;
      try
        Inc(i);
        while (i < n) and (not IsFence(lines[i])) do
        begin
          if code.Length > 0 then code.Append(#10);
          code.Append(lines[i]);
          Inc(i);
        end;
        if i < n then Inc(i);   // 跳过结束围栏（流式过程中可能尚未出现）
        b := TMdBlock.Create;
        b.Kind := bkCode;
        b.Code := code.ToString;
        Result.Add(b);
      finally
        code.Free;
      end;
      Continue;
    end;

    hl := HeadingLevel(Trim(ln));
    if hl > 0 then
    begin
      b := TMdBlock.Create;
      b.Kind := bkHeading;
      b.Level := hl;
      if hl > 3 then b.Level := 3;
      b.Runs := ParseInline(Trim(Copy(Trim(ln), hl + 2, MaxInt)));
      Result.Add(b);
      Inc(i);
      Continue;
    end;

    if IsHr(ln) and not ListMarker(ln, lvl, num, content) then
    begin
      b := TMdBlock.Create;
      b.Kind := bkHr;
      Result.Add(b);
      Inc(i);
      Continue;
    end;

    if Trim(ln).StartsWith('>') then
    begin
      paras := TList<TInlineRuns>.Create;
      try
        pb := '';
        while (i < n) and Trim(lines[i]).StartsWith('>') do
        begin
          content := Trim(lines[i]);
          content := Copy(content, 2, MaxInt);
          if content.StartsWith(' ') then content := Copy(content, 2, MaxInt);
          if Trim(content) = '' then
          begin
            if pb <> '' then paras.Add(ParseInline(pb));
            pb := '';
          end
          else if pb = '' then pb := Trim(content)
          else pb := pb + ' ' + Trim(content);
          Inc(i);
        end;
        if pb <> '' then paras.Add(ParseInline(pb));
        b := TMdBlock.Create;
        b.Kind := bkQuote;
        b.Paras := paras.ToArray;
        Result.Add(b);
      finally
        paras.Free;
      end;
      Continue;
    end;

    if ListMarker(ln, lvl, num, content) then
    begin
      items := TList<TListItemRec>.Create;
      try
        while (i < n) and ListMarker(lines[i], lvl, num, content) do
        begin
          Inc(i);
          // 续行（缩进且不是新块）
          while (i < n) and (Trim(lines[i]) <> '') and (lines[i][1] = ' ') and
            not ListMarker(lines[i], k, hl, pb) and not IsFence(lines[i]) do
          begin
            content := content + ' ' + Trim(lines[i]);
            Inc(i);
          end;
          it.Runs := ParseInline(content);
          it.Level := lvl;
          it.Number := num;
          items.Add(it);
          // 列表项之间的单个空行不打断列表
          if (i + 1 < n) and (Trim(lines[i]) = '') and ListMarker(lines[i + 1], k, hl, pb) then Inc(i);
        end;
        b := TMdBlock.Create;
        b.Kind := bkList;
        b.Items := items.ToArray;
        Result.Add(b);
      finally
        items.Free;
      end;
      Continue;
    end;

    if (Pos('|', ln) > 0) and (i + 1 < n) and IsTableSep(lines[i + 1]) then
    begin
      rows := TList<TArray<TInlineRuns>>.Create;
      try
        cells := SplitRow(ln);
        SetLength(row, Length(cells));
        for k := 0 to High(cells) do row[k] := ParseInline(cells[k]);
        rows.Add(row);
        Inc(i, 2);
        while (i < n) and (Trim(lines[i]) <> '') and (Pos('|', lines[i]) > 0) do
        begin
          cells := SplitRow(lines[i]);
          SetLength(row, Length(cells));
          for k := 0 to High(cells) do row[k] := ParseInline(cells[k]);
          rows.Add(row);
          Inc(i);
        end;
        b := TMdBlock.Create;
        b.Kind := bkTable;
        b.Rows := rows.ToArray;
        Result.Add(b);
      finally
        rows.Free;
      end;
      Continue;
    end;

    // 段落：连续非空、非块起始行，软换行视为空格
    para := Trim(ln);
    Inc(i);
    while (i < n) and not StartsBlock(lines[i]) do
    begin
      para := para + ' ' + Trim(lines[i]);
      Inc(i);
    end;
    b := TMdBlock.Create;
    b.Kind := bkPara;
    b.Runs := ParseInline(para);
    Result.Add(b);
  end;
end;

end.

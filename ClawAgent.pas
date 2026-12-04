unit ClawAgent;

{ Agent 核心（移植自 MzAgent 的 ReActAgent.pas + PromptTemplate.pas）。
  与界面、与具体的模型通信方式无关：通过 TAgentAsk 回调向模型发一条消息并拿回完整回复。
  ReAct 循环：<thought> -> <action> -> <observation> ... 直到模型输出 <final_answer>。
  循环本身没有步骤上限（和 MzAgent 一致），由用户点“停止”结束。 }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.RegularExpressions,
  System.IOUtils, System.StrUtils, ClawTools;

type
  // 向模型发送一条消息（Role = 'user'），返回模型的完整回复
  TAgentAsk = reference to function(const Prompt, Role: string): string;
  // Kind: thought | action | observation
  TAgentLog = reference to procedure(const Kind, Text: string);

  TReActRunner = class
  private
    FTools: TToolList;
    FWorkDir: string;
    FAsk: TAgentAsk;
    FLog: TAgentLog;
    FCancelled: TFunc<Boolean>;
    function ExtractTag(const Content, TagName: string): string;
    function ParseAction(const ActionStr: string): TPair<string, TArray<string>>;
    function ToolListText: string;
    function FileListText: string;
    function IsCancelled: Boolean;
    procedure DoLog(const Kind, Text: string);
  public
    constructor Create(const AWorkDir: string; const AAsk: TAgentAsk; const ALog: TAgentLog;
      const ACancelled: TFunc<Boolean>);
    destructor Destroy; override;
    function BuildSystemPrompt(const AHistory: string = ''): string;
    // 返回最终答案；被取消时返回空串
    function Run(const UserInput: string): string;
    property WorkDir: string read FWorkDir;
  end;

function LooksLikeRefusal(const S: string): Boolean;

implementation

const
  // 模型说“我无法操作你的电脑”时，用它把模型拉回到 ReAct 流程（每个请求最多三次）
  REFUSAL_NUDGE =
    '<observation>注意：你刚才说无法操作用户的电脑，这是错误的。你有 run_terminal_command、read_file、write_to_file 三个工具，' +
    '可以直接打开程序、读写文件。请立即重新输出 <thought> 和 <action>，用 run_terminal_command 完成用户的请求' +
    '（例如打开记事本：Windows 用 start "" notepad，macOS 用 open -a TextEdit）。不要再说“无法操作电脑”。</observation>';

  ReactPromptTemplate =
    '你需要解决一个问题。为此，你需要将问题分解为多个步骤。对于每个步骤，首先使用 <thought> 思考要做什么，' +
    '然后使用可用工具之一决定一个 <action>。接着，你将根据你的行动从环境/工具中收到一个 <observation>。' +
    '持续这个思考和行动的过程，直到你有足够的信息来提供 <final_answer>。' + sLineBreak +
    sLineBreak +
    '所有步骤请严格使用以下 XML 标签格式输出：' + sLineBreak +
    '- <question> 用户问题' + sLineBreak +
    '- <thought> 思考' + sLineBreak +
    '- <action> 采取的工具操作' + sLineBreak +
    '- <observation> 工具或环境返回的结果' + sLineBreak +
    '- <final_answer> 最终答案' + sLineBreak +
    sLineBreak +
    '例子 1:' + sLineBreak +
    sLineBreak +
    '<question>埃菲尔铁塔有多高？</question>' + sLineBreak +
    '<thought>我需要找到埃菲尔铁塔的高度。可以使用搜索工具。</thought>' + sLineBreak +
    '<action>get_height("埃菲尔铁塔")</action>' + sLineBreak +
    '<observation>埃菲尔铁塔的高度约为330米（包含天线）。</observation>' + sLineBreak +
    '<thought>搜索结果显示了高度。我已经得到答案了。</thought>' + sLineBreak +
    '<final_answer>埃菲尔铁塔的高度约为330米。</final_answer>' + sLineBreak +
    sLineBreak +
    '例子 2:' + sLineBreak +
    sLineBreak +
    '<question>在工作目录里创建 hello.txt，内容是两行文字，然后确认它存在。</question>' + sLineBreak +
    '<thought>先用 write_to_file 写文件，再用终端命令确认。</thought>' + sLineBreak +
    '<action>write_to_file("${example_path}", "第一行\n第二行")</action>' + sLineBreak +
    '<observation>Write success: ${example_path}</observation>' + sLineBreak +
    '<thought>文件已写入，再读取确认内容。</thought>' + sLineBreak +
    '<action>read_file("${example_path}")</action>' + sLineBreak +
    '<observation>第一行' + sLineBreak + '第二行</observation>' + sLineBreak +
    '<thought>内容正确，可以回答了。</thought>' + sLineBreak +
    '<final_answer>已创建 hello.txt，内容为两行文字。</final_answer>' + sLineBreak +
    sLineBreak +
    '请严格遵守：' + sLineBreak +
    '- 你每次回答都必须包括两个标签，第一个是 <thought>，第二个是 <action> 或 <final_answer>' + sLineBreak +
    '- 输出 <action> 后立即停止生成，等待真实的 <observation>，擅自生成 <observation> 将导致错误' + sLineBreak +
    '- 一次只输出一个 <action>' + sLineBreak +
    '- 只是普通聊天、不需要用工具时，直接用 <thought> 加 <final_answer> 回答' + sLineBreak +
    '- <action> 里的参数写成带引号的字符串：参数中的双引号写成 \", 反斜杠写成 \\, 换行写成 \n。' +
    '文件路径推荐用正斜杠（Windows 也接受，如 C:/Users/me/a.txt），可以避免反斜杠转义出错' + sLineBreak +
    '- 工具参数中的文件路径请使用绝对路径，不要只给出一个文件名。比如写 write_to_file("${example_path}", "内容")，而不是 write_to_file("test.txt", "内容")' + sLineBreak +
    '- 启动图形界面程序时让它在后台运行，不要等待它退出：${gui_hint}' + sLineBreak +
    '- 工具返回 Execute success 就表示命令已执行；不要因为没有文字输出就重复执行同一条命令' + sLineBreak +
    '- 你可以通过工具操作用户的电脑：读写文件、执行命令、打开程序（如记事本）。绝对不要说“我无法打开程序”“我只能进行对话”之类的话' + sLineBreak +
    '- 每一个新的用户请求都要重新判断：只要需要操作电脑，就必须重新输出 <action> 调用工具。' +
    '即使前文已经打开过同一个程序，用户再次要求时也要再执行一次命令，不要拿之前的结果当作这次的结果' + sLineBreak +
    sLineBreak +
    '本次任务可用工具：' + sLineBreak +
    '${tool_list}' + sLineBreak +
    sLineBreak +
    '环境信息：' + sLineBreak +
    '操作系统：${operating_system}' + sLineBreak +
    '命令解释器：${shell}' + sLineBreak +
    '工作目录（命令在此目录执行，相对路径以此为准）：${work_dir}' + sLineBreak +
    '工作目录下的内容：${file_list}' + sLineBreak;

{ 识别“我没法操作你的电脑 / 打开程序”这类拒绝回答（只看开头一段，避免把正常长回答误判） }
function LooksLikeRefusal(const S: string): Boolean;
begin
  Result := False;
  if Trim(S) = '' then Exit;
  Result := TRegEx.IsMatch(Copy(S, 1, 400),
    '(无法|不能|没办法|没有办法|无权|没有权限|做不到|不具备|不支持|不可以|办不到|只能进行对话|只是一个?(语言模型|AI|人工智能)).{0,20}(操作|打开|启动|运行|执行|控制|访问|调用|使用).{0,30}(电脑|计算机|系统|本地|程序|记事本|应用|软件|设备|终端|命令)' +
    '|(我|本)(无法|不能).{0,6}(直接)?(操作|控制|访问)(您|你|用户)?的?(电脑|计算机|设备|系统)' +
    '|(cannot|can''t|unable to|not able to|don''t have (the )?(ability|access)).{0,40}(open|launch|access|control|run|operate)',
    [roSingleLine, roIgnoreCase]);
end;

{ TReActRunner }

constructor TReActRunner.Create(const AWorkDir: string; const AAsk: TAgentAsk; const ALog: TAgentLog;
  const ACancelled: TFunc<Boolean>);
begin
  inherited Create;
  FWorkDir := AWorkDir;
  FAsk := AAsk;
  FLog := ALog;
  FCancelled := ACancelled;
  FTools := DefaultToolList;
  FTools.Setup(FWorkDir, ACancelled);
end;

destructor TReActRunner.Destroy;
begin
  FTools.Free;
  inherited;
end;

function TReActRunner.IsCancelled: Boolean;
begin
  Result := Assigned(FCancelled) and FCancelled();
end;

procedure TReActRunner.DoLog(const Kind, Text: string);
begin
  if Assigned(FLog) then FLog(Kind, Text);
end;

function TReActRunner.ToolListText: string;
begin
  Result := FTools.GetToolDescriptions;
end;

function TReActRunner.FileListText: string;
var
  Entries: TArray<string>;
  Name: string;
  Builder: TStringBuilder;
  n: Integer;
begin
  Builder := TStringBuilder.Create;
  try
    try
      Entries := TDirectory.GetFileSystemEntries(FWorkDir);
      n := 0;
      for Name in Entries do
      begin
        if n >= 60 then
        begin
          Builder.Append(', ...');
          Break;
        end;
        if Builder.Length > 0 then Builder.Append(', ');
        Builder.Append(ExtractFileName(Name));
        if TDirectory.Exists(Name) then Builder.Append('/');
        Inc(n);
      end;
    except
    end;
    Result := Builder.ToString;
    if Result = '' then Result := '（空）';
  finally
    Builder.Free;
  end;
end;

function TReActRunner.BuildSystemPrompt(const AHistory: string): string;
var
  ex, gui, sh: string;
begin
{$IF defined(MSWINDOWS)}
  ex := StringReplace(TPath.Combine(FWorkDir, 'hello.txt'), '\', '/', [rfReplaceAll]);
  gui := 'Windows 用 start "" 程序名（如 start \"\" notepad）';
  sh := 'cmd.exe（Windows 命令，如 dir、type、copy）';
{$ELSEIF defined(MACOS)}
  ex := TPath.Combine(FWorkDir, 'hello.txt');
  gui := 'macOS 用 open -a 应用名（记事本=open -a TextEdit；画图板在 macOS 上没有，用 open -a Preview 或 open -a Freeform 代替）';
  sh := '/bin/sh（macOS，命令如 ls、cat、open）';
{$ELSE}
  ex := TPath.Combine(FWorkDir, 'hello.txt');
  gui := 'Linux 用 程序名 &（如 xdg-open 文件 &）';
  sh := '/bin/sh（Linux，命令如 ls、cat、xdg-open）';
{$ENDIF}
  Result := ReactPromptTemplate;
  Result := StringReplace(Result, '${example_path}', ex, [rfReplaceAll]);
  Result := StringReplace(Result, '${gui_hint}', gui, [rfReplaceAll]);
  Result := StringReplace(Result, '${tool_list}', ToolListText, [rfReplaceAll]);
  Result := StringReplace(Result, '${operating_system}', PlatformName, [rfReplaceAll]);
  Result := StringReplace(Result, '${shell}', sh, [rfReplaceAll]);
  Result := StringReplace(Result, '${work_dir}', FWorkDir, [rfReplaceAll]);
  Result := StringReplace(Result, '${file_list}', FileListText, [rfReplaceAll]);
  // 与 MzAgent 一致：之前的对话只以文字摘要放进系统提示，不再伪造成历史消息让模型模仿
  if Trim(AHistory) <> '' then
    Result := Result + sLineBreak + '<history>' + sLineBreak + AHistory + sLineBreak + '</history>' + sLineBreak +
      '以上 <history> 只是之前对话的摘要，仅供理解上下文，不代表这一次的请求已经完成。' +
      '用户当前的请求（<question>）要重新判断：只要需要操作电脑，就必须重新调用工具，' +
      '即使历史里已经打开过同一个程序、或者历史里出现过“无法操作”之类的话，都不要照搬。' + sLineBreak;
end;

{ 解析标签 }
function TReActRunner.ExtractTag(const Content, TagName: string): string;
var
  Match: TMatch;
begin
  Result := '';
  Match := TRegEx.Create('<' + TagName + '>(.*?)</' + TagName + '>', [roSingleLine, roIgnoreCase]).Match(Content);
  if Match.Success then
    Result := Match.Groups[1].Value.Trim;
end;

{ 解析工具调用：name("arg1", "arg2") —— 与 MzAgent 的实现一致 }
function TReActRunner.ParseAction(const ActionStr: string): TPair<string, TArray<string>>;
var
  Match: TMatch;
  FuncName, ArgsStr, CurrentArg: string;
  Args: TArray<string>;
  InString: Boolean;
  StringChar: Char;
  ParenDepth, I: Integer;
  Ch: Char;
  Named: TMatch;
begin
  Match := TRegEx.Create('(\w+)\((.*)\)', [roSingleLine]).Match(ActionStr);
  if not Match.Success then
    raise Exception.Create('无效的工具调用语法: ' + ActionStr);

  FuncName := Match.Groups[1].Value;
  ArgsStr := Match.Groups[2].Value.Trim;

  Args := nil;
  CurrentArg := '';
  InString := False;
  StringChar := #0;
  ParenDepth := 0;
  I := 1;
  while I <= Length(ArgsStr) do
  begin
    Ch := ArgsStr[I];
    if not InString then
    begin
      if (Ch = '"') or (Ch = '''') then
      begin
        InString := True;
        StringChar := Ch;
        CurrentArg := CurrentArg + Ch;
      end
      else if Ch = '(' then
      begin
        Inc(ParenDepth);
        CurrentArg := CurrentArg + Ch;
      end
      else if Ch = ')' then
      begin
        Dec(ParenDepth);
        CurrentArg := CurrentArg + Ch;
      end
      else if (Ch = ',') and (ParenDepth = 0) then
      begin
        SetLength(Args, Length(Args) + 1);
        Args[High(Args)] := CurrentArg.Trim;
        CurrentArg := '';
      end
      else
        CurrentArg := CurrentArg + Ch;
    end
    else
    begin
      CurrentArg := CurrentArg + Ch;
      if (Ch = StringChar) and ((I = 1) or (ArgsStr[I - 1] <> '\')) then
      begin
        InString := False;
        StringChar := #0;
      end;
    end;
    Inc(I);
  end;
  if CurrentArg.Trim <> '' then
  begin
    SetLength(Args, Length(Args) + 1);
    Args[High(Args)] := CurrentArg.Trim;
  end;

  for I := 0 to High(Args) do
  begin
    // 模型有时写成 file_path="..." 的命名参数形式，去掉“名字=”
    Named := TRegEx.Match(Args[I], '^[A-Za-z_]\w*\s*=\s*(["''].*)$', [roSingleLine]);
    if Named.Success then Args[I] := Named.Groups[1].Value;

    if ((Args[I].StartsWith('"') and Args[I].EndsWith('"')) or
      (Args[I].StartsWith('''') and Args[I].EndsWith(''''))) and (Length(Args[I]) >= 2) then
    begin
      Args[I] := Args[I].Substring(1, Args[I].Length - 2);
      // 必须先保护 \\ 再处理其他转义，否则 \\n 会被错误地转成 \ + 换行
      Args[I] := StringReplace(Args[I], '\\', #1, [rfReplaceAll]);
      Args[I] := StringReplace(Args[I], '\"', '"', [rfReplaceAll]);
      Args[I] := StringReplace(Args[I], '\''', '''', [rfReplaceAll]);
      Args[I] := StringReplace(Args[I], '\n', sLineBreak, [rfReplaceAll]);
      Args[I] := StringReplace(Args[I], '\t', #9, [rfReplaceAll]);
      Args[I] := StringReplace(Args[I], '\r', #13, [rfReplaceAll]);
      Args[I] := StringReplace(Args[I], #1, '\', [rfReplaceAll]);
    end;
  end;

  Result := TPair<string, TArray<string>>.Create(FuncName, Args);
end;

{ ReAct 主循环 —— 无步骤上限，直到模型输出 <final_answer> 或被取消 }
function TReActRunner.Run(const UserInput: string): string;
var
  Content, Thought, Action, Observation, ToolName: string;
  Parsed: TPair<string, TArray<string>>;
  Tool: TBaseTool;
  PosA, PosF, PosO, Nudge, I, ToolRuns, Refuse: Integer;
  Disp: string;
begin
  Result := '';
  Nudge := 0;
  ToolRuns := 0;
  Refuse := 0;
  Content := FAsk('<question>' + UserInput + '</question>', 'user');

  while True do
  begin
    if IsCancelled then Exit('');

    // 模型有时会自己编造 <observation>，只保留第一个动作之前的部分
    PosA := Pos('<action>', Content);
    if PosA > 0 then
    begin
      PosO := PosEx('<observation>', Content, PosA);
      if PosO > 0 then Content := Copy(Content, 1, PosO - 1);
    end;

    Thought := ExtractTag(Content, 'thought');
    if Thought <> '' then DoLog('thought', Thought);

    PosF := Pos('<final_answer>', Content);
    // 终止条件：<final_answer> 出现在任何 <action> 之前
    if (PosF > 0) and ((PosA = 0) or (PosF < PosA)) then
    begin
      Result := ExtractTag(Content, 'final_answer');
      if Result = '' then
      begin
        Result := Trim(Copy(Content, PosF + Length('<final_answer>'), MaxInt));
        Result := Trim(StringReplace(Result, '</final_answer>', '', [rfReplaceAll, rfIgnoreCase]));
      end;
      if Result = '' then Result := Content;
      // 还没执行过任何工具就说“无法操作电脑”：多半是模型偷懒，提醒它重新走工具流程
      if (ToolRuns = 0) and (Refuse < 3) and LooksLikeRefusal(Result) then
      begin
        Inc(Refuse);
        Result := '';
        Content := FAsk(REFUSAL_NUDGE, 'user');
        Continue;
      end;
      Exit;
    end;

    if PosA = 0 then
    begin
      if (ToolRuns = 0) and (Refuse < 3) and LooksLikeRefusal(Content) then
      begin
        Inc(Refuse);
        Content := FAsk(REFUSAL_NUDGE, 'user');
        Continue;
      end;
      // 完全没有标签的普通回复，或多次提醒仍不输出 <action>：直接当作答案
      if (Pos('<thought>', Content) = 0) or (Nudge >= 2) then
      begin
        Result := Trim(Content);
        Exit;
      end;
      Inc(Nudge);
      Content := FAsk('<observation>注意：你没有输出 <action> 标签。' +
        '请重新输出 <thought> 和 <action>（或 <final_answer>）来完成当前步骤。</observation>', 'user');
      Continue;
    end;
    Nudge := 0;

    Action := ExtractTag(Content, 'action');
    if Action = '' then
    begin
      // 标签没有闭合：取 <action> 之后的全部内容
      Action := Trim(Copy(Content, PosA + Length('<action>'), MaxInt));
      if Action.EndsWith('</') then Delete(Action, Length(Action) - 1, 2);
      if Action.EndsWith('<') then Delete(Action, Length(Action), 1);
      Action := Trim(Action);
    end;

    try
      Parsed := ParseAction(Action);
      ToolName := Parsed.Key;
      Disp := ToolName + '(';
      for I := 0 to High(Parsed.Value) do
      begin
        if I > 0 then Disp := Disp + ', ';
        Disp := Disp + Parsed.Value[I];
      end;
      DoLog('action', Disp + ')');

      Tool := FTools.GetToolByName(ToolName);
      if Tool = nil then
        Observation := '错误: 未找到工具 - ' + ToolName
      else
      begin
        Observation := Tool.Execute(Parsed.Value);
        Inc(ToolRuns);
      end;
    except
      on E: Exception do
        Observation := '工具执行错误：' + E.Message;
    end;
    if IsCancelled then Exit('');
    DoLog('observation', Observation);

    // 将观察结果发回，继续循环
    Content := FAsk('<observation>' + Observation + '</observation>', 'user');
  end;
end;

end.

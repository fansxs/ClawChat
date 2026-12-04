unit ClawApi;

{ 通信层：真实模型一律通过 MakerAI 的通用组件 TAiChatConnection（按 DriverName 切换服务商）；
  “演示助手”仍是本地离线回复。流式回调可能来自后台线程，统一用 TThread.Queue 回到主线程。 }

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.DateUtils, System.Net.HttpClient,
  System.Generics.Collections, System.SyncObjs, System.IOUtils, System.StrUtils, System.RegularExpressions, IdHTTP,
  uMakerAi.Chat, uMakerAi.Chat.Messages, uMakerAi.Chat.AiConnection, uMakerAi.Chat.Initializations,
  ClawModel, ClawAgent;

type
  TDeltaEvent = reference to procedure(const AText: string);
  TFinishEvent = reference to procedure(const AError: string; AAborted: Boolean);

  TChatMsg = record
    IsUser: Boolean;
    Text: string;
  end;

  TChatStreamer = class
  private
    FSettings: TClawSettings;
    FKey: string;
    FMessages: TArray<TChatMsg>;
    FOnDelta: TDeltaEvent;
    FOnFinish: TFinishEvent;
    FConn: TAiChatConnection;
    FCancel: Boolean;
    FFinished: Boolean;
    FGotDelta: Boolean;
    FFinishTime: TDateTime;
    FHttp: TIdHTTP;
    FRaw, FDirectError: string;
    FChild: TChatStreamer;      // Agent 模式下当前正在进行的一次模型请求
    FAgentSteps: Boolean;       // 本轮是否已经执行过工具
    FPendingThought: string;
    procedure StartAgent;
    procedure RunAgent;
    procedure AgentLog(const AKind, AText: string);
    function AskModelSync(const AMsgs: TArray<TChatMsg>; const ASys: string): string;
    procedure PostDelta(const S: string);
    procedure Finish(const AError: string; AAborted: Boolean);
    procedure RunDemo;
    procedure StartAi;
    procedure StartDirect;
    procedure RunDirect;
    procedure DirectLine(const ALine: string);
    procedure ParseRaw;
    function DriverFor: string;
    function NormalizeUrl: string;
    function Clean(const S: string): string;
    function ExtractError(const S: string): string;
    procedure ConnReceiveData(const Sender: TObject; aMsg: TAiChatMessage; aResponse: TJSonObject; aRole, aText: string);
    procedure ConnReceiveDataEnd(const Sender: TObject; aMsg: TAiChatMessage; aResponse: TJSonObject; aRole, aText: string);
    procedure ConnError(Sender: TObject; const ErrorMsg: string; AException: Exception; const AResponse: IHTTPResponse);
  public
    constructor Create(const ASettings: TClawSettings; const AKey: string; const AMessages: TArray<TChatMsg>;
      AOnDelta: TDeltaEvent; AOnFinish: TFinishEvent);
    destructor Destroy; override;
    procedure Start;
    procedure Cancel;
  end;

implementation

var
  Sessions: TObjectList<TChatStreamer>;

procedure QueueMain(const AProc: TThreadProcedure);
begin
  TThread.Queue(nil, AProc);
end;

const
  // Agent 过程（思考 / 执行 / 结果）与最终回答之间的分隔行。
  // 之后的对话历史只保留这行之后的最终回答，避免过程文字干扰模型。
  AGENT_MARK = '**最终回答**';

function StripAgentProcess(const S: string): string;
var
  p: Integer;
begin
  Result := S;
  p := S.LastIndexOf(AGENT_MARK);
  if p >= 0 then
    Result := Trim(Copy(S, p + Length(AGENT_MARK) + 1, MaxInt));
end;

function FenceSafe(const S: string; AMax: Integer): string;
begin
  Result := Trim(S.Replace(#13#10, #10).Replace(#13, #10));
  if Length(Result) > AMax then
    Result := Copy(Result, 1, AMax) + #10 + '…（已省略 ' + IntToStr(Length(Result) - AMax) + ' 个字符）';
  Result := Result.Replace('```', ''''''' ');
end;

function QuoteLines(const S: string): string;
begin
  Result := '> ' + Trim(S.Replace(#13#10, #10).Replace(#13, #10)).Replace(#10, #10 + '> ');
end;

{ 把之前的对话整理成文字摘要（与 MzAgent 的 LoadHistoryFromJSON 一样，放进系统提示的 <history>）。
  之前用“伪造的 ReAct 历史消息”会让模型照着旧样子行事；摘要只交代“问过什么、答了什么、调用过什么工具”，
  每次新请求仍由模型重新判断并调用工具。上一轮模型说“无法操作电脑”的拒绝回答连同提问一起丢掉。 }
function BuildHistorySummary(const AMsgs: TArray<TChatMsg>): string;
var
  Lines: TList<string>;
  i, p, k, n, startIdx: Integer;
  body, answer, proc, tools: string;
  mt: TMatch;

  function Short(const S: string; AMax: Integer): string;
  begin
    Result := Trim(S.Replace(#13#10, #10).Replace(#13, #10)).Replace(#10, ' ');
    if Length(Result) > AMax then Result := Copy(Result, 1, AMax) + '…';
  end;

begin
  Result := '';
  Lines := TList<string>.Create;
  try
    for i := 0 to High(AMsgs) - 1 do
    begin
      if AMsgs[i].IsUser then
      begin
        Lines.Add('用户问: ' + Short(AMsgs[i].Text, 500));
        Continue;
      end;
      body := AMsgs[i].Text;
      tools := '';
      p := body.LastIndexOf(AGENT_MARK);
      if p >= 0 then
      begin
        proc := Copy(body, 1, p);
        answer := Trim(Copy(body, p + Length(AGENT_MARK) + 1, MaxInt));
        n := 0;
        for mt in TRegEx.Matches(proc, '\*\*执行\*\*\r?\n```\r?\n(.*?)\r?\n```', [roSingleLine]) do
        begin
          Inc(n);
          if n <= 6 then tools := tools + ' [已调用工具: ' + Short(mt.Groups[1].Value, 160) + ']';
        end;
      end
      else
      begin
        answer := Trim(body);
        if LooksLikeRefusal(answer) then
        begin
          if (Lines.Count > 0) and Lines[Lines.Count - 1].StartsWith('用户问: ') then
            Lines.Delete(Lines.Count - 1);
          Continue;
        end;
      end;
      if (answer = '') and (tools = '') then Continue;
      Lines.Add('Agent回答:' + tools + ' ' + Short(answer, 600));
    end;
    startIdx := Lines.Count - 16;   // 只带最近 8 轮左右
    if startIdx < 0 then startIdx := 0;
    for k := startIdx to Lines.Count - 1 do
    begin
      if Result <> '' then Result := Result + sLineBreak;
      Result := Result + Lines[k];
    end;
  finally
    Lines.Free;
  end;
end;

type
  // 接收 SSE 字节流并按行回调（行以 LF 结尾，UTF-8）
  TSseSink = class(TStream)
  private
    FBuf: TBytes;
    FLen: Integer;
    FOnLine: TProc<string>;
    FCancelled: TFunc<Boolean>;
  public
    constructor Create(const AOnLine: TProc<string>; const ACancelled: TFunc<Boolean>);
    procedure FlushTail;
    function Read(var Buffer; Count: Longint): Longint; override;
    function Write(const Buffer; Count: Longint): Longint; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;

constructor TSseSink.Create(const AOnLine: TProc<string>; const ACancelled: TFunc<Boolean>);
begin
  inherited Create;
  FOnLine := AOnLine;
  FCancelled := ACancelled;
end;

function TSseSink.Read(var Buffer; Count: Longint): Longint;
begin
  Result := 0;
end;

function TSseSink.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := 0;
end;

function TSseSink.Write(const Buffer; Count: Longint): Longint;
var
  i, start: Integer;
begin
  if FCancelled() then Abort;
  if Count > 0 then
  begin
    if FLen + Count > Length(FBuf) then SetLength(FBuf, (FLen + Count) * 2);
    Move(Buffer, FBuf[FLen], Count);
    Inc(FLen, Count);
  end;
  start := 0;
  for i := 0 to FLen - 1 do
    if FBuf[i] = 10 then
    begin
      FOnLine(TEncoding.UTF8.GetString(FBuf, start, i - start));
      start := i + 1;
    end;
  if start > 0 then
  begin
    if FLen - start > 0 then Move(FBuf[start], FBuf[0], FLen - start);
    Dec(FLen, start);
  end;
  Result := Count;
end;

procedure TSseSink.FlushTail;
begin
  if FLen > 0 then
  begin
    FOnLine(TEncoding.UTF8.GetString(FBuf, 0, FLen));
    FLen := 0;
  end;
end;

// 本机地址（127.x / localhost / ::1）
function IsLoopbackUrl(const AUrl: string): Boolean;
var
  u, h: string;
  p: Integer;
begin
  u := LowerCase(Trim(AUrl));
  p := Pos('://', u);
  if p > 0 then u := Copy(u, p + 3, MaxInt);
  p := Pos('/', u);
  if p > 0 then u := Copy(u, 1, p - 1);
  if u.StartsWith('[') then
  begin
    p := Pos(']', u);
    if p > 0 then h := Copy(u, 1, p) else h := u;
  end
  else
  begin
    p := Pos(':', u);
    if p > 0 then h := Copy(u, 1, p - 1) else h := u;
  end;
  Result := (h = 'localhost') or (h = '[::1]') or h.StartsWith('127.');
end;

procedure SweepSessions;
var
  i: Integer;
  s: TChatStreamer;
begin
  // 已结束一分钟以上的会话才释放，避免释放仍在回调栈里的对象
  for i := Sessions.Count - 1 downto 0 do
  begin
    s := Sessions[i];
    if s.FFinished and (MilliSecondsBetween(Now, s.FFinishTime) > 60000) and
      ((s.FConn = nil) or (not s.FConn.Busy)) then
      Sessions.Delete(i);
  end;
end;

{ TChatStreamer }

constructor TChatStreamer.Create(const ASettings: TClawSettings; const AKey: string; const AMessages: TArray<TChatMsg>;
  AOnDelta: TDeltaEvent; AOnFinish: TFinishEvent);
var
  i: Integer;
begin
  inherited Create;
  SweepSessions;
  FSettings := ASettings;
  FKey := AKey;
  FMessages := AMessages;
  for i := 0 to High(FMessages) do
    // Agent 模式要保留过程，之后在 RunAgent 里还原成 ReAct 格式的历史；普通聊天才只留最终回答
    if (not FMessages[i].IsUser) and (not FSettings.AgentEnabled) then
      FMessages[i].Text := StripAgentProcess(FMessages[i].Text);
  FOnDelta := AOnDelta;
  FOnFinish := AOnFinish;
  Sessions.Add(Self);   // 由本单元持有，结束后延迟释放
end;

destructor TChatStreamer.Destroy;
begin
  if FConn <> nil then
  begin
    FConn.OnReceiveData := nil;
    FConn.OnReceiveDataEnd := nil;
    FConn.OnError := nil;
    FreeAndNil(FConn);
  end;
  inherited;
end;

function TChatStreamer.Clean(const S: string): string;
begin
  Result := S;
  if FKey <> '' then Result := Result.Replace(FKey, '***');
end;

function TChatStreamer.ExtractError(const S: string): string;
var
  v: TJSONValue;
  o, e: TJSONObject;
begin
  Result := S;
  if (S = '') or (S[1] <> '{') then Exit;
  v := TJSONObject.ParseJSONValue(S);
  try
    if v is TJSONObject then
    begin
      o := TJSONObject(v);
      if o.TryGetValue<TJSONObject>('error', e) then
        Result := e.GetValue<string>('message', S)
      else
        Result := o.GetValue<string>('message', S);
    end;
  finally
    v.Free;
  end;
end;

procedure TChatStreamer.PostDelta(const S: string);
var
  cb: TDeltaEvent;
  t: string;
begin
  cb := FOnDelta;
  t := S;
  FGotDelta := True;
  QueueMain(
    procedure
    begin
      cb(t);
    end);
end;

procedure TChatStreamer.Finish(const AError: string; AAborted: Boolean);
var
  cb: TFinishEvent;
  e: string;
  a: Boolean;
begin
  if FFinished then Exit;
  FFinished := True;
  FFinishTime := Now;
  cb := FOnFinish;
  e := AError;
  a := AAborted;
  QueueMain(
    procedure
    begin
      cb(e, a);
    end);
end;

procedure TChatStreamer.Start;
begin
  if FSettings.Provider = pvDemo then
  begin
    TThread.CreateAnonymousThread(
      procedure
      begin
        try
          RunDemo;
          if not FCancel then Finish('', False);
        except
          on E: Exception do
            if not FCancel then Finish(Clean(E.Message), False);
        end;
      end).Start;
  end
  else
  begin
    try
      // 本机网关（如 PasClaw）走 Indy 直连：WinHTTP 会套用系统代理，导致 12029 连接失败
      if FSettings.AgentEnabled and (Length(FMessages) > 0) and FMessages[High(FMessages)].IsUser then
        StartAgent
      else if (FSettings.Provider = pvOpenAI) and IsLoopbackUrl(FSettings.BaseUrl) then
        StartDirect
      else
        StartAi;
    except
      on E: Exception do
        Finish(Clean(E.Message), False);
    end;
  end;
end;

procedure TChatStreamer.Cancel;
var
  child: TChatStreamer;
begin
  FCancel := True;
  TMonitor.Enter(Self);
  try
    child := FChild;
    if FHttp <> nil then
    begin
      try
        FHttp.Disconnect(False);
      except
      end;
    end;
  finally
    TMonitor.Exit(Self);
  end;
  if child <> nil then
  begin
    try
      child.Cancel;
    except
    end;
  end;
  if (FConn <> nil) and (not FFinished) then
  begin
    try
      FConn.Abort;
    except
    end;
  end;
  Finish('', True);
end;

{ ---------- Agent 模式 ----------
  把 MzAgent 的 ReAct 循环接在现有传输层之上：每一轮“问模型”都复用一个不带 Agent 的
  TChatStreamer（所以 MakerAI / 本机直连等连接方式都不用改），并在后台线程里等它返回完整回复。
  工具（读写文件、执行命令）在后台线程里执行，过程以 Markdown 逐步显示在回复里。 }

procedure TChatStreamer.StartAgent;
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      RunAgent;
    end).Start;
end;

procedure TChatStreamer.AgentLog(const AKind, AText: string);
var
  s: string;
begin
  if FCancel then Exit;
  if AKind = 'thought' then
  begin
    // 思考先暂存：只有后面真的执行了工具才显示；纯聊天时不会多出一段“思考”
    FPendingThought := AText;
    Exit;
  end;
  s := '';
  if FPendingThought <> '' then
  begin
    s := QuoteLines('**思考**　' + FPendingThought) + #10#10;
    FPendingThought := '';
  end;
  if AKind = 'action' then
  begin
    FAgentSteps := True;
    s := s + '**执行**' + #10 + '```' + #10 + FenceSafe(AText, 1200) + #10 + '```' + #10#10;
  end
  else if AKind = 'observation' then
    s := s + '**结果**' + #10 + '```' + #10 + FenceSafe(AText, 1500) + #10 + '```' + #10#10
  else
    Exit;
  PostDelta(s);
end;

function TChatStreamer.AskModelSync(const AMsgs: TArray<TChatMsg>; const ASys: string): string;
var
  done: TEvent;
  buf, err: string;
  child: TChatStreamer;
  cs: TClawSettings;
begin
  Result := '';
  if FCancel then Exit;
  buf := '';
  err := '';
  child := nil;
  done := TEvent.Create(nil, True, False, '');
  try
    cs := FSettings;
    cs.AgentEnabled := False;
    cs.SystemPrompt := ASys;
    // 子请求在主线程创建并启动（与普通聊天一致）；它的回调也在主线程执行，且先于 done 触发
    TThread.Synchronize(nil,
      procedure
      begin
        child := TChatStreamer.Create(cs, FKey, AMsgs,
          procedure(const T: string)
          begin
            buf := buf + T;
          end,
          procedure(const E: string; Aborted: Boolean)
          begin
            err := E;
            done.SetEvent;
          end);
        TMonitor.Enter(Self);
        try
          FChild := child;
        finally
          TMonitor.Exit(Self);
        end;
        if FCancel then
          done.SetEvent
        else
          child.Start;
      end);
    while done.WaitFor(100) = wrTimeout do
      if FCancel then Exit('');
    if FCancel then Exit('');
    if err <> '' then raise Exception.Create(err);
    Result := buf;
  finally
    TMonitor.Enter(Self);
    try
      FChild := nil;
    finally
      TMonitor.Exit(Self);
    end;
    done.Free;
  end;
end;

procedure TChatStreamer.RunAgent;
var
  hist: TList<TChatMsg>;
  runner: TReActRunner;
  dir, sys, answer, userInput: string;
begin
  hist := TList<TChatMsg>.Create;
  runner := nil;
  try
    try
      dir := Trim(FSettings.AgentDir);
      if dir = '' then dir := TPath.GetDocumentsPath;
      if not TDirectory.Exists(dir) then ForceDirectories(dir);

      // 之前的对话只作为文字摘要放进系统提示（见 BuildHistorySummary）；
      // hist 只装本次请求的 ReAct 往返（<question> → <action> → <observation> …），最后一条用户消息交给 ReAct 循环
      userInput := FMessages[High(FMessages)].Text;

      runner := TReActRunner.Create(dir,
        function(const Prompt, Role: string): string
        var
          p, q: Integer;
          mm: TChatMsg;
        begin
          mm.IsUser := True;
          mm.Text := Prompt;
          hist.Add(mm);
          Result := AskModelSync(hist.ToArray, sys);
          // 模型有时会自己编造 <observation>，写进历史前先截掉，避免它照着编下去
          p := Pos('<action>', Result);
          if p > 0 then
          begin
            q := PosEx('<observation>', Result, p);
            if q > 0 then Result := Copy(Result, 1, q - 1);
          end;
          mm.IsUser := False;
          mm.Text := Result;
          hist.Add(mm);
        end,
        procedure(const Kind, Text: string)
        begin
          AgentLog(Kind, Text);
        end,
        function: Boolean
        begin
          Result := FCancel;
        end);

      sys := runner.BuildSystemPrompt(BuildHistorySummary(FMessages));
      if Trim(FSettings.SystemPrompt) <> '' then
        sys := sys + sLineBreak + sLineBreak + '附加要求：' + Trim(FSettings.SystemPrompt);

      answer := runner.Run(userInput);
      if FCancel then Exit;
      if Trim(answer) = '' then answer := '（Agent 没有给出回答）';
      if FAgentSteps then PostDelta(AGENT_MARK + #10#10);
      PostDelta(answer);
      Finish('', False);
    except
      on E: Exception do
        if not FCancel then Finish(Clean(E.Message), False);
    end;
  finally
    runner.Free;
    hist.Free;
  end;
end;

procedure TChatStreamer.RunDemo;
var
  txt: string;
  pos, n: Integer;
begin
  if Length(FMessages) = 0 then Exit;
  txt := DemoAnswer(FMessages[High(FMessages)].Text);
  pos := 1;
  while pos <= Length(txt) do
  begin
    if FCancel then Exit;
    n := 6;
    // 不把代理对拆开
    if (pos + n - 1 < Length(txt)) and (Ord(txt[pos + n - 1]) >= $D800) and (Ord(txt[pos + n - 1]) <= $DBFF) then Inc(n);
    PostDelta(Copy(txt, pos, n));
    Inc(pos, n);
    Sleep(16);
  end;
end;

{ ---------- 本机直连（Indy，不走代理） ---------- }

procedure TChatStreamer.DirectLine(const ALine: string);
var
  s, payload, c: string;
  v: TJSONValue;
  o, d: TJSONObject;
  ch: TJSONArray;
  jv: TJSONValue;
begin
  s := ALine;
  if (s <> '') and (s[Length(s)] = #13) then Delete(s, Length(s), 1);
  if s = '' then Exit;
  // 注释行（含 PasClaw 的 ": pasclaw-tool {...}"）与其他 SSE 字段直接忽略
  if s.StartsWith(':') or s.StartsWith('event:') or s.StartsWith('id:') or s.StartsWith('retry:') then Exit;
  if s.StartsWith('data:') then
  begin
    payload := Trim(Copy(s, 6, MaxInt));
    if (payload = '') or (payload = '[DONE]') then Exit;
    v := TJSONObject.ParseJSONValue(payload);
    try
      if v is TJSONObject then
      begin
        o := TJSONObject(v);
        jv := o.Values['error'];
        if jv is TJSONObject then
        begin
          FDirectError := TJSONObject(jv).GetValue<string>('message', payload);
          Exit;
        end;
        jv := o.Values['choices'];
        if jv is TJSONArray then
        begin
          ch := TJSONArray(jv);
          if (ch.Count > 0) and (ch.Items[0] is TJSONObject) then
          begin
            jv := TJSONObject(ch.Items[0]).Values['delta'];
            if jv is TJSONObject then
            begin
              d := TJSONObject(jv);
              jv := d.Values['content'];
              if jv is TJSONString then
              begin
                c := TJSONString(jv).Value;
                if c <> '' then PostDelta(c);
              end;
            end;
          end;
        end;
      end;
    finally
      v.Free;
    end;
  end
  else if Length(FRaw) < 65536 then
    FRaw := FRaw + s + #10;
end;

// 网关没有按流式返回时，按完整 JSON 解析
procedure TChatStreamer.ParseRaw;
var
  v, jv: TJSONValue;
  o: TJSONObject;
  ch: TJSONArray;
begin
  v := TJSONObject.ParseJSONValue(Trim(FRaw));
  try
    if not (v is TJSONObject) then
    begin
      FDirectError := Trim(FRaw);
      Exit;
    end;
    o := TJSONObject(v);
    jv := o.Values['error'];
    if jv is TJSONObject then
    begin
      FDirectError := TJSONObject(jv).GetValue<string>('message', FRaw);
      Exit;
    end;
    jv := o.Values['choices'];
    if (jv is TJSONArray) and (TJSONArray(jv).Count > 0) and (TJSONArray(jv).Items[0] is TJSONObject) then
    begin
      ch := TJSONArray(jv);
      jv := TJSONObject(ch.Items[0]).Values['message'];
      if jv is TJSONObject then
      begin
        jv := TJSONObject(jv).Values['content'];
        if (jv is TJSONString) and (TJSONString(jv).Value <> '') then PostDelta(TJSONString(jv).Value);
      end;
    end;
  finally
    v.Free;
  end;
end;

procedure TChatStreamer.StartDirect;
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      RunDirect;
    end).Start;
end;

procedure TChatStreamer.RunDirect;
var
  http: TIdHTTP;
  sink: TSseSink;
  body: TStringStream;
  root, m: TJSONObject;
  arr: TJSONArray;
  i: Integer;
  url, sys: string;
begin
  url := '';
  http := nil;
  sink := nil;
  body := nil;
  try
    try
      url := NormalizeUrl + 'chat/completions';
      // 本机网关（PasClaw、Ollama、LM Studio 等）只提供明文 HTTP；填成 https 会因 TLS 握手失败而断开
      if url.StartsWith('https://', True) then url := 'http://' + Copy(url, 9, MaxInt);

      root := TJSONObject.Create;
      try
        root.AddPair('model', Trim(FSettings.Model));
        root.AddPair('stream', TJSONTrue.Create);
        arr := TJSONArray.Create;
        root.AddPair('messages', arr);
        sys := Trim(FSettings.SystemPrompt);
        if sys <> '' then
        begin
          m := TJSONObject.Create;
          m.AddPair('role', 'system');
          m.AddPair('content', sys);
          arr.Add(m);
        end;
        for i := 0 to High(FMessages) do
        begin
          m := TJSONObject.Create;
          if FMessages[i].IsUser then m.AddPair('role', 'user') else m.AddPair('role', 'assistant');
          m.AddPair('content', FMessages[i].Text);
          arr.Add(m);
        end;
        body := TStringStream.Create(root.ToJSON, TEncoding.UTF8);
      finally
        root.Free;
      end;

      sink := TSseSink.Create(
        procedure(L: string)
        begin
          DirectLine(L);
        end,
        function: Boolean
        begin
          Result := FCancel;
        end);

      http := TIdHTTP.Create(nil);
      http.ConnectTimeout := 10000;
      http.ReadTimeout := 600000;   // Agent 可能长时间不输出文字（执行工具中）
      http.HandleRedirects := True;
      http.Request.ContentType := 'application/json';
      http.Request.Charset := 'utf-8';
      http.Request.Accept := 'text/event-stream';
      if FKey <> '' then
        http.Request.CustomHeaders.AddValue('Authorization', 'Bearer ' + FKey);
      TMonitor.Enter(Self);
      try
        FHttp := http;
      finally
        TMonitor.Exit(Self);
      end;

      http.Post(url, body, sink);
      sink.FlushTail;

      if FCancel then Exit;
      if (FDirectError = '') and (not FGotDelta) and (Trim(FRaw) <> '') then ParseRaw;
      if FDirectError <> '' then
        Finish(Clean(ExtractError(FDirectError)), False)
      else
        Finish('', False);
    except
      on E: EIdHTTPProtocolException do
      begin
        if not FCancel then
          Finish(Clean('HTTP ' + IntToStr(E.ErrorCode) + '：' + Trim(ExtractError(E.ErrorMessage))), False);
      end;
      on E: EAbort do
        ;
      on E: Exception do
      begin
        if not FCancel then
        begin
          if url = '' then
            Finish(Clean(E.Message), False)
          else
            Finish(Clean('无法连接 ' + url + '：' + E.Message + '。请确认网关正在运行，端口和 token 与设置一致。'), False);
        end;
      end;
    end;
  finally
    TMonitor.Enter(Self);
    try
      FHttp := nil;
    finally
      TMonitor.Exit(Self);
    end;
    http.Free;
    sink.Free;
    body.Free;
  end;
end;

{ ---------- MakerAI ---------- }

function TChatStreamer.NormalizeUrl: string;
var
  u, rest, host, path, scheme: string;
  p: Integer;
begin
  u := Trim(FSettings.BaseUrl);
  p := Pos('#', u);
  if p > 0 then u := Copy(u, 1, p - 1);
  p := Pos('://', u);
  if p = 0 then raise Exception.Create('请输入有效的 HTTP 或 HTTPS 接口地址。');
  scheme := LowerCase(Copy(u, 1, p - 1));
  if (scheme <> 'http') and (scheme <> 'https') then raise Exception.Create('请输入有效的 HTTP 或 HTTPS 接口地址。');
  rest := Copy(u, p + 3, MaxInt);
  p := Pos('/', rest);
  if p = 0 then
  begin
    host := rest;
    path := '';
  end
  else
  begin
    host := Copy(rest, 1, p - 1);
    path := Copy(rest, p, MaxInt);
  end;
  while path.EndsWith('/') do path := Copy(path, 1, Length(path) - 1);
  // 用户若粘贴了完整端点，先去掉，MakerAI 驱动会自己追加
  if path.EndsWith('/chat/completions') then path := Copy(path, 1, Length(path) - Length('/chat/completions'));
  if path.EndsWith('/messages') then path := Copy(path, 1, Length(path) - Length('/messages'));
  if path = '' then path := '/v1';
  Result := scheme + '://' + host + path + '/';
end;

function TChatStreamer.DriverFor: string;
var
  h: string;
begin
  if FSettings.Provider = pvAnthropic then Exit('Claude');
  h := LowerCase(FSettings.BaseUrl);
  if h.Contains('deepseek') then Result := 'DeepSeek'
  else if h.Contains('moonshot') then Result := 'Kimi'
  else if h.Contains('groq.com') then Result := 'Groq'
  else if h.Contains('api.x.ai') then Result := 'Grok'
  else if h.Contains('dashscope') or h.Contains('aliyuncs') then Result := 'Qwen'
  else if h.Contains('bigmodel.cn') or h.Contains('z.ai') then Result := 'GLM'
  else if h.Contains('mistral.ai') then Result := 'Mistral'
  else if h.Contains('api.openai.com') then Result := 'OpenAi'
  else Result := 'GenericLLM';
end;

procedure TChatStreamer.StartAi;
var
  drv, sys: string;
  i: Integer;
  last: TChatMsg;
  role: string;
begin
  if Length(FMessages) = 0 then
  begin
    Finish('没有可发送的消息。', False);
    Exit;
  end;
  FConn := TAiChatConnection.Create(nil);
  drv := DriverFor;
  if not FConn.IsDriverAvailable(drv) then drv := 'GenericLLM';

  FConn.DriverName := drv;
  FConn.Model := Trim(FSettings.Model);
  FConn.Params.Values['Url'] := NormalizeUrl;
  if FKey <> '' then FConn.Params.Values['ApiKey'] := FKey;
  FConn.Params.Values['Asynchronous'] := 'True';   // 流式输出

  sys := Trim(FSettings.SystemPrompt);
  FConn.SystemPrompt.Text := sys;

  FConn.OnReceiveData := ConnReceiveData;
  FConn.OnReceiveDataEnd := ConnReceiveDataEnd;
  FConn.OnError := ConnError;

  // 历史消息先入列，最后一条用户消息触发请求
  for i := 0 to High(FMessages) - 1 do
  begin
    if FMessages[i].IsUser then role := 'user' else role := 'assistant';
    FConn.AddMessage(FMessages[i].Text, role);
  end;
  last := FMessages[High(FMessages)];
  if last.IsUser then
    FConn.AddMessageAndRun(last.Text, 'user', [])
  else
  begin
    FConn.AddMessage(last.Text, 'assistant');
    FConn.Run;
  end;
end;

procedure TChatStreamer.ConnReceiveData(const Sender: TObject; aMsg: TAiChatMessage; aResponse: TJSonObject;
  aRole, aText: string);
begin
  if FCancel or FFinished or (aText = '') then Exit;
  PostDelta(aText);
end;

procedure TChatStreamer.ConnReceiveDataEnd(const Sender: TObject; aMsg: TAiChatMessage; aResponse: TJSonObject;
  aRole, aText: string);
begin
  if FCancel or FFinished then Exit;
  // 不支持流式的驱动只在结束时给出完整文本
  if (not FGotDelta) and (aText <> '') then PostDelta(aText);
  Finish('', False);
end;

procedure TChatStreamer.ConnError(Sender: TObject; const ErrorMsg: string; AException: Exception;
  const AResponse: IHTTPResponse);
var
  m: string;
begin
  if FCancel or FFinished then Exit;
  m := ErrorMsg;
  if (m = '') and (AException <> nil) then m := AException.Message;
  if (m = '') and (AResponse <> nil) then m := AResponse.ContentAsString;
  m := Trim(ExtractError(m));
  if m = '' then m := '连接失败，请检查模型设置后重试。';
  if m.Contains('12029') or m.Contains('12007') then
    m := m + '（请求地址：' + FSettings.BaseUrl + '。若使用代理或 VPN，请检查系统代理设置）';
  Finish(Clean(m), False);
end;

initialization
  Sessions := TObjectList<TChatStreamer>.Create(True);

finalization
  try
    Sessions.Free;
  except
  end;

end.

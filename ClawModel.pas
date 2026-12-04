unit ClawModel;

{ 数据模型、本地持久化（JSON）、离线演示回复、Markdown 导出。对应原项目 types.ts / workspace.ts / chat.ts(demoAnswer) }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.JSON, System.IOUtils,
  System.RegularExpressions, System.DateUtils, System.NetEncoding;

type
  TProvider = (pvDemo, pvOpenAI, pvAnthropic);

  TAttachment = record
    Id, Name, Text: string;
    Size: Integer;
  end;

  TMsgStatus = (msComplete, msStreaming, msStopped, msError);

  TClawMessage = class
  public
    Id: string;
    IsUser: Boolean;
    Content: string;
    CreatedAt: Int64;
    Attachments: TArray<TAttachment>;
    Status: TMsgStatus;
    ErrorText: string;
    Demo: Boolean;
    function FullContent: string;   // 附件内容拼入发送文本（同 message.ts）
  end;

  TClawConversation = class
  public
    Id, Title: string;
    Messages: TObjectList<TClawMessage>;
    UpdatedAt: Int64;
    Pinned: Boolean;
    constructor Create;
    destructor Destroy; override;
  end;

  TClawSettings = record
    Provider: TProvider;
    BaseUrl, Model, SystemPrompt: string;
    AgentEnabled: Boolean;   // Agent 模式：允许模型读写文件、执行命令
    AgentDir: string;        // Agent 工作目录（空 = 用户文档目录）
  end;

  TClawWorkspace = class
  public
    Conversations: TObjectList<TClawConversation>;
    ActiveId: string;
    Settings: TClawSettings;
    Dark: Boolean;
    Titlebar: string;     // auto | windows | macos
    ApiKey: string;
    LoadFailed: Boolean;   // 启动时存档存在却没读出来：下次保存前先把原文件另存，避免被空工作区覆盖
    constructor Create;
    destructor Destroy; override;
    function Find(const AId: string): TClawConversation;
    function LoadFile(const AFile: string): Boolean;
    procedure Load;
    procedure Save;
  end;

function NewId: string;
function NowMs: Int64;
function DataDir: string;
procedure LogError(const S: string);
function DemoAnswer(const AInput: string): string;
function ExportMarkdown(AConv: TClawConversation): string;
function ProviderName(P: TProvider): string;

const
  DEFAULT_SYSTEM_PROMPT = '你是一位善于思考、表达清晰的 AI 助手。请优先使用中文回答，必要时使用 Markdown 排版。';

implementation

function NewId: string;
begin
  Result := TGUID.NewGuid.ToString;
  Result := Result.Replace('{', '').Replace('}', '');
end;

function NowMs: Int64;
begin
  Result := DateTimeToUnix(Now, False) * 1000 + MilliSecondOf(Now);
end;

function DataDir: string;
begin
  Result := TPath.Combine(TPath.GetHomePath, 'ClawChat');
  // 从改名前的 ClayChat 目录迁移已有数据
  if (not TDirectory.Exists(Result)) and TDirectory.Exists(TPath.Combine(TPath.GetHomePath, 'ClayChat')) then
    try
      TDirectory.Move(TPath.Combine(TPath.GetHomePath, 'ClayChat'), Result);
    except
    end;
  ForceDirectories(Result);
end;

procedure LogError(const S: string);
begin
  try
    TFile.AppendAllText(TPath.Combine(DataDir, 'error.log'),
      FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + '  ' + S + sLineBreak, TEncoding.UTF8);
  except
  end;
end;

function ProviderName(P: TProvider): string;
begin
  case P of
    pvDemo: Result := '演示助手';
    pvOpenAI: Result := 'OpenAI 兼容';
  else
    Result := 'Claude API';
  end;
end;

{ TClawMessage }

function TClawMessage.FullContent: string;
var
  a: TAttachment;
begin
  Result := Content;
  for a in Attachments do
    Result := Result + sLineBreak + sLineBreak + '【附件：' + a.Name + '】' + sLineBreak + a.Text;
end;

{ TClawConversation }

constructor TClawConversation.Create;
begin
  Messages := TObjectList<TClawMessage>.Create(True);
end;

destructor TClawConversation.Destroy;
begin
  Messages.Free;
  inherited;
end;

{ TClawWorkspace }

constructor TClawWorkspace.Create;
begin
  Conversations := TObjectList<TClawConversation>.Create(True);
  Settings.Provider := pvDemo;
  Settings.BaseUrl := 'https://api.openai.com/v1';
  Settings.Model := '';
  Settings.SystemPrompt := DEFAULT_SYSTEM_PROMPT;
  Settings.AgentEnabled := True;   // 默认开启：对话里让它打开记事本、读写文件即可直接执行
  Settings.AgentDir := '';
  Dark := False;
  Titlebar := 'macos';
end;

destructor TClawWorkspace.Destroy;
begin
  Conversations.Free;
  inherited;
end;

function TClawWorkspace.Find(const AId: string): TClawConversation;
var
  c: TClawConversation;
begin
  Result := nil;
  if AId = '' then Exit;
  for c in Conversations do
    if c.Id = AId then Exit(c);
end;

procedure TClawWorkspace.Save;
var
  root, s, o, mo, ao: TJSONObject;
  convs, msgs, atts: TJSONArray;
  c: TClawConversation;
  m: TClawMessage;
  a: TAttachment;
  tmp, target: string;
  st: string;
begin
  root := TJSONObject.Create;
  try
    root.AddPair('version', TJSONNumber.Create(1));
    root.AddPair('activeId', ActiveId);
    if Dark then root.AddPair('theme', 'dark') else root.AddPair('theme', 'light');
    root.AddPair('titlebar', Titlebar);
    s := TJSONObject.Create;
    case Settings.Provider of
      pvDemo: s.AddPair('provider', 'demo');
      pvOpenAI: s.AddPair('provider', 'openai');
    else
      s.AddPair('provider', 'anthropic');
    end;
    s.AddPair('baseUrl', Settings.BaseUrl);
    s.AddPair('model', Settings.Model);
    s.AddPair('systemPrompt', Settings.SystemPrompt);
    s.AddPair('agentEnabled', TJSONBool.Create(Settings.AgentEnabled));
    s.AddPair('agentV2', TJSONTrue.Create);
    s.AddPair('agentDir', Settings.AgentDir);
    root.AddPair('settings', s);
    convs := TJSONArray.Create;
    for c in Conversations do
    begin
      o := TJSONObject.Create;
      o.AddPair('id', c.Id);
      o.AddPair('title', c.Title);
      o.AddPair('updatedAt', TJSONNumber.Create(c.UpdatedAt));
      o.AddPair('pinned', TJSONBool.Create(c.Pinned));
      msgs := TJSONArray.Create;
      for m in c.Messages do
      begin
        mo := TJSONObject.Create;
        mo.AddPair('id', m.Id);
        if m.IsUser then mo.AddPair('role', 'user') else mo.AddPair('role', 'assistant');
        mo.AddPair('content', m.Content);
        mo.AddPair('createdAt', TJSONNumber.Create(m.CreatedAt));
        case m.Status of
          msComplete: st := 'complete';
          msStreaming: st := 'stopped';
          msStopped: st := 'stopped';
        else
          st := 'error';
        end;
        mo.AddPair('status', st);
        if m.ErrorText <> '' then mo.AddPair('error', m.ErrorText);
        mo.AddPair('demo', TJSONBool.Create(m.Demo));
        if Length(m.Attachments) > 0 then
        begin
          atts := TJSONArray.Create;
          for a in m.Attachments do
          begin
            ao := TJSONObject.Create;
            ao.AddPair('id', a.Id);
            ao.AddPair('name', a.Name);
            ao.AddPair('text', a.Text);
            ao.AddPair('size', TJSONNumber.Create(a.Size));
            atts.AddElement(ao);
          end;
          mo.AddPair('attachments', atts);
        end;
        msgs.AddElement(mo);
      end;
      o.AddPair('messages', msgs);
      convs.AddElement(o);
    end;
    root.AddPair('conversations', convs);
    target := TPath.Combine(DataDir, 'workspace.json');
    tmp := target + '.tmp';
    TFile.WriteAllText(tmp, root.ToJSON, TEncoding.UTF8);
    // 不再“先删旧文件再改名”（删完改名失败就什么都没了）：先留备份，再用新内容覆盖，任何时刻磁盘上都有完整存档
    if TFile.Exists(target) then
    begin
      if LoadFailed then
      begin
        TFile.Copy(target, target + '.corrupt', True);   // 读不出来的旧存档另存一份，不被覆盖掉
        LoadFailed := False;
      end
      else
        TFile.Copy(target, target + '.bak', True);
    end;
    TFile.Copy(tmp, target, True);
    TFile.Delete(tmp);
    // API Key 单独存放，不进入会话文件 / 导出
    TFile.WriteAllText(TPath.Combine(DataDir, 'secret.dat'), TNetEncoding.Base64.Encode(ApiKey), TEncoding.UTF8);
  finally
    root.Free;
  end;
end;

{ 早期版本的源文件没有 BOM，Delphi 把 UTF-8 中文按 ANSI 读，默认系统提示词被“乱码化”后写进了
  workspace.json；之后源码虽已修好，但启动时仍会把磁盘上的乱码读回来。这里识别并还原。 }
function IsGarbledPrompt(const S: string): Boolean;
var
  b: TBytes;
  fixed: string;
  i: Integer;
  hasCjk: Boolean;
begin
  Result := False;
  if S = '' then Exit;
  // 1) 含 Unicode 替换字符，必然是解码失败的产物
  if Pos(Char($FFFD), S) > 0 then Exit(True);
  // 2) 等于“默认提示词被当成 ANSI 解码”的结果
  if S = TEncoding.Default.GetString(TEncoding.UTF8.GetBytes(DEFAULT_SYSTEM_PROMPT)) then Exit(True);
  // 3) 通用判断：按 ANSI 编码回字节，再按 UTF-8 解码，若能得到干净的中文，说明原文是乱码
  b := TEncoding.Default.GetBytes(S);
  fixed := TEncoding.UTF8.GetString(b);
  if (fixed = S) or (Pos(Char($FFFD), fixed) > 0) then Exit;
  hasCjk := False;
  for i := 1 to Length(fixed) do
    if (Ord(fixed[i]) >= $4E00) and (Ord(fixed[i]) <= $9FFF) then
    begin
      hasCjk := True;
      Break;
    end;
  Result := hasCjk;
end;

function JStr(O: TJSONObject; const K, D: string): string;
var
  v: TJSONValue;
begin
  v := O.GetValue(K);
  if (v = nil) or (v is TJSONNull) then Result := D else Result := v.Value;
end;

function JInt(O: TJSONObject; const K: string; D: Int64): Int64;
begin
  Result := StrToInt64Def(JStr(O, K, ''), D);
end;

function JBool(O: TJSONObject; const K: string; D: Boolean): Boolean;
var
  v: TJSONValue;
begin
  v := O.GetValue(K);
  if v is TJSONBool then Result := TJSONBool(v).AsBoolean
  else if v = nil then Result := D
  else Result := SameText(v.Value, 'true');
end;

{ 读取一个存档文件。设置和对话分开处理：设置里任何一项读不出来，都不能让对话跟着丢；
  单条对话 / 消息损坏也只跳过那一条。读到了 JSON 对象就算成功。 }
function TClawWorkspace.LoadFile(const AFile: string): Boolean;
var
  v, sv: TJSONValue;
  root, o, mo, s, ao: TJSONObject;
  arr, marr, aarr: TJSONArray;
  i, j, k: Integer;
  c: TClawConversation;
  m: TClawMessage;
  att: TAttachment;
  atts: TArray<TAttachment>;
  p: string;
begin
  Result := False;
  if not TFile.Exists(AFile) then Exit;
  v := TJSONObject.ParseJSONValue(TFile.ReadAllText(AFile, TEncoding.UTF8));
  if not (v is TJSONObject) then
  begin
    v.Free;
    Exit;
  end;
  root := TJSONObject(v);
  try
    try
      Dark := JStr(root, 'theme', 'light') = 'dark';
      Titlebar := JStr(root, 'titlebar', 'macos');
      if (Titlebar <> 'auto') and (Titlebar <> 'windows') and (Titlebar <> 'macos') then Titlebar := 'macos';
      sv := root.GetValue('settings');
      if sv is TJSONObject then
      begin
        s := TJSONObject(sv);
        p := JStr(s, 'provider', 'demo');
        if p = 'openai' then Settings.Provider := pvOpenAI
        else if p = 'anthropic' then Settings.Provider := pvAnthropic
        else Settings.Provider := pvDemo;
        Settings.BaseUrl := JStr(s, 'baseUrl', Settings.BaseUrl);
        Settings.Model := JStr(s, 'model', '');
        Settings.SystemPrompt := JStr(s, 'systemPrompt', Settings.SystemPrompt);
        if IsGarbledPrompt(Settings.SystemPrompt) then Settings.SystemPrompt := DEFAULT_SYSTEM_PROMPT;
        // 旧版本默认关闭 Agent，用户根本没碰过这个开关；没有 agentV2 标记的旧配置一律改为开启一次，
        // 之后用户在设置里手动关闭会被记住（agentV2 = true）
        if JBool(s, 'agentV2', False) then Settings.AgentEnabled := JBool(s, 'agentEnabled', True)
        else Settings.AgentEnabled := True;
        Settings.AgentDir := JStr(s, 'agentDir', '');
      end;
    except
      on E: Exception do LogError('读取设置出错：' + E.Message);
    end;
    arr := nil;
    if root.GetValue('conversations') is TJSONArray then arr := TJSONArray(root.GetValue('conversations'));
    if arr <> nil then
      for i := 0 to arr.Count - 1 do
      begin
        if not (arr.Items[i] is TJSONObject) then Continue;
        try
          o := TJSONObject(arr.Items[i]);
          c := TClawConversation.Create;
          Conversations.Add(c);   // 先加入列表由工作区持有；中途出错也保留已读到的部分
          c.Id := JStr(o, 'id', NewId);
          c.Title := JStr(o, 'title', '新对话');
          c.UpdatedAt := JInt(o, 'updatedAt', NowMs);
          c.Pinned := JBool(o, 'pinned', False);
          marr := nil;
          if o.GetValue('messages') is TJSONArray then marr := TJSONArray(o.GetValue('messages'));
          if marr <> nil then
            for j := 0 to marr.Count - 1 do
            begin
              if not (marr.Items[j] is TJSONObject) then Continue;
              mo := TJSONObject(marr.Items[j]);
              m := TClawMessage.Create;
              c.Messages.Add(m);
              m.Id := JStr(mo, 'id', NewId);
              m.IsUser := JStr(mo, 'role', 'user') = 'user';
              m.Content := JStr(mo, 'content', '');
              m.CreatedAt := JInt(mo, 'createdAt', 0);
              p := JStr(mo, 'status', 'complete');
              if p = 'error' then m.Status := msError
              else if p = 'stopped' then m.Status := msStopped
              else m.Status := msComplete;
              m.ErrorText := JStr(mo, 'error', '');
              m.Demo := JBool(mo, 'demo', False);
              SetLength(atts, 0);
              aarr := nil;
              if mo.GetValue('attachments') is TJSONArray then aarr := TJSONArray(mo.GetValue('attachments'));
              if aarr <> nil then
                for k := 0 to aarr.Count - 1 do
                  if aarr.Items[k] is TJSONObject then
                  begin
                    ao := TJSONObject(aarr.Items[k]);
                    att.Id := JStr(ao, 'id', NewId);
                    att.Name := JStr(ao, 'name', '');
                    att.Text := JStr(ao, 'text', '');
                    att.Size := Integer(JInt(ao, 'size', 0));
                    SetLength(atts, Length(atts) + 1);
                    atts[High(atts)] := att;
                  end;
              m.Attachments := atts;
            end;
        except
          on E: Exception do LogError('读取第 ' + IntToStr(i + 1) + ' 个对话出错：' + E.Message);
        end;
      end;
    ActiveId := JStr(root, 'activeId', '');
    if Find(ActiveId) = nil then ActiveId := '';
    Result := True;
  finally
    root.Free;
  end;
end;

procedure TClawWorkspace.Load;
var
  fn: string;
  ok: Boolean;

  function TryFile(const AFile: string): Boolean;
  begin
    Result := False;
    try
      Result := LoadFile(AFile);
    except
      on E: Exception do LogError('读取存档 ' + ExtractFileName(AFile) + ' 失败：' + E.Message);
    end;
    if not Result then Conversations.Clear;
  end;

begin
  fn := TPath.Combine(DataDir, 'workspace.json');
  if TFile.Exists(TPath.Combine(DataDir, 'secret.dat')) then
    try
      ApiKey := TNetEncoding.Base64.Decode(TFile.ReadAllText(TPath.Combine(DataDir, 'secret.dat'), TEncoding.UTF8));
    except
      ApiKey := '';
    end;
  // 主存档读不出来（损坏 / 半截 / 上次保存中途失败）时，依次退回备份和临时文件
  ok := TryFile(fn);
  if (not ok) and TFile.Exists(fn) then LoadFailed := True;
  if not ok then ok := TryFile(fn + '.bak');
  if not ok then ok := TryFile(fn + '.tmp');
end;

{ ---- 演示回复（逐字对应 chat.ts 的 demoAnswer） ---- }

function DemoAnswer(const AInput: string): string;
var
  notice: string;
begin
  notice := '> **离线演示** · 以下为预设内容，没有调用大模型。连接你的模型后，即可获得针对问题的真实回复。' + #10#10;
  if TRegEx.IsMatch(AInput, '代码|编程|程序|函数|code|react|python|开发', [roIgnoreCase]) then
    Exit(notice +
      '## 从一个小而完整的版本开始' + #10#10 +
      '把需求拆成 **输入、处理、输出**，先跑通一条完整流程，再逐步扩展。' + #10#10 +
      '```typescript' + #10 +
      'type Idea = { title: string; done: boolean };' + #10#10 +
      'function nextStep(ideas: Idea[]) {' + #10 +
      '  return ideas.find(idea => !idea.done);' + #10 +
      '}' + #10 +
      '```' + #10#10 +
      '1. 明确用户要完成的任务。' + #10 +
      '2. 写出最小可运行的实现。' + #10 +
      '3. 用真实场景验证，再打磨细节。' + #10#10 +
      '这是 Markdown 和代码排版的演示。你可以在左下角的 **设置** 中连接模型，继续讨论你的具体需求。');
  if TRegEx.IsMatch(AInput, '写|文章|文案|邮件|表达', [roIgnoreCase]) then
    Exit(notice +
      '## 好的表达，从一个清晰的想法开始' + #10#10 +
      '先问自己三个问题：' + #10#10 +
      '- **写给谁？** 确定读者和他们关心的事。' + #10 +
      '- **想说什么？** 用一句话写下核心观点。' + #10 +
      '- **希望发生什么？** 给读者一个明确的下一步。' + #10#10 +
      '> 把复杂留给思考，把清晰留给表达。' + #10#10 +
      '可以试试这个结构：**提出问题 → 给出观点 → 用例子说明 → 邀请行动**。' + #10#10 +
      '连接模型后，我就能根据你的内容协助起草、润色和调整语气。');
  Result := notice +
    '## 给想法一个开始的地方' + #10#10 +
    '欢迎来到 **Claw Chat**。这是一个同时支持网页和桌面的 AI 对话工作台。' + #10#10 +
    '你可以在这里体验：' + #10#10 +
    '- 流式消息与 Markdown 排版' + #10 +
    '- 本地会话保存、搜索与收藏' + #10 +
    '- 文本附件与对话导出' + #10 +
    '- 浅色和深色主题' + #10#10 +
    '### 下一步' + #10#10 +
    '打开 **设置 → 模型连接**，选择协议，填写接口地址和模型 ID。保存后再次发送消息，就会调用你自己的模型服务。' + #10#10 +
    '你的这条消息已保存在当前对话中，可以随时回来继续。';
end;

function ExportMarkdown(AConv: TClawConversation): string;
var
  sb: TStringBuilder;
  m: TClawMessage;
  first: Boolean;
  a: TAttachment;
  names: string;
begin
  sb := TStringBuilder.Create;
  try
    sb.Append('# ').Append(AConv.Title).Append(#10#10);
    first := True;
    for m in AConv.Messages do
    begin
      if not first then sb.Append(#10#10'---'#10#10);
      first := False;
      if m.IsUser then sb.Append('## 你') else if m.Demo then sb.Append('## Claw（演示）') else sb.Append('## Claw');
      sb.Append(#10#10).Append(m.Content);
      if Length(m.Attachments) > 0 then
      begin
        names := '';
        for a in m.Attachments do
        begin
          if names <> '' then names := names + '、';
          names := names + a.Name;
        end;
        sb.Append(#10#10'附件：').Append(names);
      end;
      if m.ErrorText <> '' then sb.Append(#10#10'> ').Append(m.ErrorText);
    end;
    sb.Append(#10);
    Result := sb.ToString;
  finally
    sb.Free;
  end;
end;

end.

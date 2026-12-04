unit ClawTools;

{ Agent 工具层（移植自 MzAgent 的 Tools.pas，去掉 VCL / Winapi 依赖，支持 Windows / macOS / Linux）。
  三个工具：read_file、write_to_file、run_terminal_command。
  命令在后台线程里同步执行，Windows 用 cmd.exe，macOS / Linux 用 /bin/sh。 }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  TBaseTool = class abstract
  protected
    FWorkDir: string;
    FCancelled: TFunc<Boolean>;
    function AbsPath(const P: string): string;
    function IsCancelled: Boolean;
  public
    function GetName: string; virtual; abstract;
    function GetSignature: string; virtual; abstract;
    function GetDescription: string; virtual; abstract;
    function Execute(const Args: TArray<string>): string; virtual; abstract;
    procedure Setup(const AWorkDir: string; const ACancelled: TFunc<Boolean>);
  end;

  TReadFileTool = class(TBaseTool)
  public
    function GetName: string; override;
    function GetSignature: string; override;
    function GetDescription: string; override;
    function Execute(const Args: TArray<string>): string; override;
  end;

  TWriteToFileTool = class(TBaseTool)
  public
    function GetName: string; override;
    function GetSignature: string; override;
    function GetDescription: string; override;
    function Execute(const Args: TArray<string>): string; override;
  end;

  TRunTerminalCommandTool = class(TBaseTool)
  public
    function GetName: string; override;
    function GetSignature: string; override;
    function GetDescription: string; override;
    function Execute(const Args: TArray<string>): string; override;
  end;

  TToolList = class(TObjectList<TBaseTool>)
  public
    function GetToolByName(const Name: string): TBaseTool;
    function GetToolDescriptions: string;
    procedure Setup(const AWorkDir: string; const ACancelled: TFunc<Boolean>);
  end;

function DefaultToolList: TToolList;
function PlatformName: string;

implementation

uses
  System.IOUtils
{$IFDEF MSWINDOWS}
  , Winapi.Windows
{$ENDIF}
{$IFDEF POSIX}
  , Posix.Stdlib
{$ENDIF}
  ;

const
  MAX_READ_BYTES = 60000;     // read_file 最多读取的字节数
  TIMEOUT_MS = 3600000;       // 命令最长等待时间（60 分钟）
  MAX_OUTPUT = 20000;         // 回传给模型的命令输出最大字符数

function PlatformName: string;
begin
{$IF defined(MSWINDOWS)}
  Result := 'Windows';
{$ELSEIF defined(MACOS)}
  Result := 'macOS';
{$ELSEIF defined(LINUX)}
  Result := 'Linux';
{$ELSE}
  Result := 'Unknown';
{$ENDIF}
end;

function UserHome: string;
begin
{$IFDEF MSWINDOWS}
  Result := System.SysUtils.GetEnvironmentVariable('USERPROFILE');
{$ELSE}
  Result := System.SysUtils.GetEnvironmentVariable('HOME');
{$ENDIF}
  if Result = '' then Result := TPath.GetHomePath;
end;

{ TBaseTool }

procedure TBaseTool.Setup(const AWorkDir: string; const ACancelled: TFunc<Boolean>);
begin
  FWorkDir := AWorkDir;
  FCancelled := ACancelled;
end;

function TBaseTool.IsCancelled: Boolean;
begin
  Result := Assigned(FCancelled) and FCancelled();
end;

function TBaseTool.AbsPath(const P: string): string;
begin
  Result := Trim(P);
  if (Result = '~') or Result.StartsWith('~/') or Result.StartsWith('~\') then
    Result := UserHome + Copy(Result, 2, MaxInt);
  if Result = '' then Exit(FWorkDir);
  if (not TPath.IsPathRooted(Result)) and (FWorkDir <> '') then
    Result := TPath.Combine(FWorkDir, Result);
end;

{ TReadFileTool }

function TReadFileTool.GetName: string;
begin
  Result := 'read_file';
end;

function TReadFileTool.GetSignature: string;
begin
  Result := '(file_path: str)';
end;

function TReadFileTool.GetDescription: string;
begin
  Result := '用于读取文件内容（UTF-8 文本，过大的文件只返回开头部分）';
end;

function TReadFileTool.Execute(const Args: TArray<string>): string;
var
  FilePath: string;
  fs: TFileStream;
  Bytes: TBytes;
  n: Integer;
  Truncated: Boolean;
begin
  if Length(Args) < 1 then
    Exit('错误: read_file 需要一个参数 (file_path)');

  FilePath := AbsPath(Args[0]);
  if TDirectory.Exists(FilePath) then
    Exit('错误: 这是一个目录而不是文件 - ' + FilePath + '。列出目录内容请使用 run_terminal_command。');
  if not TFile.Exists(FilePath) then
    Exit('错误: 文件不存在 - ' + FilePath);

  try
    fs := TFileStream.Create(FilePath, fmOpenRead or fmShareDenyNone);
    try
      Truncated := fs.Size > MAX_READ_BYTES;
      if Truncated then n := MAX_READ_BYTES else n := Integer(fs.Size);
      SetLength(Bytes, n);
      if n > 0 then fs.ReadBuffer(Bytes[0], n);
    finally
      fs.Free;
    end;
    Result := TEncoding.UTF8.GetString(Bytes);
    if (Result <> '') and (Result[1] = #$FEFF) then Delete(Result, 1, 1);
    if Truncated then
      Result := Result + sLineBreak + '...（文件过大，只显示了前 ' + IntToStr(MAX_READ_BYTES) + ' 字节）';
  except
    on E: Exception do
      Result := '读取文件错误: ' + E.Message;
  end;
end;

{ TWriteToFileTool }

function TWriteToFileTool.GetName: string;
begin
  Result := 'write_to_file';
end;

function TWriteToFileTool.GetSignature: string;
begin
  Result := '(file_path: str, content: str)';
end;

function TWriteToFileTool.GetDescription: string;
begin
  Result := '将指定内容写入指定文件（UTF-8，无 BOM；目录不存在会自动创建，已有文件会被覆盖）';
end;

function TWriteToFileTool.Execute(const Args: TArray<string>): string;
var
  FilePath, Dir: string;
begin
  if Length(Args) < 2 then
    Exit('错误: write_to_file 需要两个参数 (file_path, content)');

  FilePath := AbsPath(Args[0]);
  try
    Dir := ExtractFilePath(FilePath);
    if (Dir <> '') and (not TDirectory.Exists(Dir)) then ForceDirectories(Dir);
    // 内容已由 ParseAction 还原转义；TEncoding.UTF8.GetBytes 不带 BOM，脚本文件也能直接执行
    TFile.WriteAllBytes(FilePath, TEncoding.UTF8.GetBytes(Args[1]));
    Result := 'Write success: ' + FilePath;
  except
    on E: Exception do
      Result := '写入文件错误: ' + E.Message;
  end;
end;

{ TRunTerminalCommandTool }

function TRunTerminalCommandTool.GetName: string;
begin
  Result := 'run_terminal_command';
end;

function TRunTerminalCommandTool.GetSignature: string;
begin
  Result := '(command: str)';
end;

function TRunTerminalCommandTool.GetDescription: string;
begin
  Result := '用于执行终端命令（在工作目录下执行，最长 60 分钟；图形程序请让它在后台启动）';
end;

{$IFDEF MSWINDOWS}

// 匿名管道版：只等待 cmd.exe 本身结束，不等待管道 EOF，
// 所以像记事本这样的图形程序持有管道句柄时也不会卡住或报文件占用错误。
function RunShell(const Command, WorkDir: string; const IsCancelled: TFunc<Boolean>;
  out ExitCodeOut: Integer; out TimedOut, WasCancelled: Boolean): string;
var
  CmdLine: string;
  SA: TSecurityAttributes;
  SI: TStartupInfo;
  PI: TProcessInformation;
  hRead, hWrite, hNul: THandle;
  Buf: array[0..4095] of Byte;
  Avail, Got, ExitCode: DWORD;
  Raw: TMemoryStream;
  Bytes: TBytes;
  Enc: TEncoding;
  StartTick: Cardinal;
  Finished: Boolean;
  WD: PChar;

  procedure Drain;
  begin
    while PeekNamedPipe(hRead, nil, 0, nil, @Avail, nil) and (Avail > 0) do
    begin
      if (not ReadFile(hRead, Buf, SizeOf(Buf), Got, nil)) or (Got = 0) then
        Break;
      Raw.WriteBuffer(Buf, Got);
    end;
  end;

begin
  Result := '';
  ExitCodeOut := 0;
  TimedOut := False;
  WasCancelled := False;

  FillChar(SA, SizeOf(SA), 0);
  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;
  SA.lpSecurityDescriptor := nil;

  hRead := 0;
  hWrite := 0;
  if not CreatePipe(hRead, hWrite, @SA, 0) then
  begin
    ExitCodeOut := -1;
    Exit('无法创建管道: ' + SysErrorMessage(GetLastError));
  end;
  SetHandleInformation(hRead, HANDLE_FLAG_INHERIT, 0);

  // 标准输入给 NUL，避免命令（如 pause）等待输入而卡住
  hNul := CreateFile('NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE,
    @SA, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);

  Raw := TMemoryStream.Create;
  try
    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES;
    SI.hStdInput := hNul;
    SI.hStdOutput := hWrite;
    SI.hStdError := hWrite;

    // /s 让 cmd 统一去掉最外层引号，命令里再有引号也不会被误解析
    CmdLine := 'cmd.exe /d /s /c "' + Command + '"';
    UniqueString(CmdLine);
    if WorkDir <> '' then WD := PChar(WorkDir) else WD := nil;

    FillChar(PI, SizeOf(PI), 0);
    if not CreateProcess(nil, PChar(CmdLine), nil, nil, True, CREATE_NO_WINDOW,
      nil, WD, SI, PI) then
    begin
      ExitCodeOut := -1;
      Exit('无法执行命令: ' + SysErrorMessage(GetLastError));
    end;

    // 父进程这边的写端必须关掉，否则永远读不到“管道已关闭”
    CloseHandle(hWrite);
    hWrite := 0;

    try
      StartTick := GetTickCount;
      repeat
        Finished := WaitForSingleObject(PI.hProcess, 50) = WAIT_OBJECT_0;
        Drain;
        if (not Finished) and Assigned(IsCancelled) and IsCancelled() then
        begin
          WasCancelled := True;
          Break;
        end;
      until Finished or (GetTickCount - StartTick > TIMEOUT_MS);

      if Finished then
      begin
        GetExitCodeProcess(PI.hProcess, ExitCode);
        ExitCodeOut := Integer(ExitCode);
      end
      else
      begin
        TerminateProcess(PI.hProcess, 1);
        ExitCodeOut := 1;
        TimedOut := not WasCancelled;
      end;
      Drain;
    finally
      CloseHandle(PI.hThread);
      CloseHandle(PI.hProcess);
    end;

    // cmd 的输出是 OEM 代码页（简体中文系统为 GBK）
    SetLength(Bytes, Raw.Size);
    if Raw.Size > 0 then
    begin
      Raw.Position := 0;
      Raw.ReadBuffer(Bytes[0], Raw.Size);
    end;
    Enc := TEncoding.GetEncoding(GetOEMCP);
    try
      Result := Enc.GetString(Bytes);
    finally
      Enc.Free;
    end;
  finally
    Raw.Free;
    if hWrite <> 0 then CloseHandle(hWrite);
    if (hNul <> 0) and (hNul <> INVALID_HANDLE_VALUE) then CloseHandle(hNul);
    CloseHandle(hRead);
  end;
end;

{$ENDIF}

{$IFDEF POSIX}

function ShQuote(const S: string): string;
begin
  Result := '''' + S.Replace('''', '''\''''') + '''';
end;

// 把命令写成临时脚本，用 sh 执行，输出重定向到临时文件；
// 外层 shell 带一个 60 分钟的看门狗。输出写文件而不是管道，
// 所以图形程序在后台继续运行也不会卡住调用。
function RunShell(const Command, WorkDir: string; const IsCancelled: TFunc<Boolean>;
  out ExitCodeOut: Integer; out TimedOut, WasCancelled: Boolean): string;
var
  Id, Script, OutFile, Wrapper, Body: string;
  U: UTF8String;
  rc: Integer;
  Bytes: TBytes;
begin
  Result := '';
  ExitCodeOut := 0;
  TimedOut := False;
  WasCancelled := False;

  Id := TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', '');
  Script := TPath.Combine(TPath.GetTempPath, 'claw_' + Id + '.sh');
  OutFile := TPath.Combine(TPath.GetTempPath, 'claw_' + Id + '.out');

  // 从 Finder / Dock 启动的 GUI 程序 PATH 很精简，这里补全常用目录
  Body := 'export PATH="$PATH:/usr/bin:/bin:/usr/sbin:/sbin:/usr/local/bin:/opt/homebrew/bin"' + #10;
  if WorkDir <> '' then Body := 'cd ' + ShQuote(WorkDir) + ' || exit 1' + #10;
  Body := Body + Command + #10;
  TFile.WriteAllBytes(Script, TEncoding.UTF8.GetBytes(Body));
  try
    Wrapper := '/bin/sh -c ''sh "$0" </dev/null >"$1" 2>&1 & p=$!; ' +
      '(sleep ' + IntToStr(TIMEOUT_MS div 1000) + '; kill -9 $p 2>/dev/null) >/dev/null 2>&1 & w=$!; ' +
      'wait $p; rc=$?; kill $w 2>/dev/null; exit $rc'' ' + ShQuote(Script) + ' ' + ShQuote(OutFile);
    U := UTF8String(Wrapper);
    rc := Posix.Stdlib._system(PAnsiChar(U));
    if rc = -1 then
    begin
      ExitCodeOut := -1;
      Exit('无法执行命令。');
    end;
    ExitCodeOut := (rc shr 8) and $FF;
    TimedOut := ExitCodeOut = 137;   // 被看门狗 kill -9
    if TFile.Exists(OutFile) then
    begin
      Bytes := TFile.ReadAllBytes(OutFile);
      Result := TEncoding.UTF8.GetString(Bytes);
    end;
  finally
    try
      if TFile.Exists(Script) then TFile.Delete(Script);
      if TFile.Exists(OutFile) then TFile.Delete(OutFile);
    except
    end;
  end;
end;

{$ENDIF}

function TRunTerminalCommandTool.Execute(const Args: TArray<string>): string;
var
  Text: string;
  ExitCode: Integer;
  TimedOut, WasCancelled: Boolean;
begin
  if Length(Args) < 1 then
    Exit('错误: run_terminal_command 需要一个参数 (command)');

  Text := RunShell(Args[0], FWorkDir, FCancelled, ExitCode, TimedOut, WasCancelled);
  if Length(Text) > MAX_OUTPUT then
    Text := Copy(Text, 1, MAX_OUTPUT) + sLineBreak + '...（输出过长，已截断）';

  if WasCancelled then
    Result := '命令已被用户取消。' + sLineBreak + Text
  else if TimedOut then
    Result := '执行超时（' + IntToStr(TIMEOUT_MS div 1000) + ' 秒），已强制结束命令。' + sLineBreak + Text
  else if ExitCode = 0 then
  begin
    if Trim(Text) = '' then
      Result := 'Execute success。命令已执行，没有文本输出。' +
        '如果启动的是图形界面程序（如记事本），它已经在后台打开，本次请求不要重复启动（用户之后再次要求时仍需重新执行）。'
    else
      Result := 'Execute success' + sLineBreak + Text;
  end
  else
    Result := '执行失败 (退出码: ' + IntToStr(ExitCode) + ')' + sLineBreak + Text;
end;

{ TToolList }

function TToolList.GetToolByName(const Name: string): TBaseTool;
var
  Tool: TBaseTool;
begin
  Result := nil;
  for Tool in Self do
    if Tool.GetName = Name then
      Exit(Tool);
end;

function TToolList.GetToolDescriptions: string;
var
  Tool: TBaseTool;
  Builder: TStringBuilder;
begin
  Builder := TStringBuilder.Create;
  try
    for Tool in Self do
    begin
      Builder.Append('- ');
      Builder.Append(Tool.GetName);
      Builder.Append(Tool.GetSignature);
      Builder.Append(': ');
      Builder.Append(Tool.GetDescription);
      Builder.AppendLine;
    end;
    Result := Builder.ToString.TrimRight([#13, #10]);
  finally
    Builder.Free;
  end;
end;

procedure TToolList.Setup(const AWorkDir: string; const ACancelled: TFunc<Boolean>);
var
  Tool: TBaseTool;
begin
  for Tool in Self do
    Tool.Setup(AWorkDir, ACancelled);
end;

function DefaultToolList: TToolList;
begin
  Result := TToolList.Create(True);
  Result.Add(TReadFileTool.Create);
  Result.Add(TWriteToFileTool.Create);
  Result.Add(TRunTerminalCommandTool.Create);
end;

end.

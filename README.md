# Claw Chat · Delphi FMX 桌面 AI 聊天客户端

使用 **Delphi FireMonkey (FMX)** 编写的桌面 AI 聊天客户端。
全部界面由自绘控件实现，支持浅色 / 深色主题，内置 Markdown 渲染和本地 Agent 能力，可对接 Claude、OpenAI 以及各类 OpenAI 兼容接口（含本地 Ollama / LM Studio）。

<p align="center">
  <img src="images/screenshot-dark.png" alt="Claw Chat 深色主题" width="48%">
  <img src="images/screenshot-light.png" alt="Claw Chat 浅色主题" width="48%">
</p>

<p align="center">深色主题（左）与浅色主题（右）</p>

---

## 目录

- [功能特性](#功能特性)
- [支持的系统](#支持的系统)
- [环境要求](#环境要求)
- [依赖库](#依赖库)
- [安装与编译](#安装与编译)
- [首次使用](#首次使用)
- [AI 连接方式](#ai-连接方式)
- [Agent 模式](#agent-模式)
- [数据存放位置](#数据存放位置)
- [快捷键](#快捷键)
- [项目结构](#项目结构)
- [常见问题](#常见问题)
- [已知限制](#已知限制)
- [致谢](#致谢)
- [许可证](#许可证)

---

## 功能特性

- 浅色 / 深色主题，Windows / macOS 风格标题栏，无边框窗口，八向边缘缩放
- 侧边栏对话管理：新建、搜索（Ctrl+K）、删除、导出为 Markdown
- 流式输出，Markdown 渲染（标题、列表、代码块、行内格式等）
- 多服务商支持：Claude、OpenAI、DeepSeek、Kimi、Groq、Grok、通义千问、智谱 GLM、Mistral，以及任意 OpenAI 兼容接口
- 本机接口（Ollama、LM Studio 等）使用 Indy 直连，不经过系统代理
- 内置 **Agent 模式**（ReAct 循环）：读文件、写文件、执行命令，跨平台
- 离线演示模式，无需 API Key 即可体验界面
- 对话自动保存（流式输出期间每 3 秒一次），存档损坏时自动从备份恢复
- 主窗体控件在 Delphi 设计器中可见、可编辑（需安装设计期控件包）

---

## 支持的系统

| 目标平台 | Delphi 平台名 | 状态 | 说明 |
|---|---|---|---|
| Windows 10 / 11 32 位 | `Win32` | ✅ 主要平台 | 默认目标平台 |
| Windows 10 / 11 64 位 | `Win64` | ✅ 主要平台 | |
| macOS Intel | `OSX64` | ⚠️ 已适配，需自行验证 | 代码有 macOS 条件编译分支，工程含 `.icns` 图标与部署配置 |
| macOS Apple Silicon | `OSXARM64` | ⚠️ 已适配，需自行验证 | 同上 |
| Linux 64 位 | `Linux64` | ⚠️ 已适配，需自行验证 | 需要 FMX for Linux |

> Android / iOS **不支持**：窗口、标题栏与 Agent 命令执行均针对桌面系统设计。

---

## 环境要求

### 编译环境

| 项目 | 要求 |
|---|---|
| IDE / 编译器 | **Embarcadero Delphi**（RAD Studio）。工程文件由 **Delphi 12 Athens** 生成，推荐 12 或更新版本；10.4 及以上理论上可用，但未逐版本验证 |
| 框架 | FireMonkey (FMX)，不依赖 VCL |
| 版本 | 需包含 FMX 的任意版本；编译 macOS / Linux 目标需要对应的版本授权（见下） |
| 操作系统（开发机） | Windows 10 / 11（Delphi IDE 仅运行于 Windows） |

### 跨平台编译额外要求

- **macOS**：一台 Mac，安装 Xcode 及命令行工具，运行 Embarcadero **PAServer**；在 Delphi 的 *Tools > Options > Connection Profile Manager* 中建立连接并 *Update Local File Cache*。
- **Linux64**：Delphi 版本需包含 FMX for Linux，一台 Linux 机器运行 PAServer，并按 Embarcadero 文档安装 FMX Linux 所需的系统库（如 GTK / X11 相关组件）。

### 运行环境

- **Windows**：无需额外运行库，单个 `ClawChat.exe` 即可运行
- **macOS / Linux**：Agent 的"执行命令"使用 `/bin/sh`；点击链接分别调用 `open`（macOS）/ `xdg-open`（Linux）
- 使用在线模型需要能访问对应服务商接口的网络

---

## 依赖库

| 依赖 | 来源 | 用途 | 是否需要手动安装 |
|---|---|---|---|
| **MakerAI** | [gustavoeenriquez/MakerAi](https://github.com/gustavoeenriquez/MakerAi)（MIT） | 与各大模型服务商通信，使用其 `TAiChatConnection` | **是** |
| Indy (`IdHTTP`) | Delphi 自带 | 本机地址接口的直连与流式解析 | 否 |
| `System.Net.HttpClient` | Delphi RTL 自带 | 网络请求辅助 | 否 |
| FMX / RTL（`System.JSON`、`System.RegularExpressions` 等） | Delphi 自带 | 界面、JSON、正则 | 否 |

**本仓库不附带 MakerAI 源码**，编译前必须自行安装。工程用到的 MakerAI 单元包括：

```
uMakerAi.Chat
uMakerAi.Chat.Messages
uMakerAi.Chat.AiConnection
uMakerAi.Chat.Initializations
```

只要这些单元能在 Delphi 的 **Library Path** 中被找到即可，**不需要**在本工程里再添加 MakerAI 的搜索路径。

---

## 安装与编译

### 1. 获取源码

```bash
git clone https://github.com/fansxs/ClawChat.git
cd ClawChat
```

或在 GitHub 页面点击 *Code > Download ZIP* 后解压。

### 2. 安装 MakerAI

1. 从 [MakerAI 仓库](https://github.com/gustavoeenriquez/MakerAi) 获取源码（或通过 Delphi 的 GetIt 包管理器安装，如果可用）。
2. 按其说明在 Delphi 中编译并安装 MakerAI 运行时包 / 设计期包。
3. 打开 *Tools > Options > Language > Delphi > Library*，选择你要编译的目标平台，确认 MakerAI 源码目录已加入 **Library path**。
   （Win32、Win64、OSX64 等每个平台的 Library path 是分开设置的，要编译哪个平台就给哪个平台添加。）

### 3. 安装设计期控件包（只需一次，可选）

主窗体的控件保存在 `ClawMain.fmx` 中，其中有自绘控件（`TClawBox`、`TClawThumb`、`TClawCtxMenu`、`TClawComposer`）。
要在设计器里打开 `ClawMain.fmx`，Delphi 必须认识这些类：

1. 用 Delphi 打开 `ClawChatDesign.dpk`
2. 在项目管理器中右键该包 → **Install**
3. 安装后控件面板会出现 **Claw Chat** 页

> 如果只想编译运行、不需要在设计器中编辑界面，可以跳过这一步。
> 更新了 `ClawUI.pas` / `ClawComposer.pas` 的控件定义后，需要重新 Build / Install 一次这个包。

### 4. 编译应用

**在 IDE 中：**

1. *File > Open Project* 选择 `ClawChat.dproj`
2. 在项目管理器中选择目标平台（Windows 32-bit / 64-bit / macOS / Linux）
3. 选择 `Debug` 或 `Release`
4. *Project > Build ClawChat*，然后运行

**命令行（Windows）：**

```bat
:: 先在 Delphi 安装目录下执行 rsvars.bat 以设置环境变量，例如：
call "C:\Program Files (x86)\Embarcadero\Studio\23.0\bin\rsvars.bat"

msbuild ClawChat.dproj /t:Build /p:Config=Release /p:Platform=Win64
```

`Studio\23.0` 对应 Delphi 12，其他版本的目录号不同（请以你的安装目录为准）。输出位于 `Win64\Release\ClawChat.exe`（Win32 则为 `Win32\Release\`）。

**macOS 打包说明：** 工程已在部署配置中加入 `ClawChat.icns`（部署到 `Contents\Resources`），通过 PAServer 部署后即生成带图标的 `.app`。

---

## 首次使用

1. 启动程序，点击左下角的 **设置**
2. 选择连接方式并填写接口地址、模型 ID、API Key（见下节）
3. 返回对话页，输入问题，按 **Enter** 发送

如果暂时没有 API Key，可使用 **演示模式**（离线回复，仅用于体验界面）。

---

## AI 连接方式

设置里的选项与 MakerAI 驱动（`TAiChatConnection.DriverName`）的对应关系：

| 设置 | 使用的驱动 |
|---|---|
| Claude API | `Claude` |
| OpenAI 兼容，接口地址含 `deepseek` | `DeepSeek` |
| 接口地址含 `moonshot` / `groq.com` / `api.x.ai` / `dashscope` / `bigmodel.cn`（或 `z.ai`）/ `mistral.ai` | `Kimi` / `Groq` / `Grok` / `Qwen` / `GLM` / `Mistral` |
| `api.openai.com` | `OpenAi` |
| 其他 OpenAI 兼容地址（含 Ollama、LM Studio 等） | `GenericLLM` |

- 接口地址、模型 ID、API Key 会传给驱动，并以流式方式输出。
- 接口地址里若带有 `/chat/completions` 或 `/messages`，会被自动去掉，直接填基础地址（如 `https://api.openai.com/v1`）即可。
- **本机地址**（`127.x` / `localhost` / `::1`）的 OpenAI 兼容接口改用 Indy 直连，一律按 `http` 连接（误填 `https` 会自动改为 `http`），不使用系统代理。

### 使用本地模型示例（Ollama）

| 项目 | 填写 |
|---|---|
| 连接方式 | OpenAI 兼容 |
| 接口地址 | `http://127.0.0.1:11434/v1` |
| 模型 ID | 如 `qwen2.5:7b`（以 `ollama list` 为准） |
| API Key | 随意填写 |

---

## Agent 模式

内置的 Agent 采用 ReAct 循环：`thought → action → observation → … → final_answer`，每一步的思考、执行、结果会实时显示在回复里。

- **开关**：设置 > Agent 模式（默认开启；演示模式下不生效）。可设置工作目录，留空则使用用户"文档"目录。
- **三个工具**：

  | 工具 | 作用 |
  |---|---|
  | `read_file` | 读取文件 |
  | `write_to_file` | 写入 / 覆盖文件 |
  | `run_terminal_command` | 执行命令（Windows 用 `cmd.exe`，macOS / Linux 用 `/bin/sh`，单条最长 60 分钟） |

- **停止**：点击"停止"可随时中断，同时结束正在执行的命令。
- **历史**：之后的对话只带上"最终回答"，过程文字不会再发给模型。
- 与连接方式无关，所有连接方式都可使用 Agent。

> ⚠️ **安全提示**
> Agent 可以在你的电脑上**执行任意命令、覆盖任意文件**，且**没有逐条确认**。
> 请只在你信任的模型和服务商下开启，并把工作目录设置在不重要的位置；不使用时请关闭 Agent 模式。

---

## 数据存放位置

数据目录为 Delphi `TPath.GetHomePath` 下的 `ClawChat` 文件夹：

| 系统 | 路径 |
|---|---|
| Windows | `%APPDATA%\ClawChat\`（即 `C:\Users\<用户名>\AppData\Roaming\ClawChat\`） |
| macOS | `~/Library/Application Support/ClawChat/` |
| Linux | `~/.config/ClawChat/`（具体以 Delphi RTL 返回值为准） |

| 文件 | 内容 |
|---|---|
| `workspace.json` | 设置与全部对话 |
| `workspace.json.bak` / `.tmp` | 保存时的备份，主存档损坏时自动回退 |
| `*.corrupt` | 读取失败的旧存档（保存前另存，便于找回） |
| `secret.dat` | API Key |
| `error.log` | 保存 / 读取错误日志 |

> ⚠️ `secret.dat` 中的 API Key **只做了 Base64 编码，并未加密**。请不要把数据目录上传到 GitHub 或分享给他人。
> 从旧版 `ClayChat` 目录会自动迁移到 `ClawChat`。

---

## 快捷键

| 快捷键 | 功能 |
|---|---|
| `Ctrl + K` | 搜索对话 |
| `Ctrl + N` | 新对话 |
| `Enter` | 发送 |
| `Shift + Enter` | 换行 |
| `Esc` | 关闭弹窗 / 菜单 |

输入框与设置页文本框带有与界面同色的自绘右键菜单（剪切 / 复制 / 粘贴 / 全选）；API Key 输入框禁止剪切和复制。

---

## 项目结构

```
ClawChatFMX/
├── ClawChat.dpr / .dproj        应用程序工程
├── ClawChatDesign.dpk           设计期控件包（可选）
├── ClawMain.pas / .fmx          主窗体（.fmx 保存全部控件）
├── ClawTheme.pas                调色板与字体
├── ClawLogo.pas                 内嵌应用标志（Base64 PNG）
├── ClawIcons.pas                lucide 图标 SVG 路径解析与绘制
├── ClawText.pas                 行内文本排版
├── ClawMarkdown.pas             Markdown 解析
├── ClawModel.pas                数据模型、本地存储、演示回复、Markdown 导出
├── ClawApi.pas                  通信层：MakerAI / 本机 Indy 直连 / 演示
├── ClawAgent.pas                Agent 核心：ReAct 循环、提示词、工具调用解析
├── ClawTools.pas                Agent 工具：读文件、写文件、执行命令
├── ClawUI.pas                   自绘控件：绘制盒、消息视图、滚动条
├── ClawComposer.pas             输入框卡片
├── ClawWin.pas                  无边框窗口的原生缩放 / 最大化 / 最小化
├── ClawReg.pas                  设计期控件注册
└── ClawChat.ico / ClawChat.icns 应用图标（Windows / macOS）
```

---

## 常见问题

**编译提示找不到 `uMakerAi.Chat` 等单元**
MakerAI 没装，或其目录没加到**当前目标平台**的 Library path。参见[安装 MakerAI](#2-安装-makerai)。

**打开 `ClawMain.fmx` 报 "Class TClawBox not found" 或 "Property Position.X does not exist"**
未安装 / 未更新设计期控件包。重新 Build 并 Install `ClawChatDesign.dpk` 即可。不编辑界面时可忽略，不影响编译运行。

**编出来的 exe 没有图标**
确认 `ClawChat.dpr` 里有 `{$R *.res}`，并重新 Build（不是仅 Compile）。

**连接本机模型提示 12029 连接失败**
本机地址会走 Indy 直连且不使用系统代理；请确认服务已启动、端口正确，地址使用 `http://` 而非 `https://`。

**Agent 回答"我无法操作电脑"**
程序已内置检测并提醒模型改用 `run_terminal_command`。若仍出现，多半是所选模型不支持按提示词格式调用工具，请换用更强的模型。

**对话丢失**
先查看数据目录下的 `workspace.json.bak`、`.tmp`、`.corrupt` 文件，以及 `error.log`。

---

## 已知限制

- 侧栏窄屏抽屉模式未实现
- 欢迎页内容超出窗口高度时不会滚动
- API Key 仅 Base64 编码保存，不是加密存储
- Agent 没有逐条命令确认机制
- macOS / Linux 目标平台已做代码适配，但需要使用者自行验证

---

## 致谢

- 模型通信使用 [MakerAI](https://github.com/gustavoeenriquez/MakerAi)（MIT 许可）
- 图标样式取自 [lucide](https://lucide.dev)

---

## 许可证

本项目基于 [MIT License](LICENSE) 开源。使用的第三方库遵循各自的许可证。

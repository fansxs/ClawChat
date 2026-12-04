unit ClawWin;

{ 无边框窗口的原生边缘缩放（上下左右 + 四角）。仅 Windows 有效，其他平台返回 False。 }

interface

uses
  System.UITypes, FMX.Types, FMX.Forms;

type
  // 判断窗口客户区内的一个点（逻辑坐标，已除以缩放）是否属于“可拖动的标题栏空白处”
  TCaptionHitTest = function(X, Y: Single): Boolean of object;

function EnableNativeResize(AForm: TCommonCustomForm): Boolean;
// 登记标题栏命中测试：Windows 下标题栏空白处交给系统当作 HTCAPTION（原生拖动、双击最大化、贴边）
procedure SetCaptionHitTest(AHit: TCaptionHitTest);
// 最大化 / 还原：按钮和双击标题栏统一走这里（Windows 下发系统命令，其他平台改 WindowState）
procedure ToggleMaximize(AForm: TCommonCustomForm);
// 最小化：无边框窗口在 macOS 上 WindowState := wsMinimized 无效（窗口没有 miniaturizable 样式），
// 这里直接调用 NSWindow.miniaturize；其他平台仍走 WindowState
procedure MinimizeWindow(AForm: TCommonCustomForm);

implementation

{$IFDEF MSWINDOWS}
uses
  Winapi.Windows, Winapi.Messages, Winapi.MultiMon, FMX.Platform.Win;

const
  GRIP = 6;

var
  OldProc: LONG_PTR = 0;
  GForm: TCommonCustomForm = nil;
  GCaptionHit: TCaptionHitTest = nil;

// 无边框 + WS_THICKFRAME 的窗口最大化时会比屏幕大一圈、并盖住任务栏；
// 这里把最大化区域限制为所在显示器的工作区（避开任务栏）。
procedure ClampMaxToWorkArea(hWnd: HWND; lParam: LPARAM);
var
  mmi: PMinMaxInfo;
  mon: HMONITOR;
  mi: TMonitorInfo;
begin
  mmi := PMinMaxInfo(lParam);
  mon := MonitorFromWindow(hWnd, MONITOR_DEFAULTTONEAREST);
  mi.cbSize := SizeOf(mi);
  if (mon <> 0) and GetMonitorInfo(mon, @mi) then
  begin
    mmi^.ptMaxPosition.X := mi.rcWork.Left - mi.rcMonitor.Left;
    mmi^.ptMaxPosition.Y := mi.rcWork.Top - mi.rcMonitor.Top;
    mmi^.ptMaxSize.X := mi.rcWork.Right - mi.rcWork.Left;
    mmi^.ptMaxSize.Y := mi.rcWork.Bottom - mi.rcWork.Top;
  end;
end;

function ClawWndProc(hWnd: HWND; Msg: UINT; wParam: WPARAM; lParam: LPARAM): LRESULT; stdcall;
var
  r: TRect;
  x, y: Integer;
  l, t, rt, b: Boolean;
  mon: HMONITOR;
  mi: TMonitorInfo;
  pt: TPoint;
  sc: Single;
begin
  if Msg = WM_NCCALCSIZE then
  begin
    // 客户区 = 整个窗口，不绘制系统边框
    if wParam <> 0 then
    begin
      // 最大化时把客户区直接钉在所在显示器的工作区上，
      // 不依赖系统算出的窗口位置，避免顶部与屏幕之间留缝隙
      if (GetWindowLong(hWnd, GWL_STYLE) and WS_MAXIMIZE) <> 0 then
      begin
        mon := MonitorFromRect(@PNCCalcSizeParams(lParam)^.rgrc[0], MONITOR_DEFAULTTONEAREST);
        mi.cbSize := SizeOf(mi);
        if (mon <> 0) and GetMonitorInfo(mon, @mi) then
          PNCCalcSizeParams(lParam)^.rgrc[0] := mi.rcWork;
      end;
      Exit(0);
    end;
  end
  else if Msg = WM_GETMINMAXINFO then
  begin
    Result := CallWindowProc(Pointer(OldProc), hWnd, Msg, wParam, lParam);
    ClampMaxToWorkArea(hWnd, lParam);
    Exit;
  end
  else if (Msg = WM_NCLBUTTONDBLCLK) and (wParam = HTCAPTION) then
  begin
    // 系统自己的“双击标题栏”也走同一条路径
    if IsZoomed(hWnd) then PostMessage(hWnd, WM_SYSCOMMAND, SC_RESTORE, 0)
    else PostMessage(hWnd, WM_SYSCOMMAND, SC_MAXIMIZE, 0);
    Exit(0);
  end
  else if Msg = WM_NCHITTEST then
  begin
    Result := CallWindowProc(Pointer(OldProc), hWnd, Msg, wParam, lParam);
    if (Result = HTCLIENT) and (not IsZoomed(hWnd)) then
    begin
      GetWindowRect(hWnd, r);
      x := SmallInt(LOWORD(lParam));
      y := SmallInt(HIWORD(lParam));
      l := x < r.Left + GRIP;
      rt := x >= r.Right - GRIP;
      t := y < r.Top + 3;
      b := y >= r.Bottom - GRIP;
      if t and l then Exit(HTTOPLEFT);
      if t and rt then Exit(HTTOPRIGHT);
      if b and l then Exit(HTBOTTOMLEFT);
      if b and rt then Exit(HTBOTTOMRIGHT);
      if l then Exit(HTLEFT);
      if rt then Exit(HTRIGHT);
      if t then Exit(HTTOP);
      if b then Exit(HTBOTTOM);
    end;
    // 标题栏空白处返回 HTCAPTION：拖动、双击最大化/还原、拖到屏幕边缘贴靠都由系统处理，
    // 双击不再依赖 FMX 的鼠标事件（原先的手动识别在 Windows 下收不到第二次按下）
    if (Result = HTCLIENT) and Assigned(GCaptionHit) and (GForm <> nil) and (GForm.Handle <> nil) then
    begin
      pt.X := SmallInt(LOWORD(lParam));
      pt.Y := SmallInt(HIWORD(lParam));
      Winapi.Windows.ScreenToClient(hWnd, pt);
      sc := GForm.Handle.Scale;
      if sc <= 0 then sc := 1;
      if GCaptionHit(pt.X / sc, pt.Y / sc) then Exit(HTCAPTION);
    end;
    Exit;
  end;
  Result := CallWindowProc(Pointer(OldProc), hWnd, Msg, wParam, lParam);
end;

function EnableNativeResize(AForm: TCommonCustomForm): Boolean;
var
  h: HWND;
begin
  Result := False;
  if OldProc <> 0 then Exit(True);
  h := FormToHWND(AForm);
  if h = 0 then Exit;
  GForm := AForm;
  OldProc := GetWindowLongPtr(h, GWLP_WNDPROC);
  SetWindowLongPtr(h, GWLP_WNDPROC, LONG_PTR(@ClawWndProc));
  SetWindowLongPtr(h, GWL_STYLE, GetWindowLongPtr(h, GWL_STYLE) or WS_THICKFRAME or WS_MINIMIZEBOX or WS_MAXIMIZEBOX);
  SetWindowPos(h, 0, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_FRAMECHANGED);
  Result := True;
end;

procedure SetCaptionHitTest(AHit: TCaptionHitTest);
begin
  GCaptionHit := AHit;
end;

procedure ToggleMaximize(AForm: TCommonCustomForm);
var
  h: HWND;
begin
  h := FormToHWND(AForm);
  if h = 0 then
  begin
    if AForm.WindowState = TWindowState.wsMaximized then AForm.WindowState := TWindowState.wsNormal
    else AForm.WindowState := TWindowState.wsMaximized;
    Exit;
  end;
  if IsZoomed(h) then PostMessage(h, WM_SYSCOMMAND, SC_RESTORE, 0)
  else PostMessage(h, WM_SYSCOMMAND, SC_MAXIMIZE, 0);
end;

procedure MinimizeWindow(AForm: TCommonCustomForm);
begin
  AForm.WindowState := TWindowState.wsMinimized;
end;
{$ELSE}
uses
  System.Types, FMX.Platform
{$IFDEF MACOS}
  {$IFNDEF IOS}
  , Macapi.AppKit, FMX.Platform.Mac
  {$ENDIF}
{$ENDIF}
  ;

var
  GMaxed: Boolean = False;
  GSavedBounds: TRect;

function EnableNativeResize(AForm: TCommonCustomForm): Boolean;
begin
  Result := False;
end;

procedure SetCaptionHitTest(AHit: TCaptionHitTest);
begin
end;

procedure MinimizeWindow(AForm: TCommonCustomForm);
{$IF defined(MACOS) and not defined(IOS)}
var
  H: TMacWindowHandle;
{$ENDIF}
begin
{$IF defined(MACOS) and not defined(IOS)}
  H := WindowHandleToPlatform(AForm.Handle);
  if (H <> nil) and (H.Wnd <> nil) then
  begin
    // 无边框窗口（styleMask=0）不带“可最小化”标志，miniaturize 会被忽略：
    // 先补上 NSWindowStyleMaskMiniaturizable(=4)，再最小化到 Dock
    H.Wnd.setStyleMask(H.Wnd.styleMask or 4);
    H.Wnd.miniaturize(nil);
    Exit;
  end;
{$ENDIF}
  AForm.WindowState := TWindowState.wsMinimized;
end;

// 无边框窗口在 macOS 上不支持系统 zoom，WindowState := wsMaximized 无效，
// 所以手动：记下当前位置大小，再把窗口铺满所在显示器的可用区域（避开菜单栏和 Dock）。
procedure ToggleMaximize(AForm: TCommonCustomForm);
var
  WA: TRect;
  D: TDisplay;
begin
  if AForm.WindowState <> TWindowState.wsNormal then
    AForm.WindowState := TWindowState.wsNormal;
  if GMaxed then
  begin
    GMaxed := False;
    AForm.SetBounds(GSavedBounds.Left, GSavedBounds.Top, GSavedBounds.Width, GSavedBounds.Height);
    Exit;
  end;
  GSavedBounds := Rect(AForm.Left, AForm.Top, AForm.Left + AForm.Width, AForm.Top + AForm.Height);
  D := Screen.DisplayFromForm(AForm);
  WA := Rect(Round(D.Workarea.Left), Round(D.Workarea.Top), Round(D.Workarea.Right), Round(D.Workarea.Bottom));
  GMaxed := True;
  AForm.SetBounds(WA.Left, WA.Top, WA.Width, WA.Height);
end;
{$ENDIF}

end.

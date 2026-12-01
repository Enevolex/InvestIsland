using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using InvestIsland.Core.Models;
using Microsoft.Win32;

namespace InvestIsland.App.Native;

public static class TaskbarInterop
{
    private const int GWL_EXSTYLE = -20;
    private const int WS_EX_TOOLWINDOW = 0x00000080;
    private const int WS_EX_NOACTIVATE = 0x08000000;
    private const uint SWP_NOSIZE = 0x0001;
    private const uint SWP_NOMOVE = 0x0002;
    private const uint SWP_NOACTIVATE = 0x0010;
    private const uint MONITOR_DEFAULTTOPRIMARY = 1;
    private const uint MONITOR_DEFAULTTONEAREST = 2;
    private static readonly IntPtr HWND_TOPMOST = new(-1);

    private enum QUERY_USER_NOTIFICATION_STATE
    {
        QUNS_NOT_PRESENT = 1,
        QUNS_BUSY = 2,
        QUNS_RUNNING_D3D_FULL_SCREEN = 3,
        QUNS_PRESENTATION_MODE = 4,
        QUNS_ACCEPTS_NOTIFICATIONS = 5,
        QUNS_QUIET_TIME = 6,
        QUNS_APP = 7
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct MONITORINFO
    {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
        public int Width => Right - Left;
        public int Height => Bottom - Top;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT
    {
        public int X;
        public int Y;
    }

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindow(string lpClassName, string? lpWindowName);

    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindowEx(IntPtr hwndParent, IntPtr hwndChildAfter, string lpszClass, string? lpszWindow);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern int GetWindowLong(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int x, int y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    private static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);

    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint dwFlags);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);

    [DllImport("shell32.dll")]
    private static extern int SHQueryUserNotificationState(out QUERY_USER_NOTIFICATION_STATE pquns);

    /// <summary>
    /// Returns true only when the primary Windows Taskbar is actually visible on-screen
    /// (not auto-hidden and not covered by a fullscreen video, game, or presentation).
    /// </summary>
    public static bool IsTaskbarVisibleAndNotFullscreen()
    {
        try
        {
            IntPtr taskbarHwnd = FindWindow("Shell_TrayWnd", null);
            if (taskbarHwnd == IntPtr.Zero || !IsWindowVisible(taskbarHwnd))
                return false;

            if (!GetWindowRect(taskbarHwnd, out var tbRect))
                return false;

            IntPtr tbMonitor = MonitorFromWindow(taskbarHwnd, MONITOR_DEFAULTTOPRIMARY);
            var monInfo = new MONITORINFO { cbSize = Marshal.SizeOf<MONITORINFO>() };
            if (tbMonitor == IntPtr.Zero || !GetMonitorInfo(tbMonitor, ref monInfo))
                return true;

            var mon = monInfo.rcMonitor;

            // 1. Check if Windows Taskbar is auto-hidden off the screen edge
            bool taskbarOnScreen =
                tbRect.Width > 8 &&
                tbRect.Height > 8 &&
                tbRect.Top < mon.Bottom - 4 &&
                tbRect.Bottom > mon.Top + 4 &&
                tbRect.Left < mon.Right - 4 &&
                tbRect.Right > mon.Left + 4;

            if (!taskbarOnScreen)
                return false;

            // 2. Check foreground window & Windows Shell fullscreen notification state
            IntPtr fg = GetForegroundWindow();
            bool fgIsOnPrimaryMonitor = fg == IntPtr.Zero || MonitorFromWindow(fg, MONITOR_DEFAULTTONEAREST) == tbMonitor;

            if (SHQueryUserNotificationState(out var quns) == 0)
            {
                if (quns == QUERY_USER_NOTIFICATION_STATE.QUNS_RUNNING_D3D_FULL_SCREEN && fgIsOnPrimaryMonitor)
                    return false;
                if (quns is QUERY_USER_NOTIFICATION_STATE.QUNS_BUSY or QUERY_USER_NOTIFICATION_STATE.QUNS_PRESENTATION_MODE && fgIsOnPrimaryMonitor)
                    return false;
            }

            // 3. Direct fullscreen rect detection (handles HTML5 YouTube/Netflix fullscreen & borderless games)
            if (fg != IntPtr.Zero && fg != taskbarHwnd && fgIsOnPrimaryMonitor)
            {
                GetWindowThreadProcessId(fg, out uint fgPid);
                if (fgPid != (uint)Environment.ProcessId)
                {
                    var sb = new StringBuilder(128);
                    _ = GetClassName(fg, sb, sb.Capacity);
                    string cls = sb.ToString();

                    bool isDesktopOrShell =
                        cls.Equals("Progman", StringComparison.OrdinalIgnoreCase) ||
                        cls.Equals("WorkerW", StringComparison.OrdinalIgnoreCase) ||
                        cls.Equals("Shell_TrayWnd", StringComparison.OrdinalIgnoreCase) ||
                        cls.Equals("Shell_SecondaryTrayWnd", StringComparison.OrdinalIgnoreCase) ||
                        cls.Equals("NotifyIconOverflowWindow", StringComparison.OrdinalIgnoreCase);

                    if (!isDesktopOrShell && GetWindowRect(fg, out var fgRect))
                    {
                        // Fullscreen app covers the entire monitor including the Taskbar region
                        bool coversFullMonitor =
                            fgRect.Left <= mon.Left + 2 &&
                            fgRect.Top <= mon.Top + 2 &&
                            fgRect.Right >= mon.Right - 2 &&
                            fgRect.Bottom >= mon.Bottom - 2;

                        if (coversFullMonitor)
                            return false;
                    }
                }
            }

            return true;
        }
        catch
        {
            return true;
        }
    }

    public static void ConfigureOverlayWindow(Window window)
    {
        var hwnd = new WindowInteropHelper(window).Handle;
        if (hwnd == IntPtr.Zero) return;

        int exStyle = GetWindowLong(hwnd, GWL_EXSTYLE);
        exStyle |= WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE;
        SetWindowLong(hwnd, GWL_EXSTYLE, exStyle);
        KeepAboveTaskbar(window);
    }

    public static void KeepAboveTaskbar(Window window)
    {
        var hwnd = new WindowInteropHelper(window).Handle;
        if (hwnd == IntPtr.Zero) return;
        SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    }

    public static (double Left, double Top, double TaskbarHeight) ComputeWindowPosition(
        Window window,
        double windowWidth,
        double windowHeight,
        TaskbarDockPosition dockPosition)
    {
        var dpi = VisualTreeHelper.GetDpi(window);
        double scaleX = dpi.DpiScaleX > 0 ? dpi.DpiScaleX : 1.0;
        double scaleY = dpi.DpiScaleY > 0 ? dpi.DpiScaleY : 1.0;

        double screenW = SystemParameters.PrimaryScreenWidth;
        double screenH = SystemParameters.PrimaryScreenHeight;

        IntPtr taskbarHwnd = FindWindow("Shell_TrayWnd", null);
        double taskbarTop = screenH - 48.0;
        double taskbarHeight = 48.0;
        double trayLeft = screenW - 240.0;

        if (taskbarHwnd != IntPtr.Zero && GetWindowRect(taskbarHwnd, out var tbRect) && tbRect.Height > 0)
        {
            taskbarTop = tbRect.Top / scaleY;
            taskbarHeight = tbRect.Height / scaleY;

            IntPtr trayHwnd = FindWindowEx(taskbarHwnd, IntPtr.Zero, "TrayNotifyWnd", null);
            if (trayHwnd != IntPtr.Zero && GetWindowRect(trayHwnd, out var trayRect) && trayRect.Left > 0)
            {
                trayLeft = trayRect.Left / scaleX;
            }
        }

        if (dockPosition == TaskbarDockPosition.TopCenter)
        {
            double left = (screenW - windowWidth) / 2.0;
            // Flush to top edge (0 px) so the tiny notch tab & expanded Mac-style island hug the top bezel
            return (Math.Max(0, left), 0.0, taskbarHeight);
        }

        // Bottom-anchored flush with the Windows Taskbar height (transparent native taskbar widget!)
        double top = (taskbarTop + taskbarHeight) - windowHeight;

        if (dockPosition == TaskbarDockPosition.TaskbarLeft)
        {
            return (10.0, top, taskbarHeight);
        }

        // TaskbarRight: dock right next to the system tray & clock
        double rightAnchoredLeft = trayLeft - windowWidth - 6.0;
        if (rightAnchoredLeft < 10.0) rightAnchoredLeft = screenW - windowWidth - 220.0;
        rightAnchoredLeft = Math.Clamp(rightAnchoredLeft, 10.0, Math.Max(10.0, screenW - windowWidth - 10.0));
        return (rightAnchoredLeft, top, taskbarHeight);
    }

    public static Point GetLogicalCursorPosition(Window referenceWindow)
    {
        if (!GetCursorPos(out var pt)) return new Point(-9999, -9999);
        var dpi = VisualTreeHelper.GetDpi(referenceWindow);
        double sx = dpi.DpiScaleX > 0 ? dpi.DpiScaleX : 1.0;
        double sy = dpi.DpiScaleY > 0 ? dpi.DpiScaleY : 1.0;
        return new Point(pt.X / sx, pt.Y / sy);
    }

    public static bool IsWindowsTaskbarLightTheme()
    {
        try
        {
            const string keyPath = @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize";
            using var key = Registry.CurrentUser.OpenSubKey(keyPath, writable: false);
            var val = key?.GetValue("SystemUsesLightTheme");
            if (val is int i) return i == 1;
        }
        catch { }
        return false;
    }

    public static bool IsWindowsAppsLightTheme()
    {
        try
        {
            const string keyPath = @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize";
            using var key = Registry.CurrentUser.OpenSubKey(keyPath, writable: false);
            var val = key?.GetValue("AppsUseLightTheme");
            if (val is int i) return i == 1;
        }
        catch { }
        return false;
    }

    public static void SetLaunchAtStartup(bool enable)
    {
        try
        {
            const string runKeyPath = @"SOFTWARE\Microsoft\Windows\CurrentVersion\Run";
            using var key = Registry.CurrentUser.OpenSubKey(runKeyPath, writable: true);
            if (key is null) return;

            if (enable)
            {
                var exePath = Environment.ProcessPath;
                if (!string.IsNullOrWhiteSpace(exePath))
                    key.SetValue("InvestIsland", $"\"{exePath}\"");
            }
            else
            {
                key.DeleteValue("InvestIsland", throwOnMissingValue: false);
            }
        }
        catch
        {
            // Registry access may be restricted by policy
        }
    }
}

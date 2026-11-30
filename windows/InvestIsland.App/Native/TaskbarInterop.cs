using System.Runtime.InteropServices;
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
    private static readonly IntPtr HWND_TOPMOST = new(-1);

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
            return (Math.Max(8, left), 8.0, taskbarHeight);
        }

        // Bottom-anchored over the Windows Taskbar (expands UPWARD cleanly out of taskbar!)
        double bottomMargin = Math.Max(4.0, (taskbarHeight - 36.0) / 2.0);
        double top = (taskbarTop + taskbarHeight) - windowHeight - bottomMargin;

        if (dockPosition == TaskbarDockPosition.TaskbarLeft)
        {
            return (12.0, top, taskbarHeight);
        }

        // TaskbarRight: dock right next to the system tray & clock
        double rightAnchoredLeft = trayLeft - windowWidth - 10.0;
        if (rightAnchoredLeft < 12.0) rightAnchoredLeft = screenW - windowWidth - 220.0;
        rightAnchoredLeft = Math.Clamp(rightAnchoredLeft, 12.0, Math.Max(12.0, screenW - windowWidth - 12.0));
        return (rightAnchoredLeft, top, taskbarHeight);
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

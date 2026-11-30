using System.Drawing;
using System.IO;
using InvestIsland.App.State;
using InvestIsland.Core.Models;
using InvestIsland.Core.Services;
using WinForms = System.Windows.Forms;
using WpfApplication = System.Windows.Application;

namespace InvestIsland.App;

public sealed class TrayIconController : IDisposable
{
    private readonly AppState _state;
    private readonly WinForms.NotifyIcon _trayIcon;
    private readonly WinForms.ContextMenuStrip _menu;

    public TrayIconController(AppState state)
    {
        _state = state;
        _menu = new WinForms.ContextMenuStrip();
        _menu.Opening += (_, _) => RebuildMenu();

        Icon appIcon = SystemIcons.Application;
        try
        {
            var iconPath = Path.Combine(AppContext.BaseDirectory, "Assets", "AppIcon.ico");
            if (File.Exists(iconPath)) appIcon = new Icon(iconPath);
        }
        catch { }

        _trayIcon = new WinForms.NotifyIcon
        {
            Icon = appIcon,
            Text = "InvestIsland",
            ContextMenuStrip = _menu,
            Visible = true
        };
        _trayIcon.MouseClick += (_, e) =>
        {
            if (e.Button == WinForms.MouseButtons.Left)
                WpfApplication.Current.Dispatcher.Invoke(() => _state.ToggleExpand());
        };
    }

    private void RebuildMenu()
    {
        _menu.Items.Clear();
        var lang = _state.Lang;
        string T(string tr, string en) => lang.T(tr, en);

        var header = new WinForms.ToolStripMenuItem($"InvestIsland · {_state.DataProviderStatusText}") { Enabled = false };
        _menu.Items.Add(header);
        _menu.Items.Add(new WinForms.ToolStripSeparator());

        _menu.Items.Add(T("Mod & Gösterim Sihirbazı...", "Setup & Mode Wizard..."), null, (_, _) => _state.RequestOpenOnboarding());
        _menu.Items.Add(
            _state.Presentation == IslandPresentationState.Expanded ? T("Ada'yı Daralt", "Collapse Island") : T("Ada'yı Genişlet", "Expand Island"),
            null,
            (_, _) => _state.ToggleExpand());
        _menu.Items.Add(
            _state.Settings.IsIslandVisible ? T("Ada'yı Gizle", "Hide Island") : T("Ada'yı Göster", "Show Island"),
            null,
            (_, _) => { _state.Settings.IsIslandVisible = !_state.Settings.IsIslandVisible; _state.SaveSettings(relayout: true); });

        _menu.Items.Add(new WinForms.ToolStripSeparator());

        // Modes
        var modeMenu = new WinForms.ToolStripMenuItem(T("Gösterim Modu", "Display Mode"));
        foreach (var mode in Enum.GetValues<CompactDisplayMode>())
        {
            var m = mode;
            var item = new WinForms.ToolStripMenuItem(m.Title(lang)) { Checked = _state.Settings.CompactMode == m };
            item.Click += (_, _) => { _state.Settings.CompactMode = m; _state.SaveSettings(relayout: true, refreshData: m == CompactDisplayMode.PopularMarkets); };
            modeMenu.DropDownItems.Add(item);
        }
        _menu.Items.Add(modeMenu);

        // List Flow Style
        var flowMenu = new WinForms.ToolStripMenuItem(T("Liste Akış Stili", "List Flow Style"));
        foreach (var style in Enum.GetValues<ListTransitionStyle>())
        {
            var st = style;
            var item = new WinForms.ToolStripMenuItem(st.Title(lang)) { Checked = _state.Settings.ListTransitionStyle == st };
            item.Click += (_, _) =>
            {
                _state.Settings.ListTransitionStyle = st;
                if (!_state.Settings.CompactMode.UsesListFlow()) _state.Settings.CompactMode = CompactDisplayMode.Watchlist;
                _state.SaveSettings(relayout: true);
            };
            flowMenu.DropDownItems.Add(item);
        }
        _menu.Items.Add(flowMenu);

        // Position
        var posMenu = new WinForms.ToolStripMenuItem(T("Görev Çubuğu Konumu", "Taskbar Position"));
        foreach (var pos in Enum.GetValues<TaskbarDockPosition>())
        {
            var p = pos;
            var item = new WinForms.ToolStripMenuItem(p.Title(lang)) { Checked = _state.Settings.DockPosition == p };
            item.Click += (_, _) => { _state.Settings.DockPosition = p; _state.SaveSettings(relayout: true); };
            posMenu.DropDownItems.Add(item);
        }
        _menu.Items.Add(posMenu);

        // Theme
        var themeMenu = new WinForms.ToolStripMenuItem(T("Tema", "Theme"));
        foreach (var th in Enum.GetValues<AppTheme>())
        {
            var tVal = th;
            var item = new WinForms.ToolStripMenuItem(tVal.Title(lang)) { Checked = _state.Settings.Theme == tVal };
            item.Click += (_, _) => { _state.Settings.Theme = tVal; _state.SaveSettings(relayout: true); };
            themeMenu.DropDownItems.Add(item);
        }
        _menu.Items.Add(themeMenu);

        // Language
        var langMenu = new WinForms.ToolStripMenuItem(T("Dil / Language", "Language / Dil"));
        foreach (var opt in Enum.GetValues<AppLanguage>())
        {
            var l = opt;
            var item = new WinForms.ToolStripMenuItem(l.DisplayName(lang)) { Checked = _state.Settings.Language == l };
            item.Click += (_, _) => { _state.Settings.Language = l; _state.SaveSettings(); };
            langMenu.DropDownItems.Add(item);
        }
        _menu.Items.Add(langMenu);

        _menu.Items.Add(new WinForms.ToolStripSeparator());

        var newsItem = new WinForms.ToolStripMenuItem(T("Önemli Haber Bildirimleri", "Breaking News Alerts")) { Checked = _state.Settings.NewsNotificationsEnabled };
        newsItem.Click += (_, _) => { _state.Settings.NewsNotificationsEnabled = !_state.Settings.NewsNotificationsEnabled; _state.SaveSettings(refreshNews: true); };
        _menu.Items.Add(newsItem);

        var privacyItem = new WinForms.ToolStripMenuItem(T("Gizlilik Modu", "Privacy Mode")) { Checked = _state.Settings.PrivacyMode };
        privacyItem.Click += (_, _) => { _state.Settings.PrivacyMode = !_state.Settings.PrivacyMode; _state.SaveSettings(); };
        _menu.Items.Add(privacyItem);

        _menu.Items.Add(new WinForms.ToolStripSeparator());
        _menu.Items.Add(T("Portföy & Ayarlar...", "Portfolio & Settings..."), null, (_, _) => _state.RequestOpenManagement(0));
        _menu.Items.Add(T("Verileri Şimdi Yenile", "Refresh Data Now"), null, async (_, _) =>
        {
            await _state.RefreshMarketDataAsync();
            await _state.RefreshNewsAsync(false);
        });
        _menu.Items.Add(new WinForms.ToolStripSeparator());
        _menu.Items.Add(T("InvestIsland'dan Çık", "Quit InvestIsland"), null, (_, _) => WpfApplication.Current.Shutdown());
    }

    public void Dispose()
    {
        _trayIcon.Visible = false;
        _trayIcon.Dispose();
        _menu.Dispose();
    }
}

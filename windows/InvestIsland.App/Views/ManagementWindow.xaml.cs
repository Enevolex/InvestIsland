using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using InvestIsland.App.State;
using InvestIsland.Core.Models;
using InvestIsland.Core.Services;

namespace InvestIsland.App.Views;

public partial class ManagementWindow : Window
{
    private readonly AppState _state;
    private int _activeTab;

    // Portfolio form state
    private string _posSymbol = "THYAO.IS";
    private string _posQty = "";
    private string _posCost = "";
    private AssetCurrency _posCurrency = AssetCurrency.TRY;

    // Market search state
    private string _searchQuery = "";
    private List<SymbolSearchResult> _searchResults = PopularSymbols.SearchLocal("");

    // Alert form state
    private string _alertSymbol = "";
    private AlertCondition _alertCond = AlertCondition.PriceAbove;
    private string _alertThreshold = "";
    private string _alertNote = "";

    // API test state
    private string? _apiTestMsg;
    private bool _apiTestOk;

    private static readonly SolidColorBrush AccentBrush = new(Color.FromRgb(10, 132, 255));
    private static readonly SolidColorBrush GreenBrush = new(Color.FromRgb(24, 140, 75));
    private static readonly SolidColorBrush BrightGreenBrush = new(Color.FromRgb(46, 214, 122));

    private bool IsLight => _state.IsLightTheme;
    private SolidColorBrush WindowBg => IsLight ? new SolidColorBrush(Color.FromRgb(245, 245, 247)) : new SolidColorBrush(Color.FromRgb(18, 18, 23));
    private SolidColorBrush SurfaceBg => IsLight ? Brushes.White : new SolidColorBrush(Color.FromRgb(27, 27, 35));
    private SolidColorBrush BorderColor => IsLight ? new SolidColorBrush(Color.FromRgb(228, 228, 234)) : new SolidColorBrush(Color.FromRgb(45, 45, 58));
    private SolidColorBrush DarkText => IsLight ? new SolidColorBrush(Color.FromRgb(29, 29, 31)) : new SolidColorBrush(Color.FromRgb(244, 244, 248));
    private SolidColorBrush MutedText => IsLight ? new SolidColorBrush(Color.FromRgb(110, 110, 115)) : new SolidColorBrush(Color.FromRgb(158, 158, 170));
    private SolidColorBrush PosText => IsLight ? GreenBrush : BrightGreenBrush;
    private SolidColorBrush SelectedNavBg => IsLight ? new SolidColorBrush(Color.FromRgb(236, 244, 255)) : new SolidColorBrush(Color.FromArgb(40, 10, 132, 255));

    public ManagementWindow(AppState state, int initialTab = 0)
    {
        InitializeComponent();
        _state = state;
        _activeTab = Math.Clamp(initialTab, 0, 3);
        _alertSymbol = _state.Watchlist.FirstOrDefault()?.Symbol ?? "THYAO.IS";
        RebuildUI();
    }

    public void SelectTab(int tab)
    {
        _activeTab = Math.Clamp(tab, 0, 3);
        RebuildUI();
    }

    private ResolvedLanguage Lang => _state.Lang;
    private string T(string tr, string en) => Lang.T(tr, en);

    private void RebuildUI()
    {
        Title = T("InvestIsland — Portföy & Ayarlar", "InvestIsland — Portfolio & Settings");
        Background = WindowBg;
        SidebarBorder.Background = SurfaceBg;
        SidebarBorder.BorderBrush = BorderColor;
        SidebarTitleText.Foreground = DarkText;
        SidebarStatusText.Foreground = MutedText;
        SidebarStatusText.Text = _state.DataProviderStatusText;

        NavStack.Children.Clear();
        var sections = new[]
        {
            T("Portföy", "Portfolio"),
            T("Piyasalar & Takip", "Markets & Watchlist"),
            T("Alarmlar", "Alerts"),
            T("Ada & Haber Ayarları", "Island & News Settings")
        };

        for (int i = 0; i < sections.Length; i++)
        {
            int idx = i;
            bool sel = _activeTab == idx;
            var btn = new Button
            {
                Content = sections[i],
                HorizontalContentAlignment = HorizontalAlignment.Left,
                Padding = new Thickness(12, 9, 12, 9),
                Margin = new Thickness(0, 0, 0, 4),
                Background = sel ? SelectedNavBg : Brushes.Transparent,
                Foreground = sel ? AccentBrush : DarkText,
                FontWeight = sel ? FontWeights.SemiBold : FontWeights.Normal,
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            btn.Click += (_, _) => { _activeTab = idx; RebuildUI(); };
            NavStack.Children.Add(btn);
        }

        DetailStack.Children.Clear();
        switch (_activeTab)
        {
            case 0: BuildPortfolioPage(); break;
            case 1: BuildMarketsPage(); break;
            case 2: BuildAlertsPage(); break;
            default: BuildSettingsPage(); break;
        }
    }

    private void BuildPortfolioPage()
    {
        var summary = _state.PortfolioSummary;
        DetailStack.Children.Add(new TextBlock { Text = T("Portföy Yönetimi", "Portfolio Management"), FontSize = 20, FontWeight = FontWeights.Bold, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 4) });
        DetailStack.Children.Add(new TextBlock { Text = T("Pozisyonlarını ekle, görev çubuğundaki InvestIsland canlı değerini otomatik hesaplasın.", "Manage your holdings to track live valuation and daily P&L on your Taskbar."), FontSize = 12, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 14) });

        // KPI Row
        var kpi = new Grid { Margin = new Thickness(0, 0, 0, 16) };
        kpi.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        kpi.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(10) });
        kpi.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        kpi.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(10) });
        kpi.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var c1 = MakeKpi(T("Toplam Değer", "Total Value"), MarketFormatting.FormatPrice(summary.TotalValue, summary.BaseCurrency, false, Lang), $"{T("Maliyet", "Cost")}: {MarketFormatting.FormatPrice(summary.TotalCost, summary.BaseCurrency, false, Lang)}", DarkText);
        var c2 = MakeKpi(T("Günlük K/Z", "Daily P&L"), MarketFormatting.FormatSignedPrice(summary.DailyPnL, summary.BaseCurrency, false, Lang), MarketFormatting.FormatPercent(summary.DailyPnLPercent, true, Lang), summary.IsDailyPositive ? PosText : Brushes.Crimson);
        var c3 = MakeKpi(T("Toplam K/Z", "Total P&L"), MarketFormatting.FormatSignedPrice(summary.TotalPnL, summary.BaseCurrency, false, Lang), MarketFormatting.FormatPercent(summary.TotalPnLPercent, true, Lang), summary.IsTotalPositive ? PosText : Brushes.Crimson);
        Grid.SetColumn(c1, 0); Grid.SetColumn(c2, 2); Grid.SetColumn(c3, 4);
        kpi.Children.Add(c1); kpi.Children.Add(c2); kpi.Children.Add(c3);
        DetailStack.Children.Add(kpi);

        // Add position card
        var formCard = MakeCard();
        var formStack = new StackPanel();
        formStack.Children.Add(new TextBlock { Text = T("Yeni Pozisyon Ekle", "Add New Position"), FontWeight = FontWeights.SemiBold, FontSize = 13.5, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 10) });

        var row = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(150) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(95) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(115) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(76) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var symBox = new TextBox { Text = _posSymbol, Padding = new Thickness(6, 5, 6, 5) };
        symBox.TextChanged += (_, _) => _posSymbol = symBox.Text;

        var qtyBox = new TextBox { Text = _posQty, Padding = new Thickness(6, 5, 6, 5) };
        qtyBox.TextChanged += (_, _) => _posQty = qtyBox.Text;

        var costBox = new TextBox { Text = _posCost, Padding = new Thickness(6, 5, 6, 5) };
        costBox.TextChanged += (_, _) => _posCost = costBox.Text;

        var curBox = new ComboBox { Padding = new Thickness(6, 5, 6, 5) };
        foreach (var c in Enum.GetValues<AssetCurrency>()) curBox.Items.Add(c);
        curBox.SelectedItem = _posCurrency;
        curBox.SelectionChanged += (_, _) => { if (curBox.SelectedItem is AssetCurrency ac) _posCurrency = ac; };

        var addBtn = new Button { Content = T("Portföye Ekle", "Add"), Background = AccentBrush, Foreground = Brushes.White, FontWeight = FontWeights.SemiBold, Padding = new Thickness(14, 5, 14, 5), BorderThickness = new Thickness(0), Cursor = Cursors.Hand, VerticalAlignment = VerticalAlignment.Bottom };
        addBtn.Click += (_, _) =>
        {
            var sym = _posSymbol.Trim().ToUpperInvariant();
            bool qOk = double.TryParse(_posQty.Replace(",", ".").Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out var qty) && qty > 0;
            bool cOk = double.TryParse(_posCost.Replace(",", ".").Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out var cost) && cost >= 0;
            if (string.IsNullOrEmpty(sym) || !qOk || !cOk) return;
            var meta = _state.GetAssetMeta(sym);
            _state.AddPosition(new PortfolioPosition
            {
                Symbol = sym, DisplaySymbol = meta.Display, Name = meta.Name,
                Category = meta.Category, Quantity = qty, AverageCost = cost, Currency = _posCurrency
            });
            _posQty = ""; _posCost = "";
            RebuildUI();
        };

        AddLabeled(row, 0, T("Sembol", "Symbol"), symBox);
        AddLabeled(row, 2, T("Adet", "Quantity"), qtyBox);
        AddLabeled(row, 4, T("Ort. Maliyet", "Avg Cost"), costBox);
        AddLabeled(row, 6, T("Birim", "Curr."), curBox);
        Grid.SetColumn(addBtn, 8);
        row.Children.Add(addBtn);
        formStack.Children.Add(row);

        if (_state.Portfolio.Count > 0)
        {
            var clearBtn = new Button { Content = T("Tümünü Temizle", "Clear All"), HorizontalAlignment = HorizontalAlignment.Right, Background = Brushes.Transparent, Foreground = Brushes.Crimson, BorderThickness = new Thickness(0), Cursor = Cursors.Hand, FontSize = 11 };
            clearBtn.Click += (_, _) => { _state.ClearPortfolio(); RebuildUI(); };
            formStack.Children.Add(clearBtn);
        }
        formCard.Child = formStack;
        DetailStack.Children.Add(formCard);

        // Existing positions
        var listCard = MakeCard();
        var ls = new StackPanel();
        ls.Children.Add(new TextBlock { Text = $"{T("Mevcut Pozisyonlar", "Current Positions")} ({summary.Positions.Count})", FontWeight = FontWeights.SemiBold, FontSize = 13.5, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 10) });

        if (summary.Positions.Count == 0)
        {
            ls.Children.Add(new TextBlock { Text = T("Henüz pozisyon bulunmuyor.", "No positions yet."), Foreground = MutedText, Margin = new Thickness(0, 8, 0, 8) });
        }
        else
        {
            foreach (var v in summary.Positions)
            {
                var g = new Grid { Margin = new Thickness(0, 0, 0, 8) };
                g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

                var left = new StackPanel();
                left.Children.Add(new TextBlock { Text = $"{v.Position.DisplaySymbol} ({v.Position.Category.ShortTitle(Lang)})", FontWeight = FontWeights.SemiBold, Foreground = DarkText });
                left.Children.Add(new TextBlock { Text = $"{MarketFormatting.FormatQuantity(v.Position.Quantity, Lang)} · {T("Ort.", "Avg")} {MarketFormatting.FormatPrice(v.Position.AverageCost, v.Position.Currency, false, Lang)} · {T("Güncel", "Now")} {MarketFormatting.FormatPrice(v.CurrentPrice, v.Position.Currency, false, Lang)}", FontSize = 11, Foreground = MutedText });
                Grid.SetColumn(left, 0);
                g.Children.Add(left);

                var right = new StackPanel { Margin = new Thickness(0, 0, 12, 0), HorizontalAlignment = HorizontalAlignment.Right };
                right.Children.Add(new TextBlock { Text = MarketFormatting.FormatPrice(v.CurrentValueBase, summary.BaseCurrency, false, Lang), FontWeight = FontWeights.Bold, Foreground = DarkText, HorizontalAlignment = HorizontalAlignment.Right });
                right.Children.Add(new TextBlock { Text = $"{MarketFormatting.FormatSignedPrice(v.TotalPnLBase, summary.BaseCurrency, false, Lang)} ({MarketFormatting.FormatPercent(v.TotalPnLPercent, true, Lang)})", FontSize = 11, FontWeight = FontWeights.SemiBold, Foreground = v.TotalPnLBase >= 0 ? PosText : Brushes.Crimson, HorizontalAlignment = HorizontalAlignment.Right });
                Grid.SetColumn(right, 1);
                g.Children.Add(right);

                var del = new Button { Content = "✕", Background = Brushes.Transparent, Foreground = MutedText, BorderThickness = new Thickness(0), Cursor = Cursors.Hand, VerticalAlignment = VerticalAlignment.Center };
                del.Click += (_, _) => { _state.DeletePosition(v.Position.Id); RebuildUI(); };
                Grid.SetColumn(del, 2);
                g.Children.Add(del);
                ls.Children.Add(g);
            }
        }
        listCard.Child = ls;
        DetailStack.Children.Add(listCard);
    }

    private void BuildMarketsPage()
    {
        DetailStack.Children.Add(new TextBlock { Text = T("Piyasalar & Takip Listesi", "Markets & Watchlist"), FontSize = 20, FontWeight = FontWeights.Bold, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 10) });

        var searchRow = new Grid { Margin = new Thickness(0, 0, 0, 14) };
        searchRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        searchRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        searchRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var box = new TextBox { Text = _searchQuery, Padding = new Thickness(8, 6, 8, 6) };
        box.TextChanged += (_, _) => _searchQuery = box.Text;
        Grid.SetColumn(box, 0);
        searchRow.Children.Add(box);

        var searchBtn = new Button { Content = T("Ara", "Search"), Background = AccentBrush, Foreground = Brushes.White, FontWeight = FontWeights.SemiBold, Padding = new Thickness(16, 6, 16, 6), BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
        searchBtn.Click += async (_, _) =>
        {
            _searchResults = await _state.SearchSymbolsAsync(_searchQuery);
            RebuildUI();
        };
        Grid.SetColumn(searchBtn, 2);
        searchRow.Children.Add(searchBtn);
        DetailStack.Children.Add(searchRow);

        var resultsCard = MakeCard();
        var rs = new StackPanel();
        rs.Children.Add(new TextBlock { Text = string.IsNullOrWhiteSpace(_searchQuery) ? T("Popüler Varlıklar", "Popular Assets") : T("Arama Sonuçları", "Search Results"), FontWeight = FontWeights.SemiBold, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 8) });
        foreach (var item in _searchResults.Take(16))
        {
            bool added = _state.IsInWatchlist(item.Symbol);
            var g = new Grid { Margin = new Thickness(0, 0, 0, 6) };
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            g.Children.Add(new TextBlock { Text = $"{item.DisplaySymbol}  —  {item.Name} ({item.Symbol})", FontSize = 12, Foreground = DarkText, VerticalAlignment = VerticalAlignment.Center });
            var btn = new Button
            {
                Content = added ? T("Kaldır", "Remove") : T("Ekle", "Add"),
                Background = added
                    ? (IsLight ? new SolidColorBrush(Color.FromRgb(236, 236, 240)) : new SolidColorBrush(Color.FromRgb(46, 46, 58)))
                    : AccentBrush,
                Foreground = added ? DarkText : Brushes.White,
                Padding = new Thickness(10, 3, 10, 3),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            btn.Click += (_, _) =>
            {
                if (added) _state.RemoveFromWatchlist(item.Symbol);
                else _state.AddToWatchlist(item.ToWatchlistItem());
                RebuildUI();
            };
            Grid.SetColumn(btn, 1);
            g.Children.Add(btn);
            rs.Children.Add(g);
        }
        resultsCard.Child = rs;
        DetailStack.Children.Add(resultsCard);
    }

    private void BuildAlertsPage()
    {
        DetailStack.Children.Add(new TextBlock { Text = T("Fiyat & Sert Hareket Alarmları", "Price & Sharp-Move Alerts"), FontSize = 20, FontWeight = FontWeights.Bold, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 14) });

        var autoCard = MakeCard();
        var autoStack = new StackPanel();
        var lbl = new TextBlock { Text = $"{T("Otomatik sert hareket eşiği", "Auto sharp-move threshold")}: {(_state.Settings.AutoMoveAlertPercent > 0 ? $"±{_state.Settings.AutoMoveAlertPercent:0.0}%" : T("Kapalı", "Off"))}", FontWeight = FontWeights.SemiBold, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 6) };
        autoStack.Children.Add(lbl);
        var sl = new Slider { Minimum = 0, Maximum = 10, Value = _state.Settings.AutoMoveAlertPercent, TickFrequency = 0.5, IsSnapToTickEnabled = true, Margin = new Thickness(0, 0, 0, 8) };
        sl.ValueChanged += (_, e) =>
        {
            _state.Settings.AutoMoveAlertPercent = e.NewValue;
            lbl.Text = $"{T("Otomatik sert hareket eşiği", "Auto sharp-move threshold")}: {(e.NewValue > 0 ? $"±{e.NewValue:0.0}%" : T("Kapalı", "Off"))}";
            _state.SaveSettings();
        };
        autoStack.Children.Add(sl);
        var snd = new CheckBox { Content = T("Alarm tetiklendiğinde uyarı sesi çal", "Play sound when alerts trigger"), IsChecked = _state.Settings.AlertSoundEnabled, Foreground = DarkText };
        snd.Click += (_, _) => { _state.Settings.AlertSoundEnabled = snd.IsChecked == true; _state.SaveSettings(); };
        autoStack.Children.Add(snd);
        autoCard.Child = autoStack;
        DetailStack.Children.Add(autoCard);

        // Add Alert Form
        var addCard = MakeCard();
        var addStack = new StackPanel();
        addStack.Children.Add(new TextBlock { Text = T("Yeni Özel Alarm", "Create Custom Alert"), FontWeight = FontWeights.SemiBold, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 8) });

        var row = new Grid { Margin = new Thickness(0, 0, 0, 8) };
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(140) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(190) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(100) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var symCombo = new ComboBox();
        foreach (var w in _state.Watchlist) symCombo.Items.Add(w.Symbol);
        symCombo.SelectedItem = _alertSymbol;
        symCombo.SelectionChanged += (_, _) => { if (symCombo.SelectedItem is string s) _alertSymbol = s; };

        var condCombo = new ComboBox();
        foreach (var c in Enum.GetValues<AlertCondition>()) condCombo.Items.Add(new ComboBoxItem { Content = c.Title(Lang), Tag = c });
        condCombo.SelectedIndex = (int)_alertCond;
        condCombo.SelectionChanged += (_, _) => { if (condCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is AlertCondition ac) _alertCond = ac; };

        var thrBox = new TextBox { Text = _alertThreshold, Padding = new Thickness(6, 4, 6, 4) };
        thrBox.TextChanged += (_, _) => _alertThreshold = thrBox.Text;

        var addBtn = new Button { Content = T("Ekle", "Add"), Background = AccentBrush, Foreground = Brushes.White, Padding = new Thickness(14, 5, 14, 5), BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
        addBtn.Click += (_, _) =>
        {
            if (string.IsNullOrWhiteSpace(_alertSymbol)) return;
            if (!double.TryParse(_alertThreshold.Replace(",", ".").Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out var val)) return;
            var meta = _state.GetAssetMeta(_alertSymbol);
            _state.AddAlert(new PriceAlert { Symbol = _alertSymbol, DisplaySymbol = meta.Display, Condition = _alertCond, Threshold = val, Note = _alertNote });
            _alertThreshold = ""; _alertNote = "";
            RebuildUI();
        };

        Grid.SetColumn(symCombo, 0); Grid.SetColumn(condCombo, 2); Grid.SetColumn(thrBox, 4); Grid.SetColumn(addBtn, 6);
        row.Children.Add(symCombo); row.Children.Add(condCombo); row.Children.Add(thrBox); row.Children.Add(addBtn);
        addStack.Children.Add(row);

        foreach (var a in _state.Alerts)
        {
            var ag = new Grid { Margin = new Thickness(0, 4, 0, 0) };
            ag.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            ag.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            ag.Children.Add(new TextBlock { Text = $"{a.DisplaySymbol} · {a.Condition.Title(Lang)} · {a.Threshold:0.##}", FontSize = 12, Foreground = DarkText });
            var del = new Button { Content = "✕", Background = Brushes.Transparent, Foreground = MutedText, BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
            del.Click += (_, _) => { _state.DeleteAlert(a.Id); RebuildUI(); };
            Grid.SetColumn(del, 1);
            ag.Children.Add(del);
            addStack.Children.Add(ag);
        }

        addCard.Child = addStack;
        DetailStack.Children.Add(addCard);
    }

    private void BuildSettingsPage()
    {
        DetailStack.Children.Add(new TextBlock { Text = T("Ada, Mod, Tema & API Ayarları", "Island, Mode, Theme & API Settings"), FontSize = 20, FontWeight = FontWeights.Bold, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 14) });

        // 1. Display Mode & Flow (Direct control without reopening Setup Wizard!)
        var modeCard = MakeCard();
        var ms = new StackPanel();
        ms.Children.Add(new TextBlock { Text = T("Gösterim Modu & Akış Stili", "Display Mode & Flow Style"), FontWeight = FontWeights.SemiBold, FontSize = 13.5, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 10) });

        ms.Children.Add(new TextBlock { Text = T("Gösterim Modu", "Display Mode"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
        var modeCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
        foreach (var m in Enum.GetValues<CompactDisplayMode>())
            modeCombo.Items.Add(new ComboBoxItem { Content = m.Title(Lang), Tag = m });
        modeCombo.SelectedIndex = (int)_state.Settings.CompactMode;
        modeCombo.SelectionChanged += (_, _) =>
        {
            if (modeCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is CompactDisplayMode cm)
            {
                _state.Settings.CompactMode = cm;
                _state.SaveSettings(relayout: true, refreshData: cm == CompactDisplayMode.PopularMarkets);
                RebuildUI();
            }
        };
        ms.Children.Add(modeCombo);

        if (_state.Settings.CompactMode.UsesListFlow())
        {
            ms.Children.Add(new TextBlock { Text = T("Liste Akış Stili", "List Flow Style"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
            var flowCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
            foreach (var st in Enum.GetValues<ListTransitionStyle>())
                flowCombo.Items.Add(new ComboBoxItem { Content = st.Title(Lang), Tag = st });
            flowCombo.SelectedIndex = (int)_state.Settings.ListTransitionStyle;
            flowCombo.SelectionChanged += (_, _) =>
            {
                if (flowCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is ListTransitionStyle ls)
                {
                    _state.Settings.ListTransitionStyle = ls;
                    _state.SaveSettings(relayout: true);
                    RebuildUI();
                }
            };
            ms.Children.Add(flowCombo);

            if (_state.Settings.ListTransitionStyle == ListTransitionStyle.TopMover)
            {
                ms.Children.Add(new TextBlock { Text = T("En Yüksek Değişim Kriteri", "Top Mover Criteria"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
                var dirCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
                foreach (var d in Enum.GetValues<TopMoverDirection>())
                    dirCombo.Items.Add(new ComboBoxItem { Content = d.Title(Lang), Tag = d });
                dirCombo.SelectedIndex = (int)_state.Settings.TopMoverDirection;
                dirCombo.SelectionChanged += (_, _) =>
                {
                    if (dirCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is TopMoverDirection td)
                    {
                        _state.Settings.TopMoverDirection = td;
                        _state.SaveSettings(relayout: true);
                    }
                };
                ms.Children.Add(dirCombo);
            }
            else if (_state.Settings.ListTransitionStyle == ListTransitionStyle.Fade)
            {
                var rotLbl = new TextBlock { Text = $"{T("Fade Geçiş Süresi", "Fade Interval")}: {_state.Settings.TickerRotationSeconds} {T("sn", "sec")}", FontSize = 11, Foreground = MutedText };
                ms.Children.Add(rotLbl);
                var rotSlider = new Slider { Minimum = 2, Maximum = 12, Value = _state.Settings.TickerRotationSeconds, TickFrequency = 1, IsSnapToTickEnabled = true, Margin = new Thickness(0, 0, 0, 8) };
                rotSlider.ValueChanged += (_, e) =>
                {
                    _state.Settings.TickerRotationSeconds = (int)e.NewValue;
                    rotLbl.Text = $"{T("Fade Geçiş Süresi", "Fade Interval")}: {(int)e.NewValue} {T("sn", "sec")}";
                    _state.SaveSettings();
                };
                ms.Children.Add(rotSlider);
            }
            else if (_state.Settings.ListTransitionStyle == ListTransitionStyle.Marquee)
            {
                var spdLbl = new TextBlock { Text = $"{T("Kayan Bant Hızı", "Marquee Speed")}: {(int)_state.Settings.MarqueeSpeed} px/sn", FontSize = 11, Foreground = MutedText };
                ms.Children.Add(spdLbl);
                var spdSlider = new Slider { Minimum = 20, Maximum = 70, Value = _state.Settings.MarqueeSpeed, TickFrequency = 5, IsSnapToTickEnabled = true, Margin = new Thickness(0, 0, 0, 8) };
                spdSlider.ValueChanged += (_, e) =>
                {
                    _state.Settings.MarqueeSpeed = e.NewValue;
                    spdLbl.Text = $"{T("Kayan Bant Hızı", "Marquee Speed")}: {(int)e.NewValue} px/sn";
                    _state.SaveSettings();
                };
                ms.Children.Add(spdSlider);
            }
        }

        var hoverChk = new CheckBox { Content = T("Görev çubuğunda imleç üzerine gelince paneli otomatik aç", "Auto-expand panel on hover over Taskbar widget"), IsChecked = _state.Settings.HoverToExpand, Foreground = DarkText, Margin = new Thickness(0, 2, 0, 6) };
        hoverChk.Click += (_, _) => { _state.Settings.HoverToExpand = hoverChk.IsChecked == true; _state.SaveSettings(); };
        ms.Children.Add(hoverChk);

        var privChk = new CheckBox { Content = T("Gizlilik Modu (Portföy tutarlarını gizle)", "Privacy Mode (Hide portfolio balances)"), IsChecked = _state.Settings.PrivacyMode, Foreground = DarkText };
        privChk.Click += (_, _) => { _state.Settings.PrivacyMode = privChk.IsChecked == true; _state.SaveSettings(); };
        ms.Children.Add(privChk);

        modeCard.Child = ms;
        DetailStack.Children.Add(modeCard);

        // 2. Appearance: Theme, Position, Width, Language & Startup
        var genCard = MakeCard();
        var gs = new StackPanel();
        gs.Children.Add(new TextBlock { Text = T("Görünüm, Tema & Dil", "Appearance, Theme & Language"), FontWeight = FontWeights.SemiBold, FontSize = 13.5, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 10) });

        gs.Children.Add(new TextBlock { Text = T("Tema (Karanlık / Aydınlık)", "Theme (Dark / Light)"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
        var themeCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
        foreach (var th in Enum.GetValues<AppTheme>())
            themeCombo.Items.Add(new ComboBoxItem { Content = th.Title(Lang), Tag = th });
        themeCombo.SelectedIndex = (int)_state.Settings.Theme;
        themeCombo.SelectionChanged += (_, _) =>
        {
            if (themeCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is AppTheme tVal)
            {
                _state.Settings.Theme = tVal;
                _state.SaveSettings(relayout: true);
                RebuildUI();
            }
        };
        gs.Children.Add(themeCombo);

        gs.Children.Add(new TextBlock { Text = T("Konum", "Position"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
        var posCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
        foreach (var pos in Enum.GetValues<TaskbarDockPosition>())
            posCombo.Items.Add(new ComboBoxItem { Content = pos.Title(Lang), Tag = pos });
        posCombo.SelectedIndex = (int)_state.Settings.DockPosition;
        posCombo.SelectionChanged += (_, _) =>
        {
            if (posCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is TaskbarDockPosition dp)
            {
                _state.Settings.DockPosition = dp;
                _state.SaveSettings(relayout: true);
            }
        };
        gs.Children.Add(posCombo);

        var widthLbl = new TextBlock { Text = $"{T("Görev Çubuğu / Ada Uzunluğu", "Taskbar / Island Width")}: {(_state.Settings.CompactWidthOffset >= 0 ? "+" : "")}{(int)_state.Settings.CompactWidthOffset} px", FontSize = 11, Foreground = MutedText };
        gs.Children.Add(widthLbl);
        var widthSlider = new Slider { Minimum = -40, Maximum = 220, Value = _state.Settings.CompactWidthOffset, TickFrequency = 10, IsSnapToTickEnabled = true, Margin = new Thickness(0, 0, 0, 10) };
        widthSlider.ValueChanged += (_, e) =>
        {
            _state.Settings.CompactWidthOffset = e.NewValue;
            widthLbl.Text = $"{T("Görev Çubuğu / Ada Uzunluğu", "Taskbar / Island Width")}: {(e.NewValue >= 0 ? "+" : "")}{(int)e.NewValue} px";
            _state.SaveSettings(relayout: true);
        };
        gs.Children.Add(widthSlider);

        gs.Children.Add(new TextBlock { Text = T("Dil / Language", "Language / Dil"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
        var langCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 10) };
        foreach (var opt in Enum.GetValues<AppLanguage>())
            langCombo.Items.Add(new ComboBoxItem { Content = opt.DisplayName(Lang), Tag = opt });
        langCombo.SelectedIndex = (int)_state.Settings.Language;
        langCombo.SelectionChanged += (_, _) =>
        {
            if (langCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is AppLanguage l)
            {
                _state.Settings.Language = l;
                _state.SaveSettings();
                RebuildUI();
            }
        };
        gs.Children.Add(langCombo);

        var startChk = new CheckBox { Content = T("Windows açıldığında otomatik başlat", "Launch automatically at Windows startup"), IsChecked = _state.Settings.LaunchAtWindowsStartup, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 10) };
        startChk.Click += (_, _) => { _state.Settings.LaunchAtWindowsStartup = startChk.IsChecked == true; _state.SaveSettings(); };
        gs.Children.Add(startChk);

        var wizardBtn = new Button { Content = T("Kurulum Sihirbazını Aç", "Open Setup Wizard"), Background = AccentBrush, Foreground = Brushes.White, FontWeight = FontWeights.SemiBold, Padding = new Thickness(14, 6, 14, 6), BorderThickness = new Thickness(0), HorizontalAlignment = HorizontalAlignment.Left, Cursor = Cursors.Hand };
        wizardBtn.Click += (_, _) => _state.RequestOpenOnboarding();
        gs.Children.Add(wizardBtn);

        genCard.Child = gs;
        DetailStack.Children.Add(genCard);

        // 3. API & Data Provider
        var apiCard = MakeCard();
        var apis = new StackPanel();
        apis.Children.Add(new TextBlock { Text = T("Piyasa Verisi & Gecikmesiz API", "Market Data & Real-Time API"), FontWeight = FontWeights.SemiBold, FontSize = 13.5, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 6) });
        apis.Children.Add(new TextBlock { Text = _state.IsUsingDelayedData ? T("Ücretsiz Yahoo Finance verileri ~15 dk gecikmeli olabilir.", "Free Yahoo Finance quotes may be delayed by ~15 minutes.") : $"{T("Aktif API", "Active API")}: {_state.Settings.DataProvider.ShortBadge(Lang)}", FontSize = 11.5, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 8) });

        var provCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 8) };
        foreach (var p in Enum.GetValues<MarketDataProvider>())
            provCombo.Items.Add(new ComboBoxItem { Content = p.Title(Lang), Tag = p });
        provCombo.SelectedIndex = (int)_state.Settings.DataProvider;
        provCombo.SelectionChanged += (_, _) =>
        {
            if (provCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is MarketDataProvider mp)
            {
                _state.Settings.DataProvider = mp;
                _state.SaveSettings(refreshData: true);
                RebuildUI();
            }
        };
        apis.Children.Add(provCombo);

        if (_state.Settings.DataProvider.RequiresApiKey())
        {
            var keyRow = new Grid { Margin = new Thickness(0, 0, 0, 6) };
            keyRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            keyRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
            keyRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            var pb = new PasswordBox { Password = _state.Settings.ApiKey, Padding = new Thickness(6, 5, 6, 5) };
            pb.PasswordChanged += (_, _) => { _state.Settings.ApiKey = pb.Password; _state.SaveSettings(); };
            Grid.SetColumn(pb, 0);
            keyRow.Children.Add(pb);

            var verifyBtn = new Button
            {
                Content = T("Bağlantıyı Doğrula", "Verify"),
                Padding = new Thickness(12, 5, 12, 5),
                Background = IsLight ? new SolidColorBrush(Color.FromRgb(236, 236, 240)) : new SolidColorBrush(Color.FromRgb(46, 46, 58)),
                Foreground = DarkText,
                BorderBrush = BorderColor,
                Cursor = Cursors.Hand
            };
            verifyBtn.Click += async (_, _) =>
            {
                var res = await _state.TestApiConnectionAsync();
                _apiTestOk = res.Success;
                _apiTestMsg = res.Message;
                RebuildUI();
            };
            Grid.SetColumn(verifyBtn, 2);
            keyRow.Children.Add(verifyBtn);
            apis.Children.Add(keyRow);

            if (!string.IsNullOrEmpty(_apiTestMsg))
                apis.Children.Add(new TextBlock { Text = _apiTestMsg, Foreground = _apiTestOk ? PosText : Brushes.Crimson, FontSize = 11.5, FontWeight = FontWeights.SemiBold });
        }

        apiCard.Child = apis;
        DetailStack.Children.Add(apiCard);

        // 4. News sources & Personalized Notification Filtering
        var newsCard = MakeCard();
        var ns = new StackPanel();
        ns.Children.Add(new TextBlock { Text = T("Haber Filtresi & Kaynakları", "News Filter & Sources"), FontWeight = FontWeights.SemiBold, FontSize = 13.5, Foreground = DarkText, Margin = new Thickness(0, 0, 0, 8) });

        var newsEnableChk = new CheckBox { Content = T("Önemli piyasa haberleri canlı bildirim olarak gelsin", "Show breaking news live banners"), IsChecked = _state.Settings.NewsNotificationsEnabled, Foreground = DarkText, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 0, 0, 8) };
        newsEnableChk.Click += (_, _) => { _state.Settings.NewsNotificationsEnabled = newsEnableChk.IsChecked == true; _state.SaveSettings(refreshNews: true); RebuildUI(); };
        ns.Children.Add(newsEnableChk);

        ns.Children.Add(new TextBlock { Text = T("Bildirim Filtresi (Sadece Seni İlgilendirenler)", "Notification Filter (Personalized)"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
        var scopeCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 8) };
        foreach (var sc in Enum.GetValues<NewsScope>())
            scopeCombo.Items.Add(new ComboBoxItem { Content = sc.Title(Lang), Tag = sc });
        scopeCombo.SelectedIndex = (int)_state.Settings.NewsScope;
        scopeCombo.SelectionChanged += (_, _) =>
        {
            if (scopeCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is NewsScope nsVal)
            {
                _state.Settings.NewsScope = nsVal;
                _state.SaveSettings(refreshNews: true);
            }
        };
        ns.Children.Add(scopeCombo);

        ns.Children.Add(new TextBlock { Text = T("Özel Filtre Kelimeleri (Opsiyonel — virgülle ayır: THYAO, temettü, faiz)", "Custom Filter Keywords (Optional — comma-separated: AAPL, earnings, Fed)"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
        var kwBox = new TextBox { Text = _state.Settings.NewsFilterKeywords, Padding = new Thickness(6, 5, 6, 5), Margin = new Thickness(0, 0, 0, 6) };
        kwBox.LostFocus += (_, _) =>
        {
            if (_state.Settings.NewsFilterKeywords != kwBox.Text)
            {
                _state.Settings.NewsFilterKeywords = kwBox.Text;
                _state.SaveSettings(refreshNews: true);
            }
        };
        ns.Children.Add(kwBox);
        ns.Children.Add(new TextBlock
        {
            Text = T("Anti-spam: Sadece son 45 dk içindeki güncel & eşleşen kritik haberler en az 10 dk arayla bildirilir.", "Anti-spam: Only fresh (<45m) matching breaking items notify with a 10-minute cooldown."),
            FontSize = 10.5,
            Foreground = MutedText,
            TextWrapping = TextWrapping.Wrap,
            Margin = new Thickness(0, 0, 0, 10)
        });

        ns.Children.Add(new TextBlock { Text = T("Aktif Haber Kaynakları", "Active News Sources"), FontSize = 11, FontWeight = FontWeights.SemiBold, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 5) });
        foreach (var src in Enum.GetValues<NewsSource>())
        {
            var cb = new CheckBox { Content = $"{src.Title()} — {src.Subtitle(Lang)}", IsChecked = _state.Settings.EnabledNewsSources.Contains(src), Foreground = DarkText, Margin = new Thickness(0, 0, 0, 5) };
            cb.Click += (_, _) => _state.ToggleNewsSource(src);
            ns.Children.Add(cb);
        }
        newsCard.Child = ns;
        DetailStack.Children.Add(newsCard);
    }

    private Border MakeCard() => new()
    {
        Background = SurfaceBg,
        BorderBrush = BorderColor,
        BorderThickness = new Thickness(1),
        CornerRadius = new CornerRadius(12),
        Padding = new Thickness(15),
        Margin = new Thickness(0, 0, 0, 14)
    };

    private Border MakeKpi(string title, string value, string sub, Brush accent)
    {
        var b = MakeCard();
        b.Margin = new Thickness(0);
        var sp = new StackPanel();
        sp.Children.Add(new TextBlock { Text = title, FontSize = 10.5, FontWeight = FontWeights.SemiBold, Foreground = MutedText });
        sp.Children.Add(new TextBlock { Text = value, FontSize = 17, FontWeight = FontWeights.Bold, Foreground = accent, Margin = new Thickness(0, 3, 0, 2) });
        sp.Children.Add(new TextBlock { Text = sub, FontSize = 11, Foreground = MutedText });
        b.Child = sp;
        return b;
    }

    private void AddLabeled(Grid grid, int col, string label, UIElement control)
    {
        var sp = new StackPanel();
        sp.Children.Add(new TextBlock { Text = label, FontSize = 10.5, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 3) });
        sp.Children.Add(control);
        Grid.SetColumn(sp, col);
        grid.Children.Add(sp);
    }
}

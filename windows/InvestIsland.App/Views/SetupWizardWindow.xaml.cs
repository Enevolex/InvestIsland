using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using InvestIsland.App.State;
using InvestIsland.Core.Models;
using InvestIsland.Core.Services;

namespace InvestIsland.App.Views;

public partial class SetupWizardWindow : Window
{
    private readonly AppState _state;

    // Inline portfolio form fields
    private string _posSymbol = "THYAO.IS";
    private string _posQty = "";
    private string _posCost = "";
    private AssetCurrency _posCurrency = AssetCurrency.TRY;

    private string? _apiTestMsg;
    private bool _apiTestOk;

    private static readonly SolidColorBrush AccentBrush = new(Color.FromRgb(10, 132, 255));
    private static readonly SolidColorBrush GreenBrush = new(Color.FromRgb(24, 140, 75));
    private static readonly SolidColorBrush GoldBrush = new(Color.FromRgb(196, 132, 0));

    private bool IsLight => _state.IsLightTheme;
    private SolidColorBrush WindowBg => IsLight ? new SolidColorBrush(Color.FromRgb(245, 245, 247)) : new SolidColorBrush(Color.FromRgb(18, 18, 23));
    private SolidColorBrush SurfaceBg => IsLight ? Brushes.White : new SolidColorBrush(Color.FromRgb(27, 27, 35));
    private SolidColorBrush SubtleBg => IsLight ? new SolidColorBrush(Color.FromRgb(242, 242, 247)) : new SolidColorBrush(Color.FromRgb(38, 38, 48));
    private SolidColorBrush BorderCol => IsLight ? new SolidColorBrush(Color.FromRgb(226, 226, 232)) : new SolidColorBrush(Color.FromRgb(46, 46, 58));
    private SolidColorBrush DarkText => IsLight ? new SolidColorBrush(Color.FromRgb(29, 29, 31)) : new SolidColorBrush(Color.FromRgb(244, 244, 248));
    private SolidColorBrush MutedText => IsLight ? new SolidColorBrush(Color.FromRgb(110, 110, 115)) : new SolidColorBrush(Color.FromRgb(158, 158, 170));

    public SetupWizardWindow(AppState state)
    {
        InitializeComponent();
        _state = state;
        RebuildUI();
    }

    private ResolvedLanguage Lang => _state.Lang;
    private string T(string tr, string en) => Lang.T(tr, en);

    private void RebuildUI()
    {
        Title = T("InvestIsland — Kurulum & Mod Seçimi", "InvestIsland — Setup & Display Mode");
        Background = WindowBg;
        HeaderBorder.Background = SurfaceBg;
        HeaderBorder.BorderBrush = BorderCol;
        FooterBorder.Background = SurfaceBg;
        FooterBorder.BorderBrush = BorderCol;
        HeaderTitle.Foreground = DarkText;
        HeaderSubtitle.Foreground = MutedText;
        FooterHint.Foreground = MutedText;
        FinishBtn.Background = IsLight ? new SolidColorBrush(Color.FromRgb(29, 29, 31)) : AccentBrush;

        WizardThemeBtn.Content = IsLight ? "🌙" : "☀";
        WizardThemeBtn.Background = SurfaceBg;
        WizardThemeBtn.Foreground = DarkText;
        WizardThemeBtn.BorderBrush = BorderCol;

        HeaderTitle.Text = T("InvestIsland Kurulumu", "InvestIsland Setup");
        HeaderSubtitle.Text = T(
            "Görev çubuğunda ne görmek istediğini, haber kaynaklarını ve veri sağlayıcını seç.",
            "Choose what to show on your Taskbar, select news feeds, and configure market data."
        );
        FinishBtn.Content = T("InvestIsland'ı Başlat", "Launch InvestIsland");

        bool isTr = Lang == ResolvedLanguage.Turkish;
        LangTrBtn.Background = isTr ? AccentBrush : SurfaceBg;
        LangTrBtn.Foreground = isTr ? Brushes.White : DarkText;
        LangTrBtn.BorderBrush = BorderCol;
        LangEnBtn.Background = !isTr ? AccentBrush : SurfaceBg;
        LangEnBtn.Foreground = !isTr ? Brushes.White : DarkText;
        LangEnBtn.BorderBrush = BorderCol;

        FooterHint.Text = (_state.Settings.CompactMode == CompactDisplayMode.PortfolioSummary && _state.Portfolio.Count == 0)
            ? T("Portföy modunda veri görebilmek için yukarıdan en az 1 varlık ekleyebilirsin.", "Add at least 1 position above to see live portfolio stats.")
            : "";

        ContentStack.Children.Clear();
        int step = 1;

        // Step 1: Display Mode
        ContentStack.Children.Add(MakeSectionHeader(step++, T("Görev Çubuğunda Ne Gösterilsin?", "What Should InvestIsland Display?")));
        var modeGrid = new WrapPanel { Margin = new Thickness(0, 0, 0, 16) };
        foreach (var mode in Enum.GetValues<CompactDisplayMode>())
            modeGrid.Children.Add(MakeModeCard(mode));
        ContentStack.Children.Add(modeGrid);

        // Step 2A: Portfolio Builder if Portfolio mode selected
        if (_state.Settings.CompactMode == CompactDisplayMode.PortfolioSummary)
        {
            ContentStack.Children.Add(MakeSectionHeader(step++, T("Portföyünü Ekle", "Add Your Portfolio")));
            ContentStack.Children.Add(BuildPortfolioCard());
        }

        // Step 2B: List Flow Style if Watchlist or Popular selected
        if (_state.Settings.CompactMode.UsesListFlow())
        {
            var title = _state.Settings.CompactMode == CompactDisplayMode.PopularMarkets
                ? T("Popüler Hisseler Nasıl Gösterilsin?", "How Should Popular Markets Flow?")
                : T("Takip Listesi Nasıl Gösterilsin?", "How Should Your Watchlist Flow?");
            ContentStack.Children.Add(MakeSectionHeader(step++, title));
            ContentStack.Children.Add(BuildListFlowCard());
        }

        // Step 3: News Sources & Alerts
        ContentStack.Children.Add(MakeSectionHeader(step++, T("Haber Kaynakları & Bildirimler", "News Sources & Notifications")));
        ContentStack.Children.Add(BuildNewsCard());

        // Step 4: Market Data & Real-Time API Key
        ContentStack.Children.Add(MakeSectionHeader(step++, T("Piyasa Verisi & Gecikmesiz API (Opsiyonel)", "Market Data & Real-Time API (Optional)")));
        ContentStack.Children.Add(BuildApiCard());

        // Step 5: Taskbar Position & Width
        ContentStack.Children.Add(MakeSectionHeader(step++, T("Görev Çubuğu Konumu & Uzunluğu", "Taskbar Position & Width")));
        ContentStack.Children.Add(BuildAppearanceCard());
    }

    private UIElement MakeSectionHeader(int num, string title)
    {
        var sp = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 4, 0, 10) };
        var badge = new Border { Width = 22, Height = 22, CornerRadius = new CornerRadius(11), Background = AccentBrush, Margin = new Thickness(0, 0, 9, 0) };
        badge.Child = new TextBlock { Text = num.ToString(), Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 11.5, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        sp.Children.Add(badge);
        sp.Children.Add(new TextBlock { Text = title, FontSize = 14.5, FontWeight = FontWeights.SemiBold, Foreground = DarkText, VerticalAlignment = VerticalAlignment.Center });
        return sp;
    }

    private Border MakeModeCard(CompactDisplayMode mode)
    {
        bool selected = _state.Settings.CompactMode == mode;
        var card = new Border
        {
            Width = 302,
            Margin = new Thickness(0, 0, 10, 10),
            Padding = new Thickness(13),
            CornerRadius = new CornerRadius(11),
            Background = selected ? (IsLight ? new SolidColorBrush(Color.FromRgb(236, 244, 255)) : new SolidColorBrush(Color.FromArgb(44, 10, 132, 255))) : SurfaceBg,
            BorderBrush = selected ? AccentBrush : BorderCol,
            BorderThickness = new Thickness(selected ? 1.8 : 1),
            Cursor = Cursors.Hand
        };
        var st = new StackPanel();
        st.Children.Add(new TextBlock { Text = mode.Title(Lang), FontWeight = FontWeights.SemiBold, FontSize = 13, Foreground = DarkText });
        st.Children.Add(new TextBlock { Text = mode.Subtitle(Lang), FontSize = 11, Foreground = MutedText, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 3, 0, 0) });
        card.Child = st;
        card.MouseLeftButtonUp += (_, _) =>
        {
            _state.Settings.CompactMode = mode;
            _state.SaveSettings(relayout: true, refreshData: mode == CompactDisplayMode.PopularMarkets);
            RebuildUI();
        };
        return card;
    }

    private Border BuildPortfolioCard()
    {
        var card = MakeCard();
        var st = new StackPanel();

        // Quick preset buttons
        var presets = new WrapPanel { Margin = new Thickness(0, 0, 0, 10) };
        presets.Children.Add(new TextBlock { Text = T("Hızlı Seç: ", "Quick Pick: "), FontSize = 11, FontWeight = FontWeights.SemiBold, Foreground = MutedText, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 6, 0) });
        foreach (var item in PopularSymbols.CreateStarterWatchlist())
        {
            var b = new Button { Content = item.DisplaySymbol, Padding = new Thickness(8, 3, 8, 3), Margin = new Thickness(0, 0, 5, 4), Background = SubtleBg, Foreground = DarkText, BorderThickness = new Thickness(0), Cursor = Cursors.Hand, FontSize = 11 };
            b.Click += (_, _) =>
            {
                _posSymbol = item.Symbol;
                _posCurrency = item.Currency;
                if (_state.Quotes.TryGetValue(item.Symbol, out var q))
                    _posCost = q.Price.ToString("0.00", CultureInfo.InvariantCulture);
                RebuildUI();
            };
            presets.Children.Add(b);
        }
        st.Children.Add(presets);

        // Input row
        var form = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(160) });
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(100) });
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(120) });
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(76) });
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        form.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var symBox = new TextBox { Text = _posSymbol, Padding = new Thickness(6, 5, 6, 5) };
        symBox.TextChanged += (_, _) => _posSymbol = symBox.Text;

        var qtyBox = new TextBox { Text = _posQty, Padding = new Thickness(6, 5, 6, 5) };
        qtyBox.TextChanged += (_, _) => _posQty = qtyBox.Text;

        var costBox = new TextBox { Text = _posCost, Padding = new Thickness(6, 5, 6, 5) };
        costBox.TextChanged += (_, _) => _posCost = costBox.Text;

        var curBox = new ComboBox { SelectedItem = _posCurrency, Padding = new Thickness(6, 5, 6, 5) };
        foreach (var c in Enum.GetValues<AssetCurrency>()) curBox.Items.Add(c);
        curBox.SelectedItem = _posCurrency;
        curBox.SelectionChanged += (_, _) => { if (curBox.SelectedItem is AssetCurrency ac) _posCurrency = ac; };

        var addBtn = new Button { Content = $"+ {T("Ekle", "Add")}", Background = AccentBrush, Foreground = Brushes.White, FontWeight = FontWeights.SemiBold, Padding = new Thickness(14, 5, 14, 5), BorderThickness = new Thickness(0), Cursor = Cursors.Hand, VerticalAlignment = VerticalAlignment.Bottom };
        addBtn.Click += (_, _) =>
        {
            var sym = _posSymbol.Trim().ToUpperInvariant();
            bool qOk = double.TryParse(_posQty.Replace(",", ".").Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out var qty) && qty > 0;
            bool cOk = double.TryParse(_posCost.Replace(",", ".").Trim(), NumberStyles.Float, CultureInfo.InvariantCulture, out var cost) && cost >= 0;
            if (string.IsNullOrEmpty(sym) || !qOk || !cOk) return;

            var meta = _state.GetAssetMeta(sym);
            _state.AddPosition(new PortfolioPosition
            {
                Symbol = sym,
                DisplaySymbol = meta.Display,
                Name = meta.Name,
                Category = meta.Category,
                Quantity = qty,
                AverageCost = cost,
                Currency = _posCurrency
            });
            _posQty = "";
            _posCost = "";
            RebuildUI();
        };

        AddLabeled(form, 0, T("Sembol", "Symbol"), symBox);
        AddLabeled(form, 2, T("Adet", "Quantity"), qtyBox);
        AddLabeled(form, 4, T("Ort. Maliyet", "Avg Cost"), costBox);
        AddLabeled(form, 6, T("Birim", "Curr."), curBox);
        Grid.SetColumn(addBtn, 8);
        form.Children.Add(addBtn);
        st.Children.Add(form);

        foreach (var pos in _state.Portfolio)
        {
            var row = new Border { Background = SubtleBg, CornerRadius = new CornerRadius(7), Padding = new Thickness(10, 6, 10, 6), Margin = new Thickness(0, 0, 0, 5) };
            var g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            g.Children.Add(new TextBlock { Text = $"{pos.DisplaySymbol}  ·  {MarketFormatting.FormatQuantity(pos.Quantity, Lang)} · {T("Ort.", "Avg")} {MarketFormatting.FormatPrice(pos.AverageCost, pos.Currency, false, Lang)}", FontSize = 11.5, Foreground = DarkText, VerticalAlignment = VerticalAlignment.Center });
            var del = new Button { Content = "✕", Background = Brushes.Transparent, Foreground = MutedText, BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
            del.Click += (_, _) => { _state.DeletePosition(pos.Id); RebuildUI(); };
            Grid.SetColumn(del, 1);
            g.Children.Add(del);
            row.Child = g;
            st.Children.Add(row);
        }

        card.Child = st;
        return card;
    }

    private Border BuildListFlowCard()
    {
        var card = MakeCard();
        var st = new StackPanel();
        var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 10) };

        foreach (var style in Enum.GetValues<ListTransitionStyle>())
        {
            bool sel = _state.Settings.ListTransitionStyle == style;
            var b = new Button
            {
                Content = style.Title(Lang),
                Padding = new Thickness(12, 8, 12, 8),
                Margin = new Thickness(0, 0, 8, 0),
                Background = sel
                    ? (IsLight ? new SolidColorBrush(Color.FromRgb(255, 246, 224)) : new SolidColorBrush(Color.FromArgb(48, 245, 180, 40)))
                    : SubtleBg,
                Foreground = DarkText,
                BorderBrush = sel ? GoldBrush : BorderCol,
                BorderThickness = new Thickness(sel ? 1.5 : 1),
                FontWeight = FontWeights.SemiBold,
                Cursor = Cursors.Hand
            };
            b.Click += (_, _) =>
            {
                _state.Settings.ListTransitionStyle = style;
                _state.SaveSettings(relayout: true);
                RebuildUI();
            };
            row.Children.Add(b);
        }
        st.Children.Add(row);

        if (_state.Settings.ListTransitionStyle == ListTransitionStyle.TopMover)
        {
            var combo = new ComboBox { Width = 240, HorizontalAlignment = HorizontalAlignment.Left };
            foreach (var dir in Enum.GetValues<TopMoverDirection>())
                combo.Items.Add(new ComboBoxItem { Content = dir.Title(Lang), Tag = dir });
            combo.SelectedIndex = (int)_state.Settings.TopMoverDirection;
            combo.SelectionChanged += (_, _) =>
            {
                if (combo.SelectedItem is ComboBoxItem cbi && cbi.Tag is TopMoverDirection d)
                {
                    _state.Settings.TopMoverDirection = d;
                    _state.SaveSettings(relayout: true);
                }
            };
            st.Children.Add(combo);
        }

        card.Child = st;
        return card;
    }

    private Border BuildNewsCard()
    {
        var card = MakeCard();
        var st = new StackPanel();

        var newsChk = new CheckBox
        {
            Content = T("Önemli piyasa haberleri görev çubuğunda canlı bildirim olarak gelsin", "Show breaking market news banners above the Taskbar"),
            IsChecked = _state.Settings.NewsNotificationsEnabled,
            Foreground = DarkText,
            FontWeight = FontWeights.SemiBold,
            Margin = new Thickness(0, 0, 0, 10)
        };
        newsChk.Checked += (_, _) => { _state.Settings.NewsNotificationsEnabled = true; _state.SaveSettings(refreshNews: true); };
        newsChk.Unchecked += (_, _) => { _state.Settings.NewsNotificationsEnabled = false; _state.SaveSettings(); };
        st.Children.Add(newsChk);

        st.Children.Add(new TextBlock { Text = T("Haber Bildirim Filtresi:", "News Notification Filter:"), FontSize = 11.5, FontWeight = FontWeights.SemiBold, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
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
        st.Children.Add(scopeCombo);

        st.Children.Add(new TextBlock { Text = T("Özel Filtre Kelimeleri (Opsiyonel — ör. THYAO, temettü, faiz):", "Custom Filter Keywords (Optional — e.g. AAPL, earnings, Fed):"), FontSize = 11, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 4) });
        var kwBox = new TextBox { Text = _state.Settings.NewsFilterKeywords, Padding = new Thickness(6, 5, 6, 5), Margin = new Thickness(0, 0, 0, 10) };
        kwBox.LostFocus += (_, _) =>
        {
            if (_state.Settings.NewsFilterKeywords != kwBox.Text)
            {
                _state.Settings.NewsFilterKeywords = kwBox.Text;
                _state.SaveSettings(refreshNews: true);
            }
        };
        st.Children.Add(kwBox);

        st.Children.Add(new TextBlock { Text = T("Haber Kaynaklarını Seç:", "Select News Sources:"), FontSize = 11.5, FontWeight = FontWeights.SemiBold, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 6) });
        var srcWrap = new WrapPanel { Margin = new Thickness(0, 0, 0, 10) };
        foreach (var src in Enum.GetValues<NewsSource>())
        {
            var cb = new CheckBox
            {
                Content = src.Title(),
                IsChecked = _state.Settings.EnabledNewsSources.Contains(src),
                Foreground = DarkText,
                Margin = new Thickness(0, 0, 14, 6)
            };
            cb.Click += (_, _) => _state.ToggleNewsSource(src);
            srcWrap.Children.Add(cb);
        }
        st.Children.Add(srcWrap);

        var moveChk = new CheckBox
        {
            Content = T("Sert fiyat hareketlerinde otomatik uyarı (±3%)", "Auto-alert on sharp price moves (±3%)"),
            IsChecked = _state.Settings.AutoMoveAlertPercent > 0,
            Foreground = DarkText
        };
        moveChk.Checked += (_, _) => { _state.Settings.AutoMoveAlertPercent = 3.0; _state.SaveSettings(); };
        moveChk.Unchecked += (_, _) => { _state.Settings.AutoMoveAlertPercent = 0.0; _state.SaveSettings(); };
        st.Children.Add(moveChk);

        card.Child = st;
        return card;
    }

    private Border BuildApiCard()
    {
        var card = MakeCard();
        var st = new StackPanel();

        var notice = new Border
        {
            Background = _state.IsUsingDelayedData
                ? (IsLight ? new SolidColorBrush(Color.FromRgb(255, 248, 230)) : new SolidColorBrush(Color.FromArgb(42, 245, 180, 40)))
                : (IsLight ? new SolidColorBrush(Color.FromRgb(234, 249, 240)) : new SolidColorBrush(Color.FromArgb(42, 46, 214, 122))),
            CornerRadius = new CornerRadius(8),
            Padding = new Thickness(10),
            Margin = new Thickness(0, 0, 0, 10)
        };
        notice.Child = new TextBlock
        {
            Text = _state.IsUsingDelayedData
                ? T("Bilgi: Ücretsiz Yahoo Finance verileri bazı borsalarda ~15 dk gecikmeli olabilir. Gecikmesiz canlı veri için aşağıdan bir API sağlayıcı seçip kendi anahtarını girebilirsin.",
                    "Notice: Free Yahoo Finance quotes may be delayed by ~15 minutes on some exchanges. Select a provider below and add your API key for real-time quotes.")
                : T($"Gerçek zamanlı API seçili: {_state.Settings.DataProvider.ShortBadge(Lang)}", $"Real-time API selected: {_state.Settings.DataProvider.ShortBadge(Lang)}"),
            FontSize = 11.5,
            Foreground = DarkText,
            TextWrapping = TextWrapping.Wrap
        };
        st.Children.Add(notice);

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
        st.Children.Add(provCombo);

        if (_state.Settings.DataProvider.RequiresApiKey())
        {
            var keyRow = new Grid { Margin = new Thickness(0, 0, 0, 6) };
            keyRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            keyRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
            keyRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            keyRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
            keyRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            var keyBox = new PasswordBox { Password = _state.Settings.ApiKey, Padding = new Thickness(6, 5, 6, 5) };
            keyBox.PasswordChanged += (_, _) =>
            {
                _state.Settings.ApiKey = keyBox.Password;
                _state.SaveSettings();
            };
            Grid.SetColumn(keyBox, 0);
            keyRow.Children.Add(keyBox);

            var testBtn = new Button { Content = T("Bağlantıyı Doğrula", "Verify Key"), Padding = new Thickness(12, 5, 12, 5), Background = SubtleBg, Foreground = DarkText, BorderBrush = BorderCol, Cursor = Cursors.Hand };
            testBtn.Click += async (_, _) =>
            {
                testBtn.IsEnabled = false;
                var res = await _state.TestApiConnectionAsync();
                _apiTestOk = res.Success;
                _apiTestMsg = res.Message;
                RebuildUI();
            };
            Grid.SetColumn(testBtn, 2);
            keyRow.Children.Add(testBtn);

            var linkBtn = new Button { Content = T("API Key Al", "Get Key"), Padding = new Thickness(10, 5, 10, 5), Background = Brushes.Transparent, Foreground = AccentBrush, BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
            linkBtn.Click += (_, _) => _state.OpenUrl(_state.Settings.DataProvider.ApiSignupUrl());
            Grid.SetColumn(linkBtn, 4);
            keyRow.Children.Add(linkBtn);

            st.Children.Add(keyRow);

            if (!string.IsNullOrEmpty(_apiTestMsg))
            {
                st.Children.Add(new TextBlock
                {
                    Text = _apiTestMsg,
                    Foreground = _apiTestOk ? GreenBrush : Brushes.Crimson,
                    FontSize = 11.5,
                    FontWeight = FontWeights.SemiBold
                });
            }
        }

        card.Child = st;
        return card;
    }

    private Border BuildAppearanceCard()
    {
        var card = MakeCard();
        var st = new StackPanel();

        var posCombo = new ComboBox { Margin = new Thickness(0, 0, 0, 12) };
        foreach (var p in Enum.GetValues<TaskbarDockPosition>())
            posCombo.Items.Add(new ComboBoxItem { Content = p.Title(Lang), Tag = p });
        posCombo.SelectedIndex = (int)_state.Settings.DockPosition;
        posCombo.SelectionChanged += (_, _) =>
        {
            if (posCombo.SelectedItem is ComboBoxItem cbi && cbi.Tag is TaskbarDockPosition dp)
            {
                _state.Settings.DockPosition = dp;
                _state.SaveSettings(relayout: true);
            }
        };
        st.Children.Add(posCombo);

        var widthLabel = new TextBlock
        {
            Text = $"{T("Görev Çubuğu Ada Uzunluğu", "Taskbar Island Width")}: {(_state.Settings.CompactWidthOffset >= 0 ? "+" : "")}{(int)_state.Settings.CompactWidthOffset} px",
            FontSize = 11.5,
            Foreground = MutedText,
            Margin = new Thickness(0, 0, 0, 4)
        };
        st.Children.Add(widthLabel);

        var slider = new Slider { Minimum = -40, Maximum = 220, Value = _state.Settings.CompactWidthOffset, TickFrequency = 10, IsSnapToTickEnabled = true, Margin = new Thickness(0, 0, 0, 10) };
        slider.ValueChanged += (_, e) =>
        {
            _state.Settings.CompactWidthOffset = e.NewValue;
            widthLabel.Text = $"{T("Görev Çubuğu Ada Uzunluğu", "Taskbar Island Width")}: {(e.NewValue >= 0 ? "+" : "")}{(int)e.NewValue} px";
            _state.SaveSettings(relayout: true);
        };
        st.Children.Add(slider);

        var startupChk = new CheckBox
        {
            Content = T("Windows açıldığında otomatik başlat", "Launch automatically at Windows startup"),
            IsChecked = _state.Settings.LaunchAtWindowsStartup,
            Foreground = DarkText
        };
        startupChk.Checked += (_, _) => { _state.Settings.LaunchAtWindowsStartup = true; _state.SaveSettings(); };
        startupChk.Unchecked += (_, _) => { _state.Settings.LaunchAtWindowsStartup = false; _state.SaveSettings(); };
        st.Children.Add(startupChk);

        card.Child = st;
        return card;
    }

    private Border MakeCard() => new()
    {
        Background = SurfaceBg,
        BorderBrush = BorderCol,
        BorderThickness = new Thickness(1),
        CornerRadius = new CornerRadius(12),
        Padding = new Thickness(14),
        Margin = new Thickness(0, 0, 0, 16)
    };

    private void AddLabeled(Grid grid, int col, string label, UIElement control)
    {
        var sp = new StackPanel();
        sp.Children.Add(new TextBlock { Text = label, FontSize = 10.5, Foreground = MutedText, Margin = new Thickness(0, 0, 0, 3) });
        sp.Children.Add(control);
        Grid.SetColumn(sp, col);
        grid.Children.Add(sp);
    }

    private void WizardThemeBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.Settings.Theme = IsLight ? AppTheme.Dark : AppTheme.Light;
        _state.SaveSettings(relayout: true);
        RebuildUI();
    }

    private void LangTrBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.Settings.Language = AppLanguage.Turkish;
        _state.SaveSettings();
        RebuildUI();
    }

    private void LangEnBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.Settings.Language = AppLanguage.English;
        _state.SaveSettings();
        RebuildUI();
    }

    private void FinishBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.CompleteOnboarding();
        Close();
    }
}

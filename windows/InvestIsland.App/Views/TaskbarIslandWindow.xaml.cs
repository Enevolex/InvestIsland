using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
using System.Windows.Threading;
using InvestIsland.App.Controls;
using InvestIsland.App.Native;
using InvestIsland.App.State;
using InvestIsland.Core.Models;
using InvestIsland.Core.Services;

namespace InvestIsland.App.Views;

public partial class TaskbarIslandWindow : Window
{
    private readonly AppState _state;
    private readonly DispatcherTimer _cursorPollTimer = new();
    private readonly DispatcherTimer _taskbarVisibilityTimer = new();
    private readonly DispatcherTimer _topmostTimer = new();
    private readonly DispatcherTimer _marqueeTimer = new();

    private double _marqueeOffset;
    private double _marqueeStripWidth;
    private double _peekMarqueeOffset;
    private double _peekMarqueeStripWidth;
    private double _lastTaskbarHeight = 48.0;
    private string _lastMarqueeSignature = "";
    private string _lastPeekMarqueeSignature = "";
    private string _lastFadeSymbol = "";
    private CompactDisplayMode _lastRenderedMode;
    private ListTransitionStyle _lastRenderedFlow;
    private IslandPresentationState _lastPresentedState = IslandPresentationState.Compact;
    private IslandTab _lastRenderedTab = IslandTab.Portfolio;
    private string? _lastRenderedDetail;
    private int _overlayAnimToken;
    private int _peekAnimToken;
    private bool _isOverlayClosing;
    private bool _isPeekClosing;

    private DateTime? _hoverEnteredAt;
    private DateTime? _hoverExitedAt;
    private bool _isCursorInsideActiveZone;
    private bool _suppressHoverUntilExit;
    private bool _hiddenByTaskbarState;

    private static readonly SolidColorBrush PositiveBrush = new(Color.FromRgb(46, 214, 122));
    private static readonly SolidColorBrush PositiveLightBrush = new(Color.FromRgb(18, 138, 72));
    private static readonly SolidColorBrush NegativeBrush = new(Color.FromRgb(245, 84, 92));
    private static readonly SolidColorBrush NegativeLightBrush = new(Color.FromRgb(204, 42, 52));
    private static readonly SolidColorBrush AccentBrush = new(Color.FromRgb(10, 132, 255));
    private static readonly SolidColorBrush GoldBrush = new(Color.FromRgb(245, 194, 61));
    private static readonly SolidColorBrush TransparentHitBrush = new(Color.FromArgb(1, 0, 0, 0));

    public TaskbarIslandWindow(AppState state)
    {
        InitializeComponent();
        _state = state;
        _lastRenderedMode = _state.Settings.CompactMode;
        _lastRenderedFlow = _state.Settings.ListTransitionStyle;

        // Unified Win32 screen-coordinate cursor polling eliminates all hover-jump / flicker bugs!
        _cursorPollTimer.Interval = TimeSpan.FromMilliseconds(55);
        _cursorPollTimer.Tick += (_, _) => TickCursorHover();

        // Hide taskbar-docked widget immediately whenever Taskbar hides (fullscreen video/game or auto-hide)
        _taskbarVisibilityTimer.Interval = TimeSpan.FromMilliseconds(250);
        _taskbarVisibilityTimer.Tick += (_, _) => SyncTaskbarVisibility();

        _topmostTimer.Interval = TimeSpan.FromSeconds(2);
        _topmostTimer.Tick += (_, _) =>
        {
            if (IsVisible && !_hiddenByTaskbarState && (IsTopNotchMode || TaskbarInterop.IsTaskbarVisibleAndNotFullscreen()))
                TaskbarInterop.KeepAboveTaskbar(this);
        };

        _marqueeTimer.Interval = TimeSpan.FromMilliseconds(16);
        _marqueeTimer.Tick += (_, _) => TickMarquee();

        Loaded += (_, _) =>
        {
            TaskbarInterop.ConfigureOverlayWindow(this);
            ApplyLayoutAndRender();
            _cursorPollTimer.Start();
            _taskbarVisibilityTimer.Start();
            _topmostTimer.Start();
            _marqueeTimer.Start();
        };

        _state.StateChanged += () => Dispatcher.Invoke(RenderCurrentState);
        _state.LayoutChanged += () => Dispatcher.Invoke(ApplyLayoutAndRender);
    }

    private bool IsTopNotchMode => _state.Settings.DockPosition == TaskbarDockPosition.TopCenter;
    private bool IsLightPanel => _state.IsLightTheme;

    private Brush PanelBgBrush => IsLightPanel
        ? new SolidColorBrush(Color.FromRgb(250, 250, 252))
        : (IsTopNotchMode ? Brushes.Black : new SolidColorBrush(Color.FromRgb(11, 11, 16)));
    private Brush PanelPrimaryText => IsLightPanel ? new SolidColorBrush(Color.FromRgb(24, 24, 28)) : Brushes.White;
    private Brush PanelSubtleText => IsLightPanel ? new SolidColorBrush(Color.FromRgb(106, 106, 114)) : new SolidColorBrush(Color.FromRgb(152, 152, 164));
    private Brush PanelCardBg => IsLightPanel ? new SolidColorBrush(Color.FromRgb(241, 241, 245)) : new SolidColorBrush(Color.FromArgb(16, 255, 255, 255));
    private Brush PanelBorderBrush => IsLightPanel ? new SolidColorBrush(Color.FromRgb(220, 220, 228)) : new SolidColorBrush(Color.FromArgb(36, 255, 255, 255));
    private Brush PanelPosBrush => IsLightPanel ? PositiveLightBrush : PositiveBrush;
    private Brush PanelNegBrush => IsLightPanel ? NegativeLightBrush : NegativeBrush;

    private void SyncTaskbarVisibility()
    {
        if (!_state.Settings.IsIslandVisible)
        {
            if (IsVisible) Hide();
            return;
        }

        if (IsTopNotchMode)
        {
            if (_hiddenByTaskbarState)
            {
                _hiddenByTaskbarState = false;
                ApplyLayoutAndRender();
            }
            return;
        }

        bool taskbarVisible = TaskbarInterop.IsTaskbarVisibleAndNotFullscreen();
        if (!taskbarVisible)
        {
            if (!_hiddenByTaskbarState || IsVisible)
            {
                _hiddenByTaskbarState = true;
                if (IsVisible) Hide();
                if (_state.Presentation == IslandPresentationState.Expanded)
                    _state.CollapseIsland();
            }
        }
        else if (_hiddenByTaskbarState || !IsVisible)
        {
            _hiddenByTaskbarState = false;
            ApplyLayoutAndRender();
        }
    }

    private void ApplyLayoutAndRender()
    {
        _hiddenByTaskbarState = !IsTopNotchMode && !TaskbarInterop.IsTaskbarVisibleAndNotFullscreen();
        if (!_state.Settings.IsIslandVisible || _hiddenByTaskbarState)
        {
            if (IsVisible) Hide();
            return;
        }
        if (!IsVisible) Show();

        // Reset animation & marquee state cleanly whenever mode or flow changes
        bool modeOrFlowChanged = _lastRenderedMode != _state.Settings.CompactMode || _lastRenderedFlow != _state.Settings.ListTransitionStyle;
        if (modeOrFlowChanged)
        {
            _lastRenderedMode = _state.Settings.CompactMode;
            _lastRenderedFlow = _state.Settings.ListTransitionStyle;
            _lastMarqueeSignature = "";
            _lastPeekMarqueeSignature = "";
            _marqueeOffset = 0;
            _peekMarqueeOffset = 0;
            _lastFadeSymbol = "";
            TaskbarStaticStack.BeginAnimation(OpacityProperty, null);
            TaskbarStaticStack.Opacity = 1.0;
            TaskbarStaticTranslate.BeginAnimation(TranslateTransform.YProperty, null);
            TaskbarStaticTranslate.Y = 0;
            PeekStaticGrid.BeginAnimation(OpacityProperty, null);
            PeekStaticGrid.Opacity = 1.0;
        }

        double userDelta = Math.Clamp(_state.Settings.CompactWidthOffset, -40, 220);

        // Fixed generous transparent canvas so switching states never shifts screen anchor
        Width = Math.Max(524, 290 + Math.Max(0, userDelta) + 40);
        Height = 486;

        var pos = TaskbarInterop.ComputeWindowPosition(this, Width, Height, _state.Settings.DockPosition);
        _lastTaskbarHeight = pos.TaskbarHeight;
        Left = pos.Left;
        Top = pos.Top;

        bool isTop = IsTopNotchMode;
        if (!isTop && _state.Presentation == IslandPresentationState.PeekIsland)
        {
            _state.CollapseIsland();
            return;
        }
        // 1. Configure Taskbar 2-Line Widget (stays anchored at bottom whenever on Taskbar)
        double tbWidth = _state.Settings.CompactMode switch
        {
            CompactDisplayMode.Minimal => 104,
            CompactDisplayMode.PortfolioSummary => Math.Clamp(146 + userDelta, 114, 380),
            CompactDisplayMode.PinnedAsset => Math.Clamp(160 + userDelta, 120, 380),
            _ => _state.Settings.ListTransitionStyle == ListTransitionStyle.Marquee
                ? Math.Clamp(260 + userDelta, 170, 500)
                : Math.Clamp(160 + userDelta, 120, 380)
        };
        TaskbarWidgetShell.Width = tbWidth;
        TaskbarWidgetShell.Height = Math.Max(38, _lastTaskbarHeight - 4);
        TaskbarWidgetShell.HorizontalAlignment = _state.Settings.DockPosition == TaskbarDockPosition.TaskbarLeft
            ? HorizontalAlignment.Left
            : HorizontalAlignment.Right;

        // 2. Configure Top Peek Dynamic Island (for TopCenter hover)
        double peekWidth = _state.Settings.CompactMode switch
        {
            CompactDisplayMode.Minimal => 140,
            CompactDisplayMode.PortfolioSummary => Math.Clamp(250 + userDelta, 200, 480),
            _ => _state.Settings.ListTransitionStyle == ListTransitionStyle.Marquee
                ? Math.Clamp(340 + userDelta, 240, 500)
                : Math.Clamp(276 + userDelta, 210, 480)
        };
        TopPeekIsland.Width = peekWidth;

        // 3. Configure Expanded / Banner Overlay Shell
        if (_state.Presentation == IslandPresentationState.Expanded)
        {
            OverlayShell.Width = 488;
            OverlayShell.Height = 412;
        }
        else if (_state.Presentation == IslandPresentationState.LiveAlert)
        {
            OverlayShell.Width = 416;
            OverlayShell.Height = 84;
        }
        else if (_state.Presentation == IslandPresentationState.LiveNews)
        {
            OverlayShell.Width = 446;
            OverlayShell.Height = 94;
        }

        if (isTop)
        {
            OverlayShell.VerticalAlignment = VerticalAlignment.Top;
            OverlayShell.HorizontalAlignment = HorizontalAlignment.Center;
            OverlayShell.RenderTransformOrigin = new Point(0.5, 0.0);
            OverlayShell.Margin = new Thickness(0, 0, 0, 12);
            OverlayShell.CornerRadius = new CornerRadius(0, 0, 22, 22);
            OverlayShell.BorderThickness = _state.Presentation == IslandPresentationState.Expanded
                ? new Thickness(1, 0, 1, 1)
                : new Thickness(0);
        }
        else
        {
            OverlayShell.VerticalAlignment = VerticalAlignment.Bottom;
            OverlayShell.HorizontalAlignment = _state.Settings.DockPosition == TaskbarDockPosition.TaskbarLeft
                ? HorizontalAlignment.Left
                : HorizontalAlignment.Right;
            OverlayShell.RenderTransformOrigin = new Point(0.5, 1.0);
            OverlayShell.Margin = new Thickness(8, 10, 8, _lastTaskbarHeight + 6);
            OverlayShell.CornerRadius = new CornerRadius(20);
            OverlayShell.BorderThickness = new Thickness(1);
        }

        OverlayShell.Background = _state.Presentation is IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews
            ? (isTop ? Brushes.Black : new SolidColorBrush(Color.FromRgb(11, 11, 16)))
            : PanelBgBrush;
        OverlayShell.BorderBrush = _state.Presentation is IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews
            ? Brushes.Transparent
            : PanelBorderBrush;

        TaskbarInterop.KeepAboveTaskbar(this);
        RenderCurrentState();
        if (modeOrFlowChanged && !isTop && TaskbarWidgetShell.Visibility == Visibility.Visible)
            AnimateTaskbarWidgetSwap();
    }

    private void RenderCurrentState()
    {
        bool isTop = IsTopNotchMode;
        var pres = _state.Presentation;
        bool stateChanged = pres != _lastPresentedState;
        var previousState = _lastPresentedState;
        _lastPresentedState = pres;

        // Taskbar widget ALWAYS stays visible on Taskbar (even while expanded panel sits above it!) -> zero flicker!
        TaskbarWidgetShell.Visibility = !isTop ? Visibility.Visible : Visibility.Collapsed;

        // Smooth TopCenter Notch Tab & Dynamic Island Peek transitions
        bool showNotch = isTop && pres == IslandPresentationState.Compact;
        bool showPeek = isTop && pres == IslandPresentationState.PeekIsland;
        TransitionTopNotch(showNotch, stateChanged);
        TransitionTopPeek(showPeek, stateChanged);

        // Smooth Expanded Panel / Live Alert / Breaking News Overlay transitions
        bool showOverlay = pres is IslandPresentationState.Expanded or IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews;
        if (showOverlay)
        {
            BannerView.Visibility = pres is IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews ? Visibility.Visible : Visibility.Collapsed;
            ExpandedView.Visibility = pres == IslandPresentationState.Expanded ? Visibility.Visible : Visibility.Collapsed;
        }
        TransitionOverlay(showOverlay, isTop, pres, stateChanged || (showOverlay && OverlayShell.Visibility != Visibility.Visible), previousState);

        if (isTop)
        {
            TopNotchIndicator.Background = _state.PortfolioSummary.IsDailyPositive ? PositiveBrush : NegativeBrush;
            if (pres == IslandPresentationState.PeekIsland)
                RenderTopPeekIsland();
        }
        else
        {
            RenderTaskbarWidget();
        }

        if (pres == IslandPresentationState.LiveAlert)
            RenderAlertBanner();
        else if (pres == IslandPresentationState.LiveNews)
            RenderNewsBanner();
        else if (pres == IslandPresentationState.Expanded)
            RenderExpanded();
    }

    // MARK: - Silky GPU-Accelerated WPF Transitions

    private void TransitionTopNotch(bool show, bool stateChanged)
    {
        if (show)
        {
            bool wasCollapsed = TopNotchTabContainer.Visibility != Visibility.Visible;
            TopNotchTabContainer.Visibility = Visibility.Visible;
            if (stateChanged || wasCollapsed)
            {
                var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
                TopNotchTabContainer.BeginAnimation(OpacityProperty, new DoubleAnimation(0.0, 1.0, TimeSpan.FromMilliseconds(200)) { EasingFunction = ease });
                TopNotchScale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(0.75, 1.0, TimeSpan.FromMilliseconds(220)) { EasingFunction = ease });
                TopNotchTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(-4.0, 0.0, TimeSpan.FromMilliseconds(200)) { EasingFunction = ease });
            }
        }
        else
        {
            TopNotchTabContainer.Visibility = Visibility.Collapsed;
        }
    }

    private void TransitionTopPeek(bool show, bool stateChanged)
    {
        if (show)
        {
            _peekAnimToken++;
            bool wasHiddenOrClosing = TopPeekIsland.Visibility != Visibility.Visible || _isPeekClosing;
            _isPeekClosing = false;
            TopPeekIsland.Visibility = Visibility.Visible;
            if (stateChanged || wasHiddenOrClosing)
            {
                var spring = new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.22 };
                var fadeEase = new CubicEase { EasingMode = EasingMode.EaseOut };
                var dur = TimeSpan.FromMilliseconds(270);
                TopPeekIsland.BeginAnimation(OpacityProperty, new DoubleAnimation(0.0, 1.0, TimeSpan.FromMilliseconds(200)) { EasingFunction = fadeEase });
                TopPeekScale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(0.58, 1.0, dur) { EasingFunction = spring });
                TopPeekScale.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(0.45, 1.0, dur) { EasingFunction = spring });
                TopPeekTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(-10.0, 0.0, dur) { EasingFunction = spring });
            }
        }
        else if (TopPeekIsland.Visibility == Visibility.Visible && !_isPeekClosing)
        {
            if (_state.Presentation == IslandPresentationState.Expanded || !IsTopNotchMode)
            {
                _peekAnimToken++;
                _isPeekClosing = false;
                TopPeekIsland.Visibility = Visibility.Collapsed;
                return;
            }
            _isPeekClosing = true;
            int token = ++_peekAnimToken;
            var ease = new CubicEase { EasingMode = EasingMode.EaseIn };
            var dur = TimeSpan.FromMilliseconds(160);
            var fade = new DoubleAnimation(TopPeekIsland.Opacity, 0.0, dur) { EasingFunction = ease };
            fade.Completed += (_, _) =>
            {
                if (token == _peekAnimToken)
                {
                    _isPeekClosing = false;
                    TopPeekIsland.Visibility = Visibility.Collapsed;
                }
            };
            TopPeekIsland.BeginAnimation(OpacityProperty, fade);
            TopPeekScale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(TopPeekScale.ScaleX, 0.72, dur) { EasingFunction = ease });
            TopPeekScale.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(TopPeekScale.ScaleY, 0.55, dur) { EasingFunction = ease });
            TopPeekTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(TopPeekTranslate.Y, -8.0, dur) { EasingFunction = ease });
        }
    }

    private void TransitionOverlay(bool show, bool isTop, IslandPresentationState pres, bool shouldAnimate, IslandPresentationState previousState)
    {
        if (show)
        {
            _overlayAnimToken++;
            bool wasHiddenOrClosing = OverlayShell.Visibility != Visibility.Visible || _isOverlayClosing;
            _isOverlayClosing = false;
            OverlayShell.Visibility = Visibility.Visible;
            if (shouldAnimate || wasHiddenOrClosing || previousState != pres)
            {
                bool isBanner = pres is IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews;
                double startY = isTop ? -14.0 : 18.0;
                double startScaleX = isBanner ? 0.89 : (isTop ? 0.86 : 0.94);
                double startScaleY = isBanner ? 0.84 : (isTop ? 0.84 : 0.92);
                IEasingFunction moveEase = isBanner
                    ? new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.24 }
                    : new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.12 };
                var fadeEase = new CubicEase { EasingMode = EasingMode.EaseOut };
                var dur = TimeSpan.FromMilliseconds(isBanner ? 290 : 265);

                OverlayShell.BeginAnimation(OpacityProperty, new DoubleAnimation(0.0, 1.0, TimeSpan.FromMilliseconds(200)) { EasingFunction = fadeEase });
                OverlayScale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(startScaleX, 1.0, dur) { EasingFunction = moveEase });
                OverlayScale.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(startScaleY, 1.0, dur) { EasingFunction = moveEase });
                OverlayTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(startY, 0.0, dur) { EasingFunction = moveEase });
            }
        }
        else if (OverlayShell.Visibility == Visibility.Visible && !_isOverlayClosing)
        {
            _isOverlayClosing = true;
            int token = ++_overlayAnimToken;
            var ease = new CubicEase { EasingMode = EasingMode.EaseIn };
            var dur = TimeSpan.FromMilliseconds(165);
            double endY = isTop ? -10.0 : 14.0;

            var fade = new DoubleAnimation(OverlayShell.Opacity, 0.0, dur) { EasingFunction = ease };
            fade.Completed += (_, _) =>
            {
                if (token == _overlayAnimToken)
                {
                    _isOverlayClosing = false;
                    OverlayShell.Visibility = Visibility.Collapsed;
                    BannerView.Visibility = Visibility.Collapsed;
                    ExpandedView.Visibility = Visibility.Collapsed;
                }
            };
            OverlayShell.BeginAnimation(OpacityProperty, fade);
            OverlayScale.BeginAnimation(ScaleTransform.ScaleXProperty, new DoubleAnimation(OverlayScale.ScaleX, 0.94, dur) { EasingFunction = ease });
            OverlayScale.BeginAnimation(ScaleTransform.ScaleYProperty, new DoubleAnimation(OverlayScale.ScaleY, 0.92, dur) { EasingFunction = ease });
            OverlayTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(OverlayTranslate.Y, endY, dur) { EasingFunction = ease });
        }
    }

    private void AnimateTaskbarWidgetSwap()
    {
        var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
        var dur = TimeSpan.FromMilliseconds(230);
        TaskbarWidgetShell.BeginAnimation(OpacityProperty, new DoubleAnimation(0.30, 1.0, dur) { EasingFunction = ease });
        TaskbarWidgetTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(6.0, 0.0, dur) { EasingFunction = ease });
    }

    // MARK: - Unified Screen-Coordinate Cursor Hover Tracking (Zero Flicker!)

    private void TickCursorHover()
    {
        if (!IsVisible || !_state.Settings.IsIslandVisible) return;

        var cursor = TaskbarInterop.GetLogicalCursorPosition(this);
        var now = DateTime.UtcNow;
        bool inside = IsCursorInActiveZone(cursor);

        if (!IsTopNotchMode)
        {
            // Subtle Windows 11 native taskbar hover tint
            bool overTaskbarWidget = GetElementScreenRect(TaskbarWidgetShell, 2).Contains(cursor);
            TaskbarWidgetShell.Background = overTaskbarWidget
                ? new SolidColorBrush(TaskbarInterop.IsWindowsTaskbarLightTheme() ? Color.FromArgb(18, 0, 0, 0) : Color.FromArgb(20, 255, 255, 255))
                : TransparentHitBrush;
        }

        if (inside)
        {
            _hoverExitedAt = null;
            if (!_isCursorInsideActiveZone)
            {
                _isCursorInsideActiveZone = true;
                _hoverEnteredAt = now;
            }

            if (!_suppressHoverUntilExit && _state.Presentation == IslandPresentationState.Compact && _hoverEnteredAt.HasValue)
            {
                double elapsedMs = (now - _hoverEnteredAt.Value).TotalMilliseconds;
                if (IsTopNotchMode)
                {
                    // TopCenter notch tab: hovering opens the compact Dynamic Island PEEK (NOT the full settings panel!)
                    if (elapsedMs >= 110)
                    {
                        _hoverEnteredAt = null;
                        _state.PeekIsland();
                    }
                }
                else if (_state.Settings.HoverToExpand && elapsedMs >= Math.Clamp(_state.Settings.HoverDelayMs, 80, 450))
                {
                    // Taskbar widget: hovering expands panel cleanly above the widget without losing hover!
                    _hoverEnteredAt = null;
                    _state.ExpandIsland();
                }
            }
        }
        else
        {
            _hoverEnteredAt = null;
            _suppressHoverUntilExit = false;
            if (_isCursorInsideActiveZone || _state.Presentation is IslandPresentationState.PeekIsland or IslandPresentationState.Expanded)
            {
                _isCursorInsideActiveZone = false;
                _hoverExitedAt ??= now;

                double awayMs = (now - _hoverExitedAt.Value).TotalMilliseconds;
                double closeDelay = _state.Presentation == IslandPresentationState.Expanded ? 360 : 260;
                if (awayMs >= closeDelay && _state.Presentation is IslandPresentationState.PeekIsland or IslandPresentationState.Expanded)
                {
                    _hoverExitedAt = null;
                    _state.CollapseIsland();
                }
            }
        }
    }

    private bool IsCursorInActiveZone(Point cursor)
    {
        if (IsTopNotchMode)
        {
            if (_state.Presentation == IslandPresentationState.Compact)
                return GetElementScreenRect(TopNotchTabContainer, 8).Contains(cursor);

            if (_state.Presentation == IslandPresentationState.PeekIsland)
            {
                var peekRect = GetElementScreenRect(TopPeekIsland, 10);
                // Guard first frame before WPF finishes layout pass
                if (peekRect.IsEmpty) return true;
                return peekRect.Contains(cursor);
            }

            var topOverlay = GetElementScreenRect(OverlayShell, 12);
            if (topOverlay.IsEmpty) return true;
            return topOverlay.Contains(cursor);
        }

        var tbRect = GetElementScreenRect(TaskbarWidgetShell, 6);
        if (_state.Presentation == IslandPresentationState.Compact)
            return tbRect.Contains(cursor);

        // Union of Taskbar widget + bridge gap + Expanded Overlay card = 100% continuous hover zone!
        var overlayRect = GetElementScreenRect(OverlayShell, 10);
        if (overlayRect.IsEmpty) return true;
        var union = Rect.Union(tbRect, overlayRect);
        return union.Contains(cursor);
    }

    private Rect GetElementScreenRect(FrameworkElement element, double pad)
    {
        if (element.Visibility != Visibility.Visible || element.ActualWidth <= 0 || element.ActualHeight <= 0)
            return Rect.Empty;
        try
        {
            var topLeft = element.TranslatePoint(new Point(0, 0), this);
            return new Rect(
                Left + topLeft.X - pad,
                Top + topLeft.Y - pad,
                element.ActualWidth + pad * 2,
                element.ActualHeight + pad * 2);
        }
        catch
        {
            return Rect.Empty;
        }
    }

    // MARK: - TopCenter Peek Dynamic Island Renderer

    private void RenderTopPeekIsland()
    {
        var mode = _state.Settings.CompactMode;
        var lang = _state.Lang;

        bool useMarquee = mode.UsesListFlow() && _state.Settings.ListTransitionStyle == ListTransitionStyle.Marquee;
        PeekMarqueeCanvas.Visibility = useMarquee ? Visibility.Visible : Visibility.Collapsed;
        PeekStaticGrid.Visibility = useMarquee ? Visibility.Collapsed : Visibility.Visible;

        if (useMarquee)
        {
            RebuildPeekMarqueeIfNeeded();
            return;
        }

        PeekBadge.Visibility = Visibility.Collapsed;
        PeekPriceText.Visibility = Visibility.Visible;
        PeekPctBorder.Visibility = Visibility.Visible;

        if (mode == CompactDisplayMode.Minimal)
        {
            var s = _state.PortfolioSummary;
            var col = s.IsDailyPositive ? PositiveBrush : NegativeBrush;
            PeekDot.Fill = col;
            PeekLeftText.Text = "InvestIsland";
            PeekPriceText.Text = "";
            PeekPctText.Text = MarketFormatting.FormatPercent(s.DailyPnLPercent, true, lang);
            PeekPctText.Foreground = col;
            PeekPctBorder.Background = new SolidColorBrush(Color.FromArgb(36, col.Color.R, col.Color.G, col.Color.B));
            return;
        }

        if (mode == CompactDisplayMode.PortfolioSummary)
        {
            var s = _state.PortfolioSummary;
            var col = s.IsDailyPositive ? PositiveBrush : NegativeBrush;
            PeekDot.Fill = col;
            PeekLeftText.Text = _state.Settings.PrivacyMode
                ? MarketFormatting.MaskedCurrency(s.BaseCurrency)
                : MarketFormatting.FormatPrice(s.TotalValue, s.BaseCurrency, compact: true, lang: lang);
            PeekPriceText.Text = "";
            PeekPctText.Text = (s.IsDailyPositive ? "▲ " : "▼ ") + MarketFormatting.FormatPercent(s.DailyPnLPercent, true, lang);
            PeekPctText.Foreground = col;
            PeekPctBorder.Background = new SolidColorBrush(Color.FromArgb(36, col.Color.R, col.Color.G, col.Color.B));
            return;
        }

        var item = ResolveCompactAssetItem(mode);
        if (mode.UsesListFlow() && _state.Settings.ListTransitionStyle == ListTransitionStyle.TopMover)
        {
            PeekBadge.Text = "⚡";
            PeekBadge.Visibility = Visibility.Visible;
        }

        ApplyFadeIfNeeded(PeekStaticGrid, mode, item?.Symbol ?? "");
        PeekLeftText.Text = item?.DisplaySymbol ?? "InvestIsland";

        if (item is not null && _state.Quotes.TryGetValue(item.Symbol, out var q))
        {
            var col = q.IsPositive ? PositiveBrush : NegativeBrush;
            PeekDot.Fill = col;
            PeekPriceText.Text = MarketFormatting.FormatPrice(q.Price, q.Currency, compact: true, lang: lang);
            PeekPctText.Text = MarketFormatting.FormatPercent(q.ChangePercent, true, lang);
            PeekPctText.Foreground = col;
            PeekPctBorder.Background = new SolidColorBrush(Color.FromArgb(36, col.Color.R, col.Color.G, col.Color.B));
        }
        else
        {
            PeekDot.Fill = Brushes.Gray;
            PeekPriceText.Text = _state.T("Yükleniyor...", "Loading...");
            PeekPctBorder.Visibility = Visibility.Collapsed;
        }
    }

    // MARK: - Transparent 2-Line Windows Taskbar Widget Renderer

    private void RenderTaskbarWidget()
    {
        var mode = _state.Settings.CompactMode;
        var lang = _state.Lang;
        bool isLightTaskbar = TaskbarInterop.IsWindowsTaskbarLightTheme();

        var primaryBrush = isLightTaskbar ? new SolidColorBrush(Color.FromRgb(24, 24, 28)) : Brushes.White;
        var secondaryBrush = isLightTaskbar ? new SolidColorBrush(Color.FromRgb(92, 92, 100)) : new SolidColorBrush(Color.FromRgb(200, 200, 210));
        var posColor = isLightTaskbar ? PositiveLightBrush : PositiveBrush;
        var negColor = isLightTaskbar ? NegativeLightBrush : NegativeBrush;

        bool useMarquee = mode.UsesListFlow() && _state.Settings.ListTransitionStyle == ListTransitionStyle.Marquee;
        TaskbarMarqueeCanvas.Visibility = useMarquee ? Visibility.Visible : Visibility.Collapsed;
        TaskbarStaticStack.Visibility = useMarquee ? Visibility.Collapsed : Visibility.Visible;

        if (useMarquee)
        {
            RebuildTaskbarMarqueeIfNeeded(isLightTaskbar);
            return;
        }

        TaskbarBadgeText.Visibility = Visibility.Collapsed;
        TaskbarTopPrimaryText.Foreground = primaryBrush;
        TaskbarTopPriceText.Foreground = secondaryBrush;

        if (mode == CompactDisplayMode.Minimal)
        {
            var s = _state.PortfolioSummary;
            var col = s.IsDailyPositive ? posColor : negColor;
            TaskbarTopPrimaryText.Text = "InvestIsland";
            TaskbarTopPriceText.Text = "";
            TaskbarStatusDot.Fill = col;
            TaskbarBottomChangeText.Text = MarketFormatting.FormatPercent(s.DailyPnLPercent, true, lang);
            TaskbarBottomChangeText.Foreground = col;
            return;
        }

        if (mode == CompactDisplayMode.PortfolioSummary)
        {
            var s = _state.PortfolioSummary;
            var col = s.IsDailyPositive ? posColor : negColor;
            TaskbarTopPrimaryText.Text = _state.Settings.PrivacyMode
                ? MarketFormatting.MaskedCurrency(s.BaseCurrency)
                : MarketFormatting.FormatPrice(s.TotalValue, s.BaseCurrency, compact: true, lang: lang);
            TaskbarTopPriceText.Text = "";
            TaskbarStatusDot.Fill = col;
            TaskbarBottomChangeText.Text = (s.IsDailyPositive ? "▲ " : "▼ ") + MarketFormatting.FormatPercent(s.DailyPnLPercent, true, lang);
            TaskbarBottomChangeText.Foreground = col;
            return;
        }

        var item = ResolveCompactAssetItem(mode);
        if (mode.UsesListFlow() && _state.Settings.ListTransitionStyle == ListTransitionStyle.TopMover)
        {
            TaskbarBadgeText.Text = "⚡";
            TaskbarBadgeText.Visibility = Visibility.Visible;
        }

        ApplyFadeIfNeeded(TaskbarStaticStack, mode, item?.Symbol ?? "");
        TaskbarTopPrimaryText.Text = item?.DisplaySymbol ?? "InvestIsland";

        if (item is not null && _state.Quotes.TryGetValue(item.Symbol, out var quote))
        {
            var col = quote.IsPositive ? posColor : negColor;
            TaskbarTopPriceText.Text = MarketFormatting.FormatPrice(quote.Price, quote.Currency, compact: true, lang: lang);
            TaskbarStatusDot.Fill = col;
            TaskbarBottomChangeText.Text = (quote.IsPositive ? "▲ " : "▼ ") + MarketFormatting.FormatPercent(quote.ChangePercent, true, lang);
            TaskbarBottomChangeText.Foreground = col;
        }
        else
        {
            TaskbarTopPriceText.Text = "";
            TaskbarStatusDot.Fill = Brushes.Gray;
            TaskbarBottomChangeText.Text = _state.T("Yükleniyor...", "Loading...");
            TaskbarBottomChangeText.Foreground = secondaryBrush;
        }
    }

    private WatchlistItem? ResolveCompactAssetItem(CompactDisplayMode mode) => mode switch
    {
        CompactDisplayMode.PinnedAsset => _state.PinnedItem,
        _ => _state.Settings.ListTransitionStyle == ListTransitionStyle.TopMover
            ? _state.CurrentTopMover?.Item ?? _state.ActiveListItems.FirstOrDefault()
            : _state.CurrentRotatingItem
    };

    private void ApplyFadeIfNeeded(UIElement target, CompactDisplayMode mode, string symbolKey)
    {
        if (mode.UsesListFlow() && _state.Settings.ListTransitionStyle == ListTransitionStyle.Fade)
        {
            if (symbolKey != _lastFadeSymbol)
            {
                _lastFadeSymbol = symbolKey;
                var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
                var dur = TimeSpan.FromMilliseconds(320);
                target.BeginAnimation(OpacityProperty, new DoubleAnimation(0.18, 1.0, dur) { EasingFunction = ease });
                if (ReferenceEquals(target, TaskbarStaticStack))
                {
                    TaskbarStaticTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(7.0, 0.0, dur) { EasingFunction = ease });
                }
            }
        }
        else
        {
            target.BeginAnimation(OpacityProperty, null);
            target.Opacity = 1.0;
            if (ReferenceEquals(target, TaskbarStaticStack))
            {
                TaskbarStaticTranslate.BeginAnimation(TranslateTransform.YProperty, null);
                TaskbarStaticTranslate.Y = 0;
            }
        }
    }

    // MARK: - Marquee Builders (Taskbar 2-Line + Top Peek Single-Line)

    private void RebuildTaskbarMarqueeIfNeeded(bool isLightTaskbar)
    {
        var items = _state.ActiveListItems;
        var lang = _state.Lang;
        var sig = $"{isLightTaskbar}|" + string.Join("|", items.Select(i =>
        {
            _state.Quotes.TryGetValue(i.Symbol, out var q);
            return $"{i.Symbol}:{q?.Price:0.##}:{q?.ChangePercent:0.##}:{lang}";
        }));
        if (sig == _lastMarqueeSignature && _marqueeStripWidth > 0) return;
        _lastMarqueeSignature = sig;

        PopulateTaskbarMarqueeStrip(TaskbarMarqueeStrip1, items, lang, isLightTaskbar);
        PopulateTaskbarMarqueeStrip(TaskbarMarqueeStrip2, items, lang, isLightTaskbar);
        TaskbarMarqueeStrip1.Measure(new Size(double.PositiveInfinity, 40));
        _marqueeStripWidth = Math.Max(120, TaskbarMarqueeStrip1.DesiredSize.Width + 24);
    }

    private void PopulateTaskbarMarqueeStrip(StackPanel panel, IReadOnlyList<WatchlistItem> items, ResolvedLanguage lang, bool isLightTaskbar)
    {
        panel.Children.Clear();
        var primaryBrush = isLightTaskbar ? new SolidColorBrush(Color.FromRgb(24, 24, 28)) : Brushes.White;
        var secondaryBrush = isLightTaskbar ? new SolidColorBrush(Color.FromRgb(92, 92, 100)) : new SolidColorBrush(Color.FromRgb(198, 198, 208));
        var posColor = isLightTaskbar ? PositiveLightBrush : PositiveBrush;
        var negColor = isLightTaskbar ? NegativeLightBrush : NegativeBrush;

        foreach (var item in items)
        {
            _state.Quotes.TryGetValue(item.Symbol, out var quote);
            bool isPos = quote?.IsPositive ?? true;
            var color = isPos ? posColor : negColor;

            var cell = new StackPanel { Orientation = Orientation.Vertical, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 22, 0) };
            var topLine = new StackPanel { Orientation = Orientation.Horizontal };
            topLine.Children.Add(new TextBlock { Text = item.DisplaySymbol, Foreground = primaryBrush, FontWeight = FontWeights.SemiBold, FontSize = 11.5 });
            if (quote is not null)
                topLine.Children.Add(new TextBlock { Text = MarketFormatting.FormatPrice(quote.Price, quote.Currency, true, lang), Foreground = secondaryBrush, FontSize = 10.5, Margin = new Thickness(5, 0.5, 0, 0) });
            cell.Children.Add(topLine);

            var bottomLine = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 1, 0, 0) };
            bottomLine.Children.Add(new Ellipse { Width = 5, Height = 5, Fill = color, Margin = new Thickness(0, 0, 4, 0), VerticalAlignment = VerticalAlignment.Center });
            bottomLine.Children.Add(new TextBlock { Text = quote is not null ? (isPos ? "▲ " : "▼ ") + MarketFormatting.FormatPercent(quote.ChangePercent, true, lang) : "—", Foreground = color, FontWeight = FontWeights.Bold, FontSize = 10 });
            cell.Children.Add(bottomLine);
            panel.Children.Add(cell);
        }
    }

    private void RebuildPeekMarqueeIfNeeded()
    {
        var items = _state.ActiveListItems;
        var lang = _state.Lang;
        var sig = string.Join("|", items.Select(i =>
        {
            _state.Quotes.TryGetValue(i.Symbol, out var q);
            return $"{i.Symbol}:{q?.Price:0.##}:{q?.ChangePercent:0.##}:{lang}";
        }));
        if (sig == _lastPeekMarqueeSignature && _peekMarqueeStripWidth > 0) return;
        _lastPeekMarqueeSignature = sig;

        PopulatePeekMarqueeStrip(PeekMarqueeStrip1, items, lang);
        PopulatePeekMarqueeStrip(PeekMarqueeStrip2, items, lang);
        PeekMarqueeStrip1.Measure(new Size(double.PositiveInfinity, 36));
        _peekMarqueeStripWidth = Math.Max(120, PeekMarqueeStrip1.DesiredSize.Width + 24);
    }

    private void PopulatePeekMarqueeStrip(StackPanel panel, IReadOnlyList<WatchlistItem> items, ResolvedLanguage lang)
    {
        panel.Children.Clear();
        foreach (var item in items)
        {
            _state.Quotes.TryGetValue(item.Symbol, out var quote);
            var col = (quote?.IsPositive ?? true) ? PositiveBrush : NegativeBrush;
            var row = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 18, 0) };
            row.Children.Add(new Ellipse { Width = 5.5, Height = 5.5, Fill = col, Margin = new Thickness(0, 0, 5, 0), VerticalAlignment = VerticalAlignment.Center });
            row.Children.Add(new TextBlock { Text = item.DisplaySymbol, Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 11, Margin = new Thickness(0, 0, 5, 0), VerticalAlignment = VerticalAlignment.Center });
            if (quote is not null)
            {
                row.Children.Add(new TextBlock { Text = MarketFormatting.FormatPrice(quote.Price, quote.Currency, true, lang), Foreground = new SolidColorBrush(Color.FromRgb(220, 220, 228)), FontWeight = FontWeights.SemiBold, FontSize = 10.5, Margin = new Thickness(0, 0, 5, 0), VerticalAlignment = VerticalAlignment.Center });
                row.Children.Add(new TextBlock { Text = MarketFormatting.FormatPercent(quote.ChangePercent, true, lang), Foreground = col, FontWeight = FontWeights.Bold, FontSize = 10, VerticalAlignment = VerticalAlignment.Center });
            }
            panel.Children.Add(row);
        }
    }

    private void TickMarquee()
    {
        double speedPxPerFrame = Math.Max(16.0, _state.Settings.MarqueeSpeed) * 0.016;
        if (TaskbarMarqueeCanvas.Visibility == Visibility.Visible && _marqueeStripWidth > 10)
        {
            _marqueeOffset = (_marqueeOffset + speedPxPerFrame) % _marqueeStripWidth;
            Canvas.SetLeft(TaskbarMarqueeStrip1, -_marqueeOffset);
            Canvas.SetLeft(TaskbarMarqueeStrip2, _marqueeStripWidth - _marqueeOffset);
        }
        if (PeekMarqueeCanvas.Visibility == Visibility.Visible && _peekMarqueeStripWidth > 10)
        {
            _peekMarqueeOffset = (_peekMarqueeOffset + speedPxPerFrame) % _peekMarqueeStripWidth;
            Canvas.SetLeft(PeekMarqueeStrip1, -_peekMarqueeOffset);
            Canvas.SetLeft(PeekMarqueeStrip2, _peekMarqueeStripWidth - _peekMarqueeOffset);
        }
    }

    // MARK: - Banners

    private void RenderAlertBanner()
    {
        var alert = _state.ActiveAlert;
        if (alert is null) return;
        var color = alert.IsPositive ? PositiveBrush : NegativeBrush;
        BannerIconCircle.Background = new SolidColorBrush(Color.FromArgb(40, color.Color.R, color.Color.G, color.Color.B));
        BannerIconText.Text = alert.IsPositive ? "▲" : "▼";
        BannerIconText.Foreground = color;
        BannerTagBorder.Background = color;
        BannerTagText.Text = _state.T("ALARM", "ALERT");
        BannerTagText.Foreground = Brushes.Black;
        BannerSubtitleText.Text = alert.Title;
        BannerBodyText.Text = alert.Message;
        BannerRightValue.Text = MarketFormatting.FormatPrice(alert.Price, alert.Currency, false, _state.Lang);
        BannerDismissBtn.Content = _state.T("Kapat", "Dismiss");
    }

    private void RenderNewsBanner()
    {
        var news = _state.ActiveNews;
        if (news is null) return;
        BannerIconCircle.Background = new SolidColorBrush(Color.FromArgb(44, 82, 158, 255));
        BannerIconText.Text = "N";
        BannerIconText.Foreground = AccentBrush;
        BannerTagBorder.Background = GoldBrush;
        BannerTagText.Text = _state.T("ÖNEMLİ HABER", "BREAKING NEWS");
        BannerTagText.Foreground = Brushes.Black;
        BannerSubtitleText.Text = string.IsNullOrWhiteSpace(news.RelatedSymbol) ? news.Publisher : $"{news.Publisher} · {news.RelatedSymbol}";
        BannerBodyText.Text = news.Title;
        BannerRightValue.Text = "↗";
        BannerDismissBtn.Content = _state.T("Kapat", "Dismiss");
    }

    // MARK: - Expanded Panel (Dark & Light Theme Aware!)

    private void RenderExpanded()
    {
        var lang = _state.Lang;
        bool light = IsLightPanel;

        OverlayShell.Background = PanelBgBrush;
        OverlayShell.BorderBrush = PanelBorderBrush;
        TabBarContainer.Background = light ? new SolidColorBrush(Color.FromRgb(234, 234, 240)) : new SolidColorBrush(Color.FromRgb(22, 22, 28));
        ContentDivider.BorderBrush = light ? new SolidColorBrush(Color.FromRgb(226, 226, 232)) : new SolidColorBrush(Color.FromRgb(28, 28, 36));

        var iconBg = light ? new SolidColorBrush(Color.FromRgb(234, 234, 240)) : new SolidColorBrush(Color.FromRgb(26, 26, 34));
        var iconFg = light ? new SolidColorBrush(Color.FromRgb(42, 42, 48)) : new SolidColorBrush(Color.FromRgb(212, 212, 220));
        ThemeToggleBtn.Content = light ? "🌙" : "☀";
        ThemeToggleBtn.ToolTip = light ? _state.T("Karanlık Mod", "Dark Mode") : _state.T("Aydınlık Mod", "Light Mode");
        foreach (var b in new[] { ThemeToggleBtn, PrivacyBtn, RefreshBtn, SettingsBtn })
        {
            b.Background = iconBg;
            b.Foreground = iconFg;
        }

        TabButtonsPanel.Children.Clear();
        var tabs = new (IslandTab Tab, string Label)[]
        {
            (IslandTab.Portfolio, _state.T("Portföy", "Portfolio")),
            (IslandTab.Watchlist, _state.T("Takip", "Watchlist")),
            (IslandTab.News, _state.T("Haberler", "News")),
            (IslandTab.Alerts, _state.T("Alarmlar", "Alerts"))
        };
        foreach (var (tab, label) in tabs)
        {
            bool active = _state.DetailSymbol is null && _state.SelectedTab == tab;
            var btn = new Button
            {
                Content = label,
                Background = active ? (light ? new SolidColorBrush(Color.FromRgb(29, 29, 31)) : Brushes.White) : Brushes.Transparent,
                Foreground = active ? (light ? Brushes.White : Brushes.Black) : PanelSubtleText,
                FontWeight = FontWeights.SemiBold,
                FontSize = 10.5,
                Padding = new Thickness(10, 4, 10, 4),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            btn.Click += (_, _) =>
            {
                _state.DetailSymbol = null;
                _state.SelectedTab = tab;
                _state.NotifyStateChanged();
            };
            TabButtonsPanel.Children.Add(btn);
        }

        QuickModePanel.Children.Clear();
        var quickModes = new (CompactDisplayMode Mode, string Label)[]
        {
            (CompactDisplayMode.PortfolioSummary, _state.T("Portföy", "Portfolio")),
            (CompactDisplayMode.Watchlist, _state.T("Takip", "Watchlist")),
            (CompactDisplayMode.PopularMarkets, _state.T("Popüler", "Popular")),
            (CompactDisplayMode.PinnedAsset, _state.T("Sabit", "Pinned"))
        };
        foreach (var (m, label) in quickModes)
        {
            bool sel = _state.Settings.CompactMode == m;
            var chip = new Button
            {
                Content = label,
                Background = sel ? AccentBrush : iconBg,
                Foreground = sel ? Brushes.White : PanelSubtleText,
                FontSize = 9.5,
                FontWeight = FontWeights.Bold,
                Padding = new Thickness(8, 2.5, 8, 2.5),
                Margin = new Thickness(0, 0, 5, 0),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            chip.Click += (_, _) =>
            {
                _state.Settings.CompactMode = m;
                _state.SaveSettings(relayout: true, refreshData: m == CompactDisplayMode.PopularMarkets);
            };
            QuickModePanel.Children.Add(chip);
        }

        QuickFlowPanel.Children.Clear();
        if (_state.Settings.CompactMode.UsesListFlow())
        {
            var flows = new (ListTransitionStyle Style, string Glyph)[]
            {
                (ListTransitionStyle.Fade, "✦"),
                (ListTransitionStyle.Marquee, "⇄"),
                (ListTransitionStyle.TopMover, "⚡")
            };
            foreach (var (st, glyph) in flows)
            {
                bool sel = _state.Settings.ListTransitionStyle == st;
                var b = new Button
                {
                    Content = glyph,
                    ToolTip = st.Title(lang),
                    Background = sel ? GoldBrush : iconBg,
                    Foreground = sel ? Brushes.Black : PanelSubtleText,
                    FontSize = 10,
                    FontWeight = FontWeights.Bold,
                    Width = 24,
                    Height = 20,
                    Margin = new Thickness(3, 0, 0, 0),
                    BorderThickness = new Thickness(0),
                    Cursor = Cursors.Hand
                };
                b.Click += (_, _) =>
                {
                    _state.Settings.ListTransitionStyle = st;
                    _state.SaveSettings(relayout: true);
                };
                QuickFlowPanel.Children.Add(b);
            }
        }

        bool tabOrDetailChanged = _lastRenderedTab != _state.SelectedTab || _lastRenderedDetail != _state.DetailSymbol;
        _lastRenderedTab = _state.SelectedTab;
        _lastRenderedDetail = _state.DetailSymbol;

        ExpandedContentPanel.Children.Clear();
        if (!string.IsNullOrEmpty(_state.DetailSymbol))
            BuildAssetDetail(_state.DetailSymbol);
        else if (_state.SelectedTab == IslandTab.Portfolio)
            BuildPortfolioTab();
        else if (_state.SelectedTab == IslandTab.Watchlist)
            BuildWatchlistTab();
        else if (_state.SelectedTab == IslandTab.News)
            BuildNewsTab();
        else
            BuildAlertsTab();

        if (tabOrDetailChanged)
        {
            var ease = new CubicEase { EasingMode = EasingMode.EaseOut };
            var dur = TimeSpan.FromMilliseconds(190);
            ExpandedContentPanel.BeginAnimation(OpacityProperty, new DoubleAnimation(0.35, 1.0, dur) { EasingFunction = ease });
            ExpandedContentTranslate.BeginAnimation(TranslateTransform.YProperty, new DoubleAnimation(7.0, 0.0, dur) { EasingFunction = ease });
        }

        FooterFxText.Foreground = PanelSubtleText;
        FooterUpdatedText.Foreground = PanelSubtleText;
        FooterFxText.Text = _state.Quotes.TryGetValue(PopularSymbols.UsdTrySymbol, out var usd)
            ? $"USD/TRY {MarketFormatting.FormatPrice(usd.Price, AssetCurrency.TRY, false, lang)}"
            : "USD/TRY —";

        if (_state.IsUsingDelayedData)
        {
            FooterProviderBtn.Content = _state.T("⏱ ~15dk Gecikmeli · API Ekle", "⏱ ~15m Delayed · Add API");
            FooterProviderBtn.Foreground = light ? new SolidColorBrush(Color.FromRgb(166, 112, 0)) : GoldBrush;
            FooterProviderBtn.Background = new SolidColorBrush(Color.FromArgb(34, 245, 194, 61));
        }
        else
        {
            FooterProviderBtn.Content = $"● {_state.Settings.DataProvider.ShortBadge(lang)}";
            FooterProviderBtn.Foreground = PanelPosBrush;
            FooterProviderBtn.Background = new SolidColorBrush(Color.FromArgb(30, 46, 214, 122));
        }

        FooterUpdatedText.Text = _state.LastUpdated.HasValue
            ? $"{_state.T("Güncel", "Updated")}: {_state.LastUpdated.Value:HH:mm}"
            : "";
    }

    private void BuildPortfolioTab()
    {
        var summary = _state.PortfolioSummary;
        var lang = _state.Lang;
        bool privacy = _state.Settings.PrivacyMode;

        var hero = new Border
        {
            Background = PanelCardBg,
            BorderBrush = PanelBorderBrush,
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(12),
            Padding = new Thickness(12),
            Margin = new Thickness(0, 0, 0, 10)
        };
        var heroStack = new StackPanel();

        var topRow = new Grid();
        topRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        topRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var valStack = new StackPanel();
        valStack.Children.Add(new TextBlock { Text = _state.T("TOPLAM PORTFÖY", "TOTAL PORTFOLIO"), Foreground = PanelSubtleText, FontSize = 9.5, FontWeight = FontWeights.Bold });
        valStack.Children.Add(new TextBlock
        {
            Text = privacy ? MarketFormatting.MaskedCurrency(summary.BaseCurrency) : MarketFormatting.FormatPrice(summary.TotalValue, summary.BaseCurrency, false, lang),
            Foreground = PanelPrimaryText,
            FontSize = 23,
            FontWeight = FontWeights.Bold,
            Margin = new Thickness(0, 2, 0, 6)
        });
        Grid.SetColumn(valStack, 0);
        topRow.Children.Add(valStack);

        var curBtn = new Button
        {
            Content = _state.Settings.BaseCurrency == AssetCurrency.TRY ? "₺ TRY" : "$ USD",
            Background = IsLightPanel ? new SolidColorBrush(Color.FromRgb(226, 226, 232)) : new SolidColorBrush(Color.FromArgb(30, 255, 255, 255)),
            Foreground = PanelPrimaryText,
            FontWeight = FontWeights.Bold,
            FontSize = 10.5,
            Padding = new Thickness(10, 4, 10, 4),
            BorderThickness = new Thickness(0),
            VerticalAlignment = VerticalAlignment.Top,
            Cursor = Cursors.Hand
        };
        curBtn.Click += (_, _) =>
        {
            _state.Settings.BaseCurrency = _state.Settings.BaseCurrency == AssetCurrency.TRY ? AssetCurrency.USD : AssetCurrency.TRY;
            _state.SaveSettings();
        };
        Grid.SetColumn(curBtn, 1);
        topRow.Children.Add(curBtn);
        heroStack.Children.Add(topRow);

        var pnlGrid = new Grid { Margin = new Thickness(0, 2, 0, 0) };
        pnlGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        pnlGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        pnlGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var dailyChip = MakePnlBadge(_state.T("Günlük", "Daily"), privacy ? "•••" : MarketFormatting.FormatSignedPrice(summary.DailyPnL, summary.BaseCurrency, true, lang), MarketFormatting.FormatPercent(summary.DailyPnLPercent, true, lang), summary.IsDailyPositive);
        var totalChip = MakePnlBadge(_state.T("Toplam K/Z", "Total P&L"), privacy ? "•••" : MarketFormatting.FormatSignedPrice(summary.TotalPnL, summary.BaseCurrency, true, lang), MarketFormatting.FormatPercent(summary.TotalPnLPercent, true, lang), summary.IsTotalPositive);
        Grid.SetColumn(dailyChip, 0);
        Grid.SetColumn(totalChip, 2);
        pnlGrid.Children.Add(dailyChip);
        pnlGrid.Children.Add(totalChip);
        heroStack.Children.Add(pnlGrid);

        hero.Child = heroStack;
        ExpandedContentPanel.Children.Add(hero);

        if (summary.Positions.Count == 0)
        {
            var empty = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 28, 0, 12) };
            empty.Children.Add(new TextBlock { Text = _state.T("Portföyünde henüz pozisyon yok", "No positions in your portfolio yet"), Foreground = PanelSubtleText, FontSize = 12, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 0, 0, 10) });
            var addBtn = new Button
            {
                Content = _state.T("Pozisyon Ekle", "Add Position"),
                Background = AccentBrush,
                Foreground = Brushes.White,
                FontWeight = FontWeights.SemiBold,
                Padding = new Thickness(14, 6, 14, 6),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            addBtn.Click += (_, _) => { _state.CollapseIsland(); _state.RequestOpenManagement(0); };
            empty.Children.Add(addBtn);
            ExpandedContentPanel.Children.Add(empty);
            return;
        }

        foreach (var pos in summary.Positions)
        {
            _state.Quotes.TryGetValue(pos.Position.Symbol, out var q);
            ExpandedContentPanel.Children.Add(MakeAssetRow(
                symbol: pos.Position.Symbol,
                displaySymbol: pos.Position.DisplaySymbol,
                subtitle: $"{MarketFormatting.FormatQuantity(pos.Position.Quantity, lang)} · {MarketFormatting.FormatPrice(pos.CurrentPrice, pos.Position.Currency, false, lang)}",
                categoryHex: pos.Position.Category.ColorHex(),
                sparkline: q?.Sparkline ?? new List<double>(),
                rightPrimary: privacy ? MarketFormatting.MaskedCurrency(summary.BaseCurrency) : MarketFormatting.FormatPrice(pos.CurrentValueBase, summary.BaseCurrency, true, lang),
                rightPercent: pos.DailyPnLPercent,
                showPin: false
            ));
        }
    }

    private void BuildWatchlistTab()
    {
        var lang = _state.Lang;
        var filterRow = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 8) };

        void AddFilter(string text, MarketCategory? cat)
        {
            bool sel = _state.SelectedCategoryFilter == cat;
            var b = new Button
            {
                Content = text,
                Background = sel ? (IsLightPanel ? new SolidColorBrush(Color.FromRgb(29, 29, 31)) : Brushes.White) : PanelCardBg,
                Foreground = sel ? (IsLightPanel ? Brushes.White : Brushes.Black) : PanelSubtleText,
                FontSize = 10,
                FontWeight = FontWeights.SemiBold,
                Padding = new Thickness(9, 3, 9, 3),
                Margin = new Thickness(0, 0, 5, 0),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            b.Click += (_, _) => { _state.SelectedCategoryFilter = cat; _state.NotifyStateChanged(); };
            filterRow.Children.Add(b);
        }

        AddFilter(_state.T("Tümü", "All"), null);
        foreach (var cat in Enum.GetValues<MarketCategory>())
            AddFilter(cat.ShortTitle(lang), cat);

        var plusBtn = new Button { Content = "+", Background = AccentBrush, Foreground = Brushes.White, FontWeight = FontWeights.Bold, Width = 24, Height = 22, Margin = new Thickness(6, 0, 0, 0), BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
        plusBtn.Click += (_, _) => { _state.CollapseIsland(); _state.RequestOpenManagement(1); };
        filterRow.Children.Add(plusBtn);
        ExpandedContentPanel.Children.Add(filterRow);

        var list = _state.SelectedCategoryFilter.HasValue
            ? _state.Watchlist.Where(w => w.Category == _state.SelectedCategoryFilter.Value).ToList()
            : _state.Watchlist;

        foreach (var item in list)
        {
            _state.Quotes.TryGetValue(item.Symbol, out var q);
            ExpandedContentPanel.Children.Add(MakeAssetRow(
                symbol: item.Symbol,
                displaySymbol: item.DisplaySymbol,
                subtitle: item.Name,
                categoryHex: item.Category.ColorHex(),
                sparkline: q?.Sparkline ?? new List<double>(),
                rightPrimary: q is not null ? MarketFormatting.FormatPrice(q.Price, q.Currency, false, lang) : "—",
                rightPercent: q?.ChangePercent ?? 0,
                showPin: true
            ));
        }
    }

    private void BuildNewsTab()
    {
        var head = new Grid { Margin = new Thickness(0, 0, 0, 8) };
        head.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        head.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var info = new StackPanel();
        info.Children.Add(new TextBlock { Text = _state.T("Önemli Piyasa Haberleri", "Market News"), Foreground = PanelPrimaryText, FontWeight = FontWeights.Bold, FontSize = 12 });
        info.Children.Add(new TextBlock { Text = string.Join(", ", _state.Settings.EnabledNewsSources.Select(s => s.Title())), Foreground = PanelSubtleText, FontSize = 9.5 });
        Grid.SetColumn(info, 0);
        head.Children.Add(info);

        var refBtn = new Button { Content = "↻", Background = PanelCardBg, Foreground = PanelPrimaryText, Width = 26, Height = 24, BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
        refBtn.Click += async (_, _) => await _state.RefreshNewsAsync(false);
        Grid.SetColumn(refBtn, 1);
        head.Children.Add(refBtn);
        ExpandedContentPanel.Children.Add(head);

        if (_state.NewsItems.Count == 0)
        {
            ExpandedContentPanel.Children.Add(new TextBlock { Text = _state.T("Haber akışı yükleniyor...", "Loading market news..."), Foreground = PanelSubtleText, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 28, 0, 0) });
            return;
        }

        foreach (var item in _state.NewsItems.Take(12))
        {
            var card = new Border { Background = PanelCardBg, CornerRadius = new CornerRadius(9), Padding = new Thickness(10, 8, 10, 8), Margin = new Thickness(0, 0, 0, 6), Cursor = Cursors.Hand };
            card.MouseLeftButtonUp += (_, _) => _state.OpenUrl(item.Link);

            var st = new StackPanel();
            var meta = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 3) };
            if (item.IsPersonalizedMatch)
            {
                var personalBadge = new Border { Background = AccentBrush, CornerRadius = new CornerRadius(5), Padding = new Thickness(5, 1, 5, 1), Margin = new Thickness(0, 0, 5, 0) };
                personalBadge.Child = new TextBlock { Text = _state.T("★ SANA ÖZEL", "★ FOR YOU"), Foreground = Brushes.White, FontSize = 8.5, FontWeight = FontWeights.Bold };
                meta.Children.Add(personalBadge);
            }
            if (item.IsImportant)
            {
                var badge = new Border { Background = GoldBrush, CornerRadius = new CornerRadius(5), Padding = new Thickness(5, 1, 5, 1), Margin = new Thickness(0, 0, 6, 0) };
                badge.Child = new TextBlock { Text = _state.T("ÖNEMLİ", "BREAKING"), Foreground = Brushes.Black, FontSize = 8.5, FontWeight = FontWeights.Bold };
                meta.Children.Add(badge);
            }
            meta.Children.Add(new TextBlock { Text = $"{item.Publisher} · {item.PublishedAt.ToLocalTime():HH:mm}", Foreground = PanelSubtleText, FontSize = 9.5 });
            st.Children.Add(meta);
            st.Children.Add(new TextBlock { Text = item.Title, Foreground = PanelPrimaryText, FontSize = 11, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap });
            card.Child = st;
            ExpandedContentPanel.Children.Add(card);
        }
    }

    private void BuildAlertsTab()
    {
        var head = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        head.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        head.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var left = new StackPanel();
        left.Children.Add(new TextBlock { Text = _state.T("Fiyat & Hareket Alarmları", "Price & Move Alerts"), Foreground = PanelPrimaryText, FontWeight = FontWeights.Bold, FontSize = 12 });
        left.Children.Add(new TextBlock
        {
            Text = _state.Settings.AutoMoveAlertPercent > 0
                ? $"{_state.T("Otomatik sert hareket eşiği", "Auto sharp-move threshold")}: ±{_state.Settings.AutoMoveAlertPercent:0.0}%"
                : _state.T("Otomatik sert hareket kapalı", "Auto sharp-move alerts off"),
            Foreground = PanelSubtleText,
            FontSize = 9.5
        });
        Grid.SetColumn(left, 0);
        head.Children.Add(left);

        var newBtn = new Button { Content = $"+ {_state.T("Yeni", "New")}", Background = AccentBrush, Foreground = Brushes.White, FontWeight = FontWeights.SemiBold, FontSize = 10.5, Padding = new Thickness(10, 4, 10, 4), BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
        newBtn.Click += (_, _) => { _state.CollapseIsland(); _state.RequestOpenManagement(2); };
        Grid.SetColumn(newBtn, 1);
        head.Children.Add(newBtn);
        ExpandedContentPanel.Children.Add(head);

        if (_state.Alerts.Count == 0)
        {
            ExpandedContentPanel.Children.Add(new TextBlock { Text = _state.T("Henüz özel fiyat alarmı yok.", "No custom price alerts yet."), Foreground = PanelSubtleText, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 28, 0, 0) });
            return;
        }

        foreach (var alert in _state.Alerts)
        {
            var card = new Border { Background = PanelCardBg, CornerRadius = new CornerRadius(9), Padding = new Thickness(10, 7, 10, 7), Margin = new Thickness(0, 0, 0, 6) };
            var g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            var badge = new TextBlock { Text = alert.Condition.ShortBadge(), Foreground = GoldBrush, FontWeight = FontWeights.Bold, FontSize = 12, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 10, 0) };
            Grid.SetColumn(badge, 0);
            g.Children.Add(badge);

            var meta = _state.GetAssetMeta(alert.Symbol);
            var targetStr = alert.Condition.IsPercentage()
                ? $"{alert.Threshold:0.0}%"
                : MarketFormatting.FormatPrice(alert.Threshold, meta.Currency, false, _state.Lang);
            var info = new StackPanel();
            info.Children.Add(new TextBlock { Text = alert.DisplaySymbol, Foreground = PanelPrimaryText, FontWeight = FontWeights.Bold, FontSize = 11.5 });
            info.Children.Add(new TextBlock { Text = $"{alert.Condition.Title(_state.Lang)} · {targetStr}", Foreground = PanelSubtleText, FontSize = 9.5 });
            Grid.SetColumn(info, 1);
            g.Children.Add(info);

            var delBtn = new Button { Content = "✕", Background = Brushes.Transparent, Foreground = PanelSubtleText, BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
            delBtn.Click += (_, _) => _state.DeleteAlert(alert.Id);
            Grid.SetColumn(delBtn, 2);
            g.Children.Add(delBtn);

            card.Child = g;
            ExpandedContentPanel.Children.Add(card);
        }
    }

    private void BuildAssetDetail(string symbol)
    {
        var meta = _state.GetAssetMeta(symbol);
        _state.Quotes.TryGetValue(symbol, out var q);
        var lang = _state.Lang;
        bool isPos = q?.IsPositive ?? true;
        var color = isPos ? PanelPosBrush : PanelNegBrush;

        var top = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        top.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        top.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        top.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var backBtn = new Button { Content = $"← {_state.T("Geri", "Back")}", Background = PanelCardBg, Foreground = PanelPrimaryText, FontSize = 10.5, Padding = new Thickness(9, 4, 9, 4), BorderThickness = new Thickness(0), Cursor = Cursors.Hand, Margin = new Thickness(0, 0, 10, 0) };
        backBtn.Click += (_, _) => _state.CloseDetail();
        Grid.SetColumn(backBtn, 0);
        top.Children.Add(backBtn);

        var titleStack = new StackPanel();
        titleStack.Children.Add(new TextBlock { Text = meta.Display, Foreground = PanelPrimaryText, FontWeight = FontWeights.Bold, FontSize = 13 });
        titleStack.Children.Add(new TextBlock { Text = meta.Name, Foreground = PanelSubtleText, FontSize = 10 });
        Grid.SetColumn(titleStack, 1);
        top.Children.Add(titleStack);

        if (q is not null)
        {
            var priceStack = new StackPanel { HorizontalAlignment = HorizontalAlignment.Right };
            priceStack.Children.Add(new TextBlock { Text = MarketFormatting.FormatPrice(q.Price, q.Currency, false, lang), Foreground = PanelPrimaryText, FontWeight = FontWeights.Bold, FontSize = 14.5, HorizontalAlignment = HorizontalAlignment.Right });
            priceStack.Children.Add(new TextBlock { Text = MarketFormatting.FormatPercent(q.ChangePercent, true, lang), Foreground = color, FontWeight = FontWeights.Bold, FontSize = 10.5, HorizontalAlignment = HorizontalAlignment.Right });
            Grid.SetColumn(priceStack, 2);
            top.Children.Add(priceStack);
        }
        ExpandedContentPanel.Children.Add(top);

        var chartCard = new Border { Background = PanelCardBg, CornerRadius = new CornerRadius(11), Padding = new Thickness(12), Margin = new Thickness(0, 0, 0, 10) };
        var chartStack = new StackPanel();
        var ranges = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 8) };
        foreach (var r in Enum.GetValues<ChartRange>())
        {
            bool sel = _state.DetailRange == r;
            var rb = new Button
            {
                Content = r.Label(),
                Background = sel ? (IsLightPanel ? new SolidColorBrush(Color.FromRgb(29, 29, 31)) : Brushes.White) : Brushes.Transparent,
                Foreground = sel ? (IsLightPanel ? Brushes.White : Brushes.Black) : PanelSubtleText,
                FontWeight = FontWeights.Bold,
                FontSize = 9.5,
                Padding = new Thickness(8, 2.5, 8, 2.5),
                Margin = new Thickness(0, 0, 5, 0),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            rb.Click += async (_, _) => await _state.SelectDetailRangeAsync(r);
            ranges.Children.Add(rb);
        }
        chartStack.Children.Add(ranges);
        chartStack.Children.Add(new SparklineControl { Points = _state.DetailSparkline.Count > 0 ? _state.DetailSparkline : (q?.Sparkline ?? new List<double>()), IsPositive = isPos, Height = 86, ShowAreaFill = true });
        chartCard.Child = chartStack;
        ExpandedContentPanel.Children.Add(chartCard);

        var actions = new Grid();
        actions.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        actions.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(6) });
        actions.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var pinBtn = new Button { Content = _state.T("Ada'ya Sabitle", "Pin to Bar"), Background = PanelCardBg, Foreground = PanelPrimaryText, FontWeight = FontWeights.SemiBold, Padding = new Thickness(8, 6, 8, 6), BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
        pinBtn.Click += (_, _) =>
        {
            _state.PinSymbol(symbol);
            _state.Settings.CompactMode = CompactDisplayMode.PinnedAsset;
            _state.SaveSettings(relayout: true);
        };
        Grid.SetColumn(pinBtn, 0);
        actions.Children.Add(pinBtn);

        var portBtn = new Button { Content = _state.T("Portföye Ekle", "Add to Portfolio"), Background = AccentBrush, Foreground = Brushes.White, FontWeight = FontWeights.SemiBold, Padding = new Thickness(8, 6, 8, 6), BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
        portBtn.Click += (_, _) => { _state.CollapseIsland(); _state.RequestOpenManagement(0); };
        Grid.SetColumn(portBtn, 2);
        actions.Children.Add(portBtn);
        ExpandedContentPanel.Children.Add(actions);
    }

    private Border MakePnlBadge(string label, string amount, string pct, bool isPos)
    {
        var color = isPos ? PanelPosBrush : PanelNegBrush;
        var baseC = isPos ? Color.FromRgb(46, 214, 122) : Color.FromRgb(245, 84, 92);
        var b = new Border { Background = new SolidColorBrush(Color.FromArgb(26, baseC.R, baseC.G, baseC.B)), CornerRadius = new CornerRadius(8), Padding = new Thickness(8, 5, 8, 5) };
        var g = new Grid();
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        g.Children.Add(new TextBlock { Text = label, Foreground = PanelSubtleText, FontSize = 9.5 });
        var right = new TextBlock { Text = $"{amount}  {pct}", Foreground = color, FontWeight = FontWeights.Bold, FontSize = 10, HorizontalAlignment = HorizontalAlignment.Right };
        Grid.SetColumn(right, 2);
        g.Children.Add(right);
        b.Child = g;
        return b;
    }

    private Border MakeAssetRow(string symbol, string displaySymbol, string subtitle, string categoryHex, List<double> sparkline, string rightPrimary, double rightPercent, bool showPin)
    {
        var isPos = rightPercent >= 0;
        var color = isPos ? PanelPosBrush : PanelNegBrush;
        var catColor = (Color)ColorConverter.ConvertFromString(categoryHex);

        var card = new Border { Background = PanelCardBg, CornerRadius = new CornerRadius(9), Padding = new Thickness(10, 7, 10, 7), Margin = new Thickness(0, 0, 0, 5), Cursor = Cursors.Hand };
        var g = new Grid();
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(58) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(84) });
        if (showPin) g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var bar = new Border { Width = 3, Height = 24, CornerRadius = new CornerRadius(1.5), Background = new SolidColorBrush(catColor), Margin = new Thickness(0, 0, 9, 0) };
        Grid.SetColumn(bar, 0);
        g.Children.Add(bar);

        var left = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
        left.Children.Add(new TextBlock { Text = displaySymbol, Foreground = PanelPrimaryText, FontWeight = FontWeights.Bold, FontSize = 11.5 });
        left.Children.Add(new TextBlock { Text = subtitle, Foreground = PanelSubtleText, FontSize = 9.5, TextTrimming = TextTrimming.CharacterEllipsis });
        Grid.SetColumn(left, 1);
        g.Children.Add(left);

        var spark = new SparklineControl { Points = sparkline, IsPositive = isPos, Height = 20, ShowAreaFill = false, Margin = new Thickness(4, 0, 6, 0), VerticalAlignment = VerticalAlignment.Center };
        Grid.SetColumn(spark, 2);
        g.Children.Add(spark);

        var right = new StackPanel { HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Center };
        right.Children.Add(new TextBlock { Text = rightPrimary, Foreground = PanelPrimaryText, FontWeight = FontWeights.Bold, FontSize = 11, HorizontalAlignment = HorizontalAlignment.Right });
        right.Children.Add(new TextBlock { Text = MarketFormatting.FormatPercent(rightPercent, true, _state.Lang), Foreground = color, FontWeight = FontWeights.Bold, FontSize = 9.5, HorizontalAlignment = HorizontalAlignment.Right });
        Grid.SetColumn(right, 3);
        g.Children.Add(right);

        if (showPin)
        {
            bool pinned = string.Equals(_state.Settings.PinnedSymbol, symbol, StringComparison.OrdinalIgnoreCase);
            var pinBtn = new Button { Content = "📌", Background = Brushes.Transparent, Foreground = pinned ? GoldBrush : PanelSubtleText, FontSize = 10, Margin = new Thickness(6, 0, 0, 0), BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
            pinBtn.Click += (_, e) => { e.Handled = true; _state.PinSymbol(symbol); };
            Grid.SetColumn(pinBtn, 4);
            g.Children.Add(pinBtn);
        }

        card.Child = g;
        card.MouseLeftButtonUp += async (_, _) => await _state.OpenDetailAsync(symbol);
        return card;
    }

    // MARK: - Click & Keyboard Events

    private void TopNotchTab_Click(object sender, MouseButtonEventArgs e) => _state.PeekIsland();

    private void TopPeekIsland_Click(object sender, MouseButtonEventArgs e)
    {
        // Left-clicking the Peek Dynamic Island opens the full expanded tabbed panel!
        _state.ExpandIsland();
    }

    private void TaskbarWidget_Click(object sender, MouseButtonEventArgs e)
    {
        if (_state.Presentation == IslandPresentationState.Expanded)
        {
            _suppressHoverUntilExit = true;
            _state.CollapseIsland();
        }
        else
        {
            _suppressHoverUntilExit = false;
            _state.ExpandIsland();
        }
    }

    private void OverlayShell_MouseLeftButtonUp(object sender, MouseButtonEventArgs e)
    {
        if (_state.Presentation == IslandPresentationState.LiveNews && _state.ActiveNews is not null)
        {
            _state.OpenUrl(_state.ActiveNews.Link);
            _state.DismissBanner();
        }
        else if (_state.Presentation == IslandPresentationState.LiveAlert && _state.ActiveAlert is not null)
        {
            var sym = _state.ActiveAlert.Symbol;
            _state.ExpandIsland(IslandTab.Watchlist);
            _ = _state.OpenDetailAsync(sym);
        }
    }

    private void Window_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Escape && _state.Presentation is IslandPresentationState.Expanded or IslandPresentationState.PeekIsland)
        {
            _suppressHoverUntilExit = true;
            _state.CollapseIsland();
        }
    }

    private void BannerDismissBtn_Click(object sender, RoutedEventArgs e)
    {
        e.Handled = true;
        _state.DismissBanner();
    }

    private void ThemeToggleBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.Settings.Theme = IsLightPanel ? AppTheme.Dark : AppTheme.Light;
        _state.SaveSettings(relayout: true);
    }

    private void PrivacyBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.Settings.PrivacyMode = !_state.Settings.PrivacyMode;
        _state.SaveSettings();
    }

    private async void RefreshBtn_Click(object sender, RoutedEventArgs e) => await _state.RefreshMarketDataAsync();

    private void SettingsBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.CollapseIsland();
        _state.RequestOpenManagement(3);
    }

    private void FooterProviderBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.CollapseIsland();
        _state.RequestOpenManagement(3);
    }
}

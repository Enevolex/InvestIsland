using System.Windows;
using System.Windows.Media;

namespace InvestIsland.App.Controls;

public sealed class SparklineControl : FrameworkElement
{
    public IReadOnlyList<double> Points
    {
        get => (IReadOnlyList<double>)GetValue(PointsProperty);
        set => SetValue(PointsProperty, value);
    }

    public static readonly DependencyProperty PointsProperty = DependencyProperty.Register(
        nameof(Points), typeof(IReadOnlyList<double>), typeof(SparklineControl),
        new FrameworkPropertyMetadata(Array.Empty<double>(), FrameworkPropertyMetadataOptions.AffectsRender));

    public bool IsPositive
    {
        get => (bool)GetValue(IsPositiveProperty);
        set => SetValue(IsPositiveProperty, value);
    }

    public static readonly DependencyProperty IsPositiveProperty = DependencyProperty.Register(
        nameof(IsPositive), typeof(bool), typeof(SparklineControl),
        new FrameworkPropertyMetadata(true, FrameworkPropertyMetadataOptions.AffectsRender));

    public bool ShowAreaFill
    {
        get => (bool)GetValue(ShowAreaFillProperty);
        set => SetValue(ShowAreaFillProperty, value);
    }

    public static readonly DependencyProperty ShowAreaFillProperty = DependencyProperty.Register(
        nameof(ShowAreaFill), typeof(bool), typeof(SparklineControl),
        new FrameworkPropertyMetadata(true, FrameworkPropertyMetadataOptions.AffectsRender));

    protected override void OnRender(DrawingContext dc)
    {
        base.OnRender(dc);
        double w = ActualWidth;
        double h = ActualHeight;
        if (w <= 2 || h <= 2) return;

        var clean = Points?.Where(double.IsFinite).ToList() ?? new List<double>();
        if (clean.Count < 2)
        {
            var dashPen = new Pen(new SolidColorBrush(Color.FromArgb(60, 255, 255, 255)), 1.0)
            {
                DashStyle = DashStyles.Dash
            };
            dc.DrawLine(dashPen, new Point(0, h / 2), new Point(w, h / 2));
            return;
        }

        double minVal = clean.Min();
        double maxVal = clean.Max();
        double range = Math.Max(maxVal - minVal, 0.00001);
        double padY = 2.5;
        double usableH = Math.Max(1.0, h - padY * 2);
        double stepX = w / (clean.Count - 1);

        var lineColor = IsPositive
            ? Color.FromRgb(46, 214, 122)
            : Color.FromRgb(245, 84, 92);

        var pts = new List<Point>(clean.Count);
        for (int i = 0; i < clean.Count; i++)
        {
            double x = i * stepX;
            double normY = (clean[i] - minVal) / range;
            double y = padY + (1.0 - normY) * usableH;
            pts.Add(new Point(x, y));
        }

        if (ShowAreaFill)
        {
            var areaGeo = new StreamGeometry();
            using (var ctx = areaGeo.Open())
            {
                ctx.BeginFigure(new Point(pts[0].X, h), true, true);
                ctx.LineTo(pts[0], false, false);
                for (int i = 1; i < pts.Count; i++) ctx.LineTo(pts[i], false, false);
                ctx.LineTo(new Point(pts[^1].X, h), false, false);
            }
            areaGeo.Freeze();

            var fillBrush = new LinearGradientBrush(
                Color.FromArgb(68, lineColor.R, lineColor.G, lineColor.B),
                Color.FromArgb(0, lineColor.R, lineColor.G, lineColor.B),
                new Point(0, 0), new Point(0, 1));
            dc.DrawGeometry(fillBrush, null, areaGeo);
        }

        var lineGeo = new StreamGeometry();
        using (var ctx = lineGeo.Open())
        {
            ctx.BeginFigure(pts[0], false, false);
            for (int i = 1; i < pts.Count; i++) ctx.LineTo(pts[i], true, true);
        }
        lineGeo.Freeze();

        var pen = new Pen(new SolidColorBrush(lineColor), 1.65)
        {
            StartLineCap = PenLineCap.Round,
            EndLineCap = PenLineCap.Round,
            LineJoin = PenLineJoin.Round
        };
        dc.DrawGeometry(null, pen, lineGeo);
    }
}

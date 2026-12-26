using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace VoicePrompt;

internal sealed class RecordingIndicator : Window
{
    readonly TextBlock label = new() { Foreground = Brushes.White, FontWeight = FontWeights.SemiBold, FontSize = 14 };
    readonly DispatcherTimer clock = new() { Interval = TimeSpan.FromMilliseconds(200) };
    long started;

    internal RecordingIndicator()
    {
        Title = "VoicePrompt microphone";
        WindowStyle = WindowStyle.None;
        ResizeMode = ResizeMode.NoResize;
        Width = 226;
        Height = 48;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        Topmost = true;
        ShowActivated = ShowInTaskbar = Focusable = false;
        var row = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
        row.Children.Add(new System.Windows.Shapes.Ellipse { Width = 10, Height = 10, Fill = Brushes.Tomato, Margin = new Thickness(0,0,12,0) });
        row.Children.Add(label);
        Content = new Border { CornerRadius = new CornerRadius(24), Background = new SolidColorBrush(Color.FromRgb(21,24,33)), Child = row };
        clock.Tick += (_,_) => UpdateTime();
        Closed += (_,_) => clock.Stop();
    }

    void UpdateTime()
    {
        var elapsed = TimeSpan.FromMilliseconds(Environment.TickCount64 - started);
        label.Text = "Recording    " + elapsed.ToString(@"mm\:ss");
    }

    internal void Begin()
    {
        Left = SystemParameters.WorkArea.Left + (SystemParameters.WorkArea.Width - Width) / 2;
        Top = SystemParameters.WorkArea.Bottom - Height - 48;
        started = Environment.TickCount64;
        UpdateTime();
        clock.Start();
        Show();
    }

    internal void End() { clock.Stop(); Hide(); }
}

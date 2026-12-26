using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Threading;

namespace VoicePrompt;

public partial class MainWindow : Window
{
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr hwnd, int id, uint modifiers, uint key);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr hwnd, int id);
    readonly Engine engine = new();
    readonly DispatcherTimer timer = new() { Interval = TimeSpan.FromMinutes(3) };
    CancellationTokenSource? work;
    bool recording;
    RecordingIndicator? indicator;

    [STAThread]
    public static int Main(string[] args)
    {
        if (args is ["--test-speech", var path])
            return Engine.TestSpeech(path).GetAwaiter().GetResult();
        return new Application().Run(new MainWindow());
    }

    public MainWindow()
    {
        InitializeComponent();
        Cloud.IsEnabled = Rewrite.Saved;
        timer.Tick += (s,e) => Toggle(this, new());
        SourceInitialized += async (_,_) =>
        {
            var handle = new WindowInteropHelper(this).Handle;
            var source = HwndSource.FromHwnd(handle);
            source.AddHook((IntPtr hwnd, int msg, IntPtr id, IntPtr l, ref bool handled) =>
            {
                if (msg == 0x312 && id == 1)
                {
                    handled = true;
                    Toggle(this, new());
                }
                return IntPtr.Zero;
            });
            if (!RegisterHotKey(handle, 1, 0x4003, 0x20))
                Shortcut.Text = "Shortcut in use. Use the recording button instead.";
            Closed += (_,_) => { UnregisterHotKey(handle, 1); timer.Stop(); recording = false; indicator?.Close(); work?.Cancel(); engine.Dispose(); };
            try { await engine.LoadAsync(); Ready("Ready for local dictation."); }
            catch { Status.Text = "Could not load the speech engine. Reinstall VoicePrompt."; }
        };
    }

    void ClearIndicator(object? sender, EventArgs e)
    {
        indicator = null;
        if (recording && IsVisible) Cancel(this, new());
    }

    void Ready(string message)
    {
        timer.Stop();
        indicator?.End();
        recording = false;
        Title = "VoicePrompt";
        Record.Content = "Start recording";
        Record.IsEnabled = Options.IsEnabled = true;
        CancelButton.IsEnabled = false;
        Status.Text = message;
    }

    async void Toggle(object sender, RoutedEventArgs e)
    {
        if (!Record.IsEnabled) return;
        if (!recording)
        {
            try
            {
                if (indicator == null)
                {
                    indicator = new RecordingIndicator();
                    indicator.Closed += ClearIndicator;
                }
                engine.Start();
                indicator.Begin();
            }
            catch { engine.Cancel(); indicator?.End(); Ready("Check the microphone and Windows microphone permissions."); return; }
            recording = true;
            timer.Start();
            Title = "● Recording — VoicePrompt";
            Record.Content = "Stop recording";
            Options.IsEnabled = false;
            CancelButton.IsEnabled = true;
            Status.Text = "Recording • Stops automatically after 3 minutes";
            return;
        }
        timer.Stop();
        indicator?.End();
        recording = Record.IsEnabled = false;
        Title = "VoicePrompt";
        Record.Content = "Processing…";
        Status.Text = "Transcribing on this PC…";
        using var cts = new CancellationTokenSource();
        work = cts;
        try
        {
            var text = await engine.StopAsync(cts.Token);
            cts.Token.ThrowIfCancellationRequested();
            if (string.IsNullOrWhiteSpace(text)) { Ready("No speech detected. Try again."); return; }
            var message = "Transcript copied.";
            if (Cloud.IsChecked == true)
            {
                Status.Text = "Rewriting with DeepSeek…";
                try { text = await Rewrite.RunAsync(text, cts.Token); message = "Prompt copied."; }
                catch { message = "Rewrite unavailable. Local transcript copied."; }
            }
            cts.Token.ThrowIfCancellationRequested();
            Output.Text = text;
            Ready(TryCopy() ? message : "Clipboard busy. Select the result or try Copy again.");
        }
        catch (OperationCanceledException) { Ready("Cancelled."); }
        catch { Ready("Transcription failed. Check your audio device and try again."); }
        finally { work = null; }
    }

    void Cancel(object sender, RoutedEventArgs e)
    {
        if (recording) { engine.Cancel(); Ready("Recording discarded."); }
        else work?.Cancel();
    }

    bool TryCopy()
    {
        if (string.IsNullOrWhiteSpace(Output.Text)) return false;
        try { Clipboard.SetText(Output.Text); return true; }
        catch (ExternalException) { return false; }
    }
    void Copy(object sender, RoutedEventArgs e) => Status.Text = TryCopy() ? "Copied." : "Nothing copied.";
    void Save(object sender, RoutedEventArgs e)
    {
        try { Rewrite.Save(Secret.Password.Trim()); Cloud.IsEnabled = true; Status.Text = "Saved. Enable rewriting above to use it."; }
        catch { Status.Text = "Could not save key. Check it and try again."; }
        finally { Secret.Clear(); }
    }
    void Forget(object sender, RoutedEventArgs e)
    {
        Secret.Clear();
        Cloud.IsChecked = false;
        try { Rewrite.Forget(); Cloud.IsEnabled = false; Status.Text = "Key removed."; }
        catch { Status.Text = "Could not remove the saved key."; }
    }
}

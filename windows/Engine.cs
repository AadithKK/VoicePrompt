using System.Buffers.Binary;
using System.IO;
using System.Text;
using NAudio;
using NAudio.Wave;
using Whisper.net;

namespace VoicePrompt;

/// <summary>
/// Records the default microphone to memory and transcribes it locally.
/// Audio is never written to disk, logged or sent anywhere.
/// </summary>
internal sealed class Engine : IDisposable
{
    internal static async Task<int> TestSpeech(string path)
    {
        using var engine = new Engine();
        await engine.LoadAsync();
        using var audio = new AudioFileReader(path);
        var data = new float[SampleRate * 15];
        int count = audio.Read(data, 0, data.Length);
        var text = await engine.TranscribeAsync(data[..count], CancellationToken.None);
        return text.Contains("hello", StringComparison.OrdinalIgnoreCase) ? 0 : 1;
    }
    private const int SampleRate = 16_000;
    private const int MinSamples = SampleRate / 10;
    private const int PaddedSamples = SampleRate * 11 / 10; // Whisper drops clips shorter than ~1 s.
    private const float SilencePeak = 0.001f;

    private readonly object _sync = new();
    private readonly SemaphoreSlim _modelGate = new(1, 1); // Guards _factory and inference.
    private readonly CancellationTokenSource _lifetime = new();
    private WhisperFactory? _factory;
    private Recording? _recording;
    private bool _disposed;

    /// <summary>Loads the bundled model off the calling thread. Repeated calls are no-ops.</summary>
    public Task LoadAsync()
    {
        ObjectDisposedException.ThrowIf(Volatile.Read(ref _disposed), this);
        return Task.Run(async () =>
        {
            await _modelGate.WaitAsync(_lifetime.Token).ConfigureAwait(false);
            try
            {
                _lifetime.Token.ThrowIfCancellationRequested();
                if (_factory is not null) return;

                var path = Path.Combine(AppContext.BaseDirectory, "ggml-tiny.bin");
                if (!File.Exists(path))
                    throw new FileNotFoundException("The speech model is missing. Please reinstall VoicePrompt.", path);

                var factory = WhisperFactory.FromPath(path);
                try
                {
                    _ = factory.CreateBuilder(); // Surfaces a corrupt model now instead of on first use.
                }
                catch
                {
                    factory.Dispose();
                    throw;
                }
                _factory = factory;
            }
            finally
            {
                _modelGate.Release();
            }
        });
    }

    /// <summary>Starts recording. Throws if already recording or no microphone is available.</summary>
    public void Start()
    {
        lock (_sync)
        {
            ObjectDisposedException.ThrowIf(_disposed, this);
            if (_recording is not null) throw new InvalidOperationException("Already recording.");
            _recording = Recording.Start();
        }
    }

    /// <summary>
    /// Stops recording and returns the transcript, or an empty string if there was no recording or no speech.
    /// The microphone is released even when <paramref name="token"/> is already cancelled.
    /// </summary>
    public Task<string> StopAsync(CancellationToken token)
    {
        var recording = TakeRecording();
        return recording is null
            ? Task.FromResult(string.Empty)
            : Task.Run(() => FinishAsync(recording, token));
    }

    /// <summary>
    /// Aborts and discards the current recording. Safe to call at any time.
    /// Once StopAsync has been called, use its token to cancel instead.
    /// </summary>
    public void Cancel() => Discard(TakeRecording());

    public void Dispose()
    {
        Recording? recording;
        lock (_sync)
        {
            if (_disposed) return;
            _disposed = true;
            recording = _recording;
            _recording = null;
        }

        Discard(recording);
        _lifetime.Cancel();

        // Native memory may only be freed once in-flight work has unwound; don't block the UI on it.
        _ = Task.Run(async () =>
        {
            await _modelGate.WaitAsync().ConfigureAwait(false);
            try
            {
                _factory?.Dispose();
                _factory = null;
            }
            finally
            {
                _modelGate.Release();
            }
        });
    }

    private Recording? TakeRecording()
    {
        lock (_sync)
        {
            var recording = _recording;
            _recording = null;
            return recording;
        }
    }

    private static void Discard(Recording? recording)
    {
        if (recording is null) return;
        recording.Discard();
        _ = Task.Run(recording.StopAsync);
    }

    private async Task<string> FinishAsync(Recording recording, CancellationToken token)
    {
        // Always release the microphone before honouring cancellation.
        await recording.StopAsync().ConfigureAwait(false);

        using var linked = CancellationTokenSource.CreateLinkedTokenSource(token, _lifetime.Token);
        try
        {
            linked.Token.ThrowIfCancellationRequested();
            var samples = recording.TakeSamples();
            if (samples.Length == 0 && recording.Error is { } error)
                throw new InvalidOperationException("The microphone stopped unexpectedly.", error);
            if (samples.Length < MinSamples || IsSilent(samples)) return string.Empty;
            if (samples.Length < PaddedSamples) Array.Resize(ref samples, PaddedSamples);

            return await TranscribeAsync(samples, linked.Token).ConfigureAwait(false);
        }
        catch (Exception) when (token.IsCancellationRequested)
        {
            // Native aborts can surface as other exception types; callers should only see cancellation.
            throw new OperationCanceledException(token);
        }
        finally
        {
            recording.Discard();
        }
    }

    private async Task<string> TranscribeAsync(float[] samples, CancellationToken token)
    {
        await _modelGate.WaitAsync(token).ConfigureAwait(false);
        try
        {
            var factory = _factory ?? throw new InvalidOperationException("The speech model is not loaded.");
            var processor = factory.CreateBuilder().WithLanguage("en").Build();
            // DisposeAsync waits for native processing to end; Dispose would throw if it is still running.
            await using (processor.ConfigureAwait(false))
            {
                var text = new StringBuilder();
                await foreach (var segment in processor.ProcessAsync(samples, token).ConfigureAwait(false))
                    text.Append(segment.Text);
                token.ThrowIfCancellationRequested();
                return text.Replace("[BLANK_AUDIO]", "").ToString().Trim();
            }
        }
        finally
        {
            _modelGate.Release();
        }
    }

    private static bool IsSilent(float[] samples)
    {
        foreach (var sample in samples)
            if (Math.Abs(sample) > SilencePeak) return false;
        return true;
    }

    /// <summary>One microphone capture. Owns its device and in-memory PCM.</summary>
    private sealed class Recording
    {
        private readonly object _sync = new();
        private readonly TaskCompletionSource _stopped = new(TaskCreationOptions.RunContinuationsAsynchronously);
        private readonly WaveInEvent _device;
        private MemoryStream? _pcm = new();
        private Exception? _error;

        private Recording()
        {
            // WaveInEvent posts RecordingStopped to the context it was created on. Hide the UI
            // context so stopping never depends on the dispatcher being responsive.
            var context = SynchronizationContext.Current;
            SynchronizationContext.SetSynchronizationContext(null);
            try
            {
                _device = new WaveInEvent
                {
                    WaveFormat = new WaveFormat(SampleRate, 16, 1),
                    BufferMilliseconds = 50
                };
            }
            finally
            {
                SynchronizationContext.SetSynchronizationContext(context);
            }

            _device.DataAvailable += (_, e) =>
            {
                lock (_sync) _pcm?.Write(e.Buffer, 0, e.BytesRecorded);
            };
            _device.RecordingStopped += (_, e) =>
            {
                lock (_sync) _error = e.Exception;
                _stopped.TrySetResult();
            };
        }

        public Exception? Error
        {
            get { lock (_sync) return _error; }
        }

        public static Recording Start()
        {
            var recording = new Recording();
            try
            {
                recording._device.StartRecording();
                return recording;
            }
            catch (Exception ex)
            {
                recording.Discard();
                try { recording._device.Dispose(); } catch (MmException) { }
                throw new InvalidOperationException(
                    "Could not start the microphone. Check that one is connected and allowed in Windows privacy settings.", ex);
            }
        }

        /// <summary>Stops the device, waits for its last buffers, then releases it.</summary>
        public async Task StopAsync()
        {
            // NAudio's capture thread can overwrite a stop issued right after start, so retry.
            for (var attempt = 0; attempt < 5 && !_stopped.Task.IsCompleted; attempt++)
            {
                try { _device.StopRecording(); }
                catch (MmException) { } // For example, the device was unplugged.
                await Task.WhenAny(_stopped.Task, Task.Delay(300)).ConfigureAwait(false);
            }

            try { _device.Dispose(); }
            catch (MmException) { }
        }

        public void Discard()
        {
            lock (_sync) _pcm = null;
        }

        public float[] TakeSamples()
        {
            lock (_sync)
            {
                if (_pcm is null) return [];
                var bytes = _pcm.GetBuffer().AsSpan(0, (int)_pcm.Length);
                var samples = new float[bytes.Length / 2];
                for (var i = 0; i < samples.Length; i++)
                    samples[i] = BinaryPrimitives.ReadInt16LittleEndian(bytes.Slice(i * 2, 2)) / 32768f;
                _pcm = null;
                return samples;
            }
        }
    }
}

import AVFoundation

@MainActor
final class RecordingManager: NSObject, AVAudioRecorderDelegate {
    private var recorder: AVAudioRecorder?
    /// Identifies the start() in flight; cleared by cancel() so a late permission grant can't start recording.
    private var pendingStart: UUID?
    private var fileURL: URL?
    private var meterTimer: Timer?

    /// Current audio level normalized to 0.0–1.0, updated during recording.
    private(set) var currentLevel: Float = 0

    // MARK: - Recording

    func start() async throws {
        // Guard against double-start: previous recording must be stopped/cancelled first.
        guard recorder == nil, pendingStart == nil else { throw RecordingError.alreadyRecording }

        let token = UUID()
        pendingStart = token
        defer { if pendingStart == token { pendingStart = nil } }

        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        switch status {
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            guard granted else { throw RecordingError.microphonePermissionDenied }
        case .denied, .restricted:
            throw RecordingError.microphonePermissionDenied
        case .authorized:
            break
        @unknown default:
            break
        }

        // Cancelled (and possibly restarted) while the permission prompt was up.
        guard pendingStart == token else { throw CancellationError() }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("wav")

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
        ]

        let rec = try AVAudioRecorder(url: url, settings: settings)
        rec.delegate = self
        rec.isMeteringEnabled = true
        rec.prepareToRecord()

        guard rec.record() else {
            try? FileManager.default.removeItem(at: url)
            throw RecordingError.recordingFailed
        }

        recorder = rec
        fileURL = url
        currentLevel = 0
        startMeterUpdates()
    }

    func stop() throws -> URL {
        guard let rec = recorder, rec.isRecording, let url = fileURL else {
            throw RecordingError.notRecording
        }
        stopMeterUpdates()
        rec.stop()
        recorder = nil
        fileURL = nil
        currentLevel = 0
        return url
    }

    func cancel() {
        pendingStart = nil
        stopMeterUpdates()
        recorder?.stop()
        if let url = fileURL {
            try? FileManager.default.removeItem(at: url)
        }
        recorder = nil
        fileURL = nil
        currentLevel = 0
    }

    // MARK: - Metering

    private func startMeterUpdates() {
        meterTimer = Timer.scheduledTimer(withTimeInterval: 0.04, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let rec = self.recorder, rec.isRecording else { return }
                rec.updateMeters()
                let dB = rec.averagePower(forChannel: 0) // –160 … 0
                // Normalize: treat –50 dB as silence floor, 0 dB as max.
                let clamped = max(-50, min(dB, 0))
                self.currentLevel = (clamped + 50) / 50
            }
        }
    }

    private func stopMeterUpdates() {
        meterTimer?.invalidate()
        meterTimer = nil
    }

    // MARK: - AVAudioRecorderDelegate

    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        // Nothing needed; stop()/cancel() handle state.
    }

    nonisolated func audioRecorderBeginInterruption(_ recorder: AVAudioRecorder) {
        // Delegate may fire on a non-main thread; cancel() is main-actor isolated.
        Task { @MainActor [weak self] in
            self?.cancel()
        }
    }
}

// MARK: - Errors

enum RecordingError: LocalizedError {
    case microphonePermissionDenied
    case recordingFailed
    case notRecording
    case alreadyRecording

    var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            return "Microphone permission denied. Grant access in System Settings → Privacy & Security → Microphone."
        case .recordingFailed:
            return "Failed to start audio recording."
        case .notRecording:
            return "No active recording to stop."
        case .alreadyRecording:
            return "A recording is already in progress."
        }
    }
}

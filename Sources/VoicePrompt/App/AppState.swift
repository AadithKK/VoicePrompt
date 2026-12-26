import SwiftUI
import Combine

@MainActor
final class AppState: ObservableObject {
    // MARK: - Published State

    @Published var recordingState: RecordingState = .idle
    @Published var recordingDuration: TimeInterval = 0
    @Published var currentTranscript: String = ""
    @Published var currentOptimizedPrompt: String = ""
    @Published var isModelLoaded: Bool = false
    @Published var isModelDownloading: Bool = false
    @Published var modelDownloadProgress: Double = 0
    @Published var errorMessage: String?
    @Published var showMainWindow: Bool = false
    @Published var audioLevel: Float = 0

    // MARK: - Services

    var settings = SettingsManager.shared
    var keychain = KeychainService()
    var recording = RecordingManager()
    var shortcut = GlobalShortcutManager()
    var speech = SpeechRecognitionService()
    var reconstruction = PromptReconstructionService()
    var vocabulary = VocabularyManager()
    var clipboard = ClipboardManager()
    var history = PromptHistoryManager()
    var tokenTracker = TokenUsageManager()

    // MARK: - HUD

    var hudController: HUDWindowController?

    // MARK: - Private

    private var recordingTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var session = 0
    private var recorderStarted = false
    private var processingTask: Task<Void, Never>?

    init() {
        setupShortcut()
        // @MainActor init already runs on main — no dispatch needed.
        hudController = HUDWindowController(appState: self)
        Task { await self.loadSpeechModel() }
    }

    // MARK: - Shortcut

    private func setupShortcut() {
        // The recording mode is read on every event, so settings changes apply immediately.
        shortcut.onPress = { [weak self] in
            guard let self else { return }
            if self.recordingState == .recording, self.settings.current.recordingMode == .toggle {
                self.stopAndProcess()
            } else {
                self.startPipeline()
            }
        }
        shortcut.onRelease = { [weak self] in
            guard let self, self.settings.current.recordingMode == .hold else { return }
            self.stopAndProcess()
        }
        shortcut.onAccessibilityMissing = { [weak self] in
            self?.errorMessage = "Accessibility permission required. Grant access in System Settings → Privacy & Security → Accessibility. VoicePrompt will activate automatically once granted."
        }
        shortcut.start()
    }

    // MARK: - Recording Pipeline

    /// Starts a new session from idle, completed or error. Ignored while a session is active.
    func startPipeline() {
        switch recordingState {
        case .recording, .transcribing, .optimizing: return
        case .idle, .completed, .error: break
        }

        processingTask?.cancel() // may still be lingering on the completed state
        session += 1
        let id = session
        recorderStarted = false
        recordingState = .recording
        recordingDuration = 0
        errorMessage = nil
        audioLevel = 0
        hudController?.show()

        Task {
            // The key may already have been released before this task ran.
            guard id == session else { return }
            do {
                try await recording.start()
                guard id == session else { return }
                recorderStarted = true
                startRecordingTimer()
            } catch {
                guard id == session else { return }
                fail("Microphone error: \(error.localizedDescription)")
            }
        }
    }

    func stopAndProcess() {
        guard recordingState == .recording else { return }
        // Stopped before audio capture began, e.g. during the permission prompt.
        guard recorderStarted else {
            cancel()
            return
        }
        stopRecordingTimer()
        recorderStarted = false

        let audioURL: URL
        do {
            audioURL = try recording.stop()
        } catch {
            fail("Recording error: \(error.localizedDescription)")
            return
        }

        recordingState = .transcribing
        let id = session
        let previous = processingTask
        processingTask = Task {
            // Let a cancelled session unwind so two transcriptions never overlap.
            await previous?.value
            await process(audioURL, session: id)
        }
    }

    /// `session` changes on cancel or restart; every await must be followed by a check against it.
    private func process(_ audioURL: URL, session id: Int) async {
        defer { cleanup(audioURL) }
        guard id == session else { return }

        // Transcribe
        let transcript: String
        do {
            transcript = try await speech.transcribe(audioURL: audioURL)
        } catch {
            guard id == session else { return }
            fail("Transcription failed: \(error.localizedDescription)")
            return
        }
        guard id == session else { return }
        currentTranscript = transcript

        // Vocabulary corrections
        let corrected = vocabulary.applyCorrections(to: transcript)

        // AI reconstruction. Without an API key the local transcript is the result.
        var finalPrompt = corrected
        var tokenUsage: TokenUsage?
        let apiKey = keychain.get("deepseek-api-key") ?? ""
        if !apiKey.isEmpty {
            recordingState = .optimizing
            do {
                let result = try await reconstruction.reconstruct(
                    transcript: corrected,
                    profile: settings.current.activeProfileType,
                    settings: settings.current,
                    apiKey: apiKey
                )
                guard id == session else { return }
                finalPrompt = result.prompt
                if finalPrompt.hasPrefix("[PASSTHROUGH]") {
                    finalPrompt = finalPrompt
                        .replacingOccurrences(of: "[PASSTHROUGH]", with: "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                }
                tokenUsage = result.tokenUsage
            } catch {
                guard id == session else { return }
                currentOptimizedPrompt = corrected
                clipboard.copy(corrected)
                fail("AI error: \(error.localizedDescription). Raw transcript copied.")
                return
            }
        }

        currentOptimizedPrompt = finalPrompt

        if let tokenUsage {
            tokenTracker.record(tokenUsage)
        }

        if settings.current.historyEnabled {
            history.save(PromptRecord(
                id: UUID(),
                date: Date(),
                originalTranscript: transcript,
                optimizedPrompt: finalPrompt,
                profileUsed: settings.current.activeProfileType,
                tokenUsage: tokenUsage,
                durationSeconds: recordingDuration
            ))
        }

        switch settings.current.insertionMode {
        case .autoPaste:
            clipboard.copyAndPaste(finalPrompt)
        case .copyOnly:
            clipboard.copy(finalPrompt)
        }

        recordingState = .completed

        try? await Task.sleep(for: .seconds(3))
        guard id == session, recordingState == .completed else { return }
        recordingState = .idle
        hudController?.dismiss()
    }

    func cancel() {
        session += 1 // invalidates any pending start or processing
        processingTask?.cancel()
        stopRecordingTimer()
        recorderStarted = false
        recording.cancel()
        recordingState = .idle
        hudController?.dismiss()
    }

    // MARK: - Speech Model

    func loadSpeechModel() async {
        guard !isModelLoaded else { return }
        isModelDownloading = true
        do {
            try await speech.loadModel(
                name: settings.current.whisperModel,
                progress: { [weak self] p in
                    Task { @MainActor in self?.modelDownloadProgress = p }
                }
            )
            isModelLoaded = true
        } catch {
            errorMessage = "Speech model error: \(error.localizedDescription)"
        }
        isModelDownloading = false
    }

    func dismissError() {
        errorMessage = nil
        if case .error = recordingState {
            recordingState = .idle
            hudController?.dismiss()
        }
    }

    // MARK: - Helpers

    private func startRecordingTimer() {
        stopRecordingTimer()
        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.recordingTimer != nil else { return }
                self.recordingDuration += 0.05
                self.audioLevel = self.recording.currentLevel
            }
        }
    }

    private func stopRecordingTimer() {
        recordingTimer?.invalidate()
        recordingTimer = nil
    }

    private func fail(_ message: String) {
        stopRecordingTimer()
        recorderStarted = false
        recording.cancel() // release the recorder so a retry can start cleanly
        errorMessage = message
        recordingState = .error(message)
    }

    private func cleanup(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}

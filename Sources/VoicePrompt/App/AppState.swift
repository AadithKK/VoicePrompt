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

    init() {
        setupShortcut()
        // @MainActor init already runs on main — no dispatch needed.
        hudController = HUDWindowController(appState: self)
        Task { await self.loadSpeechModel() }
    }

    // MARK: - Shortcut

    private func setupShortcut() {
        shortcut.onToggle = { [weak self] shouldRecord in
            guard let self else { return }
            if shouldRecord {
                Task { await self.startPipeline() }
            } else {
                Task { await self.stopAndProcess() }
            }
        }
        shortcut.onAccessibilityMissing = { [weak self] in
            self?.errorMessage = "Accessibility permission required. Grant access in System Settings → Privacy & Security → Accessibility. VoicePrompt will activate automatically once granted."
        }
        shortcut.start(settings: settings.current)
    }

    // MARK: - Recording Pipeline

    func startPipeline() async {
        guard recordingState == .idle else { return }
        recordingState = .recording
        recordingDuration = 0
        errorMessage = nil
        audioLevel = 0
        hudController?.show()

        recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.recordingDuration += 0.05
                self.audioLevel = self.recording.currentLevel
            }
        }

        do {
            try await recording.start()
        } catch {
            fail("Microphone error: \(error.localizedDescription)")
        }
    }

    func stopAndProcess() async {
        guard recordingState == .recording else { return }
        recordingTimer?.invalidate()
        recordingTimer = nil

        let audioURL: URL
        do {
            audioURL = try recording.stop()
        } catch {
            fail("Recording error: \(error.localizedDescription)")
            return
        }

        // Transcribe
        recordingState = .transcribing
        let transcript: String
        do {
            transcript = try await speech.transcribe(audioURL: audioURL)
        } catch {
            fail("Transcription failed: \(error.localizedDescription)")
            cleanup(audioURL)
            return
        }
        // Bail if cancelled during transcription
        guard recordingState == .transcribing else {
            cleanup(audioURL)
            return
        }
        currentTranscript = transcript

        // Vocabulary corrections
        let corrected = vocabulary.applyCorrections(to: transcript)

        // AI reconstruction
        recordingState = .optimizing
        let apiKey = keychain.get("deepseek-api-key") ?? ""
        guard !apiKey.isEmpty else {
            currentOptimizedPrompt = corrected
            clipboard.copy(corrected)
            fail("No API key. Open Settings → AI to add your DeepSeek key. Raw transcript copied.")
            cleanup(audioURL)
            return
        }

        do {
            let result = try await reconstruction.reconstruct(
                transcript: corrected,
                profile: settings.current.activeProfileType,
                settings: settings.current,
                apiKey: apiKey
            )
            // Bail if cancelled during reconstruction
            guard recordingState == .optimizing else {
                cleanup(audioURL)
                return
            }
            let finalPrompt: String
            if result.prompt.hasPrefix("[PASSTHROUGH]") {
                finalPrompt = result.prompt
                    .replacingOccurrences(of: "[PASSTHROUGH]", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                finalPrompt = result.prompt
            }
            currentOptimizedPrompt = finalPrompt

            vocabulary.learnCorrections(original: transcript, corrected: finalPrompt)

            if let usage = result.tokenUsage {
                tokenTracker.record(usage)
            }

            if settings.current.historyEnabled {
                history.save(PromptRecord(
                    id: UUID(),
                    date: Date(),
                    originalTranscript: transcript,
                    optimizedPrompt: finalPrompt,
                    profileUsed: settings.current.activeProfileType,
                    tokenUsage: result.tokenUsage,
                    durationSeconds: recordingDuration
                ))
            }

            switch settings.current.insertionMode {
            case .autoPaste:
                clipboard.copyAndPaste(finalPrompt)
            case .copyOnly:
                clipboard.copy(finalPrompt)
            case .preview:
                break
            }

            recordingState = .completed

            try? await Task.sleep(for: .seconds(3))
            if recordingState == .completed {
                recordingState = .idle
                hudController?.dismiss()
            }
        } catch {
            currentOptimizedPrompt = corrected
            clipboard.copy(corrected)
            fail("AI error: \(error.localizedDescription). Raw transcript copied.")
        }

        cleanup(audioURL)
    }

    func cancel() {
        recordingTimer?.invalidate()
        recordingTimer = nil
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

    private func fail(_ message: String) {
        recordingTimer?.invalidate()
        recordingTimer = nil
        errorMessage = message
        recordingState = .error(message)
    }

    private func cleanup(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}

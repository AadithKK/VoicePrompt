import Foundation
import WhisperKit

// Verified against WhisperKit 0.18.0 (argmaxinc/WhisperKit, SPM "from: 0.9.0" resolves to 0.18.0)

final class SpeechRecognitionService: @unchecked Sendable {
    private var whisperKit: WhisperKit?
    private var loadedModel: String?

    // MARK: - Model Loading

    /// Load (and download if needed) a WhisperKit model. No-op if the same model is already loaded.
    private static let modelBase: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("VoicePrompt").appendingPathComponent("models")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    func loadModel(name: String, progress: @escaping (Double) -> Void) async throws {
        if loadedModel == name, whisperKit != nil { return }

        let modelFolder = try await WhisperKit.download(
            variant: name,
            downloadBase: Self.modelBase,
            progressCallback: { p in
                progress(p.fractionCompleted)
            }
        )

        let config = WhisperKitConfig(
            model: name,
            modelFolder: modelFolder.path, // WhisperKitConfig.modelFolder is String?
            verbose: false,
            logLevel: .none,
            prewarm: true,
            load: true,
            download: false // already downloaded above
        )

        let kit = try await WhisperKit(config)
        whisperKit = kit
        loadedModel = name
    }

    // MARK: - Transcription

    func transcribe(audioURL: URL) async throws -> String {
        guard let kit = whisperKit else {
            throw SpeechError.modelNotLoaded
        }

        let options = DecodingOptions(
            language: "en",
            skipSpecialTokens: true,
            withoutTimestamps: true,
            chunkingStrategy: .vad
        )

        let results: [TranscriptionResult] = try await kit.transcribe(
            audioPath: audioURL.path,
            decodeOptions: options
        )

        let text = results.map(\.text).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            throw SpeechError.emptyTranscription
        }
        return text
    }
}

// MARK: - Errors

enum SpeechError: LocalizedError {
    case modelNotLoaded
    case emptyTranscription

    var errorDescription: String? {
        switch self {
        case .modelNotLoaded:
            return "Speech model not loaded. Wait for model download to complete."
        case .emptyTranscription:
            return "Transcription produced empty text."
        }
    }
}

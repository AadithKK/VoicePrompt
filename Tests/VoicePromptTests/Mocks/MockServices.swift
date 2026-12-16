import Foundation
@testable import VoicePrompt

// MARK: - MockSpeechRecognitionService

final class MockSpeechRecognitionService: @unchecked Sendable {
    var transcript = "hey can you uh refactor the swift u i views to use the new observation framework"
    var shouldFail = false

    func loadModel(name: String, progress: @escaping (Double) -> Void) async throws {
        progress(1.0)
        if shouldFail { throw SpeechError.modelNotLoaded }
    }

    func transcribe(audioURL: URL) async throws -> String {
        if shouldFail { throw SpeechError.transcriptionFailed("Mock failure") }
        return transcript
    }
}

// MARK: - MockPromptReconstructionService

final class MockPromptReconstructionService: @unchecked Sendable {
    var prompt = "Refactor the SwiftUI views to use the new Observation framework."
    var tokenUsage = TokenUsage(inputTokens: 50, outputTokens: 30, totalTokens: 80, estimatedCost: 0.00001)
    var shouldFail = false

    func reconstruct(
        transcript: String,
        profile: PromptProfileType,
        settings: AppSettings,
        apiKey: String
    ) async throws -> ReconstructionResult {
        if shouldFail { throw ReconstructionError.invalidAPIKey }
        return ReconstructionResult(prompt: prompt, tokenUsage: tokenUsage)
    }
}

// MARK: - MockRecordingManager

final class MockRecordingManager {
    var isRecording = false
    var shouldFail = false
    var currentLevel: Float = 0.5

    private var tempURL: URL?

    func start() throws {
        if shouldFail { throw RecordingError.microphonePermissionDenied }
        isRecording = true
        // Create a minimal WAV so the URL exists
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("wav")
        FileManager.default.createFile(atPath: url.path, contents: Data(count: 44))
        tempURL = url
    }

    func stop() throws -> URL {
        guard isRecording, let url = tempURL else { throw RecordingError.notRecording }
        isRecording = false
        return url
    }

    func cancel() {
        isRecording = false
        if let url = tempURL { try? FileManager.default.removeItem(at: url) }
        tempURL = nil
    }
}

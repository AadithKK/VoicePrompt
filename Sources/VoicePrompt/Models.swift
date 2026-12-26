import Foundation

// MARK: - Recording

enum RecordingState: Equatable {
    case idle
    case recording
    case transcribing
    case optimizing
    case completed
    case error(String)
}

enum RecordingMode: String, Codable, CaseIterable {
    case hold = "Hold to Record"
    case toggle = "Toggle to Record"
}

// MARK: - Prompt Profiles

enum PromptProfileType: String, Codable, CaseIterable, Identifiable {
    case claudeCode = "Claude Code"
    case codex = "Codex"
    case general = "General AI"
    case custom = "Custom"

    var id: String { rawValue }

    var profileContext: String {
        switch self {
        case .claudeCode:
            return """
            The user is speaking to Claude Code, an autonomous AI coding agent in a terminal. \
            Optimize for: project context awareness, codebase inspection, implementation details, \
            architecture decisions, existing conventions, testing, error handling. \
            Do not add instructions to ask questions or wait for permission when the task is clear.
            """
        case .codex:
            return """
            The user is speaking to OpenAI Codex, a software engineering agent for repositories. \
            Optimize for: repository inspection, project structure, focused changes, \
            following existing conventions, running tests, accurate reporting.
            """
        case .general:
            return """
            The user is speaking to a general-purpose AI assistant. \
            Optimize for: clear instructions, complete context, relevant constraints, \
            expected output format, appropriate detail level.
            """
        case .custom:
            return ""
        }
    }
}

// MARK: - History

struct PromptRecord: Codable, Identifiable {
    let id: UUID
    let date: Date
    let originalTranscript: String
    let optimizedPrompt: String
    let profileUsed: PromptProfileType
    let tokenUsage: TokenUsage?
    let durationSeconds: TimeInterval
}

// MARK: - Token Usage

struct TokenUsage: Codable {
    let inputTokens: Int
    let outputTokens: Int
    let totalTokens: Int
    let estimatedCost: Double?
}

// MARK: - Vocabulary

struct VocabularyEntry: Codable, Identifiable {
    let id: UUID
    var original: String
    var corrected: String
    var isEnabled: Bool
    var dateAdded: Date

    init(original: String, corrected: String) {
        self.id = UUID()
        self.original = original
        self.corrected = corrected
        self.isEnabled = true
        self.dateAdded = Date()
    }
}

// MARK: - Settings

enum OptimizationLevel: String, Codable, CaseIterable {
    case concise = "Concise"
    case balanced = "Balanced"
    case detailed = "Detailed"

    var instruction: String {
        switch self {
        case .concise:
            return "Be extremely concise. Remove all unnecessary language. Keep only essential requirements and technical details."
        case .balanced:
            return "Balance clarity with efficiency. Remove filler and repetition but preserve context and nuance."
        case .detailed:
            return "Preserve more context and detail. Elaborate complex tasks. Keep supporting information that aids understanding."
        }
    }
}

enum InsertionMode: String, Codable, CaseIterable {
    case autoPaste = "Auto Paste"
    case copyOnly = "Copy Only"

    // Saved settings may still hold the removed "Preview" mode. Fall back to copying
    // instead of failing the decode, which would reset every setting.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = InsertionMode(rawValue: raw) ?? .copyOnly
    }
}

enum HUDPosition: String, Codable, CaseIterable {
    case bottomCenter = "Bottom Center"
    case topCenter = "Top Center"
    case bottomRight = "Bottom Right"
}

struct AppSettings: Codable, Equatable {
    var apiEndpoint: String
    var model: String
    var temperature: Double
    var maxTokens: Int
    var whisperModel: String
    var recordingMode: RecordingMode
    var optimizationLevel: OptimizationLevel
    var insertionMode: InsertionMode
    var activeProfileType: PromptProfileType
    var historyEnabled: Bool
    var autoDetectApp: Bool
    var hudPosition: HUDPosition
    var customProfileInstructions: String

    static let `default` = AppSettings(
        apiEndpoint: "https://api.deepseek.com",
        model: "deepseek-flash",
        temperature: 0.3,
        maxTokens: 2048,
        whisperModel: "small",
        recordingMode: .hold,
        optimizationLevel: .balanced,
        insertionMode: .autoPaste,
        activeProfileType: .general,
        historyEnabled: true,
        autoDetectApp: true,
        hudPosition: .bottomCenter,
        customProfileInstructions: ""
    )
}

// MARK: - Reconstruction Result

struct ReconstructionResult {
    let prompt: String
    let tokenUsage: TokenUsage?
}

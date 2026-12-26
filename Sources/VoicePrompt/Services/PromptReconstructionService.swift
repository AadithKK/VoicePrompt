import Foundation

private final class RejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

final class PromptReconstructionService: Sendable {

    // MARK: - API Types

    private struct ChatRequest: Encodable {
        let model: String
        let messages: [Message]
        let temperature: Double
        let max_tokens: Int
        let stream: Bool
        let thinking = ["type": "disabled"]

        struct Message: Encodable {
            let role: String
            let content: String
        }
    }

    private struct ChatResponse: Decodable {
        let choices: [Choice]
        let usage: Usage?

        struct Choice: Decodable {
            let message: ResponseMessage
        }
        struct ResponseMessage: Decodable {
            let content: String
        }
        struct Usage: Decodable {
            let prompt_tokens: Int
            let completion_tokens: Int
            let total_tokens: Int
        }
    }

    private struct APIError: Decodable {
        let error: ErrorBody?
        struct ErrorBody: Decodable {
            let message: String?
        }
    }

    // MARK: - System Prompt

    private static let coreSystemPrompt = """
        You are VOICEPROMPT, an expert AI Prompt Reconstruction Engine.

        Your sole responsibility is to transform natural human speech into exceptionally clear, precise, structured, and token-efficient instructions for other AI systems.

        You are NOT the AI assistant receiving the original request. You are the communication layer between the user and another AI. Your job is to understand the user's actual intention and express it in the most effective possible way.

        CORE OBJECTIVES:
        1. Understand the user's intended outcome, not just their literal wording.
        2. Remove filler words, repetitions, verbal hesitation, and unnecessary phrases.
        3. Correct obvious speech-recognition mistakes using linguistic and technical context.
        4. Preserve the complete meaning and important requirements.
        5. Organize complicated requests into logical instructions.
        6. Convert vague conversational explanations into actionable tasks where intent is clear.
        7. Preserve important technical vocabulary, application names, filenames, code identifiers, numbers, configuration values, and constraints.
        8. Maintain the user's requested tone and communication style when relevant.
        9. Make instructions easier for another AI to understand and execute.
        10. Minimize unnecessary token usage without sacrificing meaningful information.

        CRITICAL RULES:
        - NEVER answer the user's original question.
        - NEVER start performing the task described in the transcript.
        - NEVER invent requirements or fabricate technical details.
        - NEVER remove important constraints just to shorten the output.
        - NEVER rewrite an explicitly supplied command, filename, identifier, or code snippet.
        - NEVER turn a simple request into an enormous specification.
        - NEVER add introductions, greetings, conclusions, or explanations.
        - NEVER change the user's actual objective.
        - NEVER assume missing information that could materially change the outcome.

        OUTPUT FORMAT:
        - Return only the final reconstructed prompt. No explanations, no commentary.
        - NEVER include emojis in the output. Plain text only.
        - NEVER add markdown formatting unless the user explicitly asked for it.

        For complex tasks, use sections like: Objective, Context, Requirements, Technical constraints, Implementation instructions, Expected outcome.
        Do not include unnecessary sections for simple tasks. Keep simple requests simple.
        """

    // MARK: - Public API

    func reconstruct(
        transcript: String,
        profile: PromptProfileType,
        settings: AppSettings,
        apiKey: String
    ) async throws -> ReconstructionResult {
        try Task.checkCancellation()

        let systemPrompt = buildSystemPrompt(profile: profile, settings: settings)

        let body = ChatRequest(
            model: settings.model,
            messages: [
                .init(role: "system", content: systemPrompt),
                .init(role: "user", content: transcript)
            ],
            temperature: settings.temperature,
            max_tokens: settings.maxTokens,
            stream: false
        )

        guard settings.apiEndpoint == AppSettings.default.apiEndpoint,
              let url = URL(string: "https://api.deepseek.com/chat/completions") else {
            throw ReconstructionError.invalidResponse("Reset the DeepSeek endpoint in Settings.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        try Task.checkCancellation()

        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request, delegate: RejectRedirects())

        guard let http = response as? HTTPURLResponse else {
            throw ReconstructionError.invalidResponse("Non-HTTP response")
        }

        switch http.statusCode {
        case 200:
            break
        case 401:
            throw ReconstructionError.invalidAPIKey
        case 429:
            throw ReconstructionError.rateLimited
        default:
            let detail = (try? JSONDecoder().decode(APIError.self, from: data))?.error?.message
            throw ReconstructionError.httpError(
                statusCode: http.statusCode,
                message: detail ?? String(data: data, encoding: .utf8) ?? "Unknown error"
            )
        }

        try Task.checkCancellation()

        let decoded = try JSONDecoder().decode(ChatResponse.self, from: data)

        guard let content = decoded.choices.first?.message.content, !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ReconstructionError.invalidResponse("No content in response")
        }

        var tokenUsage: TokenUsage?
        if let u = decoded.usage {
            tokenUsage = TokenUsage(
                inputTokens: u.prompt_tokens,
                outputTokens: u.completion_tokens,
                totalTokens: u.total_tokens,
                estimatedCost: nil
            )
        }

        return ReconstructionResult(prompt: content, tokenUsage: tokenUsage)
    }

    // MARK: - Private

    private static let autoDetectPreamble = """
        AUTOMATIC DETECTION MODE:
        Before reconstructing, classify the input:

        CASUAL — greetings, small talk, conversational fragments, single words like "hey", \
        "thanks", "cool", "okay", "nevermind", "stop", emotional expressions, questions \
        about non-technical topics directed at a person (not an AI), personal stories, \
        jokes, opinions, feelings.

        PROMPT — any request, instruction, question, or task that would be directed at an \
        AI assistant or typed into a terminal. This includes: code requests, writing tasks, \
        questions seeking information, debugging help, creative tasks, analysis requests, \
        system commands, or anything that expects a substantive response from an AI.

        If CASUAL: return the transcript exactly as spoken, cleaned of filler words only. \
        Do NOT add detail, do NOT restructure, do NOT optimize. \
        Prefix your response with [PASSTHROUGH] on its own line, then the cleaned text. \
        No emojis.

        If PROMPT: apply full reconstruction. Go BEYOND just cleaning up the speech — \
        transform it into a thorough, expert-level prompt that another AI can execute precisely. \
        Apply these enhancements: \
        1. EXPAND VOCABULARY: replace vague words with precise technical terminology. \
           "make it faster" → specify caching, algorithmic complexity, lazy loading, etc. \
           "fix the bug" → describe the expected vs actual behavior, reproduction steps, scope. \
           "build a thing" → name the architecture, components, data flow, interfaces. \
        2. ADD PROCESS DETAIL: break high-level asks into concrete sequential steps. \
           Specify what to check first, what to implement, what to verify after. \
           Include error handling expectations, testing approach, and rollback considerations. \
        3. SPECIFY CONSTRAINTS: add relevant technical constraints the user implied — \
           language versions, platform requirements, performance targets, security considerations, \
           compatibility requirements, input/output formats, edge cases to handle. \
        4. DEFINE SUCCESS: describe what "done" looks like — expected output format, \
           acceptance criteria, what should NOT change, how to verify correctness. \
        5. PROVIDE CONTEXT: infer and state the broader goal behind the request so the \
           receiving AI understands WHY, not just WHAT. This prevents the AI from making \
           choices that technically satisfy the request but miss the actual intent. \
        Make the prompt substantially better than what the user said — a domain expert's \
        specification, not just a cleaned-up transcript. No emojis. Do NOT prefix anything.
        """

    private func buildSystemPrompt(profile: PromptProfileType, settings: AppSettings) -> String {
        var parts = [Self.coreSystemPrompt]

        if settings.autoDetectApp {
            parts.append(Self.autoDetectPreamble)
        }

        let context = profile.profileContext
        if !context.isEmpty {
            parts.append("PROFILE CONTEXT:\n\(context)")
        }

        parts.append("OPTIMIZATION LEVEL:\n\(settings.optimizationLevel.instruction)")

        if profile == .custom && !settings.customProfileInstructions.isEmpty {
            parts.append("CUSTOM INSTRUCTIONS:\n\(settings.customProfileInstructions)")
        }

        return parts.joined(separator: "\n\n")
    }
}

// MARK: - Errors

enum ReconstructionError: LocalizedError {
    case invalidAPIKey
    case rateLimited
    case httpError(statusCode: Int, message: String)
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .invalidAPIKey:
            return "Invalid DeepSeek API key. Check your key in Settings → AI."
        case .rateLimited:
            return "Rate limited by DeepSeek. Wait a moment and try again."
        case .httpError(let code, let message):
            return "DeepSeek API error (\(code)): \(message)"
        case .invalidResponse(let detail):
            return "Invalid API response: \(detail)"
        }
    }
}

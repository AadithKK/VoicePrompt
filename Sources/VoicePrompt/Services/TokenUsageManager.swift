import Foundation

@MainActor
final class TokenUsageManager: ObservableObject {
    private enum Key {
        static let prefix = "com.voiceprompt.tokens."
        static let input = prefix + "input"
        static let output = prefix + "output"
        static let prompts = prefix + "prompts"
        static let cost = prefix + "cost"
    }

    @Published var totalInputTokens: Int
    @Published var totalOutputTokens: Int
    @Published var totalPrompts: Int
    @Published var totalEstimatedCost: Double

    var totalTokens: Int { totalInputTokens + totalOutputTokens }
    var averageTokensPerPrompt: Int { totalTokens / max(totalPrompts, 1) }

    init() {
        let d = UserDefaults.standard
        totalInputTokens = d.integer(forKey: Key.input)
        totalOutputTokens = d.integer(forKey: Key.output)
        totalPrompts = d.integer(forKey: Key.prompts)
        totalEstimatedCost = d.double(forKey: Key.cost)
    }

    func record(_ usage: TokenUsage) {
        totalInputTokens += usage.inputTokens
        totalOutputTokens += usage.outputTokens
        totalPrompts += 1
        totalEstimatedCost += usage.estimatedCost ?? 0
        persist()
    }

    func reset() {
        totalInputTokens = 0
        totalOutputTokens = 0
        totalPrompts = 0
        totalEstimatedCost = 0
        persist()
    }

    private func persist() {
        let d = UserDefaults.standard
        d.set(totalInputTokens, forKey: Key.input)
        d.set(totalOutputTokens, forKey: Key.output)
        d.set(totalPrompts, forKey: Key.prompts)
        d.set(totalEstimatedCost, forKey: Key.cost)
    }
}

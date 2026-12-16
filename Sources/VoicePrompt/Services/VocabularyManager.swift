import Foundation

@MainActor
final class VocabularyManager: ObservableObject {
    @Published var entries: [VocabularyEntry] = []

    private let fileURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("VoicePrompt")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("vocabulary.json")
        self.entries = load()
    }

    // MARK: - Corrections

    func applyCorrections(to text: String) -> String {
        var result = text
        for entry in entries where entry.isEnabled {
            // Try word-boundary regex first
            if let regex = try? NSRegularExpression(
                pattern: "\\b\(NSRegularExpression.escapedPattern(for: entry.original))\\b",
                options: .caseInsensitive
            ) {
                result = regex.stringByReplacingMatches(
                    in: result,
                    range: NSRange(result.startIndex..., in: result),
                    withTemplate: NSRegularExpression.escapedTemplate(for: entry.corrected)
                )
            } else {
                // Fallback: simple case-insensitive replacement
                result = result.replacingOccurrences(
                    of: entry.original,
                    with: entry.corrected,
                    options: .caseInsensitive
                )
            }
        }
        return result
    }

    // MARK: - Auto-Learn

    func learnCorrections(original: String, corrected: String) {
        let origWords = Set(original.lowercased().components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty })
        let existingOriginals = Set(entries.map { $0.original.lowercased() })

        // Find capitalized/technical terms in the corrected output that differ from the original
        let correctedWords = corrected.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        for word in correctedWords {
            let lower = word.lowercased()
            guard word != lower || word.contains("-") || word.contains("_") else { continue }
            guard !origWords.contains(word) else { continue }
            guard !existingOriginals.contains(lower) else { continue }
            // If the lowercase version appeared in original but the cased version is different, learn it
            if origWords.contains(lower) && lower != word {
                add(VocabularyEntry(original: lower, corrected: word))
            }
        }
    }

    // MARK: - CRUD

    func add(_ entry: VocabularyEntry) {
        entries.append(entry)
        persist()
    }

    func remove(id: UUID) {
        entries.removeAll { $0.id == id }
        persist()
    }

    func update(_ entry: VocabularyEntry) {
        guard let idx = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[idx] = entry
        persist()
    }

    // MARK: - Storage

    private func load() -> [VocabularyEntry] {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode([VocabularyEntry].self, from: data),
              !saved.isEmpty
        else {
            let defaults = Self.defaultEntries
            if let encoded = try? JSONEncoder().encode(defaults) {
                try? encoded.write(to: fileURL, options: .atomic)
            }
            return defaults
        }
        return saved
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    // MARK: - Defaults

    private static let defaultEntries: [VocabularyEntry] = [
        VocabularyEntry(original: "cloud flare", corrected: "Cloudflare"),
        VocabularyEntry(original: "deep seek", corrected: "DeepSeek"),
        VocabularyEntry(original: "chat g p t", corrected: "ChatGPT"),
        VocabularyEntry(original: "g p t", corrected: "GPT"),
        VocabularyEntry(original: "claude code", corrected: "Claude Code"),
        VocabularyEntry(original: "swift u i", corrected: "SwiftUI"),
        VocabularyEntry(original: "x code", corrected: "Xcode"),
        VocabularyEntry(original: "whisper kit", corrected: "WhisperKit"),
        VocabularyEntry(original: "co-deck", corrected: "Codex"),
        VocabularyEntry(original: "codex", corrected: "Codex"),
        VocabularyEntry(original: "supra base", corrected: "Supabase"),
    ]
}

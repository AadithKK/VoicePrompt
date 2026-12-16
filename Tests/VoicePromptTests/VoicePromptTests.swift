import XCTest
@testable import VoicePrompt

// MARK: - VocabularyManagerTests

@MainActor
final class VocabularyManagerTests: XCTestCase {

    var manager: VocabularyManager!

    override func setUp() {
        super.setUp()
        manager = VocabularyManager()
        // Start clean: remove all loaded entries
        for entry in manager.entries {
            manager.remove(id: entry.id)
        }
    }

    func testApplyCorrectionsReplacesKnownPhrase() {
        manager.add(VocabularyEntry(original: "cloud flare", corrected: "Cloudflare"))
        let result = manager.applyCorrections(to: "Deploy to cloud flare workers")
        XCTAssertEqual(result, "Deploy to Cloudflare workers")
    }

    func testApplyCorrectionsIsCaseInsensitive() {
        manager.add(VocabularyEntry(original: "deep seek", corrected: "DeepSeek"))
        let result = manager.applyCorrections(to: "Use Deep Seek for the API call")
        XCTAssertEqual(result, "Use DeepSeek for the API call")
    }

    func testAddAndRemoveEntry() {
        let entry = VocabularyEntry(original: "test word", corrected: "TestWord")
        manager.add(entry)
        XCTAssertTrue(manager.entries.contains(where: { $0.id == entry.id }))

        manager.remove(id: entry.id)
        XCTAssertFalse(manager.entries.contains(where: { $0.id == entry.id }))
    }

    func testDisabledEntriesAreSkipped() {
        var entry = VocabularyEntry(original: "skip me", corrected: "SKIPPED")
        entry.isEnabled = false
        manager.add(entry)
        let result = manager.applyCorrections(to: "Please skip me here")
        XCTAssertEqual(result, "Please skip me here")
    }

    func testMultipleCorrectionsApplied() {
        manager.add(VocabularyEntry(original: "g p t", corrected: "GPT"))
        manager.add(VocabularyEntry(original: "swift u i", corrected: "SwiftUI"))
        let result = manager.applyCorrections(to: "Use g p t with swift u i")
        XCTAssertEqual(result, "Use GPT with SwiftUI")
    }
}

// MARK: - PromptHistoryManagerTests

@MainActor
final class PromptHistoryManagerTests: XCTestCase {

    var manager: PromptHistoryManager!

    override func setUp() {
        super.setUp()
        manager = PromptHistoryManager()
        manager.clearAll()
    }

    override func tearDown() {
        manager.clearAll()
        super.tearDown()
    }

    private func makeRecord(transcript: String = "hello world", prompt: String = "Greet the world") -> PromptRecord {
        PromptRecord(
            id: UUID(),
            date: Date(),
            originalTranscript: transcript,
            optimizedPrompt: prompt,
            profileUsed: .general,
            tokenUsage: TokenUsage(inputTokens: 10, outputTokens: 20, totalTokens: 30, estimatedCost: 0.001),
            durationSeconds: 2.5
        )
    }

    func testSaveAndRetrieve() {
        let record = makeRecord()
        manager.save(record)
        XCTAssertEqual(manager.records.count, 1)
        XCTAssertEqual(manager.records.first?.id, record.id)
    }

    func testDelete() {
        let record = makeRecord()
        manager.save(record)
        manager.delete(id: record.id)
        XCTAssertTrue(manager.records.isEmpty)
    }

    func testClearAll() {
        manager.save(makeRecord())
        manager.save(makeRecord(transcript: "second"))
        manager.clearAll()
        XCTAssertTrue(manager.records.isEmpty)
    }

    func testSearch() {
        manager.save(makeRecord(transcript: "deploy the cloudflare worker", prompt: "Deploy Cloudflare Worker"))
        manager.save(makeRecord(transcript: "fix the bug", prompt: "Fix the null pointer bug"))
        let results = manager.search(query: "cloudflare")
        XCTAssertEqual(results.count, 1)
        XCTAssertTrue(results.first!.originalTranscript.lowercased().contains("cloudflare"))
    }

    func testSearchMatchesOptimizedPrompt() {
        manager.save(makeRecord(transcript: "something", prompt: "Refactor the SwiftUI views"))
        let results = manager.search(query: "swiftui")
        XCTAssertEqual(results.count, 1)
    }

    func testNewestFirst() {
        let first = makeRecord(transcript: "first")
        let second = makeRecord(transcript: "second")
        manager.save(first)
        manager.save(second)
        XCTAssertEqual(manager.records.first?.originalTranscript, "second")
    }
}

// MARK: - TokenUsageManagerTests

@MainActor
final class TokenUsageManagerTests: XCTestCase {

    var manager: TokenUsageManager!

    override func setUp() {
        super.setUp()
        manager = TokenUsageManager()
        manager.reset()
    }

    override func tearDown() {
        manager.reset()
        super.tearDown()
    }

    func testRecordAccumulatesTotals() {
        let usage1 = TokenUsage(inputTokens: 100, outputTokens: 50, totalTokens: 150, estimatedCost: 0.01)
        let usage2 = TokenUsage(inputTokens: 200, outputTokens: 80, totalTokens: 280, estimatedCost: 0.02)
        manager.record(usage1)
        manager.record(usage2)
        XCTAssertEqual(manager.totalInputTokens, 300)
        XCTAssertEqual(manager.totalOutputTokens, 130)
        XCTAssertEqual(manager.totalPrompts, 2)
        XCTAssertEqual(manager.totalEstimatedCost, 0.03, accuracy: 0.0001)
    }

    func testResetZerosEverything() {
        manager.record(TokenUsage(inputTokens: 500, outputTokens: 200, totalTokens: 700, estimatedCost: 0.05))
        manager.reset()
        XCTAssertEqual(manager.totalInputTokens, 0)
        XCTAssertEqual(manager.totalOutputTokens, 0)
        XCTAssertEqual(manager.totalPrompts, 0)
        XCTAssertEqual(manager.totalEstimatedCost, 0)
    }

    func testTotalTokensComputed() {
        manager.record(TokenUsage(inputTokens: 100, outputTokens: 50, totalTokens: 150, estimatedCost: nil))
        XCTAssertEqual(manager.totalTokens, 150)
    }

    func testNilCostTreatedAsZero() {
        manager.record(TokenUsage(inputTokens: 10, outputTokens: 5, totalTokens: 15, estimatedCost: nil))
        XCTAssertEqual(manager.totalEstimatedCost, 0)
    }
}

// MARK: - SettingsManagerTests

@MainActor
final class SettingsManagerTests: XCTestCase {

    func testDefaultSettings() {
        let defaults = AppSettings.default
        XCTAssertEqual(defaults.apiEndpoint, "https://api.deepseek.com")
        XCTAssertEqual(defaults.model, "deepseek-chat")
        XCTAssertEqual(defaults.temperature, 0.3)
        XCTAssertEqual(defaults.maxTokens, 2048)
        XCTAssertEqual(defaults.whisperModel, "base")
        XCTAssertEqual(defaults.recordingMode, .hold)
        XCTAssertEqual(defaults.optimizationLevel, .balanced)
        XCTAssertEqual(defaults.insertionMode, .autoPaste)
        XCTAssertEqual(defaults.activeProfileType, .general)
        XCTAssertFalse(defaults.useAlternativeShortcut)
        XCTAssertTrue(defaults.historyEnabled)
        XCTAssertFalse(defaults.autoDetectApp)
        XCTAssertEqual(defaults.hudPosition, .bottomCenter)
        XCTAssertEqual(defaults.customProfileInstructions, "")
    }

    func testSettingsRoundTrip() throws {
        var settings = AppSettings.default
        settings.model = "deepseek-coder"
        settings.temperature = 0.7
        settings.optimizationLevel = .concise

        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)

        XCTAssertEqual(decoded.model, "deepseek-coder")
        XCTAssertEqual(decoded.temperature, 0.7)
        XCTAssertEqual(decoded.optimizationLevel, .concise)
    }
}

// MARK: - KeychainServiceTests

final class KeychainServiceTests: XCTestCase {

    let keychain = KeychainService()
    let testKey = "com.voiceprompt.test.key-\(UUID().uuidString)"

    override func tearDown() {
        try? keychain.delete(testKey)
        super.tearDown()
    }

    func testSetAndGet() throws {
        try keychain.set(testKey, value: "sk-test-secret-123")
        let retrieved = keychain.get(testKey)
        XCTAssertEqual(retrieved, "sk-test-secret-123")
    }

    func testDelete() throws {
        try keychain.set(testKey, value: "to-be-deleted")
        try keychain.delete(testKey)
        XCTAssertNil(keychain.get(testKey))
    }

    func testGetReturnsNilForMissingKey() {
        XCTAssertNil(keychain.get("com.voiceprompt.nonexistent.\(UUID().uuidString)"))
    }

    func testOverwriteExistingKey() throws {
        try keychain.set(testKey, value: "original")
        try keychain.set(testKey, value: "updated")
        XCTAssertEqual(keychain.get(testKey), "updated")
    }
}

// MARK: - ModelTests

final class ModelTests: XCTestCase {

    func testPromptProfileContextNotEmpty() {
        for profile in PromptProfileType.allCases where profile != .custom {
            XCTAssertFalse(profile.profileContext.isEmpty, "\(profile.rawValue) should have context")
        }
    }

    func testCustomProfileContextIsEmpty() {
        XCTAssertTrue(PromptProfileType.custom.profileContext.isEmpty)
    }

    func testOptimizationLevelInstructionNotEmpty() {
        for level in OptimizationLevel.allCases {
            XCTAssertFalse(level.instruction.isEmpty, "\(level.rawValue) should have an instruction")
        }
    }

    func testPromptRecordCodable() throws {
        let record = PromptRecord(
            id: UUID(),
            date: Date(),
            originalTranscript: "test",
            optimizedPrompt: "Test prompt",
            profileUsed: .claudeCode,
            tokenUsage: TokenUsage(inputTokens: 10, outputTokens: 20, totalTokens: 30, estimatedCost: 0.001),
            durationSeconds: 1.5
        )
        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(PromptRecord.self, from: data)
        XCTAssertEqual(decoded.id, record.id)
        XCTAssertEqual(decoded.optimizedPrompt, "Test prompt")
        XCTAssertEqual(decoded.profileUsed, .claudeCode)
    }

    func testVocabularyEntryCodable() throws {
        let entry = VocabularyEntry(original: "test", corrected: "Test")
        let data = try JSONEncoder().encode(entry)
        let decoded = try JSONDecoder().decode(VocabularyEntry.self, from: data)
        XCTAssertEqual(decoded.original, "test")
        XCTAssertEqual(decoded.corrected, "Test")
        XCTAssertTrue(decoded.isEnabled)
    }
}

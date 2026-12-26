import Foundation
import Combine

@MainActor
final class SettingsManager: ObservableObject {
    static let shared = SettingsManager()

    private static let defaultsKey = "com.voiceprompt.settings"
    private static let migrationKey = "com.voiceprompt.migrated-whisper-model-v1"

    @Published var current: AppSettings {
        didSet { save() }
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
           var decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            if !UserDefaults.standard.bool(forKey: Self.migrationKey) {
                if decoded.whisperModel == "base" || decoded.whisperModel == "large-v3" {
                    decoded.whisperModel = "small"
                }
                UserDefaults.standard.set(true, forKey: Self.migrationKey)
            }
            if ["deepseek-chat", "deepseek-reasoner"].contains(decoded.model) {
                decoded.model = "deepseek-flash"
            }
            current = decoded
        } else {
            current = .default
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(current) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }
}

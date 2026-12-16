import Foundation

struct KeychainService {
    private let dir: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        dir = appSupport.appendingPathComponent("VoicePrompt").appendingPathComponent("secrets")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // Owner-only permissions
        try? (dir as NSURL).setResourceValue(URLFileProtection.complete, forKey: .fileProtectionKey)
        chmod(dir.path, 0o700)
    }

    private func fileURL(_ key: String) -> URL {
        dir.appendingPathComponent(key)
    }

    func get(_ key: String) -> String? {
        let url = fileURL(key)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func set(_ key: String, value: String) throws {
        guard let data = value.data(using: .utf8) else {
            throw KeychainError.encodingFailed
        }
        let url = fileURL(key)
        try data.write(to: url, options: .atomic)
        chmod(url.path, 0o600)
    }

    func delete(_ key: String) throws {
        let url = fileURL(key)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }
}

enum KeychainError: LocalizedError {
    case encodingFailed
    case osstatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "Failed to encode value as UTF-8"
        case .osstatus(let code):
            return "Storage error \(code)"
        }
    }
}

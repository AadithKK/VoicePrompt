import Foundation
import Security

struct KeychainService {
    private func query(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.voiceprompt.app",
            kSecAttrAccount as String: key
        ]
    }

    private func legacy(_ key: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VoicePrompt/secrets").appendingPathComponent(key)
    }

    func get(_ key: String) -> String? {
        var search = query(key)
        search[kSecReturnData as String] = true
        search[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func set(_ key: String, value: String) throws {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains(where: { $0.isWhitespace }) else {
            throw KeychainError.invalidKey
        }
        let search = query(key)
        let attrs = [kSecValueData as String: Data(clean.utf8)]
        var status = SecItemUpdate(search as CFDictionary, attrs as CFDictionary)
        if status == errSecItemNotFound {
            var entry = search
            entry[kSecValueData as String] = Data(clean.utf8)
            status = SecItemAdd(entry as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainError.osstatus(status) }
        try removeLegacy(key)
    }

    private func removeLegacy(_ key: String) throws {
        let path = legacy(key)
        if FileManager.default.fileExists(atPath: path.path) {
            try FileManager.default.removeItem(at: path)
        }
    }

    func delete(_ key: String) throws {
        let status = SecItemDelete(query(key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.osstatus(status)
        }
        try removeLegacy(key)
    }
}

enum KeychainError: LocalizedError {
    case invalidKey
    case osstatus(OSStatus)
    var errorDescription: String? {
        switch self {
        case .invalidKey: return "Enter a key without spaces."
        case .osstatus(let code): return "Keychain error \(code)"
        }
    }
}

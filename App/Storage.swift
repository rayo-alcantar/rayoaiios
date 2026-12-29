import Foundation
import Security
import RayoCore

enum Credential {
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: Bundle.main.bundleIdentifier ?? "RayoAI",
         kSecAttrAccount as String: "Gemini"]
    }

    static func read() throws -> String {
        var lookup = query
        lookup[kSecReturnData as String] = true
        var value: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &value)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let data = value as? Data,
              let text = String(data: data, encoding: .utf8) else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return text
    }

    static func save(_ key: String) throws {
        var status: OSStatus
        if key.isEmpty {
            status = SecItemDelete(query as CFDictionary)
            if status == errSecItemNotFound { return }
        } else {
            let attributes: [String: Any] = [
                kSecValueData as String: Data(key.utf8),
                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            ]
            status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
            if status == errSecItemNotFound {
                status = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
            }
        }
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}

actor Archive {
    private func directory() throws -> URL {
        var url = URL.applicationSupportDirectory.appending(path: "Conversations")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
        return url
    }

    func list() throws -> [Conversation] {
        let files = try FileManager.default.contentsOfDirectory(at: directory(), includingPropertiesForKeys: nil)
        return try files.filter { $0.pathExtension == "json" }.map {
            try JSONDecoder().decode(Conversation.self, from: Data(contentsOf: $0))
        }.sorted { $0.updated > $1.updated }
    }

    func save(_ chat: Conversation) throws {
        let file = try directory().appending(path: chat.id.uuidString + ".json")
        try JSONEncoder().encode(chat).write(to: file, options: [.atomic, .completeFileProtection])
    }

    func delete(_ chat: Conversation) throws {
        try FileManager.default.removeItem(at: directory().appending(path: chat.id.uuidString + ".json"))
    }
}

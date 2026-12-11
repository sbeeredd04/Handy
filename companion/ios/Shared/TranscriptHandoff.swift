import Foundation
import Security

/// Both signed targets can read this single item. Only the containing app saves it.
enum TranscriptHandoff {
    struct Entry: Codable {
        let text: String
        let expires: Date
    }

    enum HandoffError: Error { case unavailable, empty }

    private static func item(_ account: String) throws -> [String: Any] {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "HandyHandoffGroup") as? String,
              !group.isEmpty else { throw HandoffError.unavailable }
        return [kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: "HandyPhone.KeyboardTranscript",
                kSecAttrAccount as String: account,
                kSecAttrAccessGroup as String: group,
                kSecAttrSynchronizable as String: false]
    }

    static func save(_ text: String, at now: Date = Date(), account: String = "latest") throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw HandoffError.empty }
        let entry = Entry(text: text, expires: now.addingTimeInterval(600))
        let query = try item(account)
        let attributes: [String: Any] = [
            kSecValueData as String: try JSONEncoder().encode(entry),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        var result = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
        if result == errSecDuplicateItem {
            result = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        }
        guard result == errSecSuccess else { throw HandoffError.unavailable }
    }

    static func latest(at now: Date = Date(), account: String = "latest") -> Entry? {
        guard var query = try? item(account) else { return nil }
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let entry = try? JSONDecoder().decode(Entry.self, from: data),
              entry.expires > now, !entry.text.isEmpty else { return nil }
        return entry
    }

    static func clear(account: String = "latest") throws {
        let result = SecItemDelete(try item(account) as CFDictionary)
        guard result == errSecSuccess || result == errSecItemNotFound else { throw HandoffError.unavailable }
    }

    static func purgeExpired() {
        if latest() == nil { try? clear() }
    }
}

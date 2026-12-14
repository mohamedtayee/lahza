import Foundation
import LahzaCore
import Security

/// Stores the user's API keys in the login keychain, one per provider.
enum KeychainStore {
    private static let service = Bundle.main.bundleIdentifier ?? "dev.lahza.Lahza"

    static func readAPIKey(for provider: Provider) -> String? {
        var query = baseQuery(for: provider)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    /// Saves the key, or removes it when `key` is empty.
    /// - Returns: Whether the keychain accepted the change.
    @discardableResult
    static func saveAPIKey(_ key: String, for provider: Provider) -> Bool {
        let baseQuery = baseQuery(for: provider)
        SecItemDelete(baseQuery as CFDictionary)
        guard !key.isEmpty else { return true }

        var attributes = baseQuery
        attributes[kSecValueData as String] = Data(key.utf8)
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess
    }

    private static func baseQuery(for provider: Provider) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "\(provider.rawValue)-api-key",
        ]
    }
}

internal import Foundation
import Security

/// Small secrets in the Keychain, readable after the first unlock so background sync can use them (MOBILE §4).
/// Not UserDefaults: that plist is unencrypted in device backups.
enum Keychain {
    private static let service = "tripbunch"

    static func read(_ key: String) -> Data? {
        var result: AnyObject?
        let status = SecItemCopyMatching(query(key).merging([
            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne,
        ]) { $1 } as CFDictionary, &result)
        return status == errSecSuccess ? result as? Data : nil
    }

    /// nil deletes the item.
    static func write(_ key: String, _ data: Data?) {
        SecItemDelete(query(key) as CFDictionary)
        guard let data else { return }
        SecItemAdd(query(key).merging([
            kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]) { $1 } as CFDictionary, nil)
    }

    private static func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: key]
    }
}

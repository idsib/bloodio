import Foundation
import Security

/// Keep arbitrary manifest paths and query strings out of user defaults.
/// A custom install owns one keychain item; removing it deletes that item.
struct Installation: Codable {
    let key: String
    let name: String
    let host: String

    private static let presets = [Addon.cinemeta, Addon.openSubtitles]
    private static let storeKey = "installedAddons"

    static func saved(in defaults: UserDefaults) -> [Self] {
        guard let data = defaults.data(forKey: storeKey) else { return [] }
        return (try? JSONDecoder().decode([Self].self, from: data)) ?? []
    }

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "io.github.idsib.bloodio.addon",
            kSecAttrAccount as String: key,
        ]
    }

    static func install(_ addon: Addon, in defaults: UserDefaults) throws -> Self {
        let link = addon.url.absoluteString
        let preset = presets.contains(link)
        let record = Self(key: preset ? link : UUID().uuidString, name: addon.name, host: addon.url.host ?? "")
        let updated = try JSONEncoder().encode(saved(in: defaults) + [record])
        if !preset {
            var item = record.query
            item[kSecValueData as String] = Data(link.utf8)
            item[kSecAttrLabel as String] = "Bloodio addon · \(record.host)"
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw ClientError.storage }
        }
        defaults.set(updated, forKey: storeKey)
        return record
    }

    func address() throws -> URL {
        if Self.presets.contains(key) { return try Address.manifest(key) }
        var item = query
        item[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess, let bytes = result as? Data,
            let text = String(data: bytes, encoding: .utf8)
        else { throw ClientError.storage }
        return try Address.manifest(text)
    }

    func remove(from defaults: UserDefaults) throws {
        let updated = try JSONEncoder().encode(Self.saved(in: defaults).filter { $0.key != key })
        if !Self.presets.contains(key) {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw ClientError.storage }
        }
        defaults.set(updated, forKey: Self.storeKey)
    }
}

import Foundation
import Security

/// Keep arbitrary manifest paths and query strings out of user defaults.
/// A custom install owns one keychain item; removing it deletes that item.
struct Installation: Codable {
    let key: String
    let name: String
    let host: String

    private static let presets = [Addon.cinemeta, Addon.openSubtitles, Addon.kitsu]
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

    static func install(_ addon: Addon, in defaults: UserDefaults, replacing old: Self? = nil) throws -> Self {
        let link = addon.url.absoluteString
        let preset = presets.contains(link)
        let existing = saved(in: defaults)
        let replaceKey = old.flatMap { presets.contains($0.key) ? nil : $0.key }
        let record = Self(
            key: preset ? link : replaceKey ?? UUID().uuidString, name: addon.name, host: addon.url.host ?? "")
        var records = existing
        if let old {
            guard let index = existing.firstIndex(where: { $0.key == old.key }) else { throw ClientError.storage }
            records[index] = record
        } else {
            records.append(record)
        }
        let updated = try JSONEncoder().encode(records)
        if !preset {
            let values = [
                kSecValueData as String: Data(link.utf8) as Any,
                kSecAttrLabel as String: "Bloodio addon · \(record.host)",
            ]
            let status =
                replaceKey == nil
                ? errSecItemNotFound : SecItemUpdate(record.query as CFDictionary, values as CFDictionary)
            if status == errSecItemNotFound {
                let item = record.query.merging(values) { _, value in value }
                guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw ClientError.storage }
            } else if status != errSecSuccess {
                throw ClientError.storage
            }
        } else if replaceKey != nil, let old {
            let status = SecItemDelete(old.query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw ClientError.storage }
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

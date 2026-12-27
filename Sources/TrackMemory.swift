import CryptoKit
import Foundation
import Security

private func fingerprint(_ value: String) -> String {
    Data(SHA256.hash(data: Data(value.utf8))).base64EncodedString()
}

struct SavedSubtitle: Codable {
    let item, address, id, provider, language, display: String
    let manifest: String?

    init(_ subtitle: Subtitle, itemID: String) {
        item = fingerprint(itemID)
        address = fingerprint(subtitle.url.absoluteString)
        id = fingerprint(subtitle.id)
        provider = subtitle.provider.contains("://") ? "" : subtitle.provider
        language = subtitle.language.contains("://") ? "unknown" : subtitle.language
        display = subtitle.display.contains("://") ? "" : subtitle.display
        manifest = subtitle.manifest.map { fingerprint($0.absoluteString) }
    }

    func belongs(to itemID: String) -> Bool { !itemID.isEmpty && item == fingerprint(itemID) }

    func restore(_ items: [Subtitle], loading: Bool) -> Subtitle? {
        func sameProvider(_ sub: Subtitle) -> Bool {
            provider.isEmpty || sub.provider.caseInsensitiveCompare(provider) == .orderedSame
        }
        if let match = items.first(where: { fingerprint($0.url.absoluteString) == address }) { return match }
        if let match = items.first(where: { sameProvider($0) && fingerprint($0.id) == id }) { return match }
        let matches = items.filter { $0.matches(language) }
        let same = matches.filter(sameProvider)
        if loading && same.isEmpty { return nil }
        let pool = same.isEmpty ? matches : same
        return pool.first { $0.display.caseInsensitiveCompare(display) == .orderedSame } ?? pool.first
    }

    func activeProvider(_ context: PlaybackContext) -> Addon? {
        context.library.addons.first {
            fingerprint($0.url.absoluteString) == manifest
                && $0.endpoint("subtitles", context.type, context.videoID) != nil
        }
    }
}

struct SavedTracks: Codable {
    enum Selection: Codable {
        case off
        case embedded(MediaTrack)
        case addon(SavedSubtitle)
    }
    var audio: MediaTrack?
    var subtitle: Selection?
}

// Provider URLs can carry credentials. Only the Keychain holds the URL, scoped to this profile and title.
@MainActor
struct TrackMemory {
    private let profiles: Profiles
    private let profile, key: String

    init?(_ profiles: Profiles, media: Media) {
        guard !profiles.unreadable, !media.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        self.profiles = profiles
        profile = profiles.current.id
        key = fingerprint(media.key)
    }

    var saved: SavedTracks {
        guard profiles.current.id == profile else { return SavedTracks() }
        return profiles.current.tracks?[key] ?? SavedTracks()
    }

    private static func query(_ profile: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "io.github.idsib.bloodio.subtitles.\(profile)",
        ]
    }

    private var query: [String: Any] {
        var attributes = Self.query(profile)
        attributes[kSecAttrAccount as String] = key
        return attributes
    }

    static func clear(_ profile: LocalProfile) throws {
        guard
            profile.tracks?.values.contains(where: {
                if case .addon(let choice) = $0.subtitle { return choice.manifest != nil }
                return false
            }) == true
        else { return }
        try remove(query(profile.id))
    }

    private static func remove(_ query: [String: Any]) throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw ClientError.storage }
    }

    func cached(_ selection: SavedSubtitle, context: PlaybackContext) -> Subtitle? {
        guard profiles.current.id == profile, selection.belongs(to: context.itemID),
            let addon = selection.activeProvider(context)
        else { return nil }
        var lookup = query
        lookup[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &result) == errSecSuccess, let bytes = result as? Data,
            let raw = String(data: bytes, encoding: .utf8), fingerprint(raw) == selection.address,
            let url = Address.publicURL(raw)
        else { return nil }
        return Subtitle(
            id: raw, url: url, language: selection.language, provider: addon.name, manifest: addon.url,
            display: selection.display, title: nil)
    }

    private func update(_ change: (inout SavedTracks) -> Void) throws {
        guard profiles.current.id == profile else { return }
        var tracks = saved
        change(&tracks)
        try profiles.edit { data in
            if data.tracks == nil { data.tracks = [:] }
            guard data.tracks?[key] != nil || (data.tracks?.count ?? 0) < 1000 else { throw Profiles.Failure.full }
            data.tracks?[key] = tracks
        }
    }

    func remember(audio: MediaTrack) throws {
        try update { $0.audio = audio }
    }

    func remember(_ choice: CaptionChoice, tracks: [MediaTrack], itemID: String) throws {
        guard profiles.current.id == profile else { return }
        let previous = saved.subtitle
        let selection: SavedTracks.Selection?
        switch choice {
        case .off: selection = .off
        case .file: selection = nil
        case .embedded(let index): selection = .embedded(tracks[index])
        case .addon(let sub): selection = .addon(SavedSubtitle(sub, itemID: itemID))
        }
        try update { $0.subtitle = selection }
        if case .addon(let sub) = choice, sub.manifest != nil {
            let values = [kSecValueData as String: Data(sub.url.absoluteString.utf8)]
            let status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
            if status == errSecItemNotFound {
                var item = query.merging(values) { _, value in value }
                item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
                guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw ClientError.storage }
            } else if status != errSecSuccess {
                throw ClientError.storage
            }
        } else if case .addon(let old) = previous, old.manifest != nil {
            try Self.remove(query)
        }
    }
}

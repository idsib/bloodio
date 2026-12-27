import Foundation

enum LibraryOrder: String, CaseIterable {
    case last, az, za, most, watched, unwatched
    var title: String {
        switch self {
        case .last: "Last Watched"
        case .az: "A–Z"
        case .za: "Z–A"
        case .most: "Most Watched"
        case .watched: "Watched"
        case .unwatched: "Not Watched"
        }
    }
}

extension Media {
    var key: String { type + "\0" + id }
}

struct WatchRecord: Codable {
    let id: String
    let type: String
    let name: String
    let release: String?
    let genres: [String]
    let metahub: Bool
    var saved = false
    var videoID: String?
    var position = 0
    var duration = 0
    var plays = 0
    var last: Int64 = 0

    init?(_ item: Media) {
        guard !item.id.isEmpty, !item.type.isEmpty, item.id.utf8.count <= 2048, item.type.utf8.count <= 64,
            !item.id.contains("://"), !item.id.contains("\0"), !item.type.contains("\0")
        else { return nil }
        id = item.id
        type = item.type
        name = String(item.name.prefix(180))
        genres = (item.genres ?? []).prefix(8).map { String($0.prefix(32)) }
        release = item.releaseInfo.map { String($0.prefix(30)) }
        metahub =
            id.range(of: #"\Att[0-9]{1,14}\z"#, options: .regularExpression) != nil
            && item.poster == "https://images.metahub.space/poster/small/\(id)/img"
    }

    var key: String { type + "\0" + id }
    var fraction: Double { duration > 0 ? min(1, Double(position) / Double(duration)) : 0 }

    func media(artwork: Bool) -> Media {
        Media(
            id: id, type: type, name: name,
            poster: artwork && metahub ? "https://images.metahub.space/poster/small/\(id)/img" : nil,
            description: nil, releaseInfo: release, runtime: nil, genres: genres, imdbRating: nil, videos: nil,
            behaviorHints: nil)
    }
}

struct LocalProfile: Codable {
    let id: String
    var name: String
    var records = [WatchRecord]()
    var tracks: [String: SavedTracks]?
    var remember = true
    var resume = true
    var recommendations = true
    var order = LibraryOrder.last.rawValue
    var trakt = false
}

@MainActor
final class Profiles {
    private let defaults: UserDefaults
    private static let key = "profiles.v1"
    private struct Store: Codable {
        var profiles = [LocalProfile(id: UUID().uuidString, name: "Me")]
        var selected = 0
    }
    private var store: Store
    private(set) var unreadable = false
    var all: [LocalProfile] { store.profiles }
    var selected: Int { store.selected }
    var current: LocalProfile { all[selected] }
    var records: [WatchRecord] { current.records }

    init(_ defaults: UserDefaults) {
        self.defaults = defaults
        store = Store()
        if let data = defaults.data(forKey: Self.key) {
            guard let saved = try? JSONDecoder().decode(Store.self, from: data),
                saved.profiles.indices.contains(saved.selected), saved.profiles.count <= 8,
                saved.profiles.allSatisfy({
                    UUID(uuidString: $0.id) != nil && $0.records.count <= 1000 && ($0.tracks?.count ?? 0) <= 1000
                })
            else {
                unreadable = true
                return
            }
            store = saved
        }
    }

    enum Failure: LocalizedError {
        case name, full, unavailable, invalid
        var errorDescription: String? {
            switch self {
            case .name: "Choose a unique profile name with 1–30 characters."
            case .full: "This profile is full. Remove a title before adding more."
            case .unavailable: "The saved profiles couldn’t be read. The original data has been preserved."
            case .invalid: "This provider’s title or video ID cannot be saved safely."
            }
        }
    }

    private func commit(_ updated: Store) throws {
        guard !unreadable else { throw Failure.unavailable }
        defaults.set(try JSONEncoder().encode(updated), forKey: Self.key)
        store = updated
    }

    func edit(_ change: (inout LocalProfile) throws -> Void) throws {
        var next = store
        try change(&next.profiles[selected])
        try commit(next)
    }

    func name(_ input: String, create: Bool) throws {
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 30, !name.contains(where: \.isNewline),
            !all.enumerated().contains(where: {
                (create || $0.offset != selected) && $0.element.name.caseInsensitiveCompare(name) == .orderedSame
            }), !create || all.count < 8
        else { throw Failure.name }
        var next = store
        if create {
            next.selected = all.count
            next.profiles.append(LocalProfile(id: UUID().uuidString, name: name))
        } else {
            next.profiles[selected].name = name
        }
        try commit(next)
    }

    func select(_ index: Int) throws {
        guard all.indices.contains(index) else { throw Failure.unavailable }
        var next = store
        next.selected = index
        try commit(next)
    }

    func deleteSelected() throws {
        guard all.count > 1 else { throw Failure.unavailable }
        try TrackMemory.clear(current)
        var next = store
        next.profiles.remove(at: selected)
        next.selected = 0
        try commit(next)
    }

    func record(_ item: Media) -> WatchRecord? { records.first { $0.key == item.key } }

    func update(_ item: Media, change: (inout WatchRecord) -> Void) throws {
        guard var row = record(item) ?? WatchRecord(item) else { throw Failure.invalid }
        change(&row)
        try edit { profile in
            profile.records.removeAll { $0.key == item.key }
            guard row.saved || row.last > 0 else { return }
            guard profile.records.count < 1000 else { throw Failure.full }
            profile.records.insert(row, at: 0)
        }
    }

    func progress(_ item: Media, video: String, position: Int, duration: Int) throws -> Bool {
        guard current.remember, position > 0, duration > 0, item.type != "tv" else { return false }
        guard video.utf8.count <= 2048, !video.contains("://") else { throw Failure.invalid }
        let completed = bloodio_completed(UInt64(position), UInt64(duration))
        try update(item) {
            $0.videoID = video
            $0.last = Int64(Date().timeIntervalSince1970 * 1000)
            $0.duration = duration
            $0.position = completed ? 0 : position
            if completed { $0.plays += 1 }
        }
        return completed
    }

    func clearHistory() throws {
        try TrackMemory.clear(current)
        try edit { profile in
            profile.tracks = nil
            profile.records.removeAll { !$0.saved }
            for i in profile.records.indices {
                profile.records[i].videoID = nil
                profile.records[i].position = 0
                profile.records[i].duration = 0
                profile.records[i].last = 0
                profile.records[i].plays = 0
            }
        }
    }

    func importWatchlist(_ items: [Media]) throws -> Int {
        var count = 0
        try edit { profile in
            for item in items {
                if let i = profile.records.firstIndex(where: { $0.key == item.key }) {
                    if profile.records[i].saved { continue }
                    profile.records[i].saved = true
                } else {
                    guard var row = WatchRecord(item) else { continue }
                    guard profile.records.count < 1000 else { throw Failure.full }
                    row.saved = true
                    profile.records.append(row)
                }
                count += 1
            }
        }
        return count
    }

    private struct Request: Encodable {
        let mode: String
        let query: String
        let interests: [String]
        let rows: [WatchRecord]
    }

    func project(_ mode: String, query: String = "", candidates: [Media]? = nil) -> [WatchRecord] {
        let rows: [WatchRecord]
        var interests = [String]()
        if let candidates {
            var known = Set(records.map(\.key))
            rows = candidates.filter { known.insert($0.key).inserted }.compactMap(WatchRecord.init)
            interests = Array(Set(records.prefix(16).flatMap(\.genres)))
        } else {
            rows = records
        }
        let request = Request(mode: mode, query: String(query.prefix(256)), interests: interests, rows: rows)
        guard let data = try? JSONEncoder().encode(request),
            let indices: [Int] = Engine.decode(data, using: bloodio_library)
        else { return [] }
        return indices.compactMap { rows.indices.contains($0) ? rows[$0] : nil }
    }
}

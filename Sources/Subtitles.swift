import Foundation

struct SubtitleDescriptor: Decodable {
    let index: Int
    let id, url, language, label, name: String

    func subtitle(from addon: Addon? = nil) -> Subtitle? {
        guard let address = Address.publicURL(url) else { return nil }
        let code = Languages.code(language) ?? "unknown"
        let provider = addon?.name ?? name
        let title = [label, id != url && id != language && addon != nil ? id : ""]
            .first { !$0.isEmpty && !$0.contains("://") }
        return Subtitle(
            id: addon.map { id.isEmpty ? "\($0.id)_\(index)" : id } ?? url, url: address,
            language: code, provider: provider, manifest: addon?.url,
            display: addon == nil
                ? (name.isEmpty ? Languages.label(code) : name) : "\(Languages.label(code)) (\(provider))",
            title: title)
    }
}

struct Subtitle: Equatable {
    let id: String
    let url: URL
    let language, provider: String
    let manifest: URL?
    let display: String
    let title: String?

    var forced: Bool {
        [id, url.absoluteString, provider].contains { $0.localizedCaseInsensitiveContains("forced") }
    }
    var badge: String? { ["ass", "ssa"].contains(url.pathExtension.lowercased()) ? "ASS" : nil }
    var key: String { Languages.key(language) }
    var optionID: String { "addon:\(provider):\(id):\(url.absoluteString)" }
    var menuTitle: String {
        let parts = [display, title, forced ? "Forced" : nil, badge].compactMap { $0 }
        return String(
            parts.joined(separator: " · ").split(whereSeparator: \.isNewline).joined(separator: " ").prefix(140))
    }

    func matches(_ target: String) -> Bool {
        Languages.matches(language, target)
            || Languages.mentions(
                target, in: [language, id, url.absoluteString, provider].joined(separator: " ").lowercased())
    }

    static func merge(_ sidecars: [Subtitle], _ fetched: [Subtitle]) -> [Subtitle] {
        var seen = Set<String>()
        var merged = [Subtitle]()
        for item in sidecars + fetched where seen.insert(item.id + "|" + item.url.absoluteString).inserted {
            merged.append(item)
            if merged.count == 500 { break }
        }
        return merged
    }
}

struct PlaybackContext {
    let library: Library
    let type, videoID: String
    let season, episode: Int?
    let original: String?
    let hints: [String: String]
    var itemID: String { "\(videoID)|\(season ?? -1)|\(episode ?? -1)" }
}

extension Client {
    func movieHash(_ url: URL) async throws -> (hash: String, size: UInt64)? {
        var header = URLRequest(url: url)
        header.httpMethod = "HEAD"
        header.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        let (_, info) = try await response(header, limit: 0, redirects: true, timeout: .seconds(10))
        guard info.value(forHTTPHeaderField: "Accept-Ranges")?.lowercased() != "none",
            let raw = info.value(forHTTPHeaderField: "Content-Length"), let size = UInt64(raw), size >= 131_072
        else { return nil }

        func window(_ offset: UInt64) async throws -> Data {
            var request = URLRequest(url: url)
            request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
            request.setValue("bytes=\(offset)-\(offset + 65535)", forHTTPHeaderField: "Range")
            let (bytes, info) = try await response(request, limit: 65536, redirects: true, timeout: .seconds(10))
            guard info.statusCode == 206, bytes.count == 65536 else { throw ClientError.response }
            if let range = info.value(forHTTPHeaderField: "Content-Range"),
                range.lowercased() != "bytes \(offset)-\(offset + 65535)/\(size)"
            {
                throw ClientError.response
            }
            return bytes
        }
        let head = try await window(0)
        let tail = try await window(size - 65536)
        let checksum = head.withUnsafeBytes { a in
            tail.withUnsafeBytes { b in
                bloodio_movie_hash(
                    size, a.bindMemory(to: UInt8.self).baseAddress, a.count, b.bindMemory(to: UInt8.self).baseAddress,
                    b.count)
            }
        }
        guard blood_last_trap_code() == 0 else { throw ClientError.response }
        return (String(format: "%016llx", checksum), size)
    }
}

extension Library {
    func subtitles(
        type: String, id: String, hints: [String: String], source: URL? = nil,
        onLoaded: (@MainActor @Sendable ([Subtitle]) -> Void)? = nil
    ) async throws -> [Subtitle] {
        try Task.checkCancellation()
        guard source?.isFileURL != true, !type.isEmpty, !id.isEmpty else { throw ClientError.unsupported }
        let providers = addons.filter { $0.endpoint("subtitles", type, id) != nil }.prefix(Self.requestLimit)
        guard !providers.isEmpty else { throw ClientError.unsupported }
        var extras = hints
        if extras["videoHash"] == nil, let source, let file = try? await client.movieHash(source) {
            extras["videoHash"] = file.hash
            if extras["videoSize"] == nil { extras["videoSize"] = String(file.size) }
        }
        try Task.checkCancellation()
        return try await withThrowingTaskGroup(of: (Int, [Subtitle]).self) { group in
            for (index, addon) in providers.enumerated() {
                guard let url = addon.endpoint("subtitles", type, id, extras: extras) else { continue }
                group.addTask {
                    do {
                        let (data, _) = try await client.response(
                            URLRequest(url: url), limit: 6_291_456, redirects: true, timeout: .seconds(10))
                        let rows: [SubtitleDescriptor] = Engine.decode(data, using: bloodio_subtitles) ?? []
                        return (index, rows.compactMap { $0.subtitle(from: addon) })
                    } catch {
                        try Task.checkCancellation()
                        return (index, [])
                    }
                }
            }
            var results = Array(repeating: [Subtitle](), count: providers.count)
            var ordered = [Subtitle]()
            for try await (index, list) in group {
                try Task.checkCancellation()
                results[index] = list
                ordered = Array(results.joined().prefix(500))
                await onLoaded?(ordered)
            }
            try Task.checkCancellation()
            return ordered
        }
    }
}

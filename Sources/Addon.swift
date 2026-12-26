import Foundation

enum ClientError: LocalizedError {
    case url, manifest, configure, unsupported, response, limit, unavailable, captions, storage
    case status(Int)

    var errorDescription: String? {
        switch self {
        case .url: return "Use a public HTTPS address without embedded credentials."
        case .manifest: return "This address did not return a valid addon manifest."
        case .configure: return "Configure this addon on its website, then paste the configured manifest link."
        case .unsupported: return "No installed addon supports this request."
        case .response: return "The provider returned an unreadable response."
        case .limit: return "The download exceeds the size limit."
        case .unavailable: return "The provider could not be reached. Check your connection and try again."
        case .captions: return "Choose a UTF-8 SubRip (.srt) or WebVTT (.vtt) subtitle file."
        case .storage: return "The configured address could not be saved in Keychain."
        case .status(let code): return "The provider returned HTTP \(code)."
        }
    }

    static func message(_ error: Error) -> String {
        (error as? ClientError)?.errorDescription ?? ClientError.unavailable.localizedDescription
    }
}

enum Address {
    static func publicURL(_ raw: String) -> URL? {
        guard raw.utf8.count <= 16384, let url = URL(string: raw, encodingInvalidCharacters: false),
            url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
            let host = url.host?.lowercased(), !host.isEmpty, !host.hasSuffix("."),
            !host.hasSuffix(".localhost"), !host.hasSuffix(".local"), !host.hasSuffix(".internal"),
            host.contains("."), !host.contains(":"), !host.contains("%"),
            host.split(separator: ".").last?.first?.isLetter == true
        else { return nil }
        return url
    }

    static func manifest(_ text: String) throws -> URL {
        var link = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if link.lowercased().hasPrefix("stremio://") {
            link = "https://" + link.dropFirst(10)
        }
        guard let url = publicURL(link), url.fragment == nil,
            url.path(percentEncoded: true).hasSuffix("/manifest.json")
        else { throw ClientError.manifest }
        return url
    }
}

struct Catalog: Decodable {
    struct Extra: Decodable {
        let name: String
        let options: [String]?
        let isRequired: Bool?
    }
    let type: String
    let id: String
    let name: String?
    let extra: [Extra]?
    let extraSupported: [String]?
    let extraRequired: [String]?

    var genres: [String] { extra?.first { $0.name == "genre" }?.options ?? [] }
    var required: [String] { extra?.filter { $0.isRequired == true }.map(\.name) ?? extraRequired ?? [] }
    var browsable: Bool { required.allSatisfy { $0 == "genre" && !genres.isEmpty } }
    func accepts(_ name: String) -> Bool {
        extra?.contains { $0.name == name } ?? extraSupported?.contains(name) ?? false
    }
}

struct Addon {
    private struct Manifest: Decodable {
        struct Hints: Decodable { let configurationRequired: Bool? }
        let id: String
        let version: String
        let name: String
        let catalogs: [Catalog]?
        let behaviorHints: Hints?
    }

    static let cinemeta = "https://v3-cinemeta.strem.io/manifest.json"
    static let openSubtitles = "https://opensubtitles-v3.strem.io/manifest.json"
    let url: URL
    let data: Data
    let id: String
    let name: String
    let catalogs: [Catalog]

    init(url: URL, data: Data) throws {
        guard data.count <= 524288, let model = try? JSONDecoder().decode(Manifest.self, from: data),
            !model.id.isEmpty, !model.name.isEmpty, !model.version.isEmpty,
            model.id.utf8.count <= 256, model.name.utf8.count <= 256,
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let resources = json["resources"] as? [Any], !resources.isEmpty,
            resources.allSatisfy({ $0 is String || ($0 as? [String: Any])?["name"] is String }),
            (model.catalogs?.count ?? 0) <= 500
        else { throw ClientError.manifest }
        guard model.behaviorHints?.configurationRequired != true else { throw ClientError.configure }
        self.url = url
        self.data = data
        id = model.id
        name = model.name
        catalogs = model.catalogs ?? []
    }

    func endpoint(_ resource: String, _ type: String, _ id: String, extras: [String: String] = [:]) -> URL? {
        guard let route = Engine.route(data, resource: resource, type: type, id: id, extras: extras),
            var parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
            parts.percentEncodedPath.hasSuffix("/manifest.json")
        else { return nil }
        parts.percentEncodedPath = parts.percentEncodedPath.dropLast("manifest.json".count) + route
        return parts.url
    }
}

// One incomplete card should not hide the rest of a catalog.
struct Entry<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

struct Media: Decodable {
    let id: String
    let type: String
    let name: String
    let poster: String?
    let description: String?
    let releaseInfo: String?
    let runtime: String?
    let genres: [String]?
    let videos: [Entry<Video>]?
    let behaviorHints: Hints?
    struct Hints: Decodable { let defaultVideoId: String? }

    var caption: String {
        [releaseInfo, runtime, genres?.first].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "   ·   ")
    }
}

struct Video: Decodable {
    let id: String
    let title: String?
    let name: String?
    let season: Int?
    let episode: Int?
    let streams: [Entry<Stream>]?
    var label: String {
        let number = [season.map { "S\($0)" }, episode.map { "E\($0)" }].compactMap { $0 }.joined()
        return [number, title ?? name ?? id].filter { !$0.isEmpty }.joined(separator: "  ·  ")
    }
}

struct Stream: Decodable {
    struct Hints: Decodable {
        let filename: String?
        let videoHash: String?
        let videoSize: UInt64?
        let proxyHeaders: Headers?
        struct Headers: Decodable {}
    }
    let name: String?
    let description: String?
    let title: String?
    let url: String?
    let externalUrl: String?
    let ytId: String?
    let infoHash: String?
    let subtitles: [Entry<Subtitle>]?
    let behaviorHints: Hints?

    var direct: URL? {
        guard behaviorHints?.proxyHeaders == nil else { return nil }
        return url.flatMap(Address.publicURL)
    }
    var external: URL? {
        if let link = externalUrl.flatMap(Address.publicURL) { return link }
        if let ytId, ytId.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil {
            return URL(string: "https://www.youtube.com/watch?v=\(ytId)")
        }
        return nil
    }
    var subtitleHints: [String: String] {
        guard let h = behaviorHints else { return [:] }
        return ["filename": h.filename, "videoHash": h.videoHash, "videoSize": h.videoSize.map(String.init)]
            .compactMapValues { $0 }
    }
    var label: String {
        let fallback = direct?.host ?? external?.host ?? "Stream"
        let text = [name, description ?? title].compactMap { $0 }.joined(separator: " · ")
            .split(whereSeparator: \.isNewline).joined(separator: " ")
        return text.isEmpty ? fallback : String(text.prefix(140))
    }
}

struct Subtitle: Decodable {
    let id: String?
    let url: String
    let lang: String
    let label: String?
    var title: String { label ?? Locale.current.localizedString(forLanguageCode: lang) ?? lang }
}

struct CatalogResult: Decodable {
    let metas: [Entry<Media>]?
    let metasDetailed: [Entry<Media>]?
    var items: [Media] {
        (metas ?? metasDetailed ?? []).compactMap(\.value).filter { !$0.id.isEmpty && !$0.name.isEmpty }
    }
}
struct MetaResult: Decodable { let meta: Media }
struct StreamResult: Decodable { let streams: [Entry<Stream>] }
struct SubtitleResult: Decodable { let subtitles: [Entry<Subtitle>] }

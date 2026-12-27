import Foundation

enum ClientError: LocalizedError {
    case url, redirect, manifest, configure, unsupported, response, limit, unavailable, captions, storage
    case status(Int)

    var errorDescription: String? {
        switch self {
        case .url: return "Use a public HTTPS address without embedded credentials."
        case .redirect: return "The provider redirected to an untrusted address."
        case .manifest: return "This address did not return a valid addon manifest."
        case .configure: return "Configure this addon on its website, then paste the configured manifest link."
        case .unsupported: return "No installed addon supports this request."
        case .response: return "The provider returned an unreadable response."
        case .limit: return "The download exceeds the size limit."
        case .unavailable: return "The provider could not be reached. Check your connection and try again."
        case .captions: return "Choose UTF-8 SubRip, WebVTT, or ASS/SSA subtitles with standard dialogue timing."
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

    static func allowsRedirect(from source: URL, to target: URL) -> Bool {
        guard publicURL(source.absoluteString) != nil, publicURL(target.absoluteString) != nil,
            source.port == target.port
        else { return false }
        return source.host == target.host || Engine.redirect(from: source, to: target)
    }
}

struct Catalog: Decodable {
    let type: String
    let id: String
    let name: String?
    let genres: [String]
    let genreRequired: Bool
    let browsable: Bool
    let searchable: Bool
    let paged: Bool
}

struct Addon {
    struct Manifest: Decodable {
        let id: String
        let name: String
        let catalogs: [Catalog]
        let configure: Bool
    }

    static let cinemeta = "https://v3-cinemeta.strem.io/manifest.json"
    static let openSubtitles = "https://opensubtitles-v3.strem.io/manifest.json"
    static let kitsu = "https://anime-kitsu.strem.fun/manifest.json"
    let url: URL
    let data: Data
    let id: String
    let name: String
    let catalogs: [Catalog]

    init(url: URL, data: Data) throws {
        guard let model = Engine.manifest(data) else { throw ClientError.manifest }
        guard !model.configure else { throw ClientError.configure }
        self.url = url
        self.data = data
        id = model.id
        name = model.name
        catalogs = model.catalogs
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

// Ignore individual malformed entries without dropping the rest of a response.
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
    let imdbRating: String?
    let videos: String?
    let behaviorHints: Hints?
    var premiere: Int64? = nil
    var anime: Bool? = nil
    struct Hints: Decodable { let defaultVideoId: String? }

    var caption: String {
        let rating = imdbRating.flatMap { value -> String? in
            guard let score = Double(value), (0...10).contains(score) else { return nil }
            return "IMDb \(value)"
        }
        return [type.capitalized, releaseInfo, runtime, rating, genres?.prefix(3).joined(separator: ", ")]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "   ·   ")
    }
}

struct Details: Decodable {
    let item: Media
    let directors: [String]
    let cast: [String]
    let trailers: [Stream]
    let language, country: String
}

struct VideoSelection: Decodable {
    let seasons: [Season]
    let season: Int
    let episode: Int
}

struct Season: Decodable {
    let number: Int?
    let episodes: [Video]
    var title: String {
        guard let number else { return "Videos" }
        return number == 0 ? "Specials" : "Season \(number)"
    }
}

struct Video: Decodable {
    let id: String
    let title: String
    let season: Int?
    let episode: Int?
    let overview: String?
    let released: Int64?
    let streams: [Stream]
    var label: String {
        let number = episode.map { "Episode \($0)" } ?? ""
        let text = [number, title].filter { !$0.isEmpty }.joined(separator: "  ·  ")
        return text.isEmpty ? "Untitled video" : text
    }
}

struct Stream: Decodable {
    struct Hints: Decodable {
        let filename: String?
        let videoHash: String?
        let videoSize: UInt64?
    }
    let name: String?
    let description: String?
    let title: String?
    let url: String?
    let externalUrl: String?
    let subtitles: [SubtitleDescriptor]?
    let behaviorHints: Hints?

    var direct: URL? { url.flatMap(Address.publicURL) }
    var external: URL? { externalUrl.flatMap(Address.publicURL) }
    var subtitleHints: [String: String] {
        var hints = [String: String]()
        if let size = behaviorHints?.videoSize, size > 0 { hints["videoSize"] = String(size) }
        if let hash = behaviorHints?.videoHash?.trimmingCharacters(in: .whitespacesAndNewlines), !hash.isEmpty {
            hints["videoHash"] = hash
        }
        if let name = behaviorHints?.filename?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            hints["filename"] = name
        } else if let file = direct?.lastPathComponent, file.contains(".") {
            hints["filename"] = file
        }
        return hints
    }
    var label: String {
        let fallback = direct?.host ?? external?.host ?? "Stream"
        let text = [name, description ?? title].compactMap { $0 }.joined(separator: " · ")
            .split(whereSeparator: \.isNewline).joined(separator: " ")
        return text.isEmpty ? fallback : String(text.prefix(140))
    }
}

struct CatalogResult: Decodable {
    let items: [Media]
    let received: Int
    let nextSkip: Int?
}

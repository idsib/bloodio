import Foundation

final class Fixture: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let body: String
        let status: Int
        let configured = url.pathComponents.dropFirst().first == "token"
        switch url.pathComponents.dropFirst().first {
        case "token", "manifest.json", "catalog", "meta", "stream", "subtitles":
            switch url.pathComponents.dropFirst(configured ? 2 : 1).first {
            case "manifest.json":
                body = """
                    {"id":"test","name":"Example","version":"1.0.0","types":["movie","series"],
                    "catalogs":[{"type":"movie","id":"latest","extra":[{"name":"search"}]}],
                    "resources":["catalog","meta","stream","subtitles"]}
                    """
            case "catalog":
                body = #"{"metas":[null,{"type":"movie","id":"a","name":"Motion"},{"id":7}]}"#
            case "meta":
                body = """
                    {"meta":{"type":"movie","id":"a","name":"Motion",
                    "videos":[{"id":"a:1","title":"One"},{"id":"a:2","title":"Two"}]}}
                    """
            case "stream":
                body = """
                    {"streams":[{"name":"HD","url":"https://video.example.org/1.mp4",
                    "behaviorHints":{"filename":"A & B.mp4","videoSize":110}},
                    {"infoHash":"unplayable"},{"externalUrl":"https://example.org/watch"}]}
                    """
            case "subtitles":
                body = #"{"subtitles":[{"id":"en","lang":"eng","url":"https://example.org/en.srt"}]}"#
            default: body = "{}"
            }
            status = 200
        case "large":
            status = 200
            body = String(repeating: "x", count: 5000)
        default:
            status = 503
            body = "private failure"
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

func testClient() async throws {
    for bad in [
        "file:///etc/hosts", "http://example.org", "https://127.0.0.1", "https://localhost",
        "https://0x7f000001", "https://[::1]", "https://a.local", "https://u:p@example.org/",
    ] {
        precondition(Address.publicURL(bad) == nil)
    }
    let path = "/catalog/movie/top/genre=Action&skip=50.json"
    let source = "https://v3-cinemeta.strem.io" + path
    let cdn = "https://cinemeta-catalogs.strem.io/top" + path
    func allowed(_ from: String, _ to: String) -> Bool {
        Address.allowsRedirect(from: URL(string: from)!, to: URL(string: to)!)
    }
    precondition(allowed(source, cdn) && allowed(source, source + "?version=1"))
    for bad in [
        "http://cinemeta-catalogs.strem.io/top" + path, "https://cinemeta-catalogs.strem.io.evil.org/top" + path,
        "https://cinemeta-catalogs.strem.io:8443/top" + path, "https://user@cinemeta-catalogs.strem.io/top" + path,
        "https://cinemeta-catalogs.strem.io/year" + path, cdn + "?extra=1", cdn + "#fragment",
    ] {
        precondition(!allowed(source, bad))
    }
    precondition(!allowed(source + "?extra=1", cdn))
    precondition(!allowed("https://example.org" + path, cdn))
    for route in ["/private" + path, "/catalog/movie/top/search=abc.json", "/meta/movie/tt1.json"] {
        precondition(!allowed("https://v3-cinemeta.strem.io" + route, "https://cinemeta-catalogs.strem.io/top" + route))
    }
    let poster = "/poster/small/tt1254207/img"
    precondition(allowed("https://images.metahub.space" + poster, "https://live.metahub.space" + poster))
    precondition(!allowed("https://images.metahub.space" + poster, "https://live.metahub.space/other"))
    precondition(!allowed("https://images.metahub.space/private", "https://live.metahub.space/private"))
    for body in [#"{}"#, #"{"error":"unavailable"}"#, #"{"metas":[null,{}]}"#] {
        precondition(Engine.catalog(Data(body.utf8)) == nil)
    }
    let partial = Engine.catalog(
        Data(#"{"metasDetailed":[null,{"type":"movie","id":"a","name":"A"}],"hasMore":false}"#.utf8))
    precondition(partial?.items.count == 1 && partial?.received == 2 && partial?.nextSkip == nil)
    let rows = Data(
        """
        {"metas":[{"type":"series","id":"tt1","name":"A","videos":[{"id":"s1"}],"behaviorHints":{"defaultVideoId":"s1"}},
        {"type":"movie","id":"tt2","name":"B","videos":{}},null,{"id":"invalid","behaviorHints":3}]}
        """.utf8)
    let mixed = Engine.catalog(rows, skip: 50)
    precondition(mixed?.items.count == 2 && mixed?.nextSkip == 54)
    precondition(mixed?.items.first?.behaviorHints?.defaultVideoId == "s1")
    let rowsVideos = Engine.videos(mixed?.items.first?.videos ?? "")
    precondition(rowsVideos?.seasons.first?.episodes.first?.id == "s1")
    precondition(mixed?.items.last?.videos == nil && Engine.catalog(rows, skip: -1) == nil)
    let url = try Address.manifest("stremio://example.org/token/manifest.json?version=1")
    for bad in [
        #"{"id":"a","name":"A","version":"1","resources":[]}"#,
        #"{"id":"a","name":"A","version":"1","resources":[{}]}"#,
        #"{"id":"a","name":"A","resources":["catalog"]}"#,
        #"{"id":"a","name":"A","version":"1","resources":["catalog"]}{}"#,
    ] {
        precondition(Engine.manifest(Data(bad.utf8)) == nil)
    }
    let required = Data(
        """
        {"id":"a","name":"A","version":"1","resources":["stream"],"behaviorHints":{"configurationRequired":true}}
        """.utf8)
    do {
        _ = try Addon(url: url, data: required)
        preconditionFailure("Accepted an unconfigured addon")
    } catch ClientError.configure {}
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [Fixture.self]
    let client = Client(configuration: config)
    let addon = try await client.load(url)
    let library = Library(addons: [addon], client: client)
    let offline = try Addon(url: Address.manifest("https://example.org/error/manifest.json"), data: addon.data)
    do {
        _ = try await Library(addons: [offline], client: client).search("test")
        preconditionFailure("Catalog error hidden")
    } catch ClientError.status(503) {}
    let recovered = try await Library(addons: [offline, addon], client: client).search("test")
    precondition(recovered.count == 1)
    precondition(
        addon.endpoint("stream", "series", "a:1")?.absoluteString
            == "https://example.org/token/stream/series/a%3A1.json?version=1")
    precondition(addon.endpoint("catalog", "movie", "latest", extras: ["skip": "5"]) == nil)
    let results = try await library.search("Foo & bar")
    precondition(results.count == 1 && results[0].name == "Motion")
    let detail = try await library.details(results[0], provider: addon).item
    let selection = try await library.selection(detail, fallback: results[0])
    precondition(selection?.seasons.first?.episodes.first?.id == "a:1")
    let streams = try await library.streams(type: "movie", id: detail.id)
    precondition(
        streams.count == 3 && streams[0].direct != nil && streams[1].direct == nil && streams[2].external != nil)
    let hints = streams[0].subtitleHints
    precondition(hints["videoSize"] == "110" && hints["filename"] == "A & B.mp4")
    let subs = try await library.subtitles(type: "movie", id: detail.id, hints: hints)
    precondition(subs.first?.language == "en" && subs.first?.provider == addon.name)
    do {
        _ = try await client.fetch(URL(string: "https://example.org/large")!, limit: 256)
        preconditionFailure("oversized body accepted")
    } catch ClientError.limit {}
    do {
        _ = try await client.fetch(URL(string: "https://example.org/error")!, limit: 1024)
        preconditionFailure("HTTP failure ignored")
    } catch ClientError.status(503) {}
    print("Addons: configured URLs, search, metadata, video, streams, subtitles and network limits passed")
}

func testPublicAddons() async throws {
    let client = Client.shared
    async let cinema = client.load(Address.manifest(Addon.cinemeta))
    async let subtitles = client.load(Address.manifest(Addon.openSubtitles))
    async let anime = client.load(Address.manifest(Addon.kitsu))
    async let demo = client.load(
        Address.manifest("https://stremio.github.io/stremio-static-addon-example/manifest.json"))
    let library = try await Library(addons: [cinema, subtitles, demo])
    try await testCinemeta(library.addons[0])
    let items = try await library.search("Big Buck Bunny")
    precondition(!items.isEmpty)
    guard let endpoint = library.addons[2].endpoint("catalog", "movie", "BigBuckBunnyCatalog"),
        let item = try await client.catalog(at: endpoint).items.first
    else { throw ClientError.response }
    let movie = try await library.details(item, provider: library.addons[2]).item
    let streams = try await library.streams(type: movie.type, id: movie.id)
    let subs = try await library.subtitles(type: "movie", id: "tt1254207", hints: [:])
    precondition(movie.name == "Big Buck Bunny" && !streams.isEmpty && !subs.isEmpty)
    let captions = try await Playback.captions(at: subs[0].url, client: client)
    precondition(!captions.isEmpty)
    let kitsu = try await anime
    guard let feed = Feed.all([("kitsu", kitsu)]).first(where: { $0.kind == "Anime" }),
        let url = feed.endpoint(),
        let card = try await client.catalog(at: url).items.first(where: { $0.type == "series" }), card.anime == true
    else { throw ClientError.response }
    let metadata = try await Library(addons: [kitsu]).details(card, provider: kitsu)
    precondition(metadata.item.id == card.id && metadata.item.videos != nil)
    print("Live: OpenSubtitles timed text and Anime Kitsu catalog and metadata passed")
    print(
        "Live: \(items.count) search results, \(movie.name), \(streams.count) stream descriptor(s), \(subs.count) subtitle descriptor(s)"
    )
}

private func testCinemeta(_ addon: Addon) async throws {
    let client = Client.shared
    guard addon.id == "com.linvo.cinemeta" else { throw ClientError.manifest }
    for type in ["movie", "series"] {
        func page(_ id: String, _ extras: [String: String] = [:]) async throws -> CatalogResult {
            guard let endpoint = addon.endpoint("catalog", type, id, extras: extras) else {
                throw ClientError.unsupported
            }
            return try await client.catalog(at: endpoint, skip: extras["skip"].flatMap(Int.init) ?? 0)
        }
        let catalogs = addon.catalogs.filter { $0.type == type && $0.browsable }
        guard let top = catalogs.first(where: { $0.id == "top" }), top.searchable, top.paged,
            let genre = top.genres.first, let year = catalogs.first(where: { $0.id == "year" })?.genres.first
        else { throw ClientError.manifest }
        let first = try await page(top.id)
        guard let next = first.nextSkip, next == first.received else { throw ClientError.response }
        let second = try await page(top.id, ["skip": String(next)])
        let filtered = try await page(top.id, ["genre": genre, "skip": String(next)])
        let recent = try await page("year", ["genre": year])
        let featured = try await page("imdbRating")
        let search = try await page(top.id, ["search": "Star Wars"])
        let last = try await page(top.id, ["skip": "50000"])
        let ids = Set(first.items.map(\.id))
        guard second.nextSkip == next + second.received, second.items.contains(where: { !ids.contains($0.id) }),
            last.items.isEmpty, last.nextSkip == nil,
            [first, second, filtered, recent, featured, search].allSatisfy({ result in
                !result.items.isEmpty && result.items.allSatisfy { $0.type == type }
            }), let item = first.items.first
        else { throw ClientError.response }
        let library = Library(addons: [addon])
        let detail = try await library.details(item, provider: addon).item
        guard detail.id == item.id, detail.type == type, !detail.name.isEmpty, detail.poster != nil else {
            throw ClientError.response
        }
        print(
            "Cinemeta \(type): \(first.items.count) + \(second.items.count) cards, \(search.items.count) search results; filters, metadata and end of catalog passed"
        )
    }
    let series = try await Library(addons: [addon]).search("Breaking Bad")
    guard let show = series.first(where: { $0.id == "tt0903747" && $0.type == "series" }) else {
        throw ClientError.response
    }
    let library = Library(addons: [addon])
    let details = try await library.details(show, provider: addon)
    let detail = details.item
    guard let selection = try await library.selection(detail, fallback: show),
        selection.seasons.first?.number == 1, selection.seasons.count >= 5,
        let final = selection.seasons.first(where: { $0.number == 5 })?.episodes.last,
        final.id == "tt0903747:5:16", final.episode == 16, !final.title.isEmpty,
        final.overview != nil, final.released != nil, detail.imdbRating != nil, !details.cast.isEmpty
    else { throw ClientError.response }
    print("Cinemeta: full series metadata, five seasons, episode IDs and release dates passed")
    do {
        _ = try await client.catalog(at: addon.url)
        preconditionFailure("Accepted a manifest as a catalog")
    } catch ClientError.response {}
    do {
        _ = try await client.fetch(
            addon.url.deletingLastPathComponent().appendingPathComponent("unknown.json"), limit: 524288)
        preconditionFailure("Unknown Cinemeta resource succeeded")
    } catch ClientError.status(404) {}
    print("Cinemeta: invalid catalog and HTTP 404 handled")
}

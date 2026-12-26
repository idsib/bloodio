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
    let url = try Address.manifest("stremio://example.org/token/manifest.json?version=1")
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [Fixture.self]
    let client = Client(configuration: config)
    let addon = try await client.load(url)
    let library = Library(addons: [addon], client: client)
    precondition(
        addon.endpoint("stream", "series", "a:1")?.absoluteString
            == "https://example.org/token/stream/series/a%3A1.json?version=1")
    precondition(addon.endpoint("catalog", "movie", "latest", extras: ["skip": "5"]) == nil)
    let results = try await library.search("Foo & bar")
    precondition(results.count == 1 && results[0].name == "Motion")
    let detail = try await library.details(results[0], provider: addon)
    precondition(detail.videos?.first?.value?.id == "a:1")
    let streams = try await library.streams(type: "movie", id: detail.id)
    precondition(
        streams.count == 3 && streams[0].direct != nil && streams[1].direct == nil && streams[2].external != nil)
    let hints = streams[0].subtitleHints
    precondition(hints["videoSize"] == "110" && hints["filename"] == "A & B.mp4")
    let subs = try await library.subtitles(type: "movie", id: detail.id, hints: hints)
    precondition(subs.first?.lang == "eng")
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
    async let demo = client.load(
        Address.manifest("https://stremio.github.io/stremio-static-addon-example/manifest.json"))
    let library = try await Library(addons: [cinema, subtitles, demo])
    let items = try await library.search("Big Buck Bunny")
    precondition(!items.isEmpty)
    let page = try await client.request(
        CatalogResult.self, at: library.addons[2].endpoint("catalog", "movie", "BigBuckBunnyCatalog")!)
    let movie = try await library.details(page.items[0], provider: library.addons[2])
    let streams = try await library.streams(type: movie.type, id: movie.id)
    let subs = try await library.subtitles(type: "movie", id: "tt1254207", hints: [:])
    precondition(movie.name == "Big Buck Bunny" && !streams.isEmpty && !subs.isEmpty)
    print(
        "Live: \(items.count) search results, \(movie.name), \(streams.count) stream descriptor(s), \(subs.count) subtitle descriptor(s)"
    )
}

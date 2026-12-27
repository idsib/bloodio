import AVKit
import os

private func sampleSubtitle(_ code: String, _ id: String, provider: String = "Catalog", file: String? = nil) -> Subtitle
{
    Subtitle(
        id: id, url: URL(string: "https://example.org/" + (file ?? "\(id).vtt"))!, language: code, provider: provider,
        manifest: nil, display: "\(Languages.label(code)) (\(provider))", title: nil)
}

@MainActor
func testSubtitles() async throws {
    let suite = "io.github.idsib.bloodio.subtitles." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let prefs = LanguagePreferences(defaults, device: "de-DE")
    precondition(
        prefs.useForced && !prefs.preferredOnly && prefs.preferred.isEmpty
            && prefs.audioTargets(original: "es") == ["de-de"])
    for item in Languages.options { precondition(Languages.label(item.code) == item.label) }
    precondition(Languages.label(" ENG ") == "English" && Languages.label("English  \t SDH") == "English")
    precondition(Languages.label("zh_TW") == "Chinese (Traditional)" && Languages.label("und") == "Unknown")
    precondition(Languages.code("Hindi Dutch") == "nl" && Languages.code("Lao Vietnamese") == "vi")
    precondition(Languages.code("Malayalam SDH") == "ml" && Languages.code("Brazilian Portuguese") == "pt-br")
    precondition(Languages.code("spa_MX") == "es-mx" && Languages.code("Spanish (Latin America)") == "es-419")
    precondition(
        Languages.code("Bahasa Malaysia", matching: true) == "ms" && Languages.matches("Bahasa Indonesia", "ind"))
    precondition(Languages.sameAudio("pt-BR", "por") && !Languages.matches("pt-BR", "pt"))
    precondition(!Languages.matches("es-419", "es") && Languages.matches("dual.cze", "cs"))
    precondition(Languages.mentions("en", in: "v2.en.hi") && !Languages.mentions("en", in: "french"))
    precondition(
        Languages.original("jpn", country: "France") == "ja" && Languages.original(nil, country: "Japan") == "ja")
    let english = MediaTrack(id: "0", label: "English", language: "eng")
    let spanish = MediaTrack(id: "1", label: "Spanish", language: "spa")
    let forced = MediaTrack(id: "2", label: "English Signs & Songs", language: "en")
    let wrong = MediaTrack(id: "3", label: "Forced", language: "rus")
    let brazil = MediaTrack(id: "4", label: "Brasil", language: "por")
    let portugal = MediaTrack(id: "5", label: "Portugal", language: "pt")
    precondition(forced.forced && wrong.forced && brazil.key == "pt-br" && portugal.key == "pt")
    precondition(MediaTrack.preferredAudio([spanish, english], targets: ["en", "es"], selected: 0) == 1)
    precondition(
        MediaTrack.preferredAudio([MediaTrack(id: "0", label: "French", language: nil)], targets: ["fr"], selected: nil)
            == 0)
    precondition(
        MediaTrack.preferredAudio(
            [MediaTrack(id: "0", label: "French", language: "de")], targets: ["fr"], selected: nil) == nil)
    precondition(english.restoreAudio(in: [MediaTrack(id: "0", label: "English", language: "es"), english]) == 1)
    precondition(forced.restoreSubtitle(in: [english, wrong]) == nil)
    precondition(english.restoreSubtitle(in: [MediaTrack(id: "0", label: "Spanish", language: "es"), english]) == 1)
    defaults.set("original", forKey: LanguagePreferences.audioKey)
    defaults.set("en", forKey: LanguagePreferences.secondAudioKey)
    defaults.set("es", forKey: LanguagePreferences.secondSubtitleKey)
    let original = LanguagePreferences(defaults, device: "fr")
    precondition(
        original.audioTargets(original: nil) == ["fr", "en"] && original.audioTargets(original: "jpn") == ["ja", "en"])
    precondition(original.automatic.isEmpty && original.preferred == ["es"])
    precondition(SubtitlePlan(audio: nil, preferredAudio: [], languages: original) == nil)
    defaults.set("en", forKey: LanguagePreferences.subtitleKey)
    func plan(_ audio: MediaTrack?) -> SubtitlePlan {
        SubtitlePlan(audio: audio, preferredAudio: ["en"], languages: LanguagePreferences(defaults))!
    }
    let en = sampleSubtitle("en", "en")
    let es = sampleSubtitle("es", "es")
    let forcedEn = sampleSubtitle("en", "forced-en")
    let unknown = sampleSubtitle("und", "unknown")
    let fr = sampleSubtitle("fr", "fr", file: "film.ssa?ext=.srt")
    precondition(fr.badge == "ASS" && en.badge == nil && forcedEn.forced)
    let same = plan(english)
    precondition(same.forcedOnly && same.targets == ["en"])
    precondition(
        same.choose(tracks: [english, wrong], addons: [forcedEn], loading: true, current: .embedded(1)) == .off)
    precondition(
        same.choose(tracks: [english, forced], addons: [forcedEn], loading: true, current: .embedded(1)) == .embedded(1)
    )
    precondition(same.choose(tracks: [], addons: [en, forcedEn], loading: false, current: .off) == .addon(forcedEn))
    let normal = plan(spanish)
    precondition(!normal.forcedOnly && normal.targets == ["en", "es"])
    precondition(normal.choose(tracks: [forced, english], addons: [en], loading: false, current: .off) == .embedded(1))
    precondition(normal.choose(tracks: [spanish], addons: [es], loading: true, current: .off) == .off)
    precondition(normal.choose(tracks: [spanish], addons: [en], loading: false, current: .embedded(0)) == .addon(en))
    precondition(
        normal.choose(tracks: [], addons: [es, forcedEn, en], loading: false, current: .addon(es)) == .addon(en))
    defaults.set(false, forKey: LanguagePreferences.forcedKey)
    defaults.set("pt-BR", forKey: LanguagePreferences.subtitleKey)
    precondition(
        plan(nil).choose(tracks: [portugal, brazil], addons: [], loading: false, current: .off) == .embedded(1))
    defaults.set("pt", forKey: LanguagePreferences.subtitleKey)
    precondition(
        plan(nil).choose(tracks: [brazil, portugal], addons: [], loading: false, current: .off) == .embedded(1))
    precondition(plan(nil).choose(tracks: [brazil], addons: [], loading: false, current: .off) == .off)
    defaults.set("es-419", forKey: LanguagePreferences.subtitleKey)
    let latin = MediaTrack(id: "lat", label: "Spanish Latino", language: "es")
    precondition(plan(nil).choose(tracks: [spanish, latin], addons: [], loading: false, current: .off) == .embedded(1))
    let generic = [
        MediaTrack(id: "0", label: "Castilian", language: "es"), MediaTrack(id: "1", label: "Latino", language: "spa"),
    ]
    precondition(plan(nil).choose(tracks: generic, addons: [], loading: false, current: .off) == .embedded(1))
    defaults.set("en", forKey: LanguagePreferences.subtitleKey)
    defaults.set(true, forKey: LanguagePreferences.preferredOnlyKey)
    let groups = SubtitleGroup.menu(
        tracks: [brazil, english], addons: [es, en, en, fr, unknown],
        languages: LanguagePreferences(defaults), current: .addon(fr))
    precondition(
        groups.map(\.key) == ["en", "es", "fr", Languages.unknown]
            && groups.first?.choices == [.embedded(1), .addon(en)])
    precondition(Subtitle.merge([en, en], [en, es]) == [en, es])

    let saved = SavedSubtitle(en, itemID: "show|1|1")
    precondition(!saved.belongs(to: "show|1|2") && saved.belongs(to: "show|1|1"))
    let alternative = sampleSubtitle("en", "en", provider: "Other", file: "other.srt")
    precondition(
        saved.restore([alternative], loading: true) == nil
            && saved.restore([alternative], loading: false) == alternative)
    precondition(saved.restore([alternative, en], loading: false) == en)
    let media = Engine.catalog(Data(#"{"metas":[{"id":"show","name":"Example","type":"series"}]}"#.utf8))!.items[0]
    let profiles = Profiles(defaults)
    let memory = TrackMemory(profiles, media: media)!
    try memory.remember(audio: english)
    try memory.remember(.addon(en), tracks: [], itemID: "show|1|1")
    let reloaded = TrackMemory(Profiles(defaults), media: media)!.saved
    guard case .addon(let restored) = reloaded.subtitle else { preconditionFailure("Missing title preference") }
    precondition(reloaded.audio == english && restored.restore([en], loading: false) == en)
    precondition(!String(decoding: defaults.data(forKey: "profiles.v1")!, as: UTF8.self).contains("example.org"))
    try profiles.name("Another", create: true)
    precondition(TrackMemory(profiles, media: media)!.saved.audio == nil)
    try profiles.select(0)
    try profiles.clearHistory()
    precondition(memory.saved.audio == nil && memory.saved.subtitle == nil)
    print("Subtitles: language variants, forced choices, preferences, ranking, filtering and episode isolation passed")
    try await testSubtitleRequests()
    try await testPlayerPreferences(defaults: defaults, media: media)
}

final class SubtitleFixture: URLProtocol, @unchecked Sendable {
    static let requests = OSAllocatedUnfairLock(initialState: [String]())
    private let cancelled = OSAllocatedUnfairLock(initialState: false)
    static func client() -> Client {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Self.self]
        return Client(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() { cancelled.withLock { $0 = true } }

    override func startLoading() {
        let url = request.url!
        let path = url.path
        let range = request.value(forHTTPHeaderField: "Range") ?? ""
        Self.requests.withLock { $0.append((request.httpMethod ?? "") + path + range) }
        func send(_ status: Int, _ data: Data, headers: [String: String] = [:]) {
            guard !cancelled.withLock({ $0 }) else { return }
            let reply = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers)!
            client?.urlProtocol(self, didReceive: reply, cacheStoragePolicy: .notAllowed)
            if !data.isEmpty { client?.urlProtocol(self, didLoad: data) }
            client?.urlProtocolDidFinishLoading(self)
        }
        if request.httpMethod == "HEAD" {
            send(
                200, Data(),
                headers: [
                    "Content-Length": path == "/tiny" ? "8192" : "150000",
                    "Accept-Ranges": path == "/disabled" ? "None" : "bytes",
                ])
        } else if !range.isEmpty {
            var data = Data(count: path == "/short" ? 128 : 65536)
            if range == "bytes=0-65535" {
                data[1] = 2
            } else if range == "bytes=84464-149999" {
                data[65528] = 1
            } else {
                return send(416, Data())
            }
            let contentRange = path == "/misplaced" ? "bytes 0-65535/150000" : "bytes " + range.dropFirst(6) + "/150000"
            send(path == "/ignored" ? 200 : 206, data, headers: ["Content-Range": contentRange])
        } else if path.contains("/slow/") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [self] in
                guard !cancelled.withLock({ $0 }) else { return }
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(
                    self,
                    didLoad: Data(#"{"subtitles":[{"id":"one","lang":"eng","url":"https://example.org/en.vtt"}]}"#.utf8)
                )
                client?.urlProtocolDidFinishLoading(self)
            }
        } else if path.contains("/fast/") {
            send(
                200,
                Data(
                    """
                    {"subtitles":[false,{},{"url":"file:///bad"},{"url":"https://localhost/bad"},
                    {"locale":"spa","url":"https://example.org/es.srt","label":"Spanish SubRip"}]}
                    """.utf8))
        } else if path == "/en.vtt" {
            send(200, Data("WEBVTT\n\n00:00.000 --> 00:14.000\nAutomatic caption\n\n".utf8))
        } else if path == "/es.srt" {
            send(200, Data("1\n00:00:00,000 --> 00:00:14,000\nManual caption\n\n".utf8))
        } else if path != "/timeout" && !path.contains("/hang/") {
            send(503, Data())
        }
    }

    static func provider(_ name: String) throws -> Addon {
        try Addon(
            url: Address.manifest("https://example.org/\(name)/manifest.json"),
            data: Data(
                """
                {"name":"\(name)","id":"\(name)","version":"1","resources":[{"name":"Subtitle","types":["series"],"idPrefixes":["show"]}]}
                """.utf8))
    }
}

@MainActor
private func testSubtitleRequests() async throws {
    let client = SubtitleFixture.client()
    let source = URL(string: "https://example.org/media.mp4")!
    let library = try Library(addons: ["slow", "bad", "fast"].map(SubtitleFixture.provider), client: client)
    let info = try await client.movieHash(source)
    precondition(info?.size == 150000 && info?.hash == String(format: "%016llx", 150513))
    for path in ["tiny", "disabled", "short", "ignored", "misplaced"] {
        let result = try? await client.movieHash(URL(string: "https://example.org/\(path)")!)
        precondition(result == nil)
    }
    let data = Data(
        """
        {"streams":[{"url":"https://example.org/movie.mp4?private=1",
        "subtitles":[{"url":"file:///a.vtt"},{"url":"https://example.org/en.vtt","lang":"eng","name":"Sidecar"}]}]}
        """.utf8)
    let stream = Engine.streams(data)!.first!
    precondition(stream.subtitleHints["filename"] == "movie.mp4" && stream.subtitles?.count == 1)
    precondition(stream.subtitles?.first?.subtitle()?.display == "Sidecar")
    let meta = Engine.metadata(
        Data(#"{"meta":{"type":"series","name":"Example","id":"show","language":"jpn","country":"Japan"}}"#.utf8))
    precondition(meta?.language == "jpn" && meta?.country == "Japan")
    var snapshots = [[String]]()
    let result = try await library.subtitles(
        type: "tv", id: "show:1", hints: ["filename": "odd & (test).mp4"], source: source
    ) { list in
        snapshots.append(list.map(\.language))
    }
    precondition(snapshots.contains(["es"]) && snapshots.last == ["en", "es"] && snapshots.count == 3)
    precondition(result.last?.id == "fast_4" && result.last?.title == "Spanish SubRip")
    precondition(
        SubtitleFixture.requests.withLock {
            $0.contains { $0.contains("videoHash=\(info!.hash)&videoSize=150000&filename=odd & (test).mp4") }
        })
    SubtitleFixture.requests.withLock { $0.removeAll() }
    let bad = try Library(addons: [SubtitleFixture.provider("bad")], client: client)
    let empty = try await bad.subtitles(type: "series", id: "show", hints: ["videoHash": "present"], source: source)
    precondition(empty.isEmpty && SubtitleFixture.requests.withLock { $0.count } == 1)
    for (kind, id, url) in [
        ("movie", "show", source), ("series", "unmatched", source), ("tv", "show", URL(fileURLWithPath: "/sample")),
    ] {
        do {
            _ = try await library.subtitles(type: kind, id: id, hints: [:], source: url)
            preconditionFailure("An incompatible provider received a subtitle request")
        } catch ClientError.unsupported {}
    }
    precondition(SubtitleFixture.requests.withLock { $0.count } == 1)
    let request = URLRequest(url: URL(string: "https://example.org/timeout")!)
    do {
        _ = try await client.response(request, limit: 128, redirects: true, timeout: .milliseconds(50))
        preconditionFailure("Request did not time out")
    } catch ClientError.unavailable {}
    for _ in 0..<20 {
        let task = Task.detached {
            try await client.response(request, limit: 128, redirects: true, timeout: .seconds(1))
        }
        task.cancel()
        do {
            _ = try await task.value
            preconditionFailure("An immediately cancelled request returned a response")
        } catch is CancellationError {}
    }
    let hung = try Library(addons: [SubtitleFixture.provider("hang")], client: client)
    let cancelled = Task { try await hung.subtitles(type: "series", id: "show", hints: [:]) }
    try await waitFor("Start subtitle request") {
        SubtitleFixture.requests.withLock { $0.last?.contains("/hang/") == true }
    }
    cancelled.cancel()
    do {
        _ = try await cancelled.value
        preconditionFailure("Subtitle request did not cancel")
    } catch is CancellationError {}
    print("Subtitles: range checksum, extras, descriptor validation, ordering, timeout and cancellation passed")
}

@MainActor
private func testPlayerPreferences(defaults: UserDefaults, media: Media) async throws {
    defaults.set("es", forKey: LanguagePreferences.audioKey)
    defaults.set("en", forKey: LanguagePreferences.subtitleKey)
    defaults.set(false, forKey: LanguagePreferences.forcedKey)
    let clip = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
    defer { try? FileManager.default.removeItem(at: clip) }
    try await MediaFixture.write(to: clip, seconds: 15, audio: true)
    let library = Library(addons: [], client: SubtitleFixture.client())
    let context = PlaybackContext(
        library: library, type: media.type, videoID: "show:1", season: 1, episode: 1, original: "en", hints: [:])
    let inline = [
        sampleSubtitle("en", "broken"), sampleSubtitle("en", "en"), sampleSubtitle("es", "es", file: "es.srt"),
    ]
    func open() throws -> (PlayerWindow, NSView) {
        let window = try PlayerWindow(
            url: clip, name: "Player preferences", inline: inline, options: PlayerOptions(defaults),
            context: context, memory: TrackMemory(Profiles(defaults), media: media))
        return (window, NSApp.windows.first { $0.title == "Player preferences" && $0.isVisible }!.contentView!)
    }
    func caption(_ root: NSView) -> String? {
        let overlay = views(root).compactMap { $0 as? AVPlayerView }.first?.contentOverlayView
        return overlay?.subviews.compactMap { $0 as? NSTextField }.first { !$0.isHidden }?.stringValue
    }
    func menu(_ root: NSView, audio: Bool = false) -> NSPopUpButton? {
        views(root).compactMap { $0 as? NSPopUpButton }.first {
            $0.itemTitles.first?.hasPrefix(audio ? "Audio · " : "Subtitles off") == true
        }
    }
    func pick(_ index: Int, in control: NSPopUpButton) {
        control.selectItem(at: index)
        control.sendAction(control.action, to: control.target)
    }
    let (first, root) = try open()
    try await waitFor("Automatic caption after failed first file") { caption(root) == "Automatic caption" }
    let audio = menu(root, audio: true)!
    precondition(audio.indexOfSelectedItem == 1)
    let subtitles = menu(root)!
    pick(subtitles.itemTitles.firstIndex { $0.contains("(Catalog)") && $0.hasPrefix("Spanish") }!, in: subtitles)
    try await waitFor("User caption selection") { caption(root) == "Manual caption" }
    pick(0, in: audio)
    precondition(caption(root) == "Manual caption")
    first.close()
    let (second, next) = try open()
    try await waitFor("Remember manual tracks") {
        caption(next) == "Manual caption" && menu(next, audio: true)?.indexOfSelectedItem == 0
    }
    pick(0, in: menu(next)!)
    second.close()
    let (third, final) = try open()
    defer { third.close() }
    try await waitFor("Off restored after reopening") { menu(final, audio: true) != nil }
    guard case .off = TrackMemory(Profiles(defaults), media: media)!.saved.subtitle else {
        preconditionFailure("Off lost")
    }
    precondition(menu(final)?.indexOfSelectedItem == 0 && caption(final) == nil)
    print("Subtitles: AVKit audio preference, fallback, manual choice, restoration and Off passed")
}

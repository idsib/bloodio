import AppKit

private final class ServiceFixture: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        let body: String
        let status: Int
        let app = request.value(forHTTPHeaderField: "trakt-api-key")
        switch (url.host, url.path) {
        case ("auth.trakt.tv", "/oauth/device/code"):
            precondition(request.httpMethod == "POST" && request.value(forHTTPHeaderField: "Authorization") == nil)
            let host = app == "invalid-fixture" ? "example.org" : "auth.trakt.tv"
            body = """
                {"user_code":"ABC12345","device_code":"test","verification_url":"https://\(host)/activate","expires_in":30,"interval":1}
                """
            status = 200
        case ("auth.trakt.tv", "/oauth/device/token"):
            precondition(request.httpMethod == "POST" && app == "test-client")
            body = #"{"access_token":"sample","refresh_token":"sample-refresh","expires_in":604800}"#
            status = 200
        case ("api.trakt.tv", "/sync/watchlist/movies/added/desc"),
            ("api.trakt.tv", "/sync/watchlist/shows/added/desc"):
            precondition(request.value(forHTTPHeaderField: "Authorization") == "Bearer sample" && app == "test-client")
            precondition(url.query == "limit=100" && request.httpMethod == "GET")
            body =
                url.path.contains("/movies/")
                ? #"[null,{"movie":{"title":"First","year":2024,"ids":{"imdb":"tt1"}}},{"movie":{"title":"Invalid","ids":{"imdb":"bad"}}}]"#
                : #"[{"show":{"title":"Second","ids":{"imdb":"tt2"}}}]"#
            status = 200
        case ("api.github.com", "/repos/idsib/bloodio/releases/latest"):
            precondition(request.value(forHTTPHeaderField: "Authorization") == nil)
            body = #"{"tag_name":"v9.1.3","draft":false,"prerelease":false}"#
            status = 200
        default:
            body = "{}"
            status = 404
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor
func testScreens() async throws {
    let suite = "io.github.idsib.bloodio.screens." + UUID().uuidString
    let prefs = UserDefaults(suiteName: suite)!
    defer { prefs.removePersistentDomain(forName: suite) }
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [ServiceFixture.self]
    let client = Client(configuration: config)
    let browser = Browser(client: client, defaults: prefs)
    browser.start(fresh: true)
    let window = browser.window
    defer { window.close() }
    let root = window.contentView!
    func button(_ title: String) -> ActionButton? {
        views(root).compactMap { $0 as? ActionButton }.first { $0.title == title }
    }
    func picker(_ name: String) -> Picker? {
        views(root).compactMap { $0 as? Picker }.first { $0.accessibilityLabel() == name }
    }
    func choose(_ name: String, _ option: String) throws {
        guard let control = picker(name), let index = control.itemTitles.firstIndex(of: option) else {
            throw ClientError.response
        }
        control.selectItem(at: index)
        control.sendAction(control.action, to: control.target)
    }
    func toggle(_ name: String) -> HeroSwitch {
        views(root).compactMap { $0 as? HeroSwitch }.first { $0.title == name }!
    }
    func settings(_ page: SettingsSection) {
        browser.settingsSection = page
        browser.showSettings()
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
    }
    func checkPlayerLayout() {
        let control = picker("Preferred Language")!
        let document = control.enclosingScrollView!.documentView!
        precondition(document.bounds.width >= 460 && control.bounds.width >= 120, "Player settings collapsed")
        precondition(document.convert(control.bounds, from: control).maxX <= document.bounds.width)
    }
    func count() -> Int {
        window.displayIfNeeded()
        return views(root).compactMap { $0 as? NSCollectionView }.first?.numberOfItems(inSection: 0) ?? -1
    }
    settings(.preferences)
    for section in SettingsSection.allCases { precondition(button(section.rawValue)?.image != nil) }
    try choose("Start page", "Library")
    try choose("Appearance", "Light")
    precondition(window.appearance?.name == .aqua && prefs.integer(forKey: "startPage") == 2)
    try choose("Appearance", "Dark")
    settings(.player)
    try screenshot(root, name: "player-settings")
    checkPlayerLayout()
    let filter = toggle("Show Only Preferred Languages")
    precondition(!filter.isEnabled && toggle("Use Forced Subtitles").state == .on)
    try choose("Preferred Language", "English")
    precondition(filter.isEnabled)
    filter.performClick(nil)
    try choose("Preferred Audio Language", "Original language")
    try choose("Secondary Audio Language", "Japanese")
    try choose("Secondary Preferred Language", "Spanish (Latin America)")
    try choose("Subtitle size", "26 pt")
    toggle("Find subtitles").performClick(nil)
    settings(.streaming)
    try choose("Forward buffer", "12 s")
    try choose("Peak bitrate", "6 Mbps")
    settings(.shortcuts)
    try choose("Seek interval", "15 s")
    settings(.playback)
    toggle("Pause when minimized").performClick(nil)
    let options = PlayerOptions(UserDefaults(suiteName: suite))
    precondition(
        !options.discoverSubtitles && options.languages.preferredOnly
            && options.languages.preferred == ["en", "es-419"])
    precondition(options.languages.audioTargets(original: "de") == ["de", "ja"])
    precondition(
        options.buffer == 12 && options.bitrate == 6 && options.caption == 26 && options.seek == 15
            && options.pauseWhenMinimized)
    let item = try Playback.item(URL(string: "https://example.org/program.m3u8")!, options: options)
    precondition(item.preferredForwardBufferDuration == 12 && item.preferredPeakBitRate == 6_000_000)
    settings(.content)
    toggle("Recommendations").performClick(nil)
    precondition(!Profiles(prefs).current.recommendations)
    try browser.profiles.name("Guest", create: true)
    settings(.account)
    try choose("Active profile", "Me")
    precondition(browser.profiles.selected == 0)
    settings(.integrations)
    precondition(button("Connect") != nil)
    let trakt = Trakt(client: client, profile: browser.profiles.current.id)
    for bad in ["x", "invalid-fixture"] {
        do {
            _ = try await trakt.begin(bad)
            preconditionFailure("Invalid Trakt authorization accepted")
        } catch ClientError.response {}
    }
    let device = try await trakt.begin("test-client")
    let session = try await trakt.connect("test-client", device: device)
    let items = try await trakt.watchlist(session)
    precondition(items.map(\.type) == ["movie", "series"])
    let countAdded = try browser.profiles.importWatchlist(items)
    precondition(countAdded == 2)
    settings(.updates)
    button("Check now")!.performClick(nil)
    try await waitFor("Stable release check") { prefs.string(forKey: "latestStable") == "9.1.3" }
    window.setContentSize(NSSize(width: 780, height: 560))
    settings(.player)
    precondition(picker("Settings section")?.isHidden == false)
    try screenshot(root, name: "player-settings-small")
    checkPlayerLayout()
    try choose("Settings section", "Playback & App")
    precondition(browser.settingsSection == .playback)
    window.setContentSize(NSSize(width: 1100, height: 730))
    browser.go(.library)
    precondition(count() == 2)
    try choose("Library order", "Z–A")
    precondition(Profiles(prefs).current.order == "za" && browser.profiles.project("za").first?.name == "Second")
    let search = views(root).compactMap { $0 as? NSSearchField }.first!
    search.stringValue = "FIRST"
    search.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: search))
    precondition(count() == 1)
    browser.showDetail(items[0], provider: nil)
    button("Mark watched")!.performClick(nil)
    precondition(button("Watched") != nil && browser.profiles.project("watched").count == 1)
    button("Saved")!.performClick(nil)
    precondition(button("Save") != nil)
    button("Save")!.performClick(nil)
    button("Back")!.performClick(nil)
    try choose("Library order", "Not Watched")
    precondition(count() == 1 && Profiles(prefs).project("unwatched").first?.id == "tt2")
    try choose("Library order", "Watched")
    precondition(count() == 1 && Profiles(prefs).project("watched").first?.id == "tt1")
    let fresh = Browser(client: client, defaults: prefs)
    fresh.start()
    defer { fresh.window.close() }
    precondition(views(fresh.window.contentView!).contains { $0 is LibraryPage })
    print("Settings: navigation, persisted controls, library, profiles, Trakt device flow and update fixtures passed")
}

func testFeeds() throws {
    let manifest = Data(
        """
        {"id":"catalog","name":"Example","version":"1","resources":["catalog"],"catalogs":[
        {"type":"movie","id":"top","name":"Popular","extra":[{"name":"genre","options":["Action","Drama"]}]},
        {"type":"movie","id":"year","name":"New","extra":[{"name":"genre","isRequired":true,"options":["2026","2025"]}]},
        {"type":"series","id":"top","name":"Popular","extra":[{"name":"genre","options":["Drama"]}]},
        {"type":"series","id":"imdbRating","name":"Featured","extra":[{"name":"genre","options":["Drama"]}]}]}
        """.utf8)
    let addon = try Addon(url: Address.manifest(Addon.cinemeta), data: manifest)
    let feeds = Feed.all([("public", addon)])
    let anime = feeds.filter(\.anime)
    precondition(anime.map(\.name) == ["Popular", "New", "Featured"])
    precondition(anime.allSatisfy { $0.endpoint()?.path.contains("genre=Anime") == true })
    let year = feeds.first { !$0.years.isEmpty }!
    precondition(year.endpoint(year: "2025")?.path.hasSuffix("/genre=2025.json") == true)
    let rows = Engine.catalog(
        Data(
            """
            {"metas":[{"id":"a","name":"First","type":"series","country":"Japan","genres":["Animation","Drama"],"released":"2025-01-03T00:00:00.000Z"},
            {"id":"b","name":"Second","type":"series","genres":["Action"],"released":"2026-01-03T00:00:00.000Z"},
            {"id":"c","name":"Third","type":"series","genres":["Anime"],"released":"2027-01-03T00:00:00.000Z"}]}
            """.utf8))!.items
    precondition(rows.map(\.anime) == [true, false, true])
    let today = ISO8601DateFormatter().date(from: "2026-02-01T00:00:00Z")!
    precondition(year.filter(rows, genre: "Cinema", now: today).map(\.id) == ["b"])
    precondition(anime[1].filter(rows, genre: "").map(\.id) == ["c", "b", "a"])
    precondition(anime[0].filter(rows, genre: "Drama").map(\.id) == ["a"])
    print("Discover: anime, year, genre and recent premiere filters passed")
}

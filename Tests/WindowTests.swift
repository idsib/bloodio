import AVKit
import os

@MainActor func views(_ root: NSView) -> [NSView] {
    [root] + root.subviews.flatMap(views)
}

@MainActor func screenshot(_ root: NSView, name: String) throws {
    guard CommandLine.arguments.contains("--screenshots"), let frame = root.superview else { return }
    let image = frame.bitmapImageRepForCachingDisplay(in: frame.bounds)!
    frame.cacheDisplay(in: frame.bounds, to: image)
    try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/\(name).png"))
}

@MainActor func waitFor(_ description: String, timeout: TimeInterval = 8, _ match: () -> Bool) async throws {
    let deadline = Date().addingTimeInterval(timeout)
    while !match() {
        if Date() >= deadline {
            print("Timed out: \(description)")
            throw MediaFixture.Failure.timeout
        }
        try await Task.sleep(nanoseconds: 20_000_000)
    }
}

@MainActor func testWindows() async throws {
    let suite = "io.github.idsib.bloodio.tests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let app = NSApplication.shared
    let logo = NSImage(contentsOfFile: "assets/branding/logo.png")!
    logo.setName("logo")
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [Fixture.self]
    let browser = Browser(client: Client(configuration: config), defaults: defaults)
    let window = browser.window
    browser.start()
    defer { window.close() }
    let root = window.contentView!
    func button(_ title: String) -> ActionButton? {
        views(root).compactMap { $0 as? ActionButton }.first { $0.title == title }
    }
    window.displayIfNeeded()
    let marks = views(root).compactMap { $0 as? NSImageView }.filter { $0.image === logo }
    precondition(
        window.isVisible && marks.contains { $0.frame.width == 356 } && marks.contains { $0.frame.width == 122 })
    for page in Destination.allCases { precondition(button(page.title)?.image != nil) }
    try screenshot(root, name: "welcome")
    button("Player…")!.performClick(nil)
    try await waitFor("Player settings") { window.attachedSheet != nil }
    let sheet = window.attachedSheet!
    let settings = views(sheet.contentView!).compactMap { $0 as? Picker }.first!
    precondition(settings.indexOfSelectedItem == 0 && settings.item(at: 1)?.isEnabled == (MPV.detect() != nil))
    if MPV.detect() != nil { settings.selectItem(at: 1) }
    views(sheet.contentView!).compactMap { $0 as? NSButton }.first { $0.title == "Save" }!.performClick(nil)
    try await waitFor("Save default player") {
        window.attachedSheet == nil && defaults.object(forKey: MPV.preference) != nil
    }
    precondition(defaults.bool(forKey: MPV.preference) == (MPV.detect() != nil))
    defaults.set(false, forKey: MPV.preference)
    button("Browse Cinemeta")!.performClick(nil)
    try await waitFor("Catalog card") {
        window.displayIfNeeded()
        return views(root).contains { ($0 as? NSTextField)?.stringValue == "Motion" }
    }
    precondition(Installation.saved(in: defaults).count == 1)
    browser.focusSearch()
    let search = views(root).compactMap { $0 as? NSSearchField }.first!
    search.stringValue = "Motion"
    search.sendAction(search.action, to: search.target)
    let collection = views(root).compactMap { $0 as? NSCollectionView }.first!
    try await waitFor("Search results") {
        window.displayIfNeeded()
        return button("Clear") != nil && collection.visibleItems().count == 1
    }
    let index = IndexPath(item: 0, section: 0)
    collection.delegate?.collectionView?(collection, didSelectItemsAt: [index])
    try await waitFor("Stream selection") { button("Play") != nil }
    let picker = views(root).compactMap { $0 as? Picker }.first { $0.itemTitles == ["One", "Two"] }!
    picker.selectItem(at: 1)
    picker.sendAction(picker.action, to: picker.target)
    try await waitFor("Second video") { button("Play") != nil }
    browser.back()
    precondition(button("Clear") != nil)
    browser.showAddons()
    let before = browser.installed[0]
    browser.install(Addon.cinemeta, replacing: before)
    try await waitFor("Reconfigure installed addon") { button("Configure") != nil }
    precondition(browser.installed.count == 1 && browser.installed.first?.key == before.key)
    button("Reload")!.performClick(nil)
    try await waitFor("Reload verified configuration") { button("Refresh") != nil && browser.providers.count == 1 }
    browser.showAddons()
    button("Remove")!.performClick(nil)
    browser.back()
    precondition(Installation.saved(in: defaults).isEmpty && button("Browse Cinemeta") != nil)
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
    defer { try? FileManager.default.removeItem(at: file) }
    try await MediaFixture.write(to: file, seconds: 15, audio: true)
    browser.play(file, "Synthetic clip")
    let playerWindow = app.windows.first { $0.title == "Synthetic clip" }!
    let surface = views(playerWindow.contentView!).compactMap { $0 as? AVPlayerView }.first!
    try await waitFor("Video presented") { surface.isReadyForDisplay && surface.player!.currentTime().seconds > 0.1 }
    let player = surface.player!
    let item = player.currentItem!
    guard let group = try await item.asset.loadMediaSelectionGroup(for: .audible), group.options.count == 2 else {
        throw MediaFixture.Failure.decode
    }
    func audioMenu() -> NSPopUpButton? {
        views(playerWindow.contentView!).compactMap { $0 as? NSPopUpButton }.first {
            $0.itemTitles.first?.hasPrefix("Audio · ") == true && !$0.isHidden
        }
    }
    try await waitFor("Audio menu") { audioMenu() != nil }
    let audio = audioMenu()!
    let other = audio.indexOfSelectedItem == 0 ? 1 : 0
    audio.selectItem(at: other)
    audio.sendAction(audio.action, to: audio.target)
    try await waitFor("Alternate audio selection") {
        item.currentMediaSelection.selectedMediaOption(in: group) == group.options[other]
    }
    func key(_ code: UInt16) {
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: playerWindow.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "",
            isARepeat: false, keyCode: code)!
        surface.keyDown(with: event)
    }
    key(49)
    try await waitFor("Pause") { player.rate == 0 }
    key(124)
    try await waitFor("Forward") { player.currentTime().seconds >= 10 }
    key(123)
    try await waitFor("Backward") { player.currentTime().seconds < 5 }
    key(49)
    try await waitFor("Resume") { player.rate > 0 }
    precondition(surface.showsFullScreenToggleButton && playerWindow.collectionBehavior.contains(.fullScreenPrimary))
    try screenshot(playerWindow.contentView!, name: "player")
    if CommandLine.arguments.contains("--fullscreen") {
        for event in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
            let finished = OSAllocatedUnfairLock(initialState: false)
            let observer = NotificationCenter.default.addObserver(forName: event, object: playerWindow, queue: .main) {
                _ in
                finished.withLock { $0 = true }
            }
            defer { NotificationCenter.default.removeObserver(observer) }
            playerWindow.toggleFullScreen(nil)
            try await waitFor(event.rawValue) { finished.withLock { $0 } }
            precondition(
                playerWindow.styleMask.contains(.fullScreen) == (event == NSWindow.didEnterFullScreenNotification))
        }
        print("Player: full screen entry and exit passed")
    }
    print("Player: default selection, alternate AAC tracks, keyboard seeking, pause and resume passed")
    playerWindow.close()
    precondition(surface.player == nil)
    print("AppKit: artwork, installation, catalog, search, videos, streams, removal and video display passed")
}

// Interrupt one request before it reaches the network. Every response still comes from the live provider.
private final class InterruptedPage: URLProtocol {
    private static let pending = OSAllocatedUnfairLock(initialState: true)

    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.path.hasPrefix("/catalog/movie/top/skip=") == true && pending.withLock { $0 }
    }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        Self.pending.withLock { $0 = false }
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
}

@MainActor func testCinemetaWindow() async throws {
    let suite = "io.github.idsib.bloodio.live." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [InterruptedPage.self]
    let browser = Browser(client: Client(configuration: config), defaults: defaults)
    let window = browser.window
    browser.start(fresh: true)
    defer { window.close() }
    let root = window.contentView!
    func button(_ title: String) -> ActionButton? {
        views(root).compactMap { $0 as? ActionButton }.first { $0.title == title }
    }
    func select(_ prefix: String) throws {
        for picker in views(root).compactMap({ $0 as? Picker }) {
            if let index = picker.itemTitles.firstIndex(where: { $0.hasPrefix(prefix) }) {
                picker.selectItem(at: index)
                picker.sendAction(picker.action, to: picker.target)
                return
            }
        }
        throw ClientError.manifest
    }
    func displayed(_ stage: String, after count: Int = 0) async throws -> NSCollectionView {
        var collection: NSCollectionView?
        try await waitFor(stage, timeout: 55) {
            window.displayIfNeeded()
            guard let cards = views(root).compactMap({ $0 as? NSCollectionView }).first else { return false }
            collection = cards
            return cards.numberOfItems(inSection: 0) > count
                && cards.visibleItems().contains { item in
                    guard let title = item.view.toolTip, !title.isEmpty else { return false }
                    let fields = views(item.view)
                    return fields.contains { ($0 as? NSTextField)?.stringValue == title && $0.frame.width > 0 }
                        && fields.contains { $0 is Poster && $0.frame.height > 0 && $0.layer?.contents != nil }
                }
        }
        return collection!
    }
    button("Browse Cinemeta")?.performClick(nil)
    for type in ["Movie", "Series"] {
        if type == "Series" { button("Series")?.performClick(nil) }
        let cards = try await displayed("\(type) grid and poster")
        let first = cards.numberOfItems(inSection: 0)
        guard let more = button("Load more"), more.isEnabled else { throw ClientError.response }
        cards.scrollToItems(at: [IndexPath(item: first - 1, section: 0)], scrollPosition: .bottom)
        window.displayIfNeeded()
        let offset = cards.visibleRect.minY
        more.performClick(nil)
        if type == "Movie" {
            try await waitFor("Network interruption") {
                more.isEnabled
                    && views(root).contains {
                        ($0 as? NSTextField)?.stringValue == ClientError.unavailable.localizedDescription
                    }
            }
            guard cards.numberOfItems(inSection: 0) == first else { throw ClientError.response }
            more.performClick(nil)
        }
        _ = try await displayed("\(type) pagination", after: first)
        guard offset > 0, abs(cards.visibleRect.minY - offset) < 1 else { throw ClientError.response }
        print("Cinemeta window: \(type) grid grew from \(first) to \(cards.numberOfItems(inSection: 0)) titles")
        button("Refresh")?.performClick(nil)
        _ = try await displayed("\(type) refresh")
        guard cards.visibleRect.minY == 0, cards.numberOfItems(inSection: 0) == first else {
            throw ClientError.response
        }
        if CommandLine.arguments.contains("--screenshots") {
            try await waitFor("\(type) visible posters", timeout: 55) {
                let posters = cards.visibleItems().flatMap { views($0.view) }.compactMap { $0 as? Poster }
                return !posters.isEmpty && posters.allSatisfy { $0.layer?.contents != nil }
            }
        }
        try screenshot(root, name: type.lowercased())
        cards.delegate?.collectionView?(cards, didSelectItemsAt: [IndexPath(item: 0, section: 0)])
        try await waitFor("\(type) detail", timeout: 30) { button("Manage addons…") != nil }
        window.displayIfNeeded()
        try screenshot(root, name: type.lowercased() + "-detail")
        browser.back()
        guard more.isEnabled && cards.numberOfItems(inSection: 0) == first else { throw ClientError.response }
    }
    try select("Action")
    _ = try await displayed("Filtered series")
    browser.focusSearch()
    guard let search = views(root).compactMap({ $0 as? NSSearchField }).first else { throw ClientError.response }
    search.stringValue = "Star Wars"
    search.sendAction(search.action, to: search.target)
    _ = try await displayed("Search results")
    guard button("Clear") != nil else { throw ClientError.response }
    search.stringValue = "Breaking Bad"
    search.sendAction(search.action, to: search.target)
    let results = try await displayed("Series with multiple seasons")
    for row in 0..<results.numberOfItems(inSection: 0) {
        if results.visibleItems().contains(where: { $0.view.toolTip == "Breaking Bad" }) { break }
        results.scrollToItems(at: [IndexPath(item: row, section: 0)], scrollPosition: .top)
        window.displayIfNeeded()
    }
    guard let card = results.visibleItems().first(where: { $0.view.toolTip == "Breaking Bad" }),
        let index = results.indexPath(for: card)
    else { throw ClientError.response }
    results.delegate?.collectionView?(results, didSelectItemsAt: [index])
    try await waitFor("Real season picker", timeout: 35) {
        views(root).compactMap { $0 as? Picker }.contains { $0.itemTitles.first == "Season 1" }
    }
    try select("Season 5")
    try select("Episode 16")
    try await waitFor("Series and episode information") {
        window.displayIfNeeded()
        return button("Manage addons…") != nil
            && views(root).contains { ($0 as? NSTextField)?.stringValue.contains("IMDb ") == true }
            && views(root).contains { $0 is Poster && $0.layer?.contents != nil }
    }
    try screenshot(root, name: "season")
    window.setContentSize(NSSize(width: 780, height: 538))
    window.displayIfNeeded()
    for picker in views(root).compactMap({ $0 as? Picker }) {
        let frame = picker.convert(picker.bounds, to: root)
        guard frame.width > 40, frame.maxX <= root.bounds.maxX else { throw ClientError.response }
    }
    try screenshot(root, name: "season-small")
    if let trailer = button("Trailer"), trailer.identifier?.rawValue == "ExternalTrailer" {
        trailer.performClick(nil)
        try await waitFor("External trailer confirmation") { window.attachedSheet != nil }
        let prompt = window.attachedSheet!
        views(prompt.contentView!).compactMap { $0 as? NSButton }.first { $0.title == "Cancel" }?.performClick(nil)
        try await waitFor("Cancel external link") { window.attachedSheet == nil }
    }
    window.setContentSize(NSSize(width: 1100, height: 730))
    print("Cinemeta window: series poster, rating, season and episode selection passed")
    browser.back()
    search.stringValue = "BloodioNoMatches0217421"
    search.sendAction(search.action, to: search.target)
    try await waitFor("Empty search", timeout: 30) {
        views(root).contains { ($0 as? NSTextField)?.stringValue == "No titles found" }
    }
    button("Clear")?.performClick(nil)
    _ = try await displayed("Restored filtered series")
    button("Movie")?.performClick(nil)
    try select("New")
    try select("1920")
    _ = try await displayed("Last page of historical movies")
    guard button("Load more")?.isEnabled == false else { throw ClientError.response }
    browser.showAddons()
    button("Reload")?.performClick(nil)
    _ = try await displayed("Reload installed Cinemeta")
    guard button("Load more")?.isEnabled == false,
        views(root).compactMap({ $0 as? Picker }).contains(where: { $0.titleOfSelectedItem == "1920" })
    else { throw ClientError.response }
    try select("Popular")
    _ = try await displayed("Restored popular movies")
    guard button("Load more")?.isEnabled == true else { throw ClientError.response }
    button("Anime")?.performClick(nil)
    _ = try await displayed("Anime catalog")
    try select("Featured")
    _ = try await displayed("Featured anime")
    browser.go(.home)
    try await waitFor("Home recommendations and catalogs", timeout: 55) {
        window.displayIfNeeded()
        let grids = views(root).compactMap { $0 as? PosterGrid }.filter { !$0.isHidden }
        guard grids.count >= 4, let top = grids.first, top.accessibilityLabel() == "Recommendations" else {
            return false
        }
        return grids.allSatisfy { ($0.documentView as? NSCollectionView)?.numberOfItems(inSection: 0) ?? 0 > 0 }
            && views(top).contains { $0 is Poster && $0.layer?.contents != nil }
    }
    try screenshot(root, name: "home")
    button("See all")?.performClick(nil)
    _ = try await displayed("Catalog opened from Home")
    print("Cinemeta window: posters, retry, scroll, refresh, details, filters, search, last page and reload passed")
}

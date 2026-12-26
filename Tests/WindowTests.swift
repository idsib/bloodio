import AVKit
import os

@MainActor private func views(_ root: NSView) -> [NSView] {
    [root] + root.subviews.flatMap(views)
}

@MainActor private func screenshot(_ root: NSView, name: String) throws {
    guard CommandLine.arguments.contains("--screenshots"), let frame = root.superview else { return }
    let image = frame.bitmapImageRepForCachingDisplay(in: frame.bounds)!
    frame.cacheDisplay(in: frame.bounds, to: image)
    try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/\(name).png"))
}

@MainActor private func waitFor(_ description: String, timeout: TimeInterval = 8, _ match: () -> Bool) async throws {
    let deadline = Date().addingTimeInterval(timeout)
    while !match() {
        if Date() >= deadline {
            print("Timed out: \(description)")
            throw ClientError.unavailable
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
    let mark = views(root).compactMap { $0 as? NSImageView }.first { $0.image === logo }
    precondition(window.isVisible && mark?.frame.width == 356)
    try screenshot(root, name: "welcome")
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
    button("Remove")!.performClick(nil)
    browser.back()
    precondition(Installation.saved(in: defaults).isEmpty && button("Browse Cinemeta") != nil)
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
    defer { try? FileManager.default.removeItem(at: file) }
    try await MediaFixture.write(to: file)
    browser.play(file, "Synthetic clip")
    let playerWindow = app.windows.first { $0.title == "Synthetic clip" }!
    let surface = views(playerWindow.contentView!).compactMap { $0 as? AVPlayerView }.first!
    try await waitFor("Video presented") { surface.isReadyForDisplay && surface.player!.currentTime().seconds > 0.1 }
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
        if type == "Series" { try select("Series · Popular") }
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
    search.stringValue = "BloodioNoMatches0217421"
    search.sendAction(search.action, to: search.target)
    try await waitFor("Empty search", timeout: 30) {
        views(root).contains { ($0 as? NSTextField)?.stringValue == "No titles found" }
    }
    button("Clear")?.performClick(nil)
    _ = try await displayed("Restored filtered series")
    try select("Movie · New")
    try select("1920")
    _ = try await displayed("Last page of historical movies")
    guard button("Load more")?.isEnabled == false else { throw ClientError.response }
    browser.showAddons()
    button("Reload")?.performClick(nil)
    _ = try await displayed("Reload installed Cinemeta")
    guard button("Load more")?.isEnabled == true else { throw ClientError.response }
    print("Cinemeta window: posters, retry, scroll, refresh, details, filters, search, last page and reload passed")
}

import AVKit

@MainActor private func views(_ root: NSView) -> [NSView] {
    [root] + root.subviews.flatMap(views)
}

@MainActor private func waitFor(_ description: String, _ match: () -> Bool) async throws {
    let deadline = Date().addingTimeInterval(8)
    while !match() {
        precondition(Date() < deadline, description)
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
    if CommandLine.arguments.contains("--screenshots"), let frame = root.superview {
        let image = frame.bitmapImageRepForCachingDisplay(in: frame.bounds)!
        frame.cacheDisplay(in: frame.bounds, to: image)
        try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/welcome.png"))
    }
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

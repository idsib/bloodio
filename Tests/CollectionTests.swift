import AVKit

@MainActor
func testCollection() async throws {
    let suite = "io.github.idsib.bloodio.collection." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let source = Data(
        """
        {"metas":[{"id":"a","name":"Zulu","type":"movie","genres":["Drama"],"poster":"https://example.org/art?private=1",
        "videos":[{"id":"a:1","streams":[{"url":"https://example.org/video?private=1"}]}]},
        {"id":"b","name":"Alpha","type":"series","genres":["Action"]},
        {"id":"c","name":"Café","type":"movie","genres":["Drama"]}]}
        """.utf8)
    let items = Engine.catalog(source)!.items
    let profiles = Profiles(defaults)
    try profiles.update(items[0]) { $0.saved = true }
    let finished = try profiles.progress(items[1], video: "b:2:1", position: 30, duration: 40)
    precondition(!finished && profiles.project("continue").first?.fraction == 0.75)
    precondition(profiles.project("az").map(\.id) == ["b", "a"])
    precondition(profiles.project("picks", candidates: items).map(\.id) == ["c"])
    let saved = defaults.data(forKey: "profiles.v1")!
    precondition(!String(decoding: saved, as: UTF8.self).contains("private=1"))
    let restored = Profiles(defaults)
    precondition(restored.record(items[1])?.videoID == "b:2:1")
    let completed = try restored.progress(items[1], video: "b:2:1", position: 37, duration: 40)
    precondition(completed && restored.project("continue").isEmpty)
    precondition(restored.project("most").first?.id == "b" && restored.project("watched").count == 1)
    precondition(restored.project("unwatched").first?.id == "a")
    try restored.name("Test", create: true)
    precondition(restored.records.isEmpty && Profiles(defaults).current.name == "Test")
    try restored.name("Second", create: false)
    let imported = try restored.importWatchlist([items[2], items[2]])
    precondition(imported == 1 && restored.project("az", query: "CAFE").first?.id == "c")
    try restored.select(0)
    precondition(restored.records.count == 2 && restored.current.name == "Me")
    try restored.clearHistory()
    precondition(restored.records.count == 1 && restored.records.first?.saved == true)
    try restored.select(1)
    try restored.deleteSelected()
    precondition(Profiles(defaults).all.count == 1 && Profiles(defaults).current.name == "Me")
    defaults.set(Data("invalid".utf8), forKey: "profiles.v1")
    let damaged = Profiles(defaults)
    do {
        try damaged.clearHistory()
        preconditionFailure("An unreadable profile store was overwritten")
    } catch Profiles.Failure.unavailable {}
    precondition(defaults.data(forKey: "profiles.v1") == Data("invalid".utf8))
    print("Library: persistent profiles, watch progress, filters, import and privacy passed")
}

@MainActor
func testResume() async throws {
    let suite = "io.github.idsib.bloodio.progress." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let data = Data(#"{"metas":[{"id":"a","name":"Test","type":"movie"}]}"#.utf8)
    let title = Engine.catalog(data)!.items[0]
    let clip = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
    defer { try? FileManager.default.removeItem(at: clip) }
    try await MediaFixture.write(to: clip, seconds: 15)
    let browser = Browser(defaults: defaults)
    browser.start()
    defer {
        browser.stopPlayback()
        browser.window.close()
    }
    let info = (title, "a:1")
    func surface() -> AVPlayerView? {
        guard let content = NSApp.windows.first(where: { $0.isVisible && $0.title == "Generated preview" })?.contentView
        else { return nil }
        return views(content).compactMap { $0 as? AVPlayerView }.first
    }
    browser.play(clip, "Generated preview", media: info)
    try await waitFor("Start preview") { surface()?.isReadyForDisplay == true }
    let player = surface()!.player!
    player.pause()
    await player.seek(to: CMTime(seconds: 5, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    browser.stopPlayback()
    let rows = Profiles(defaults).project("continue")
    precondition(rows.count == 1 && (4...6).contains(rows[0].position))
    browser.window.displayIfNeeded()
    try await waitFor("Board progress") {
        browser.window.displayIfNeeded()
        return views(browser.window.contentView!).compactMap { $0 as? NSTextField }.contains {
            $0.stringValue.hasSuffix("% watched")
        }
    }
    try screenshot(browser.window.contentView!, name: "board-offline")
    browser.play(clip, "Generated preview", media: info)
    try await waitFor("Resume preview") {
        guard let surface = surface(), let player = surface.player else { return false }
        return surface.isReadyForDisplay && player.currentTime().seconds > 4 && player.rate > 0
    }
    let resumed = surface()!.player!
    await resumed.seek(to: CMTime(seconds: 14, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    browser.stopPlayback()
    precondition(browser.profiles.project("continue").isEmpty && Profiles(defaults).record(title)?.plays == 1)
    print("Board: native progress, player close, resume and completion passed")
}

import AVKit
import VideoToolbox

// Only the integration test executable includes this harness.
private struct Reading: Encodable {
    let stage: String
    let elapsedMS: Double
    let cpuMS: Double
    let footprintBytes: UInt64
    let residentBytes: UInt64
    let idleWakeups: UInt64
    let titles: Int
    let visiblePosters: Int
    let mediaSeconds: Double?
}

@MainActor func measureWorkload(clip: URL) async throws {
    let suite = "io.github.idsib.bloodio.benchmark." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let logo = NSImage(contentsOfFile: "assets/branding/logo.png")!
    logo.setName("logo")
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    var scale = mach_timebase_info_data_t()
    mach_timebase_info(&scale)
    let started = CACurrentMediaTime()
    var cards: NSCollectionView?
    func record(_ stage: String, player: AVPlayer? = nil) throws {
        var stats = rusage_info_v6()
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V6, $0)
            }
        }
        guard result == 0 else { throw MediaFixture.Failure.writer }
        let cpu = Double(stats.ri_user_time + stats.ri_system_time) * Double(scale.numer) / Double(scale.denom)
        let sample = Reading(
            stage: stage, elapsedMS: (CACurrentMediaTime() - started) * 1000, cpuMS: cpu / 1e6,
            footprintBytes: stats.ri_phys_footprint, residentBytes: stats.ri_resident_size,
            idleWakeups: stats.ri_pkg_idle_wkups, titles: cards?.numberOfItems(inSection: 0) ?? 0,
            visiblePosters: cards?.visibleItems().filter { item in
                views(item.view).contains { $0 is Poster && $0.layer?.contents != nil }
            }.count ?? 0, mediaSeconds: player?.currentTime().seconds)
        var data = try encoder.encode(sample)
        data.append(10)
        FileHandle.standardOutput.write(data)
    }

    try record("baseline")
    let browser = Browser(defaults: defaults)
    let window = browser.window
    browser.start(fresh: true)
    defer { window.close() }
    let root = window.contentView!
    window.displayIfNeeded()
    try await Task.sleep(nanoseconds: 1_000_000_000)
    try record("welcome")
    func click(_ title: String) throws {
        guard let button = views(root).compactMap({ $0 as? ActionButton }).first(where: { $0.title == title }),
            button.isEnabled
        else { throw ClientError.response }
        button.performClick(nil)
    }
    func page(_ stage: String, after count: Int = 0) async throws {
        try await waitFor(stage, timeout: 55) {
            window.displayIfNeeded()
            cards = views(root).compactMap { $0 as? NSCollectionView }.first
            guard let cards, cards.numberOfItems(inSection: 0) > count else { return false }
            return cards.visibleItems().contains { item in
                views(item.view).contains { $0 is Poster && $0.layer?.contents != nil }
            }
        }
        try record(stage)
    }
    try click("Browse Cinemeta")
    try await page("movies")
    let count = cards!.numberOfItems(inSection: 0)
    try click("Load more")
    try await page("movies-appended", after: count)
    guard
        let picker = views(root).compactMap({ $0 as? Picker }).first(where: {
            $0.itemTitles.contains { $0.hasPrefix("Series · Popular") }
        }),
        let index = picker.itemTitles.firstIndex(where: { $0.hasPrefix("Series · Popular") })
    else { throw ClientError.manifest }
    picker.selectItem(at: index)
    picker.sendAction(picker.action, to: picker.target)
    try await page("series")
    try await Task.sleep(nanoseconds: 2_000_000_000)
    try record("series-settled")

    browser.play(clip, "Playback benchmark")
    guard let video = NSApp.windows.first(where: { $0.title == "Playback benchmark" }),
        let surface = views(video.contentView!).compactMap({ $0 as? AVPlayerView }).first, let player = surface.player
    else { throw MediaFixture.Failure.decode }
    try await waitFor("1080p playback", timeout: 12) {
        surface.isReadyForDisplay && player.currentTime().seconds >= 0.1
    }
    try record("playing", player: player)
    try await Task.sleep(nanoseconds: 6_000_000_000)
    guard player.currentTime().seconds >= 5.5, player.currentItem?.presentationSize.width == 1920 else {
        throw MediaFixture.Failure.decode
    }
    try record("playing-6s", player: player)
    video.close()
    try await Task.sleep(nanoseconds: 1_000_000_000)
    try record("closed")
}

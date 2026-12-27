import AVKit
import Network
import os

// Only the test target accepts loopback HTTP. Serve the generated fragments to AVFoundation itself.
private final class Segments: NSObject, AVAssetWriterDelegate {
    let data = OSAllocatedUnfairLock(initialState: [Data]())

    func assetWriter(_ writer: AVAssetWriter, didOutputSegmentData bytes: Data, segmentType: AVAssetSegmentType) {
        data.withLock { $0.append(bytes) }
    }
}

private func serve(_ fragments: [Data]) throws -> NWListener {
    let params = NWParameters.tcp
    params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    let server = try NWListener(using: params)
    let queue = DispatchQueue(label: "io.github.idsib.bloodio.fixture")
    let master = """
        #EXTM3U
        #EXT-X-VERSION:7
        #EXT-X-MEDIA:TYPE=SUBTITLES,GROUP-ID="subs",NAME="English",LANGUAGE="en",URI="captions.m3u8"
        #EXT-X-STREAM-INF:BANDWIDTH=200000,SUBTITLES="subs"
        video.m3u8

        """
    let header = "#EXTM3U\n#EXT-X-VERSION:7\n#EXT-X-TARGETDURATION:6\n#EXT-X-PLAYLIST-TYPE:VOD\n"
    let video =
        header + "#EXT-X-MAP:URI=\"init.mp4\"\n"
        + fragments.indices.dropFirst().map { "#EXTINF:2.0,\n\($0).m4s\n" }.joined() + "#EXT-X-ENDLIST\n"
    let captions = header + "#EXTINF:6.0,\ntrack.vtt\n#EXT-X-ENDLIST\n"
    let documents = ["/master.m3u8": master, "/video.m3u8": video, "/captions.m3u8": captions]
    server.newConnectionHandler = { connection in
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, _, _ in
            guard let data, let request = String(data: data, encoding: .utf8),
                let path = request.split(separator: " ").dropFirst().first.map(String.init)
            else { return connection.cancel() }
            let body: Data
            let type: String
            if let text = documents[path] {
                body = Data(text.utf8)
                type = "application/vnd.apple.mpegurl"
            } else if path == "/track.vtt" {
                body = Data("WEBVTT\n\n00:00.000 --> 00:05.900\nTest caption\n\n".utf8)
                type = "text/vtt"
            } else if path == "/init.mp4" {
                body = fragments[0]
                type = "video/mp4"
            } else if let i = fragments.indices.dropFirst().first(where: { path == "/\($0).m4s" }) {
                body = fragments[i]
                type = "video/mp4"
            } else {
                return connection.cancel()
            }
            let response =
                "HTTP/1.1 200 OK\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
            connection.send(
                content: Data(response.utf8) + body, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
    server.start(queue: queue)
    return server
}

@MainActor func testStreaming() async throws {
    let segments = Segments()
    try await MediaFixture.hls(segments)
    let fragments = segments.data.withLock { $0 }
    guard fragments.count == 4 else { throw MediaFixture.Failure.writer }
    let server = try serve(fragments)
    defer { server.cancel() }
    try await waitFor("Loopback HLS server") { (server.port?.rawValue ?? 0) > 0 }
    let url = URL(string: "http://127.0.0.1:\(server.port!.rawValue)/master.m3u8")!
    precondition((try? Playback.item(url)) == nil)
    let suite = "io.github.idsib.bloodio.hls." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(false, forKey: LanguagePreferences.forcedKey)
    defaults.set("en", forKey: LanguagePreferences.subtitleKey)
    let library = try Library(addons: [SubtitleFixture.provider("fast")], client: SubtitleFixture.client())
    let context = PlaybackContext(
        library: library, type: "series", videoID: "show:1", season: 1, episode: 1,
        original: nil, hints: ["videoHash": "fixture"])
    SubtitleFixture.requests.withLock { $0.removeAll() }
    let item = AVPlayerItem(url: url)
    let controller = PlayerWindow(
        item: item, name: "Streaming fixture", options: PlayerOptions(defaults), context: context)
    defer { controller.close() }
    let root = NSApp.windows.first { $0.title == "Streaming fixture" }!.contentView!
    let surface = views(root).compactMap { $0 as? AVPlayerView }.first!
    try await waitFor("HLS playback and track discovery", timeout: 20) {
        surface.isReadyForDisplay && item.currentTime().seconds > 0.1
            && views(root).compactMap { $0 as? NSPopUpButton }.contains {
                $0.itemTitles.contains { $0.hasPrefix("Embedded") }
            }
    }
    let menu = views(root).compactMap { $0 as? NSPopUpButton }.first { $0.itemTitles.contains("Subtitles off") }!
    let group = try await item.asset.loadMediaSelectionGroup(for: .legible)!
    try await waitFor("Automatic embedded HLS captions alongside provider results") {
        item.currentMediaSelection.selectedMediaOption(in: group) != nil
            && menu.titleOfSelectedItem?.hasPrefix("Embedded") == true
            && menu.itemTitles.contains { $0.hasPrefix("Spanish (fast)") }
    }
    menu.selectItem(at: menu.itemTitles.firstIndex { $0.hasPrefix("Spanish (fast)") }!)
    menu.sendAction(menu.action, to: menu.target)
    try await waitFor("Provider sidecar replaces automatic captions") {
        item.currentMediaSelection.selectedMediaOption(in: group) == nil && caption("Manual caption")
    }
    menu.selectItem(at: menu.itemTitles.firstIndex { $0.hasPrefix("Embedded") }!)
    menu.sendAction(menu.action, to: menu.target)
    try await waitFor("Enable embedded HLS subtitles") {
        item.currentMediaSelection.selectedMediaOption(in: group) != nil
    }
    menu.selectItem(at: 0)
    menu.sendAction(menu.action, to: menu.target)
    try await waitFor("Disable embedded HLS subtitles") {
        item.currentMediaSelection.selectedMediaOption(in: group) == nil
    }
    surface.player?.pause()
    let seeked = await surface.player!.seek(
        to: CMTime(value: 1, timescale: 2), toleranceBefore: .zero, toleranceAfter: .zero)
    guard seeked else { throw MediaFixture.Failure.decode }
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".vtt")
    defer { try? FileManager.default.removeItem(at: file) }
    try "WEBVTT\n\n00:00.000 --> 00:02.500\nSidecar\n\n00:02.500 --> 00:06.000\nAfter the jump\n".write(
        to: file, atomically: true, encoding: .utf8)
    controller.loadSubtitle(file)
    func caption(_ text: String) -> Bool {
        guard let overlay = surface.contentOverlayView else { return false }
        return overlay.subviews.contains { ($0 as? NSTextField)?.stringValue == text && !$0.isHidden }
    }
    do { try await waitFor("WebVTT overlay") { caption("Sidecar") } } catch {
        let overlay = surface.contentOverlayView
        print(
            "Fixture playback position:", item.currentTime().seconds, "track:", menu.indexOfSelectedItem,
            "overlay:", overlay?.frame.size ?? .zero, "window:", overlay?.window != nil,
            "children:", overlay?.subviews.count ?? 0, "root fields:",
            views(root).compactMap { $0 as? NSTextField }.count)
        throw error
    }
    Playback.jump(surface.player!, seconds: 3)
    try await waitFor("HLS seek across fragments") { item.currentTime().seconds >= 3 && caption("After the jump") }
    menu.selectItem(at: 0)
    menu.sendAction(menu.action, to: menu.target)
    precondition(!caption("After the jump"))
    let requests = SubtitleFixture.requests.withLock { $0 }
    precondition(requests.count == 2 && requests.last == "GET/es.srt")
    defaults.set(true, forKey: "disableSubtitleSearch")
    let offlineItem = AVPlayerItem(url: url)
    let offline = PlayerWindow(
        item: offlineItem, name: "Local tracks only", options: PlayerOptions(defaults), context: context)
    defer { offline.close() }
    let embedded = try await offlineItem.asset.loadMediaSelectionGroup(for: .legible)!
    try await waitFor("Embedded selection with discovery disabled", timeout: 20) {
        offlineItem.currentMediaSelection.selectedMediaOption(in: embedded) != nil
    }
    precondition(SubtitleFixture.requests.withLock { $0 } == requests)
    print("HLS: loopback playback, embedded WebVTT selection and seek across generated fragments passed")
}

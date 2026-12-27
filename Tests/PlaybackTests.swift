import AVFoundation

@MainActor func testPlayback() async throws {
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: temp) }
    let url = temp.appendingPathComponent("test & #1.mp4")
    try await MediaFixture.write(to: url)
    let item = try Playback.item(url)
    try await MediaFixture.verify(item)
    let subtitle = temp.appendingPathComponent("sample.srt")
    try "1\n00:00:00,100 --> 00:00:01,000\nHello\n\n2\n00:00:01,000 --> 00:00:01,900\nAgain".write(
        to: subtitle, atomically: true, encoding: .utf8)
    let timeline = try await Timeline(cues: Playback.captions(at: subtitle))
    precondition(timeline.boundaries.count == 3)
    precondition(timeline.text(at: 99) == nil && timeline.text(at: 100) == "Hello")
    precondition(timeline.text(at: 1000) == "Again" && timeline.text(at: 1900) == nil)
    precondition(timeline.text(at: 300) == "Hello")
    precondition((try? Playback.item(URL(string: "http://example.org/media.mp4")!)) == nil)
    let stream = URL(string: "https://example.org/stream.m3u8?x=1&y=2")!
    let web = try Playback.item(stream)
    precondition((web.asset as? AVURLAsset)?.url == stream && web.preferredForwardBufferDuration == 6)
    precondition(Engine.playlist(URL(string: "https://localhost/clip")!) == nil)
    precondition(Engine.playlist(URL(string: "file://untrusted.example.org/share/clip")!) == nil)
    let entry = try MPV.command(stream, executable: URL(fileURLWithPath: "/usr/bin/false"))
    precondition(entry.arguments?.contains(where: { $0.contains(stream.host!) }) == false)
    let pipe = entry.standardInput as! Pipe
    precondition(pipe.fileHandleForReading.readDataToEndOfFile() == Data("#EXTM3U\n\(stream.absoluteString)\n".utf8))
    if CommandLine.arguments.contains("--mpv") {
        guard let binary = MPV.detect() else { throw ClientError.unsupported }
        let process = try MPV.command(url, executable: binary)
        process.arguments?.append(contentsOf: ["--vo=null", "--ao=null", "--frames=4"])
        try process.run()
        defer { if process.isRunning { process.terminate() } }
        try await waitFor("mpv playback", timeout: 15) { !process.isRunning }
        precondition(process.terminationStatus == 0)
        print("mpv: detected player decoded the generated clip using a private stdin playlist")
    }
    print("Subtitles: seek, boundaries and UTF-8 file loading passed")
}

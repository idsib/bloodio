import Foundation

@MainActor func testPlayback() async throws {
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: temp) }
    let url = temp.appendingPathComponent("sample.mp4")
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
    print("Subtitles: seek, boundaries and UTF-8 file loading passed")
}

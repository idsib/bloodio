import Foundation

func testEngine() {
    let data = Data(
        #"{"types":["movie","series"],"idPrefixes":["tt"],"resources":["meta","stream","subtitles"],"catalogs":[{"type":"movie","id":"hot","extraSupported":["skip","search"]}]}"#
            .utf8)
    precondition(
        Engine.route(
            data, resource: "catalog", type: "movie", id: "hot",
            extras: ["search": "The A+B / Ω"]) == "catalog/movie/hot/search=The%20A%2BB%20%2F%20%CE%A9.json")
    precondition(
        Engine.route(data, resource: "stream", type: "series", id: "tt1:3:7") == "stream/series/tt1%3A3%3A7.json")
    precondition(Engine.route(data, resource: "meta", type: "movie", id: "private") == nil)
    precondition(Engine.route(data, resource: "player", type: "movie", id: "tt1") == nil)
    precondition(Engine.route(Data(), resource: "meta", type: "movie", id: "tt1") == nil)
    precondition(
        Engine.route(data, resource: "stream", type: "series", id: "tt" + String(repeating: "x", count: 8192)) == nil)
    let lines = "1\r\n00:00:00,125 --> 00:00:03,012\r\nHello\n世界\n\n"
    precondition(Engine.captions(Data(lines.utf8)) == [Cue(start: 125, end: 3012, text: "Hello\n世界")])
    precondition(Engine.captions(Data([0xff, 0x80])).isEmpty)
    precondition(Engine.captions(Data("WEBVTT\n\n".utf8)).isEmpty)
    precondition(Engine.metadata(Data(#"{"meta":{"id":"a","type":"movie","name":""}}"#.utf8)) == nil)
    let dataStreams = Data(
        """
        {"streams":[{"url":"https://example.org/a","behaviorHints":{"proxyHeaders":{}}},
        {"ytId":"abcdefgh_1-"},{"url":"file:///test"},{"url":"https://video.example.org/live.m3u8"}]}
        """.utf8)
    let streams = Engine.streams(dataStreams)!
    precondition(streams[0].direct == nil && streams[1].external?.host == "www.youtube.com")
    precondition(streams[2].direct == nil && streams[3].direct?.pathExtension == "m3u8")
    precondition(Engine.seek(17, by: -10, start: 10, end: 30) == 10)
    precondition(Engine.seek(25, by: 10, start: 10, end: 30) == 30)
    print("Blood ABI: routing, bounds, Unicode and captions passed")
}

import AVFoundation
import Foundation

enum Playback {
    static func item(_ url: URL) throws -> AVPlayerItem {
        guard url.isFileURL || Address.publicURL(url.absoluteString) != nil else { throw ClientError.url }
        let restrictions: AVAssetReferenceRestrictions = [.forbidLocalReferenceToRemote, .forbidRemoteReferenceToLocal]
        let asset = AVURLAsset(url: url, options: [AVURLAssetReferenceRestrictionsKey: restrictions.rawValue])
        let item = AVPlayerItem(asset: asset)
        if !url.isFileURL { item.preferredForwardBufferDuration = 6 }
        return item
    }

    @MainActor static func jump(_ player: AVPlayer, seconds: Int64) {
        guard let item = player.currentItem else { return }
        let time = player.currentTime()
        guard time.isNumeric else { return }
        let ranges = item.seekableTimeRanges.map(\.timeRangeValue)
        let range =
            ranges.first { $0.containsTime(time) } ?? ranges.last ?? CMTimeRange(start: .zero, duration: item.duration)
        guard range.start.isNumeric, range.end.isNumeric else { return }
        func ms(_ t: CMTime) -> Int64 { t.convertScale(1000, method: .default).value }
        let target = Engine.seek(ms(time), by: seconds * 1000, start: ms(range.start), end: ms(range.end))
        player.seek(to: CMTime(value: target, timescale: 1000), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    static func captions(at url: URL) async throws -> [Cue] {
        let data: Data
        if url.isFileURL {
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            data = try file.read(upToCount: 2_097_153) ?? Data()
        } else {
            data = try await Client.shared.fetch(url, limit: 2_097_152)
        }
        guard data.count <= 2_097_152 else { throw ClientError.limit }
        let cues = Engine.captions(data)
        guard !cues.isEmpty else { throw ClientError.captions }
        return cues
    }
}

struct Timeline {
    let cues: [Cue]

    var boundaries: [NSValue] {
        Set(cues.flatMap { [$0.start, $0.end] }).sorted().map {
            NSValue(time: CMTime(value: Int64($0), timescale: 1000))
        }
    }

    // Binary search works after seeks in either direction without a running timer.
    func text(at milliseconds: Int) -> String? {
        var low = 0
        var high = cues.count
        while low < high {
            let mid = low + (high - low) / 2
            if cues[mid].start <= milliseconds { low = mid + 1 } else { high = mid }
        }
        guard low > 0, milliseconds < cues[low - 1].end else { return nil }
        return cues[low - 1].text
    }
}

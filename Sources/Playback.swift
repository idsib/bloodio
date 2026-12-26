import AVFoundation
import Foundation

enum Playback {
    static func item(_ url: URL) throws -> AVPlayerItem {
        guard url.isFileURL || Address.publicURL(url.absoluteString) != nil else { throw ClientError.url }
        let restrictions: AVAssetReferenceRestrictions = [.forbidLocalReferenceToRemote, .forbidRemoteReferenceToLocal]
        let asset = AVURLAsset(url: url, options: [AVURLAssetReferenceRestrictionsKey: restrictions.rawValue])
        return AVPlayerItem(asset: asset)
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

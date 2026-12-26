import AVFoundation
import VideoToolbox

enum MediaFixture {
    enum Failure: Error { case writer, pixels, timeout, decode }

    /// Two seconds of original silent video. No network, decoder bundle or licensed clip.
    static func write(to url: URL, seconds: Int = 2) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let width = 320
        let height = 180
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width, AVVideoHeightKey: height,
            ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
            ])
        guard writer.canAdd(input) else { throw Failure.writer }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? Failure.writer }
        writer.startSession(atSourceTime: .zero)
        guard let pool = adaptor.pixelBufferPool else { throw Failure.pixels }
        let deadline = Date().addingTimeInterval(30)
        for i in 0..<(seconds * 24) {
            while !input.isReadyForMoreMediaData {
                guard Date() < deadline, writer.status == .writing else { throw Failure.timeout }
                try await Task.sleep(nanoseconds: 2_000_000)
            }
            var pixel: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixel) == kCVReturnSuccess, let pixel else {
                throw Failure.pixels
            }
            CVPixelBufferLockBaseAddress(pixel, [])
            let stride = CVPixelBufferGetBytesPerRow(pixel)
            let ptr = CVPixelBufferGetBaseAddress(pixel)!
            for y in 0..<height {
                let row = ptr.advanced(by: y * stride).assumingMemoryBound(to: UInt32.self)
                for x in 0..<width {
                    row[x] = (x + i * 6) % width < 100 ? 0xFFDC_1F3A : 0xFF00_0000
                }
            }
            CVPixelBufferUnlockBaseAddress(pixel, [])
            guard adaptor.append(pixel, withPresentationTime: CMTime(value: Int64(i), timescale: 24)) else {
                throw writer.error ?? Failure.writer
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure.writer }
    }

    @MainActor static func verify(_ item: AVPlayerItem) async throws {
        let asset = item.asset
        let duration = try await asset.load(.duration)
        guard duration.seconds > 1.8 else { throw Failure.decode }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let (image, time) = try await generator.image(at: CMTime(value: 1, timescale: 1))
        guard image.width == 320, image.height == 180, time.seconds == 1 else { throw Failure.decode }
        let player = AVPlayer(playerItem: item)
        player.isMuted = true
        let ok = await player.seek(to: CMTime(value: 1, timescale: 2), toleranceBefore: .zero, toleranceAfter: .zero)
        guard ok, abs(player.currentTime().seconds - 0.5) < 0.1 else { throw Failure.decode }
        player.play()
        let deadline = Date().addingTimeInterval(8)
        while player.currentTime().seconds < 0.75 {
            guard Date() < deadline, player.status != .failed else { throw Failure.timeout }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        player.pause()
        print(
            "AVFoundation: H.264 frame, seek, play and pause passed. VideoToolbox H.264 capability: \(VTIsHardwareDecodeSupported(kCMVideoCodecType_H264))"
        )
    }
}

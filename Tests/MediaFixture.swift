import AVFoundation
import UniformTypeIdentifiers
import VideoToolbox

enum MediaFixture {
    enum Failure: Error { case writer, pixels, timeout, decode }

    /// Generated H.264 with optional alternate silent AAC tracks.
    static func write(to url: URL, seconds: Int = 2, audio: Bool = false, width: Int = 320) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        try await write(writer, seconds: seconds, audio: audio, width: width)
    }

    static func hls(_ delegate: AVAssetWriterDelegate) async throws {
        let writer = AVAssetWriter(contentType: .mpeg4Movie)
        writer.outputFileTypeProfile = .mpeg4AppleHLS
        writer.initialSegmentStartTime = .zero
        writer.preferredOutputSegmentInterval = CMTime(value: 2, timescale: 1)
        writer.delegate = delegate
        try await write(writer, seconds: 6, audio: false, width: 320)
    }

    private static func silence(seconds: Int) throws -> CMSampleBuffer {
        let count = seconds * 48000
        let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 48000, channels: 1, interleaved: true)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = buffer.frameCapacity
        buffer.int16ChannelData![0].initialize(repeating: 0, count: count)
        var sample: CMSampleBuffer?
        guard
            CMAudioSampleBufferCreateWithPacketDescriptions(
                allocator: nil, dataBuffer: nil, dataReady: false, makeDataReadyCallback: nil, refcon: nil,
                formatDescription: format.formatDescription, sampleCount: count, presentationTimeStamp: .zero,
                packetDescriptions: nil, sampleBufferOut: &sample) == noErr, let sample,
            CMSampleBufferSetDataBufferFromAudioBufferList(
                sample, blockBufferAllocator: nil,
                blockBufferMemoryAllocator: nil, flags: 0, bufferList: buffer.audioBufferList) == noErr,
            CMSampleBufferSetDataReady(sample) == noErr
        else { throw Failure.writer }
        return sample
    }

    private static func write(_ writer: AVAssetWriter, seconds: Int, audio: Bool, width: Int) async throws {
        let height = width * 9 / 16
        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width, AVVideoHeightKey: height,
                AVVideoCompressionPropertiesKey: [
                    AVVideoMaxKeyFrameIntervalKey: 24, AVVideoAllowFrameReorderingKey: false,
                ],
            ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
            ])
        guard writer.canAdd(input) else { throw Failure.writer }
        writer.add(input)
        var sound = [AVAssetWriterInput]()
        if audio {
            for language in ["eng", "spa"] {
                let track = AVAssetWriterInput(
                    mediaType: .audio,
                    outputSettings: [
                        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 1,
                    ])
                track.languageCode = language
                guard writer.canAdd(track) else { throw Failure.writer }
                writer.add(track)
                sound.append(track)
            }
            let group = AVAssetWriterInputGroup(inputs: sound, defaultInput: sound.first)
            guard writer.canAdd(group) else { throw Failure.writer }
            writer.add(group)
        }
        guard writer.startWriting() else { throw writer.error ?? Failure.writer }
        writer.startSession(atSourceTime: .zero)
        if audio {
            let sample = try silence(seconds: seconds)
            for track in sound {
                guard track.append(sample) else { throw Failure.writer }
                track.markAsFinished()
            }
        }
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
            let time = CMTime(value: Int64(i), timescale: 24)
            guard adaptor.append(pixel, withPresentationTime: time) else {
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

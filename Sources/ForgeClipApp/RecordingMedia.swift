@preconcurrency import AVFoundation
import ImageIO
@preconcurrency import ScreenCaptureKit
import UniformTypeIdentifiers

enum RecordingError: Error { case invalidRegion, noVideo, encoding, interrupted, microphone }

struct RecordingPreferences: Sendable {
    static let fpsKey = "recording.fps"
    static let cursorKey = "recording.cursor"
    static let formatKey = "recording.format"
    static let gifSizeKey = "recording.gifSize"
    static let folderKey = "recording.folder"
    static let frameRates = [15, 30, 60]
    static let gifSizes = [640, 960, 1280]
    let fps: Int
    let showsCursor: Bool
    let gifSize: Int
    let format: RecordingFormat?

    init(defaults: UserDefaults = .standard) {
        let rate = defaults.integer(forKey: Self.fpsKey)
        fps = Self.frameRates.contains(rate) ? rate : 30
        showsCursor = defaults.object(forKey: Self.cursorKey) as? Bool ?? true
        let size = defaults.integer(forKey: Self.gifSizeKey)
        gifSize = Self.gifSizes.contains(size) ? size : 960
        format = defaults.string(forKey: Self.formatKey).flatMap(RecordingFormat.init(rawValue:))
    }

    func automaticFormat(hasAudio: Bool) -> RecordingFormat? {
        format == .gif && hasAudio ? nil : format
    }
}

struct RecordingRegion: Sendable {
    let preferences: RecordingPreferences
    let source: CGRect
    let width: Int
    let height: Int

    init(selection: CGRect, displaySize: CGSize, scale: CGFloat,
         preferences: RecordingPreferences = RecordingPreferences()) throws {
        self.preferences = preferences
        guard scale.isFinite, scale > 0, CGRect(origin: .zero, size: displaySize).contains(selection) else {
            throw RecordingError.invalidRegion
        }
        // Align inward in display pixels. Rounding only the encoder size makes
        // ScreenCaptureKit resample the entire crop and letterbox odd selections.
        let left = ceil(selection.minX * scale)
        let top = ceil((displaySize.height - selection.maxY) * scale)
        let pixelsWide = floor((selection.maxX * scale - left) / 2) * 2
        let pixelsHigh = floor(((displaySize.height - selection.minY) * scale - top) / 2) * 2
        guard pixelsWide >= 16, pixelsHigh >= 16 else { throw RecordingError.invalidRegion }
        source = CGRect(x: left / scale, y: top / scale, width: pixelsWide / scale, height: pixelsHigh / scale)
        let ratio = min(1, 3840 / max(pixelsWide, pixelsHigh), 2160 / min(pixelsWide, pixelsHigh))
        width = max(16, Int(pixelsWide * ratio / 2) * 2)
        height = max(16, Int(pixelsHigh * ratio / 2) * 2)
    }

    func configuration(audio: RecordingAudio = RecordingAudio()) -> SCStreamConfiguration {
        let config = SCStreamConfiguration()
        config.sourceRect = source
        config.width = width
        config.height = height
        // The two axes may round differently when scaling a large display down.
        config.preservesAspectRatio = false
        config.destinationRect = CGRect(x: 0, y: 0, width: width, height: height)
        config.minimumFrameInterval = CMTime(value: 1, timescale: Int32(preferences.fps))
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.showsCursor = preferences.showsCursor
        config.capturesAudio = audio.system
        config.excludesCurrentProcessAudio = true
        config.sampleRate = 48_000
        config.channelCount = 2
        return config
    }
}

// All input, timing and writer mutations after initialization run on the stream's serial queue.
final class RecordingWriter: NSObject, SCStreamOutput, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "dev.forgeclip.recording", qos: .userInitiated)
    private let writer: AVAssetWriter
    private let input: AVAssetWriterInput
    private let tick: CMTime
    enum Source: Sendable { case system, microphone }
    private var tracks = [Source: AVAssetWriterInput]()
    private var lastAudioTime = [Source: CMTime]()
    private var nextAudioTime = [Source: CMTime]()
    private var audioFormats = [Source: CMAudioFormatDescription]()
    private var enabledSince = [Source: CMTime]()
    private var requested = Set<Source>()
    private var pausedAt: CMTime?
    private var resumedAt: CMTime?
    private var skipped = CMTime.zero
    private var start: CMTime?
    var microphoneClock: CMClock?
    private var last: CMSampleBuffer?
    private var accepting = true
    private var closed = false
    private let interrupted: @Sendable () -> Void

    init(url: URL, region: RecordingRegion, audio: RecordingAudio = RecordingAudio(),
         interrupted: @escaping @Sendable () -> Void) throws {
        self.interrupted = interrupted
        tick = CMTime(value: 1, timescale: Int32(region.preferences.fps))
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: region.width, AVVideoHeightKey: region.height,
            AVVideoCompressionPropertiesKey: [
                AVVideoMaxKeyFrameIntervalKey: 60, AVVideoAllowFrameReorderingKey: false,
                // Small UI crops still need enough bits for sharp text and moving cursors.
                AVVideoAverageBitRateKey: max(2_000_000, region.width * region.height * 5)
            ]
        ])
        input.expectsMediaDataInRealTime = true
        super.init()
        guard writer.canAdd(input) else { throw RecordingError.encoding }
        writer.add(input)
        // AVAssetWriter inputs cannot be added once writing starts. Empty inputs
        // receive no samples and do not create audio tracks in the exported file.
        tracks[.system] = RecordingAudio.track(channels: 2)
        tracks[.microphone] = RecordingAudio.track(channels: 1)
        if audio.system { enabledSince[.system] = .zero }
        if audio.microphone { enabledSince[.microphone] = .zero }
        requested = Set(enabledSince.keys)
        for track in tracks.values {
            track.expectsMediaDataInRealTime = true
            guard writer.canAdd(track) else { throw RecordingError.encoding }
            writer.add(track)
        }
        guard writer.startWriting() else { throw RecordingError.encoding }
    }

    func advanceMutedAudio(to time: CMTime) {
        queue.async { [self] in
            guard accepting, pausedAt == nil else { return }
            for source in tracks.keys where enabledSince[source] == nil {
                _ = fillGap(for: source, until: time - skipped)
            }
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        if type == .audio {
            appendAudio(buffer, source: .system)
            return
        }
        guard type == .screen, buffer.isValid,
              let info = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false)
                  as? [[SCStreamFrameInfo: Any]],
              let raw = info.first?[.status] as? Int, let status = SCFrameStatus(rawValue: raw),
              status == .complete || status == .started else { return }
        append(buffer)
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        appendMicrophone(buffer)
    }

    func appendMicrophone(_ buffer: CMSampleBuffer) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard accepting, let microphoneClock, buffer.isValid else { return }
        let hostTime = CMSyncConvertTime(buffer.presentationTimeStamp, from: microphoneClock,
                                         to: CMClockGetHostTimeClock())
        appendAudio(buffer, source: .microphone, hostTime: hostTime)
    }

    func setEnabled(_ source: Source, _ enabled: Bool, at time: CMTime) {
        queue.async { [self] in
            enabledSince[source] = enabled ? time : nil
            if enabled { requested.insert(source) }
        }
    }

    func pause(at time: CMTime) {
        queue.async { [self] in
            guard accepting, pausedAt == nil else { return }
            pausedAt = time
        }
    }

    func resume(at time: CMTime, audio: RecordingAudio) {
        queue.async { [self] in
            guard accepting, let pause = pausedAt, time >= pause else { return }
            skipped = skipped + (time - pause)
            pausedAt = nil
            resumedAt = time
            enabledSince[.system] = audio.system ? time : nil
            enabledSince[.microphone] = audio.microphone ? time : nil
            requested.formUnion(enabledSince.keys)
        }
    }

    // Video and both audio sources share the host clock. Reject late callbacks
    // from a paused interval before subtracting it from presentation times.
    private func retimed(_ buffer: CMSampleBuffer, hostTime: CMTime) -> CMSampleBuffer? {
        guard accepting, pausedAt == nil, hostTime.isNumeric,
              resumedAt.map({ hostTime >= $0 }) ?? true else { return nil }
        let pts = hostTime - skipped
        if buffer.presentationTimeStamp == pts { return buffer }
        var timing = CMSampleTimingInfo()
        guard CMSampleBufferGetSampleTimingInfo(buffer, at: 0, timingInfoOut: &timing) == noErr else { return nil }
        timing.presentationTimeStamp = pts
        timing.decodeTimeStamp = .invalid
        var copy: CMSampleBuffer?
        guard CMSampleBufferCreateCopyWithNewTiming(allocator: kCFAllocatorDefault, sampleBuffer: buffer,
            sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleBufferOut: &copy) == noErr else { return nil }
        return copy
    }

    func appendAudio(_ buffer: CMSampleBuffer, source: Source, hostTime: CMTime? = nil) {
        dispatchPrecondition(condition: .onQueue(queue))
        let time = hostTime ?? buffer.presentationTimeStamp
        guard let since = enabledSince[source], time >= since, buffer.isValid, buffer.dataReadiness == .ready,
              let start, let track = tracks[source], track.isReadyForMoreMediaData,
              let sample = retimed(buffer, hostTime: time) else { return }
        let pts = sample.presentationTimeStamp
        guard pts >= start, lastAudioTime[source].map({ pts > $0 }) ?? true else { return }
        guard let format = sample.formatDescription else { return }
        audioFormats[source] = format
        guard fillGap(for: source, until: pts), track.isReadyForMoreMediaData else { return }
        guard track.append(sample) else { interrupted(); return }
        lastAudioTime[source] = pts
        nextAudioTime[source] = (nextAudioTime[source] ?? pts) + CMTime(value: Int64(sample.numSamples), timescale: 48_000)
    }

    // AAC concatenates discontinuous buffers. Pad muted intervals so later sounds
    // stay aligned with the video, without ever reading a muted device.
    private func fillGap(for source: Source, until end: CMTime) -> Bool {
        guard let track = tracks[source], let format = audioFormats[source],
              var cursor = nextAudioTime[source] else { return true }
        while end - cursor > CMTime(value: 1, timescale: 1000) {
            guard track.isReadyForMoreMediaData else { return false }
            let count = min(12_000, (end - cursor).convertScale(48_000, method: .roundTowardZero).value)
            guard let silence = RecordingAudio.silence(format: format, start: cursor, count: Int(count)),
                  track.append(silence) else { interrupted(); return false }
            cursor = cursor + CMTime(value: count, timescale: 48_000)
            nextAudioTime[source] = cursor
        }
        return true
    }

    func append(_ buffer: CMSampleBuffer) {
        dispatchPrecondition(condition: .onQueue(queue))
        guard buffer.imageBuffer != nil, let sample = retimed(buffer, hostTime: buffer.presentationTimeStamp) else { return }
        guard writer.status == .writing else { interrupted(); return }
        guard input.isReadyForMoreMediaData else { return }
        if let last {
            guard sample.presentationTimeStamp > last.presentationTimeStamp else { return }
        } else {
            start = sample.presentationTimeStamp
            writer.startSession(atSourceTime: sample.presentationTimeStamp)
        }
        guard input.append(sample) else { interrupted(); return }
        last = sample
    }

    func stopAcceptingSamples() {
        queue.async { self.accepting = false }
    }

    @discardableResult
    func finish(at stop: CMTime) async throws -> [Source] {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[Source], Error>) in
            queue.async { [self] in
                guard !closed else { continuation.resume(throwing: RecordingError.interrupted); return }
                accepting = false
                closed = true
                for track in tracks.values { track.markAsFinished() }
                finishVideo(at: (pausedAt ?? stop) - skipped, deadline: .now() + 3, continuation: continuation)
            }
        }
    }

    private func finishVideo(at stop: CMTime, deadline: DispatchTime,
                             continuation: CheckedContinuation<[Source], Error>) {
        guard let frame = last, writer.status == .writing else {
            if writer.status == .writing { writer.cancelWriting() }
            continuation.resume(throwing: RecordingError.noVideo)
            return
        }
        // The last frame is essential on a static desktop. Let the encoder drain
        // instead of dropping this frame under load as we would during live capture.
        let end = max(stop, frame.presentationTimeStamp + tick)
        if end - frame.presentationTimeStamp > tick {
            if !input.isReadyForMoreMediaData && DispatchTime.now() < deadline {
                queue.asyncAfter(deadline: .now() + .milliseconds(5)) { [self] in
                    finishVideo(at: stop, deadline: deadline, continuation: continuation)
                }
                return
            }
            var timing = CMSampleTimingInfo(duration: tick, presentationTimeStamp: end - tick,
                                            decodeTimeStamp: .invalid)
            var copy: CMSampleBuffer?
            guard input.isReadyForMoreMediaData,
                  CMSampleBufferCreateCopyWithNewTiming(allocator: kCFAllocatorDefault, sampleBuffer: frame,
                    sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleBufferOut: &copy) == noErr,
                  let copy, input.append(copy) else {
                if writer.status == .writing { writer.cancelWriting() }
                continuation.resume(throwing: RecordingError.encoding)
                return
            }
        }
        last = nil
        writer.endSession(atSourceTime: end)
        input.markAsFinished()
        let missing = requested.filter { lastAudioTime[$0] == nil }
        writer.finishWriting { [self] in
            if writer.status == .completed { continuation.resume(returning: Array(missing)) }
            else { continuation.resume(throwing: RecordingError.encoding) }
        }
    }
}

enum RecordingFormat: String, CaseIterable, Sendable {
    case mp4, mov, gif

    func export(movie: URL, destination: CaptureDestination, gifSize: Int = 960) async throws -> URL {
        let directory = try destination.directory()
        let name = "ForgeClip " + Date().formatted(.iso8601).replacingOccurrences(of: ":", with: "-")
            + " " + UUID().uuidString.prefix(6)
        let output = directory.appendingPathComponent(name).appendingPathExtension(rawValue)
        let staging = directory.appendingPathComponent("." + UUID().uuidString).appendingPathExtension(rawValue)
        let fm = FileManager.default
        defer { try? fm.removeItem(at: staging) }
        let asset = AVURLAsset(url: movie)
        switch self {
        case .mp4:
            if try await !RecordingMix.exportIfNeeded(asset: asset, to: staging, type: .mp4) {
                try fm.copyItem(at: movie, to: staging)
            }
        case .mov:
            if try await RecordingMix.exportIfNeeded(asset: asset, to: staging, type: .mov) { break }
            guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetPassthrough)
            else { throw RecordingError.encoding }
            if #available(macOS 15, *) {
                try await export.export(to: staging, as: .mov)
            } else {
                export.outputURL = staging
                export.outputFileType = .mov
                await export.export()
                guard export.status == .completed else { throw RecordingError.encoding }
            }
        case .gif:
            try await Self.gif(movie: movie, to: staging, size: gifSize)
        }
        try fm.moveItem(at: staging, to: output)
        return output
    }

    private static func gif(movie: URL, to url: URL, size: Int) async throws {
        let asset = AVURLAsset(url: movie)
        let seconds = try await asset.load(.duration).seconds
        guard seconds.isFinite, seconds > 0 else { throw RecordingError.noVideo }
        // GIF delays have centisecond precision. Sample fewer frames on long recordings.
        let delay = max(10, Int(ceil(seconds * 100 / 600)))
        let count = max(1, Int((seconds * 100 / Double(delay)).rounded()))
        let frames = AVAssetImageGenerator(asset: asset)
        frames.maximumSize = CGSize(width: size, height: size)
        frames.requestedTimeToleranceBefore = .zero
        frames.requestedTimeToleranceAfter = .zero
        guard let gif = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, count, nil)
        else { throw RecordingError.encoding }
        CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFLoopCount: 0
        ]] as CFDictionary)
        let properties = [kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFDelayTime: Double(delay) / 100
        ]] as CFDictionary
        for i in 0..<count {
            try Task.checkCancellation()
            let time = CMTime(value: Int64(i * delay), timescale: 100)
            let frame = try await frames.image(at: time).image
            try autoreleasepool {
                CGImageDestinationAddImage(gif, try ditheredFrame(frame), properties)
            }
        }
        guard CGImageDestinationFinalize(gif) else { throw RecordingError.encoding }
    }

    // ImageIO groups neighboring intensities into bins about eight levels wide.
    // A fixed Bayer pattern softens those steps without flickering between frames.
    private static let ditherTable: [UInt8] = [
        0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5
    ].flatMap { threshold in
        (0...255).map { value in
            if value == 0 || value == 255 { return UInt8(value) }
            return UInt8(clamping: value + threshold / 2 - 4)
        }
    }

    private static func ditheredFrame(_ image: CGImage) throws -> CGImage {
        let w = image.width, h = image.height
        guard let context = CaptureFrame.bitmap(w, h), let data = context.data else {
            throw RecordingError.encoding
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        for y in 0..<h {
            let row = data.advanced(by: y * context.bytesPerRow).assumingMemoryBound(to: UInt8.self)
            let pattern = (y % 4) * 4
            for x in 0..<w {
                let p = row + x * 4
                let base = (pattern + x % 4) * 256
                p[0] = ditherTable[base + Int(p[0])]
                p[1] = ditherTable[base + Int(p[1])]
                p[2] = ditherTable[base + Int(p[2])]
            }
        }
        guard let result = context.makeImage() else { throw RecordingError.encoding }
        return result
    }
}

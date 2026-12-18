@preconcurrency import AVFoundation

struct RecordingAudio: Equatable, Sendable {
    static let systemKey = "recording.systemAudio"
    static let microphoneKey = "recording.microphone"
    var system: Bool
    var microphone: Bool

    init(system: Bool = false, microphone: Bool = false) {
        self.system = system
        self.microphone = microphone
    }

    init(defaults: UserDefaults) {
        system = defaults.bool(forKey: Self.systemKey)
        microphone = defaults.bool(forKey: Self.microphoneKey)
    }

    static func silence(format: CMAudioFormatDescription, start: CMTime, count: Int) -> CMSampleBuffer? {
        let audio = AVAudioFormat(cmAudioFormatDescription: format)
        guard let pcm = AVAudioPCMBuffer(pcmFormat: audio, frameCapacity: AVAudioFrameCount(count)) else { return nil }
        pcm.frameLength = AVAudioFrameCount(count)
        for buffer in UnsafeMutableAudioBufferListPointer(pcm.mutableAudioBufferList) {
            guard let data = buffer.mData else { return nil }
            memset(data, 0, Int(buffer.mDataByteSize))
        }
        var sample: CMSampleBuffer?
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 48_000),
                                        presentationTimeStamp: start, decodeTimeStamp: .invalid)
        guard CMSampleBufferCreate(allocator: nil, dataBuffer: nil, dataReady: true,
            makeDataReadyCallback: nil, refcon: nil, formatDescription: format,
            sampleCount: count, sampleTimingEntryCount: 1, sampleTimingArray: &timing,
            sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample) == noErr,
            let sample, CMSampleBufferSetDataBufferFromAudioBufferList(sample, blockBufferAllocator: nil,
                blockBufferMemoryAllocator: nil, flags: 0, bufferList: pcm.audioBufferList) == noErr else { return nil }
        return sample
    }

    static func track(channels: Int) -> AVAssetWriterInput {
        AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000,
            AVNumberOfChannelsKey: channels, AVEncoderBitRateKey: channels * 96_000,
        ])
    }
}

// AVCaptureSession also works on macOS 14. Keep its blocking start/stop off the UI thread.
actor RecordingMicrophone {
    private var session: AVCaptureSession?

    func start(writer: RecordingWriter) throws {
        guard let device = AVCaptureDevice.default(for: .audio) else { throw RecordingError.microphone }
        let input = try AVCaptureDeviceInput(device: device)
        let output = AVCaptureAudioDataOutput()
        let session = AVCaptureSession()
        guard session.canAddInput(input) else { throw RecordingError.microphone }
        session.addInput(input)
        guard session.canAddOutput(output) else { throw RecordingError.microphone }
        session.addOutput(output)
        output.audioSettings = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        output.setSampleBufferDelegate(writer, queue: writer.queue)
        session.startRunning()
        guard session.isRunning, let clock = session.synchronizationClock else {
            session.stopRunning()
            throw RecordingError.microphone
        }
        writer.queue.sync { writer.microphoneClock = clock }
        self.session = session
    }

    func stop() {
        session?.stopRunning()
        session = nil
    }
}

// The temporary recording preserves both sources on the same timeline. Export a single
// audible mix, passing the compressed H.264 samples through without transcoding the video.
enum RecordingMix {
    static func exportIfNeeded(asset: AVAsset, to url: URL, type: AVFileType) async throws -> Bool {
        let audio = try await asset.loadTracks(withMediaType: .audio)
        guard audio.count > 1 else { return false }
        guard let video = try await asset.loadTracks(withMediaType: .video).first,
              let description = try await video.load(.formatDescriptions).first else { throw RecordingError.noVideo }
        let reader = try AVAssetReader(asset: asset)
        let videoOutput = AVAssetReaderTrackOutput(track: video, outputSettings: nil)
        let audioOutput = AVAssetReaderAudioMixOutput(audioTracks: audio, audioSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 2,
        ])
        let mix = AVMutableAudioMix()
        mix.inputParameters = audio.map { track in
            let params = AVMutableAudioMixInputParameters(track: track)
            params.setVolume(0.5, at: .zero)
            return params
        }
        audioOutput.audioMix = mix
        let writer = try AVAssetWriter(outputURL: url, fileType: type)
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: description)
        let audioInput = RecordingAudio.track(channels: 2)
        guard reader.canAdd(videoOutput), writer.canAdd(videoInput) else { throw RecordingError.encoding }
        reader.add(videoOutput)
        writer.add(videoInput)
        guard reader.canAdd(audioOutput), writer.canAdd(audioInput) else { throw RecordingError.encoding }
        reader.add(audioOutput)
        writer.add(audioInput)
        let duration = try await asset.load(.duration)
        guard reader.startReading(), writer.startWriting() else { throw RecordingError.encoding }
        writer.startSession(atSourceTime: .zero)
        var pairs: [(AVAssetReaderOutput, AVAssetWriterInput)] = [(videoOutput, videoInput), (audioOutput, audioInput)]
        do {
            while !pairs.isEmpty {
                try Task.checkCancellation()
                guard reader.status != .failed, writer.status == .writing else { throw RecordingError.encoding }
                var advanced = false
                for index in pairs.indices.reversed() {
                    let (output, input) = pairs[index]
                    guard input.isReadyForMoreMediaData else { continue }
                    advanced = true
                    if let sample = output.copyNextSampleBuffer() {
                        guard input.append(sample) else { throw RecordingError.encoding }
                    } else {
                        input.markAsFinished()
                        pairs.remove(at: index)
                    }
                }
                if !advanced { try await Task.sleep(for: .milliseconds(2)) }
            }
            guard reader.status == .completed else { throw RecordingError.encoding }
            writer.endSession(atSourceTime: duration)
            await writer.finishWriting()
            guard writer.status == .completed else { throw RecordingError.encoding }
        } catch {
            reader.cancelReading()
            if writer.status == .writing { writer.cancelWriting() }
            throw error
        }
        return true
    }
}

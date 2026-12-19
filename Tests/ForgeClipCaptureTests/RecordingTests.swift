import AppKit
@preconcurrency import AVFoundation
import Testing
@testable import ForgeClipApp

struct RecordingTests {
    @Test func selectedRegionUsesDisplayLocalPointsAndEvenOutput() throws {
        let region = try RecordingRegion(selection: CGRect(x: 11, y: 20, width: 320.5, height: 180.5),
                                         displaySize: CGSize(width: 900, height: 600), scale: 2)
        let config = region.configuration()
        #expect(config.sourceRect == CGRect(x: 11, y: 399.5, width: 320, height: 180))
        #expect(config.width == 640 && config.height == 360)
        #expect(!config.capturesAudio && config.showsCursor)
        #expect(throws: RecordingError.invalidRegion) {
            try RecordingRegion(selection: CGRect(x: -1, y: 0, width: 320, height: 180),
                                displaySize: CGSize(width: 900, height: 600), scale: 2)
        }
    }

    @Test func oddRetinaCropUsesNativePixelsWithoutPaddedEdges() throws {
        let display = CGSize(width: 1920, height: 1080)
        let crop = CGRect(x: 20.5, y: 30.5, width: 363.5, height: 111.5)
        let config = try RecordingRegion(selection: crop, displaySize: display, scale: 2).configuration()
        #expect(config.sourceRect == CGRect(x: 20.5, y: 938, width: 363, height: 111))
        #expect(config.width == 726 && config.height == 222)
        #expect(config.destinationRect == CGRect(x: 0, y: 0, width: 726, height: 222))
        #expect(!config.preservesAspectRatio)
        for scale: CGFloat in [1, 2] {
            let selection = CGRect(x: 3.25, y: 7.25, width: 303.5, height: 207.5)
            let region = try RecordingRegion(selection: selection, displaySize: display, scale: scale)
            let rect = region.source
            #expect(selection.contains(CGRect(x: rect.minX, y: display.height - rect.maxY,
                                            width: rect.width, height: rect.height)))
            #expect(rect.width * scale == CGFloat(region.width))
            #expect(rect.height * scale == CGFloat(region.height))
            #expect((rect.minX * scale).rounded() == rect.minX * scale)
            #expect((rect.minY * scale).rounded() == rect.minY * scale)
        }
    }

    @Test func exportedGIFRetainsLightShadowStepsAndSharpEdges() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(root.path, forKey: "capture.folder")
        let region = try RecordingRegion(selection: CGRect(x: 0, y: 0, width: 320, height: 180),
                                         displaySize: CGSize(width: 320, height: 180), scale: 1)
        let url = root.appendingPathComponent("shadow.mp4")
        let writer = try RecordingWriter(url: url, region: region) { Issue.record("Unexpected interruption") }
        try writer.queue.sync {
            let sample = try frame(100, color: 0xFFFFFFFF)
            let pixel = try #require(sample.imageBuffer)
            CVPixelBufferLockBaseAddress(pixel, [])
            let data = try #require(CVPixelBufferGetBaseAddress(pixel))
            for y in 0..<180 {
                let row = data.advanced(by: y * CVPixelBufferGetBytesPerRow(pixel)).assumingMemoryBound(to: UInt32.self)
                for x in 0..<256 {
                    row[x + 16] = 0xFF000000 | (UInt32(192 + x / 4) * 0x010101)
                }
                row[288] = 0xFF000000
            }
            CVPixelBufferUnlockBaseAddress(pixel, [])
            writer.append(sample)
        }
        try await writer.finish(at: CMTime(value: 11, timescale: 1))
        let output = try await RecordingFormat.gif.export(movie: url, destination: CaptureDestination(defaults: defaults))
        let source = try #require(CGImageSourceCreateWithURL(output as CFURL, nil))
        let first = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(first.width == 320 && first.height == 180)
        let context = try #require(CaptureFrame.bitmap(320, 180))
        context.draw(first, in: CGRect(x: 0, y: 0, width: 320, height: 180))
        let bytes = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        func value(_ x: Int, _ y: Int) -> Int { Int(bytes[y * context.bytesPerRow + x * 4]) }
        var levels = Set<Int>()
        for i in 0..<64 {
            var sum = 0
            for y in 0..<4 {
                for x in 0..<4 { sum += value(16 + i * 4 + x, y + 64) }
            }
            levels.insert((sum + 8) / 16)
        }
        #expect(levels.count >= 24)
        #expect(value(287, 64) > 238 && value(288, 64) < 18 && value(289, 64) > 238)
    }

    private func frame(_ time: Int64, color: UInt32) throws -> CMSampleBuffer {
        var pixel: CVPixelBuffer?
        let options = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary
        #expect(CVPixelBufferCreate(nil, 320, 180, kCVPixelFormatType_32BGRA, options, &pixel) == noErr)
        let buffer = try #require(pixel)
        CVPixelBufferLockBaseAddress(buffer, [])
        let addr = try #require(CVPixelBufferGetBaseAddress(buffer))
        addr.assumingMemoryBound(to: UInt32.self).initialize(repeating: color, count: CVPixelBufferGetBytesPerRow(buffer)*180/4)
        CVPixelBufferUnlockBaseAddress(buffer, [])
        var format: CMVideoFormatDescription?
        #expect(CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: buffer,
                                                           formatDescriptionOut: &format) == noErr)
        var timing = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: CMTime(value: time, timescale: 10),
                                        decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        let description = try #require(format)
        #expect(CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: buffer,
            formatDescription: description, sampleTiming: &timing, sampleBufferOut: &sample) == noErr)
        return try #require(sample)
    }

    @Test func exportsVideoAndAnimatedGIFIncludingStaticTail() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(root.path, forKey: "capture.folder")
        let destination = CaptureDestination(defaults: defaults)
        let rect = CGRect(x: 0, y: 0, width: 320, height: 180)
        let region = try RecordingRegion(selection: rect, displaySize: rect.size, scale: 1)
        let url = root.appendingPathComponent("sample.mp4")
        let writer = try RecordingWriter(url: url, region: region) { Issue.record("Unexpected interruption") }
        try writer.queue.sync {
            writer.append(try frame(100, color: 0xFFFF0000))
            writer.append(try frame(105, color: 0xFF0000FF))
        }
        try await writer.finish(at: CMTime(value: 12, timescale: 1))
        for format in RecordingFormat.allCases {
            let result = try await format.export(movie: url, destination: destination)
            #expect(result.pathExtension == format.rawValue)
            if format == .gif {
                let source = try #require(CGImageSourceCreateWithURL(result as CFURL, nil))
                #expect(CGImageSourceGetCount(source) == 20)
                for index in [0, 7, 19] {
                    let image = try #require(CGImageSourceCreateImageAtIndex(source, index, nil))
                    let sample = try #require(CaptureFrame.bitmap(1, 1))
                    sample.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                    let bytes = try #require(sample.data).assumingMemoryBound(to: UInt8.self)
                    #expect(bytes[index == 0 ? 0 : 2] > 220)
                }
            } else {
                let asset = AVURLAsset(url: result)
                let duration = try await asset.load(.duration)
                #expect(abs(duration.seconds - 2) < 0.05)
                let video = try await asset.loadTracks(withMediaType: .video)
                let audio = try await asset.loadTracks(withMediaType: .audio)
                #expect(video.count == 1 && audio.isEmpty)
            }
        }
    }
}

@MainActor
struct RecordingEditorTests {
    @Test func buttonAndKeyUseFinalSelectionButNeverBypassRedaction() throws {
        _ = NSApplication.shared
        let frame = try sample(1800, 1000)
        let rect = CGRect(x: 110, y: 110, width: 540, height: 300)
        var starts = [CGRect]()
        let editor = CaptureEditor(snapshot: frame, selected: rect, previous: nil, windows: []) {
            starts.append($0)
        }
        let panel = CapturePanel(contentRect: frame.bounds, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        defer { panel.close() }
        editor.install(in: panel, imageRect: frame.bounds)
        let bar = try #require(editor.subviews.compactMap { $0 as? NSStackView }.first)
        let button = try #require(bar.arrangedSubviews.compactMap { $0 as? CaptureButton }
            .first { $0.toolTip?.hasPrefix("录制选区") == true })
        #expect(button.title.isEmpty && button.image?.isValid == true)
        button.performClick(nil)
        func key(_ text: String) throws {
            editor.keyDown(with: try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
                context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: 0)))
        }
        try key("r")
        #expect(starts == [rect, rect])
        try key("5")
        func mouse(_ type: NSEvent.EventType, x: CGFloat, y: CGFloat) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: y), modifierFlags: [],
                timestamp: 0, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
        }
        editor.mouseDown(with: try mouse(.leftMouseDown, x: 150, y: 200))
        editor.mouseUp(with: try mouse(.leftMouseUp, x: 260, y: 270))
        #expect(!button.isEnabled)
        try key("r")
        #expect(starts.count == 2)
        try key("q")
        try key("f")
        try key("r")
        #expect(button.isEnabled && starts.last == frame.bounds)
    }
}

extension RecordingTests {
    @Test func promptAndAudioPreferencesAreIndependent() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(RecordingAudio(defaults: defaults) == RecordingAudio())
        for sound in CaptureSound.allCases {
            #expect(sound.enabled(in: defaults))
            #expect(try AVAudioFile(forReading: sound.url).length > 0)
        }
        defaults.set(false, forKey: CaptureSound.screenshotKey)
        #expect(!CaptureSound.screenshot.enabled(in: defaults))
        #expect(CaptureSound.start.enabled(in: defaults) && CaptureSound.stop.enabled(in: defaults))
        defaults.set(true, forKey: CaptureSound.screenshotKey)
        defaults.set(false, forKey: CaptureSound.recordingKey)
        #expect(CaptureSound.screenshot.enabled(in: defaults))
        #expect(!CaptureSound.start.enabled(in: defaults) && !CaptureSound.stop.enabled(in: defaults))
        defaults.set(true, forKey: RecordingAudio.systemKey)
        #expect(RecordingAudio(defaults: defaults) == RecordingAudio(system: true))
        defaults.set(true, forKey: RecordingAudio.microphoneKey)
        #expect(RecordingAudio(defaults: defaults) == RecordingAudio(system: true, microphone: true))
    }

    // Mimic stereo system audio and a mono microphone without touching either physical device.
    private func tone(_ source: RecordingWriter.Source, index: Int) throws -> CMSampleBuffer {
        let system = source == .system
        let format = try #require(AVAudioFormat(commonFormat: system ? .pcmFormatFloat32 : .pcmFormatInt16,
            sampleRate: 48_000, channels: system ? 2 : 1, interleaved: !system))
        let pcm = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 2400))
        pcm.frameLength = 2400
        for i in 0..<2400 {
            let value = 0.4 * sin(Double(i) * 2 * .pi * (system ? 440 : 880) / 48_000)
            if system {
                pcm.floatChannelData![0][i] = Float(value)
                pcm.floatChannelData![1][i] = Float(value)
            } else {
                pcm.int16ChannelData![0][i] = Int16(value * 32767)
            }
        }
        var sample: CMSampleBuffer?
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 48_000),
            presentationTimeStamp: CMTime(value: Int64(200 + index), timescale: 20), decodeTimeStamp: .invalid)
        let status = CMSampleBufferCreate(allocator: nil, dataBuffer: nil, dataReady: true,
            makeDataReadyCallback: nil, refcon: nil, formatDescription: format.formatDescription,
            sampleCount: 2400, sampleTimingEntryCount: 1, sampleTimingArray: &timing,
            sampleSizeEntryCount: 0, sampleSizeArray: nil, sampleBufferOut: &sample)
        #expect(status == noErr)
        let buffer = try #require(sample)
        let result = CMSampleBufferSetDataBufferFromAudioBufferList(buffer, blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil, flags: 0, bufferList: pcm.audioBufferList)
        #expect(result == noErr)
        return buffer
    }

    private func checkTones(_ asset: AVAsset, expected: RecordingAudio, second: Int? = nil) async throws {
        let audio = try await asset.loadTracks(withMediaType: .audio)
        #expect(audio.count == 1)
        let track = try #require(audio.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMIsFloatKey: true, AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsNonInterleaved: false,
        ])
        reader.add(output)
        try #require(reader.startReading())
        var values: [Float] = []
        while let sample = output.copyNextSampleBuffer() {
            let block = try #require(sample.dataBuffer)
            let channels = try #require(sample.formatDescription?.audioStreamBasicDescription?.mChannelsPerFrame)
            var chunk = [Float](repeating: 0, count: CMBlockBufferGetDataLength(block) / 4)
            let status = chunk.withUnsafeMutableBytes { bytes in
                CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: bytes.count, destination: bytes.baseAddress!)
            }
            #expect(status == noErr)
            let position = Int((sample.presentationTimeStamp.seconds * 48_000).rounded())
            if position > values.count { values += Array(repeating: 0, count: position - values.count) }
            for i in stride(from: 0, to: chunk.count, by: Int(channels)) { values.append(chunk[i]) }
        }
        #expect(reader.status == .completed)
        if let second {
            let start = second * 48_000 + 6_000
            values = Array(values.dropFirst(start).prefix(36_000))
        }
        #expect(values.count > 24_000)
        func hasTone(_ hz: Double) -> Bool {
            var x = 0.0
            var y = 0.0
            for (i, value) in values.enumerated() {
                let angle = Double(i) * 2 * .pi * hz / 48_000
                x += Double(value) * cos(angle)
                y += Double(value) * sin(angle)
            }
            return hypot(x, y) > 0.02 * Double(values.count)
        }
        #expect(hasTone(440) == expected.system, "system at second \(second ?? 0)")
        #expect(hasTone(880) == expected.microphone, "microphone at second \(second ?? 0)")
    }

    @Test(arguments: [RecordingAudio(system: true), RecordingAudio(microphone: true),
                      RecordingAudio(system: true, microphone: true)])
    func exportedAudioMatchesSelection(_ selected: RecordingAudio) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(root.path, forKey: "capture.folder")
        let rect = CGRect(x: 0, y: 0, width: 320, height: 180)
        let region = try RecordingRegion(selection: rect, displaySize: rect.size, scale: 1)
        let config = region.configuration(audio: selected)
        #expect(config.capturesAudio == selected.system && config.excludesCurrentProcessAudio)
        let url = root.appendingPathComponent("source.mp4")
        let writer = try RecordingWriter(url: url, region: region, audio: selected) {
            Issue.record("Audio input failed")
        }
        try writer.queue.sync {
            writer.microphoneClock = CMClockGetHostTimeClock()
            writer.append(try frame(100, color: 0xFFFF0000))
        }
        for i in 0..<20 {
            try writer.queue.sync {
                writer.appendAudio(try tone(.system, index: i), source: .system)
                writer.appendMicrophone(try tone(.microphone, index: i))
            }
            try await Task.sleep(for: .milliseconds(5))
        }
        writer.stopAcceptingSamples()
        let missing = try await writer.finish(at: CMTime(value: 11, timescale: 1))
        #expect(missing.isEmpty)
        for format in [RecordingFormat.mp4, .mov] {
            let file = try await format.export(movie: url, destination: CaptureDestination(defaults: defaults))
            let asset = AVURLAsset(url: file)
            let duration = try await asset.load(.duration)
            #expect(abs(duration.seconds - 1) < 0.05)
            let video = try await asset.loadTracks(withMediaType: .video)
            #expect(video.count == 1)
            try await checkTones(asset, expected: selected)
        }
    }
}

extension RecordingTests {
    @Test func pauseResumeAndLiveAudioSwitches() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(root.path, forKey: "capture.folder")
        let rect = CGRect(x: 0, y: 0, width: 320, height: 180)
        let region = try RecordingRegion(selection: rect, displaySize: rect.size, scale: 1)
        let url = root.appendingPathComponent("source.mp4")
        let writer = try RecordingWriter(url: url, region: region) { Issue.record("Unexpected interruption") }
        func time(_ seconds: Int64) -> CMTime { CMTime(value: 10 + seconds, timescale: 1) }
        let both = RecordingAudio(system: true, microphone: true)
        let expected = [both, RecordingAudio(microphone: true), RecordingAudio(system: true), both]
        writer.setEnabled(.system, true, at: time(0))
        writer.setEnabled(.microphone, true, at: time(0))
        for i in 0..<120 {
            switch i {
            case 20: writer.pause(at: time(1))
            case 60:
                writer.resume(at: time(3), audio: both)
                writer.setEnabled(.system, false, at: time(3))
                // Old frames may arrive after a resume.
                try writer.queue.sync { writer.append(try frame(129, color: 0xFF00FF00)) }
            case 80:
                writer.setEnabled(.system, true, at: time(4))
                writer.setEnabled(.microphone, false, at: time(4))
            case 100: writer.setEnabled(.microphone, true, at: time(5))
            default: break
            }
            try writer.queue.sync {
                if i % 10 == 0 {
                    let color: UInt32 = i < 20 ? 0xFFFF0000 : (i < 60 ? 0xFF00FF00 : 0xFF0000FF)
                    writer.append(try frame(Int64(100 + i / 2), color: color))
                }
                writer.appendAudio(try tone(.system, index: i), source: .system)
                writer.appendAudio(try tone(.microphone, index: i), source: .microphone)
            }
            try await Task.sleep(for: .milliseconds(5))
        }
        writer.pause(at: time(6))
        let missing = try await writer.finish(at: time(20))
        #expect(missing.isEmpty)
        for format in RecordingFormat.allCases {
            let file = try await format.export(movie: url, destination: CaptureDestination(defaults: defaults))
            if format == .gif {
                let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
                #expect(CGImageSourceGetCount(source) == 40)
                for i in 0..<40 {
                    let image = try #require(CGImageSourceCreateImageAtIndex(source, i, nil))
                    let sample = try #require(CaptureFrame.bitmap(1, 1))
                    sample.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                    let bytes = try #require(sample.data).assumingMemoryBound(to: UInt8.self)
                    #expect(bytes[i < 10 ? 0 : 2] > 220)
                }
            } else {
                let asset = AVURLAsset(url: file)
                let duration = try await asset.load(.duration)
                #expect(abs(duration.seconds - 4) < 0.05)
                for (index, selection) in expected.enumerated() {
                    try await checkTones(asset, expected: selection, second: index)
                }
            }
        }
    }
}

extension RecordingTests {
    @Test func startSilentThenEnableMicrophoneAfterTwoPauses() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let rect = CGRect(x: 0, y: 0, width: 320, height: 180)
        let region = try RecordingRegion(selection: rect, displaySize: rect.size, scale: 1)
        let url = root.appendingPathComponent("delayed.mp4")
        let writer = try RecordingWriter(url: url, region: region) { Issue.record("Unexpected interruption") }
        func time(_ value: Int64) -> CMTime { CMTime(value: value, timescale: 1) }
        for i in 0..<40 {
            try writer.queue.sync { writer.append(try frame(Int64(100 + i), color: 0xFFFF0000)) }
            try await Task.sleep(for: .milliseconds(3))
        }
        writer.pause(at: time(14))
        writer.resume(at: time(18), audio: RecordingAudio())
        try writer.queue.sync { writer.append(try frame(180, color: 0xFFFF0000)) }
        writer.pause(at: time(19))
        writer.resume(at: time(21), audio: RecordingAudio(microphone: true))
        try writer.queue.sync { writer.append(try frame(210, color: 0xFF0000FF)) }
        for i in 220..<240 {
            try writer.queue.sync { writer.appendAudio(try tone(.microphone, index: i), source: .microphone) }
            try await Task.sleep(for: .milliseconds(4))
        }
        try await writer.finish(at: time(22))
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        #expect(abs(duration.seconds - 6) < 0.05)
        try await checkTones(asset, expected: RecordingAudio(), second: 0)
        try await checkTones(asset, expected: RecordingAudio(), second: 4)
        try await checkTones(asset, expected: RecordingAudio(microphone: true), second: 5)
        #expect(RecordingControls.elapsedLabel(12.8) == "0:12")
        #expect(RecordingControls.elapsedLabel(3605) == "1:00:05")
    }
}

extension RecordingTests {
    @Test func recordingDefaultsAndAudioSafeGIFSelection() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let initial = RecordingPreferences(defaults: defaults)
        #expect(initial.format == nil && initial.showsCursor && initial.fps == 30 && initial.gifSize == 960)
        defaults.set("gif", forKey: RecordingPreferences.formatKey)
        defaults.set(60, forKey: RecordingPreferences.fpsKey)
        defaults.set(1280, forKey: RecordingPreferences.gifSizeKey)
        defaults.set(false, forKey: RecordingPreferences.cursorKey)
        defaults.set("/tmp/images", forKey: "capture.folder")
        #expect(CaptureDestination(defaults: defaults, recording: true).path == "/tmp/images")
        defaults.set("/tmp/video", forKey: RecordingPreferences.folderKey)
        #expect(CaptureDestination(defaults: defaults, recording: true).path == "/tmp/video")
        #expect(CaptureDestination(defaults: defaults).path == "/tmp/images")
        let selected = RecordingPreferences(defaults: defaults)
        #expect(selected.automaticFormat(hasAudio: true) == nil)
        #expect(selected.automaticFormat(hasAudio: false) == .gif)
        #expect(selected.gifSize == 1280)
        let rect = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let region = try RecordingRegion(selection: rect, displaySize: rect.size, scale: 1, preferences: selected)
        defaults.set(0, forKey: RecordingPreferences.fpsKey)
        defaults.set(99999, forKey: RecordingPreferences.gifSizeKey)
        defaults.set(true, forKey: RecordingPreferences.cursorKey)
        defaults.set("mov", forKey: RecordingPreferences.formatKey)
        let fallback = RecordingPreferences(defaults: defaults)
        #expect(fallback.fps == 30 && fallback.gifSize == 960)
        #expect(fallback.automaticFormat(hasAudio: true) == .mov)
        for system in [true, false] {
            let config = region.configuration(audio: RecordingAudio(system: system))
            #expect(!config.showsCursor && config.capturesAudio == system)
            #expect(config.minimumFrameInterval == CMTime(value: 1, timescale: 60))
        }
    }
}

extension RecordingEditorTests {
    @Test func directRecordingOpensOptionsAfterSelectionInsteadOfCopying() throws {
        _ = NSApplication.shared
        let snapshot = try sample(1400, 800)
        let panel = CapturePanel(contentRect: snapshot.bounds, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        defer { panel.close() }
        for direct in [false, true] {
            var selected = [CGRect]()
            let editor = CaptureEditor(snapshot: snapshot, selected: nil, previous: nil, windows: [],
                                       recordingSelection: direct) { selected.append($0) }
            editor.completed = { _, _, _ in Issue.record("Unexpected screenshot output") }
            editor.install(in: panel, imageRect: snapshot.bounds)
            func mouse(_ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) throws -> NSEvent {
                try #require(NSEvent.mouseEvent(with: type, location: CGPoint(x: x, y: y), modifierFlags: [],
                    timestamp: 0, windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
            }
            editor.mouseDown(with: try mouse(.leftMouseDown, 20, 30))
            editor.mouseUp(with: try mouse(.leftMouseUp, 400, 260))
            #expect(selected == (direct ? [CGRect(x: 20, y: 30, width: 380, height: 230)] : []))
        }
    }
}

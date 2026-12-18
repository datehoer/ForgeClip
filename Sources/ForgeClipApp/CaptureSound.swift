import AVFAudio
import Foundation

enum CaptureSound: CaseIterable {
    case screenshot, start, stop

    static let screenshotKey = "capture.shutterSound"
    static let recordingKey = "recording.sound"
    @MainActor private static var active: AVAudioPlayer?

    func enabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: self == .screenshot ? Self.screenshotKey : Self.recordingKey) as? Bool ?? true
    }

    var url: URL {
        let name: String
        let fallback: String
        switch self {
        case .screenshot: (name, fallback) = ("Screen Capture.aif", "Pop")
        case .start: (name, fallback) = ("begin_record.caf", "Tink")
        case .stop: (name, fallback) = ("end_record.caf", "Bottle")
        }
        let path = "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/"
        if FileManager.default.isReadableFile(atPath: path + name) { return URL(fileURLWithPath: path + name) }
        return URL(fileURLWithPath: "/System/Library/Sounds/\(fallback).aiff")
    }

    @MainActor @discardableResult
    func play() -> AVAudioPlayer? {
        guard enabled(), let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        Self.active?.stop()
        Self.active = player
        guard player.play() else { return nil }
        return player
    }

    @MainActor static func beforeRecording() async {
        guard let player = start.play() else { return }
        // Never sample the start cue through the microphone, even when speakers are in use.
        while player.isPlaying {
            do { try await Task.sleep(for: .milliseconds(15)) }
            catch { player.stop(); return }
        }
    }
}

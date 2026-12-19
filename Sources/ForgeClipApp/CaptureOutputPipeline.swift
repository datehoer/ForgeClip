import AppKit
import ForgeClipAppSupport
import ForgeClipCore

struct CaptureDestination: Sendable {
    let path: String
    let format: String
    let quality: Double

    init(defaults: UserDefaults = .standard, recording: Bool = false) {
        let recordings = defaults.string(forKey: RecordingPreferences.folderKey) ?? ""
        path = recording && !recordings.isEmpty ? recordings : defaults.string(forKey: "capture.folder") ?? ""
        let value = defaults.string(forKey: "capture.format") ?? "png"
        format = ["jpg", "tiff"].contains(value) ? value : "png"
        quality = defaults.object(forKey: "capture.quality") as? Double ?? 0.9
    }

    func directory() throws -> URL {
        let fm = FileManager.default
        let directory: URL
        if path.isEmpty {
            directory = try fm.url(for: .picturesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("ForgeClip", isDirectory: true)
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        } else {
            // Never recreate a missing external volume under /Volumes.
            directory = URL(fileURLWithPath: path, isDirectory: true)
        }
        return directory
    }

    func write(image: CGImage, png: Data) throws -> URL {
        let directory = try directory()
        let date = Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: true))
            .replacingOccurrences(of: ":", with: "-")
        let url = directory.appendingPathComponent("ForgeClip \(date) \(UUID().uuidString.prefix(5)).\(format)")
        guard let fileData = format == "png" ? png : CaptureCodec.encode(image, format: format, quality: quality)
        else {
            throw CocoaError(.fileWriteUnknown)
        }
        try fileData.write(to: url, options: .atomic)
        return url
    }
}

actor CaptureArchive {
    private let path: String
    private var storage: ClipStorage?
    init(path: String) { self.path = path }

    func record(_ png: Data, width: Int, height: Int, sourceName: String?, bundle: String?, limit: Int) throws
        -> Bool
    {
        let database = try storage ?? ClipStorage(path: path)
        storage = database
        let service = database.service(limit: limit)
        let image = ClipboardImageContent(
            data: png, pasteboardType: "public.png", fileExtension: "png", width: width, height: height)
        return try service.record(image: image, sourceAppName: sourceName, sourceBundleID: bundle).acceptedItem
            != nil
    }
}

@MainActor
final class CaptureOutputPipeline {
    let pins = DesktopPins()
    let notice = CaptureNotice()
    let archive: CaptureArchive
    let runner: ClipboardPollingRunner
    let settings: SettingsService
    static let historyKey = "capture.includeInHistory"
    private let defaults: UserDefaults
    private var includeInHistory: Bool { defaults.object(forKey: Self.historyKey) as? Bool ?? true }
    let board: NSPasteboard
    var changed: (() -> Void)?
    private(set) var busy = false

    init(path: String, runner: ClipboardPollingRunner, settings: SettingsService, board: NSPasteboard = .general,
         defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.runner = runner
        self.settings = settings
        self.board = board
        self.archive = CaptureArchive(path: path)
        pins.output = { [weak self] image, action in
            let frame = CaptureFrame(image: image, size: CGSize(width: image.width, height: image.height))
            self?.submit(
                frame, rect: frame.bounds, marks: [], action: action, source: nil, position: nil, archive: false)
        }
    }

    func submit(
        _ frame: CaptureFrame, rect: CGRect, marks: [CaptureMark], action: CaptureOutput,
        source: SourceApplication?, position: CGPoint?, archive allowHistory: Bool = true,
        visibleSources: [SourceApplication] = [], onSuccess: (() -> Void)? = nil
    ) {
        guard !busy else {
            notice.show("上一张图片正在处理，请稍后再试")
            return
        }
        busy = true
        let revision = board.changeCount
        let destination = CaptureDestination(defaults: defaults)
        let session = runner.session
        let checker = SettingsAppExclusionChecker(settingsService: settings)
        let sources = visibleSources + [source].compactMap { $0 }
        let recording = includeInHistory && allowHistory && runner.status.isRunning && !sources.contains(where: checker.isExcluded)
        let scale = frame.scale
        let operation = Task.detached(priority: .userInitiated) {
            frame.render(rect, marks: marks, detach: action == .pin)
        }
        Task {
            defer { busy = false }
            guard let image = await operation.value else {
                notice.show("无法生成图片，请缩小选区重试")
                return
            }
            if action == .pin {
                pins.add(image, at: position, scale: scale)
                onSuccess?()
                if !recording { return }
            }
            let encoding = Task.detached(priority: .userInitiated) { CaptureCodec.encode(image) }
            guard let png = await encoding.value else {
                if action != .pin { pins.add(image, at: position, scale: scale) }
                notice.show("编码失败，图片已贴到桌面")
                return
            }
            var message = ""
            var copied = false
            if action == .copy || action == .both {
                copied = publish(png, expected: revision)
                if copied { onSuccess?() }
                if !copied {
                    pins.add(image, at: position, scale: scale)
                    message = "剪贴板已变化或不可写，结果已贴到桌面"
                }
            }
            if action == .save || action == .both {
                let saved = await Task.detached(priority: .userInitiated) {
                    try? destination.write(image: image, png: png)
                }.value
                if let saved {
                    if !copied { onSuccess?() }
                    if message.isEmpty {
                        message =
                            (copied ? "已复制并保存至 " : "已保存至 ") + saved.deletingLastPathComponent().lastPathComponent
                    }
                } else {
                    if !copied, action == .save { pins.add(image, at: position, scale: scale) }
                    message = (copied ? "图片已复制" : "图片已贴到桌面") + "，保存失败，请在设置中更换目录"
                }
            }
            if recording, includeInHistory, runner.status.isRunning, session == runner.session,
                !sources.contains(where: checker.isExcluded)
            {
                do {
                    if try await archive.record(
                        png, width: image.width, height: image.height, sourceName: source?.name,
                        bundle: source?.bundleID, limit: settings.settings.maxHistoryCount)
                    {
                        runner.recordedCapture()
                        changed?()
                    } else {
                        message += "  图片超过 20 MB，未写入历史"
                    }
                } catch {
                    message += "  历史写入失败"
                }
            }
            if !message.isEmpty { notice.show(message) }
        }
    }

    @discardableResult
    func publish(_ png: Data, expected: Int) -> Bool {
        guard board.changeCount == expected else { return false }
        let revision = board.clearContents()
        guard board.setData(png, forType: .png) else { return false }
        runner.acknowledgeWrite(changeCount: revision)
        return true
    }
}

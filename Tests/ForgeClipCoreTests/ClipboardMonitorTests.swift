import Foundation
import Testing
@testable import ForgeClipCore

struct ClipboardMonitorTests {
    @Test func firstPollEstablishesBaselineWithoutRecordingStaleClipboard() throws {
        let pasteboard = FakePasteboardReader(changeCount: 10, content: "stale text")
        let store = InMemoryClipStore()
        let service = ClipService(store: store, processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        let result = try monitor.poll(now: Date(timeIntervalSince1970: 100))

        #expect(result == .initialized)
        #expect(try service.recent(limit: 10).isEmpty)
    }

    @Test func advancingChangeCountRecordsText() throws {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        _ = try monitor.poll(now: Date(timeIntervalSince1970: 100))
        pasteboard.changeCount = 1
        pasteboard.content = "hello from clipboard"

        let result = try monitor.poll(now: Date(timeIntervalSince1970: 200))

        guard case let .recorded(item) = result else {
            Issue.record("Expected recorded item, got \(result)")
            return
        }
        #expect(item.content == "hello from clipboard")
        #expect(item.lastCopiedAt == Date(timeIntervalSince1970: 200))
        #expect(try service.recent(limit: 10).map(\.content) == ["hello from clipboard"])
    }

    @Test func unchangedChangeCountDoesNotRecordAgain() throws {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        _ = try monitor.poll()
        pasteboard.changeCount = 1
        pasteboard.content = "same item"
        _ = try monitor.poll()

        let result = try monitor.poll()

        #expect(result == .unchanged)
        #expect(try service.recent(limit: 10).count == 1)
    }

    @Test func noTextChangeIsSkippedAndNotRetried() throws {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        _ = try monitor.poll()
        pasteboard.changeCount = 1

        #expect(try monitor.poll() == .noText)
        #expect(try monitor.poll() == .unchanged)
        #expect(try service.recent(limit: 10).isEmpty)
    }

    @Test func excludedSourceAppDoesNotEnterHistory() throws {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let application = SourceApplication(name: "Keychain Access", bundleID: "com.apple.keychainaccess")
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(application: application),
            exclusionChecker: FixedExclusionChecker(excluded: true),
            service: service
        )

        _ = try monitor.poll()
        pasteboard.changeCount = 1
        pasteboard.content = "sanitized excluded text"

        #expect(try monitor.poll() == .excludedApp(application))
        #expect(try service.recent(limit: 10).isEmpty)
    }

    @Test func processorSkipIsSurfacedAndNotPersisted() throws {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        _ = try monitor.poll()
        pasteboard.changeCount = 1
        pasteboard.content = "token: <redacted>"

        #expect(try monitor.poll() == .skipped(.sensitiveContent))
        #expect(try service.recent(limit: 10).isEmpty)
    }

    @Test func recordedClipPreservesSourceApplicationMetadata() throws {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(
                application: SourceApplication(name: "Terminal", bundleID: "com.apple.Terminal")
            ),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        _ = try monitor.poll()
        pasteboard.changeCount = 1
        pasteboard.content = "swift test"

        guard case let .recorded(item) = try monitor.poll() else {
            Issue.record("Expected recorded item")
            return
        }
        #expect(item.sourceAppName == "Terminal")
        #expect(item.sourceBundleID == "com.apple.Terminal")
    }

    @Test func imageOnlyChangeRecordsImageWhenNoTextIsAvailable() throws {
        let pasteboard = FakePasteboardReader(changeCount: 0, content: nil)
        let imageStore = MonitorFakeImageStore()
        let service = ClipService(
            store: InMemoryClipStore(),
            processor: ClipProcessor(),
            imageStore: imageStore
        )
        let monitor = ClipboardMonitor(
            pasteboard: pasteboard,
            sourceApplicationProvider: FixedSourceApplicationProvider(
                application: SourceApplication(name: "Preview", bundleID: "com.apple.Preview")
            ),
            exclusionChecker: FixedExclusionChecker(),
            service: service
        )

        _ = try monitor.poll()
        pasteboard.changeCount = 1
        pasteboard.image = ClipboardImageContent(
            data: Data([0x01, 0x02, 0x03]),
            pasteboardType: "public.png",
            fileExtension: "png",
            width: 3,
            height: 1
        )

        guard case let .recorded(item) = try monitor.poll() else {
            Issue.record("Expected recorded image item")
            return
        }

        #expect(item.contentType == .image)
        #expect(item.sourceAppName == "Preview")
        #expect(try service.recent(limit: 10).first?.contentType == .image)
        #expect(imageStore.savedImages.count == 1)
    }

    @Test func staticExclusionCheckerBlocksDefaultSensitiveApps() {
        let checker = StaticAppExclusionChecker()

        #expect(checker.isExcluded(SourceApplication(name: "1Password", bundleID: "com.1password.1password")))
        #expect(checker.isExcluded(SourceApplication(name: "Bitwarden", bundleID: "com.bitwarden.desktop")))
        #expect(checker.isExcluded(SourceApplication(name: "KeePassXC", bundleID: "org.keepassxc.keepassxc")))
        #expect(checker.isExcluded(SourceApplication(name: "Keychain Access", bundleID: "com.apple.keychainaccess")))
        #expect(checker.isExcluded(SourceApplication(name: "loginwindow", bundleID: "com.apple.loginwindow")))
        #expect(!checker.isExcluded(SourceApplication(name: "Terminal", bundleID: "com.apple.Terminal")))
        #expect(!checker.isExcluded(nil))
    }
}

private final class FakePasteboardReader: PasteboardReading {
    var changeCount: Int
    var content: String?
    var image: ClipboardImageContent?

    init(changeCount: Int, content: String?) {
        self.changeCount = changeCount
        self.content = content
    }

    func stringContent() -> String? {
        content
    }

    func imageContent() -> ClipboardImageContent? {
        image
    }
}

private struct FixedSourceApplicationProvider: SourceApplicationProviding {
    var application: SourceApplication?

    init(application: SourceApplication? = nil) {
        self.application = application
    }

    func currentSourceApplication() -> SourceApplication? {
        application
    }
}

private struct FixedExclusionChecker: AppExclusionChecking {
    var excluded = false

    func isExcluded(_ application: SourceApplication?) -> Bool {
        excluded
    }
}

private final class MonitorFakeImageStore: ClipImageStoring {
    private(set) var savedImages: [String: Data] = [:]

    func saveImage(data: Data, contentHash: String, fileExtension: String) throws -> StoredImageAsset {
        let relativePath = "Images/\(contentHash).\(fileExtension)"
        savedImages[relativePath] = data
        return StoredImageAsset(relativePath: relativePath, byteCount: data.count)
    }

    func imageData(relativePath: String) throws -> Data? {
        savedImages[relativePath]
    }

    func deleteImage(relativePath: String) throws {
        savedImages.removeValue(forKey: relativePath)
    }

    func absoluteURL(for relativePath: String) -> URL {
        URL(fileURLWithPath: "/tmp").appendingPathComponent(relativePath)
    }
}

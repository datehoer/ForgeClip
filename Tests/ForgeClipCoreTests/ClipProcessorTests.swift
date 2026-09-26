import Foundation
import Testing
@testable import ForgeClipCore

struct ClipProcessorTests {
    @Test func packageLoadsCoreTarget() {
        #expect(ClipContentType.text.rawValue == "text")
    }

    @Test func processorBuildsJSONClipWithStableHash() {
        let processor = ClipProcessor()
        let result = processor.process(
            content: "{\"error\":\"timeout\"}",
            sourceAppName: "Terminal",
            sourceBundleID: "com.apple.Terminal",
            now: Date(timeIntervalSince1970: 100)
        )

        guard case let .accepted(item) = result else {
            Issue.record("Expected accepted clip")
            return
        }

        #expect(item.contentType == .json)
        #expect(item.sourceAppName == "Terminal")
        #expect(item.sourceBundleID == "com.apple.Terminal")
        #expect(item.copyCount == 1)
        #expect(!item.contentHash.isEmpty)
        #expect(item.contentHash == processor.hash(for: "{\"error\":\"timeout\"}"))
    }

    @Test func processorSkipsSensitiveContentByDefault() {
        let processor = ClipProcessor()
        let result = processor.process(content: "authorization: Bearer redacted-token")

        #expect(result == .skipped(.sensitiveContent))
    }

    @Test func processorDetectsURLShellLogCodeAndText() {
        let processor = ClipProcessor()

        #expect(processor.detectType(for: "https://example.com/a") == .url)
        #expect(processor.detectType(for: "git status --short") == .shell)
        #expect(processor.detectType(for: "Traceback: failed with exception") == .log)
        #expect(processor.detectType(for: "func parseJob() -> String { \"ok\" }") == .code)
        #expect(processor.detectType(for: "plain note") == .text)
    }
}

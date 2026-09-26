import Foundation
import Testing
@testable import ForgeClipCore

struct ForgeClipCLITests {
    @Test func recentJSONOutputsPRDFields() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        _ = try service.record(
            content: "{\"error\":\"timeout\"}",
            sourceAppName: "Terminal",
            now: Date(timeIntervalSince1970: 100)
        )
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["recent", "--limit", "5", "--json"])

        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("\"content_type\":\"json\""))
        #expect(result.stdout.contains("\"source_app\":\"Terminal\""))
        #expect(result.stdout.contains("\"is_pinned\":false"))
    }

    @Test func searchJSONReturnsOnlyMatches() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        _ = try service.record(content: "error one")
        _ = try service.record(content: "plain note")
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["search", "error", "--limit", "10", "--json"])

        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("error one"))
        #expect(!result.stdout.contains("plain note"))
    }

    @Test func missingClipReturnsNonZeroWithoutSecretOutput() {
        let cli = ForgeClipCLI(service: ClipService(store: InMemoryClipStore(), processor: ClipProcessor()))

        let result = cli.run(arguments: ["get", "clip_missing"])

        #expect(result.exitCode == 1)
        #expect(result.stderr.contains("not found"))
        #expect(!result.stderr.lowercased().contains("token"))
    }

    @Test func getRawOutputsExactContentWithoutAddedNewline() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let item = try service.record(
            content: "first line\nsecond line",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["get", item.id, "--raw"])

        #expect(result.exitCode == 0)
        #expect(result.stdout == "first line\nsecond line")
        #expect(result.stderr.isEmpty)
    }

    @Test func getRawPreservesStoredTrailingNewline() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let item = try service.record(
            content: "line with stored newline\n",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["get", item.id, "--raw"])

        #expect(result.exitCode == 0)
        #expect(result.stdout == "line with stored newline\n")
    }

    @Test func rawCannotBeCombinedWithJSONWithoutPrintingContent() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let item = try service.record(
            content: "raw json conflict sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["get", item.id, "--raw", "--json"])

        #expect(result.exitCode == 1)
        #expect(result.stderr.contains("--raw cannot be combined with --json"))
        #expect(!result.stdout.contains("raw json conflict sample"))
        #expect(!result.stderr.contains("raw json conflict sample"))
    }

    @Test func rawOnlyAppliesToGetWithoutPrintingContent() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        _ = try service.record(
            content: "recent raw invalid sample",
            now: Date(timeIntervalSince1970: 100)
        )
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["recent", "--raw"])

        #expect(result.exitCode == 1)
        #expect(result.stderr.contains("--raw is only supported for get"))
        #expect(!result.stdout.contains("recent raw invalid sample"))
        #expect(!result.stderr.contains("recent raw invalid sample"))
    }

    @Test func recentJSONWorksWithSQLiteBackedService() throws {
        let path = try temporaryDatabasePath()
        let service = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )
        _ = try service.record(
            content: "{\"error\":\"timeout\"}",
            sourceAppName: "Terminal",
            now: Date(timeIntervalSince1970: 100)
        )

        let reopened = try ClipService(
            store: SQLiteClipStore(path: path),
            processor: ClipProcessor()
        )
        let cli = ForgeClipCLI(service: reopened)

        let result = cli.run(arguments: ["recent", "--limit", "5", "--json"])

        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("\"content_type\":\"json\""))
        #expect(result.stdout.contains("\"source_app\":\"Terminal\""))
    }

    @Test func deleteCommandRemovesClipWithoutPrintingContent() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let item = try service.record(
            content: "delete command sample",
            now: Date(timeIntervalSince1970: 100)
        ).acceptedItem!
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["delete", item.id])

        #expect(result.exitCode == 0)
        #expect(result.stdout.contains("deleted 1 clip"))
        #expect(!result.stdout.contains("delete command sample"))
        #expect(try service.get(id: item.id) == nil)
    }

    @Test func clearCommandDeletesUnpinnedAndKeepsPinnedByDefault() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let pinned = try service.record(content: "pinned keep", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        _ = try service.setPinned(id: pinned.id, isPinned: true)
        _ = try service.record(content: "regular delete", now: Date(timeIntervalSince1970: 200))
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["clear"])

        #expect(result.exitCode == 0)
        #expect(result.stdout == "deleted 1 clip\n")
        #expect(try service.recent(limit: 10).map(\.content) == ["pinned keep"])
        #expect(!result.stdout.contains("regular delete"))
    }

    @Test func clearCommandCanIncludePinned() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let pinned = try service.record(content: "pinned delete", now: Date(timeIntervalSince1970: 100)).acceptedItem!
        _ = try service.setPinned(id: pinned.id, isPinned: true)
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["clear", "--include-pinned", "--json"])

        #expect(result.exitCode == 0)
        #expect(result.stdout == "{\"deleted_count\":1}\n")
        #expect(try service.recent(limit: 10).isEmpty)
    }

    @Test func clearOlderThanDeletesOnlyOldEnoughUnpinnedClips() throws {
        let service = ClipService(store: InMemoryClipStore(), processor: ClipProcessor())
        let pinned = try service.record(content: "old pinned keep", now: Date(timeIntervalSinceNow: -40 * 24 * 60 * 60)).acceptedItem!
        _ = try service.setPinned(id: pinned.id, isPinned: true)
        _ = try service.record(content: "old regular delete", now: Date(timeIntervalSinceNow: -40 * 24 * 60 * 60))
        _ = try service.record(content: "new regular keep", now: Date())
        let cli = ForgeClipCLI(service: service)

        let result = cli.run(arguments: ["clear", "--older-than", "30d"])

        #expect(result.exitCode == 0)
        #expect(result.stdout == "deleted 1 clip\n")
        #expect(try service.recent(limit: 10).map(\.content) == ["old pinned keep", "new regular keep"])
    }

    private func temporaryDatabasePath() throws -> String {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipCLITests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("forgeclip.sqlite").path
    }
}

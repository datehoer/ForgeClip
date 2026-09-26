import Foundation
import Testing
@testable import ForgeClipCore

struct ClipImageStoreTests {
    @Test func fileImageStoreWritesReadsAndDeletesImageData() throws {
        let root = try temporaryAssetRoot()
        let store = try FileClipImageStore(rootDirectory: root)
        let data = Data([0x89, 0x50, 0x4E, 0x47])

        let stored = try store.saveImage(
            data: data,
            contentHash: "abc123",
            fileExtension: "png"
        )

        #expect(stored.relativePath == "Images/abc123.png")
        #expect(try store.imageData(relativePath: stored.relativePath) == data)
        #expect(store.absoluteURL(for: stored.relativePath).lastPathComponent == "abc123.png")

        try store.deleteImage(relativePath: stored.relativePath)

        #expect(try store.imageData(relativePath: stored.relativePath) == nil)
    }

    @Test func databaseAssetDirectorySitsBesideConfiguredDatabase() {
        let directory = ForgeClipDatabase.assetsDirectory(
            forDatabasePath: "/tmp/ForgeClipSmoke/forgeclip.sqlite"
        )

        #expect(directory.path == "/tmp/ForgeClipSmoke/Assets")
    }

    private func temporaryAssetRoot() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ForgeClipImageStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}

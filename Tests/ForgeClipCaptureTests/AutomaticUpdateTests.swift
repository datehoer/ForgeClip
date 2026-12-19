import Foundation
import Testing

@testable import ForgeClipApp

struct AutomaticUpdateTests {
    @Test func stableVersionsOnly() throws {
        let installed = try #require(ClipVersion("0.2.9"))
        let next = try #require(ClipVersion("0.2.10"))
        #expect(next > installed)
        for invalid in ["v1.0.0", "2.1", "2.1.0-beta", "01.1.0", "1.-1.0", "2.1.0/extra"] {
            #expect(ClipVersion(invalid) == nil)
        }
        #expect(ClipVersion.fromArchive(next.archive) == next)
        #expect(ClipVersion.fromArchive("X" + next.archive) == nil)
        let releases = """
            [
              {"tag_name":"v0.2.10","draft":false,"prerelease":false,"assets":[{"name":"\(next.archive)","size":222}]},
              {"tag_name":"1.0.0","draft":false,"prerelease":true,"assets":[{"name":"ForgeClip-1.0.0-\(ClipVersion.architecture).zip","size":22}]},
              {"tag_name":"2.0.0","draft":true,"prerelease":false,"assets":[{"name":"ForgeClip-2.0.0-\(ClipVersion.architecture).zip","size":22}]},
              {"tag_name":"3.0.0","draft":false,"prerelease":false,"assets":[{"name":"unrelated.zip","size":22}]}
            ]
            """
        let selected = try #require(try ClipRelease.newest(Data(releases.utf8), after: installed))
        #expect(selected.0 == next)
        #expect(selected.1.host == "github.com")
        #expect(try ClipRelease.newest(Data(releases.utf8), after: next) == nil)
    }

    @Test func cleanupIsScoped() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let current = try #require(ClipVersion("0.2.6"))
        let new = try #require(ClipVersion("0.2.7"))
        for name in [new.archive, current.archive, "other.zip"] {
            try Data().write(to: folder.appendingPathComponent(name))
        }
        let updates = try AutomaticUpdates.pending(in: folder, after: current)
        #expect(updates.map(\.0) == [new])
        #expect(!fm.fileExists(atPath: folder.appendingPathComponent(current.archive).path))
        #expect(fm.fileExists(atPath: folder.appendingPathComponent("other.zip").path))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["FORGECLIP_UPDATE_FIXTURES"] != nil))
    func signedUpdateAndRollback() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let fixtures = URL(
            fileURLWithPath: try #require(ProcessInfo.processInfo.environment["FORGECLIP_UPDATE_FIXTURES"]))
        let installed = folder.appendingPathComponent("ForgeClip.app")
        try fm.copyItem(at: fixtures.appendingPathComponent("ForgeClip.app"), to: installed)
        let version = try #require(ClipVersion(ProcessInfo.processInfo.environment["FORGECLIP_UPDATE_VERSION"] ?? "0.2.5"))
        let archive = fixtures.appendingPathComponent(version.archive)
        let package = try UpdatePackage.prepare(archive: archive, installed: installed, version: version)
        try package.swap()
        #expect(throws: UpdateError.self) {
            try UpdatePackage.validate(package.candidate, against: installed, version: version)
        }
        try package.swap()
        try UpdatePackage.validate(package.candidate, against: installed, version: version)
        try Data("changed".utf8).write(
            to: package.candidate.appendingPathComponent("Contents/Resources/ForgeClip.icns"))
        #expect(throws: UpdateError.self) {
            try UpdatePackage.validate(package.candidate, against: installed, version: version)
        }
    }
}

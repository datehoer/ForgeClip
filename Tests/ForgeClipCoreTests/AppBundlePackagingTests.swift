import Foundation
import Testing

struct AppBundlePackagingTests {
    @Test func buildScriptCreatesMenuBarAppBundle() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let outputDirectory = FileManager.default.temporaryDirectory
            .appending(path: "ForgeClipPackagingTests-\(UUID().uuidString)")
        let fixtureBinPath = outputDirectory.appending(path: "bin")
        try FileManager.default.createDirectory(
            at: fixtureBinPath,
            withIntermediateDirectories: true
        )
        try writeExecutableFixture(to: fixtureBinPath.appending(path: "ForgeClipApp"))
        try FileManager.default.createDirectory(
            at: fixtureBinPath.appending(path: "KeyboardShortcuts_KeyboardShortcuts.bundle"),
            withIntermediateDirectories: true
        )
        defer {
            try? FileManager.default.removeItem(at: outputDirectory)
        }

        let script = packageRoot.appending(path: "scripts/build-app-bundle.sh")
        #expect(FileManager.default.fileExists(atPath: script.path))

        let result = try run(
            script,
            currentDirectory: packageRoot,
            environment: [
                "OUTPUT_DIR": outputDirectory.path,
                "BIN_PATH": fixtureBinPath.path,
                "SKIP_BUILD": "1",
                "FORGECLIP_PACKAGING_FIXTURE": "1"
            ]
        )

        #expect(result.exitCode == 0)
        let appPath = outputDirectory.appending(path: "ForgeClip.app")
        #expect(FileManager.default.fileExists(atPath: appPath.appending(path: "Contents/MacOS/ForgeClipApp").path))
        #expect(FileManager.default.fileExists(atPath: appPath.appending(path: "Contents/Info.plist").path))
        #expect(FileManager.default.fileExists(atPath: appPath.appending(path: "Contents/PkgInfo").path))
        #expect(FileManager.default.fileExists(atPath: appPath.appending(path: "Contents/Resources/ForgeClip.icns").path))
        #expect(FileManager.default.fileExists(atPath: appPath.appending(path: "Contents/Resources/KeyboardShortcuts_KeyboardShortcuts.bundle").path))

        let infoPlist = try readPlist(appPath.appending(path: "Contents/Info.plist"))
        #expect(infoPlist["CFBundleExecutable"] as? String == "ForgeClipApp")
        #expect(infoPlist["CFBundleIconFile"] as? String == "ForgeClip")
        #expect(infoPlist["CFBundleIdentifier"] as? String == "dev.forgeclip.ForgeClip")
        #expect(infoPlist["CFBundleName"] as? String == "ForgeClip")
        #expect(infoPlist["CFBundlePackageType"] as? String == "APPL")
        #expect(infoPlist["LSBackgroundOnly"] as? Bool == true)

        // A failed update must leave the known-good bundle intact.
        let marker = appPath.appending(path: "keep-on-failure")
        try Data().write(to: marker)
        let refused = try run(
            script,
            currentDirectory: packageRoot,
            environment: [
                "OUTPUT_DIR": outputDirectory.path,
                "BIN_PATH": fixtureBinPath.path,
                "SKIP_BUILD": "1",
                "FORGECLIP_PACKAGING_FIXTURE": "0",
                "FORGECLIP_SIGNING_IDENTITY": "-"
            ]
        )
        #expect(refused.exitCode == 2)
        #expect(refused.stderr.contains("Refusing ad hoc signing"))
        #expect(FileManager.default.fileExists(atPath: marker.path))
        let remaining = try FileManager.default.contentsOfDirectory(atPath: outputDirectory.path)
        #expect(!remaining.contains { $0.hasPrefix(".forgeclip-build.") })
    }

    private func writeExecutableFixture(to url: URL) throws {
        let script = Data("#!/usr/bin/env bash\nexit 0\n".utf8)
        FileManager.default.createFile(atPath: url.path, contents: script)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: url.path
        )
    }

    private func run(
        _ script: URL,
        currentDirectory: URL,
        environment: [String: String]
    ) throws -> CommandResult {
        let process = Process()
        process.executableURL = script
        process.currentDirectoryURL = currentDirectory
        process.environment = ProcessInfo.processInfo.environment.merging(environment) { _, new in
            new
        }

        let stdoutURL = FileManager.default.temporaryDirectory
            .appending(path: "ForgeClipPackagingTests-stdout-\(UUID().uuidString).log")
        let stderrURL = FileManager.default.temporaryDirectory
            .appending(path: "ForgeClipPackagingTests-stderr-\(UUID().uuidString).log")
        FileManager.default.createFile(atPath: stdoutURL.path, contents: nil)
        FileManager.default.createFile(atPath: stderrURL.path, contents: nil)
        defer {
            try? FileManager.default.removeItem(at: stdoutURL)
            try? FileManager.default.removeItem(at: stderrURL)
        }
        let stdout = try FileHandle(forWritingTo: stdoutURL)
        let stderr = try FileHandle(forWritingTo: stderrURL)
        process.standardOutput = stdout
        process.standardError = stderr

        try process.run()
        process.waitUntilExit()
        try stdout.close()
        try stderr.close()

        return CommandResult(
            exitCode: process.terminationStatus,
            stdout: (try? String(contentsOf: stdoutURL, encoding: .utf8)) ?? "",
            stderr: (try? String(contentsOf: stderrURL, encoding: .utf8)) ?? ""
        )
    }

    private func readPlist(_ url: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try #require(plist as? [String: Any])
    }
}

private struct CommandResult {
    let exitCode: Int32
    let stdout: String
    let stderr: String
}

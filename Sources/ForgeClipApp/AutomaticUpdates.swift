import AppKit
import CryptoKit
import Security
import os

struct ClipVersion: Comparable, Sendable {
    let text: String
    private let parts: [Int]

    init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).compactMap { Int($0) }
        guard parts.count == 3, parts.allSatisfy({ $0 >= 0 }),
            parts.map(String.init).joined(separator: ".") == text
        else { return nil }
        self.parts = parts
        self.text = text
    }

    static func < (a: Self, b: Self) -> Bool { a.parts.lexicographicallyPrecedes(b.parts) }
    #if arch(arm64)
        static let architecture = "arm64"
    #else
        static let architecture = "x86_64"
    #endif
    var archive: String { "ForgeClip-\(text)-\(Self.architecture).zip" }

    static func fromArchive(_ name: String) -> Self? {
        guard let version = ClipVersion(String(name.dropFirst("ForgeClip-".count).prefix(while: { $0 != "-" }))),
            name == version.archive
        else { return nil }
        return version
    }
}

enum UpdateError: Error { case invalid, network, replacement }

struct ClipRelease: Decodable {
    let tag_name: String
    let draft, prerelease: Bool
    let assets: [Asset]
    struct Asset: Decodable {
        let name: String
        let size: Int
        let digest: String?
    }

    static func newest(_ data: Data, after current: ClipVersion) throws -> (ClipVersion, URL, Asset)? {
        let releases = try JSONDecoder().decode([Self].self, from: data)
        return releases.compactMap { release -> (ClipVersion, URL, Asset)? in
            let tag = release.tag_name
            guard !release.draft, !release.prerelease,
                let version = ClipVersion(tag.hasPrefix("v") ? String(tag.dropFirst()) : tag), version > current,
                let asset = release.assets.first(where: { $0.name == version.archive }),
                (1...67_108_864).contains(asset.size),
                let url = URL(
                    string: "https://github.com/datehoer/ForgeClip/releases/download/\(tag)/\(asset.name)")
            else { return nil }
            return (version, url, asset)
        }.max { $0.0 < $1.0 }
    }
}

struct UpdatePackage: Sendable {
    let installed: URL
    let version: ClipVersion
    let staging: URL
    var candidate: URL { staging.appendingPathComponent("ForgeClip.app") }

    static func validate(_ candidate: URL, against installed: URL, version: ClipVersion) throws {
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures)
        var original: SecStaticCode?
        var proposed: SecStaticCode?
        var requirement: SecRequirement?
        guard SecStaticCodeCreateWithPath(installed as CFURL, [], &original) == errSecSuccess, let original,
            SecStaticCodeCheckValidity(original, flags, nil) == errSecSuccess,
            SecCodeCopyDesignatedRequirement(original, [], &requirement) == errSecSuccess, let requirement,
            SecStaticCodeCreateWithPath(candidate as CFURL, [], &proposed) == errSecSuccess, let proposed,
            SecStaticCodeCheckValidity(proposed, flags, requirement) == errSecSuccess,
            let info = NSDictionary(contentsOf: candidate.appendingPathComponent("Contents/Info.plist")),
            info["CFBundleIdentifier"] as? String == "dev.forgeclip.ForgeClip",
            info["CFBundleExecutable"] as? String == "ForgeClipApp",
            info["CFBundleShortVersionString"] as? String == version.text,
            let current = NSDictionary(contentsOf: installed.appendingPathComponent("Contents/Info.plist")),
            let currentText = current["CFBundleShortVersionString"] as? String,
            let currentVersion = ClipVersion(currentText), currentVersion < version
        else { throw UpdateError.invalid }
    }

    static func prepare(archive: URL, installed: URL, version: ClipVersion) throws -> Self {
        let staging = installed.deletingLastPathComponent().appendingPathComponent(
            ".ForgeClip-\(UUID().uuidString)")
        let package = Self(installed: installed, version: version, staging: staging)
        let fm = FileManager.default
        try fm.createDirectory(
            at: staging, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        do {
            // Extract only the app tree. Keep bsdtar's path traversal protections enabled.
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
            process.arguments = [
                "-xf", archive.path, "-C", staging.path, "--no-same-owner", "--no-same-permissions", "--no-xattrs",
                "ForgeClip.app",
            ]
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0, let files = fm.enumerator(atPath: staging.path) else {
                throw UpdateError.invalid
            }
            for case let entry as String in files {
                let metadata = try fm.attributesOfItem(atPath: staging.appendingPathComponent(entry).path)
                guard let type = metadata[.type] as? FileAttributeType,
                    type == .typeDirectory || type == .typeRegular
                else { throw UpdateError.invalid }
            }
            try validate(package.candidate, against: installed, version: version)
            return package
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }

    func swap() throws {
        guard renameatx_np(AT_FDCWD, installed.path, AT_FDCWD, candidate.path, UInt32(RENAME_SWAP)) == 0
        else { throw UpdateError.replacement }
    }
}

enum AutomaticUpdates {
    static let enabledKey = "updates.enabled"

    static func enabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: enabledKey) as? Bool ?? true
    }

    static let log = Logger(subsystem: "dev.forgeclip.ForgeClip", category: "updates")
    static let inbox = URL.applicationSupportDirectory.appendingPathComponent(
        "ForgeClip/Updates", isDirectory: true)

    static func checkGitHub(current: ClipVersion) async throws {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 120
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let feed = URL(string: "https://api.github.com/repos/datehoer/ForgeClip/releases")!
        let (json, response) = try await session.data(from: feed)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.network }
        guard let (version, url, asset) = try ClipRelease.newest(json, after: current) else {
            log.info("Stable release check complete. No newer package.")
            return
        }
        guard enabled() else { return }
        let (archive, reply) = try await session.download(from: url)
        defer { try? FileManager.default.removeItem(at: archive) }
        guard (reply as? HTTPURLResponse)?.statusCode == 200,
            try archive.resourceValues(forKeys: [.fileSizeKey]).fileSize == asset.size
        else { throw UpdateError.invalid }
        if let digest = asset.digest {
            let hash = SHA256.hash(data: try Data(contentsOf: archive, options: .mappedIfSafe))
            guard "sha256:" + hash.map({ String(format: "%02x", $0) }).joined() == digest else {
                throw UpdateError.invalid
            }
        }
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        let destination = inbox.appendingPathComponent(version.archive)
        try Data(contentsOf: archive, options: .mappedIfSafe).write(to: destination, options: .atomic)
    }

    static func pending(in directory: URL, after current: ClipVersion) throws -> [(ClipVersion, URL)] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: directory.path) else { return [] }
        let files = try fm.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        var candidates: [(ClipVersion, URL)] = []
        for file in files {
            guard let version = ClipVersion.fromArchive(file.lastPathComponent),
                let info = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
                info.isRegularFile == true, info.isSymbolicLink != true
            else { continue }
            if version > current { candidates.append((version, file)) } else { try? fm.removeItem(at: file) }
        }
        return candidates.sorted { $0.0 > $1.0 }
    }

    static func start(model: ForgeClipAppModel) {
        let app = Bundle.main.bundleURL
        guard
            [
                "/Applications/ForgeClip.app",
                URL.homeDirectory.appendingPathComponent("Applications/ForgeClip.app").path,
            ].contains(app.path),
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
            let current = ClipVersion(version)
        else { return }
        Task.detached(priority: .utility) {
            try? await Task.sleep(for: .seconds(5))
            var nextCheck = Date.distantPast
            while !Task.isCancelled {
                guard enabled() else {
                    nextCheck = .distantPast
                    try? await Task.sleep(for: .seconds(60))
                    continue
                }
                if Date() >= nextCheck {
                    do {
                        try await checkGitHub(current: current)
                        nextCheck = Date().addingTimeInterval(21600)
                    } catch {
                        log.error("Release check failed. Will retry in one hour.")
                        nextCheck = Date().addingTimeInterval(3600)
                    }
                }
                for (version, archive) in (try? pending(in: inbox, after: current)) ?? [] {
                    do {
                        guard enabled(), await model.canRestartForUpdate else {
                            log.info("Waiting for ForgeClip to be idle.")
                            break
                        }
                        let package = try UpdatePackage.prepare(archive: archive, installed: app, version: version)
                        if try await apply(package, model: model) { return }
                    } catch UpdateError.invalid {
                        log.error("Rejected invalid or incompatible update.")
                        try? FileManager.default.removeItem(at: archive)
                    } catch {
                        log.error("Could not install update. Keeping current version.")
                    }
                }
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    @MainActor
    static func apply(_ package: UpdatePackage, model: ForgeClipAppModel) async throws -> Bool {
        var preservePrevious = false
        defer { if !preservePrevious { try? FileManager.default.removeItem(at: package.staging) } }
        guard enabled(), model.canRestartForUpdate else { return false }
        try package.swap()
        preservePrevious = true
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.createsNewApplicationInstance = true
        configuration.addsToRecentItems = false
        configuration.environment = ["FORGECLIP_PREVIOUS_PID": String(getpid())]
        do {
            let next = try await NSWorkspace.shared.openApplication(
                at: package.installed, configuration: configuration)
            guard next.processIdentifier != getpid(), !next.isTerminated else { throw UpdateError.replacement }
        } catch {
            try package.swap()
            preservePrevious = false
            throw error
        }
        try? FileManager.default.removeItem(at: package.staging)
        log.info("Installed signed update and launched replacement.")
        NSApp.terminate(nil)
        return true
    }
}

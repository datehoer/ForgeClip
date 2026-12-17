import CryptoKit
import Foundation

public enum ClipSkipReason: Equatable, Sendable {
    case emptyContent
    case tooLong
    case sensitiveContent
}

public enum ClipProcessingResult: Equatable {
    case accepted(ClipItem)
    case skipped(ClipSkipReason)

    public var acceptedItem: ClipItem? {
        guard case let .accepted(item) = self else {
            return nil
        }
        return item
    }
}

public struct ClipProcessor {
    public var maxContentLength: Int
    public var skipSensitiveContent: Bool

    private let sensitiveNeedles = [
        "password",
        "passwd",
        "pwd",
        "secret",
        "token",
        "api_key",
        "apikey",
        "private_key",
        "private key",
        "access_key",
        "refresh_token",
        "bearer",
        "authorization",
        "ssh-rsa",
        "ssh-ed25519"
    ]

    public init(maxContentLength: Int = 20_000, skipSensitiveContent: Bool = true) {
        self.maxContentLength = maxContentLength
        self.skipSensitiveContent = skipSensitiveContent
    }

    public func process(
        content: String,
        sourceAppName: String? = nil,
        sourceBundleID: String? = nil,
        now: Date = Date()
    ) -> ClipProcessingResult {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .skipped(.emptyContent)
        }

        guard content.count <= maxContentLength else {
            return .skipped(.tooLong)
        }

        if skipSensitiveContent && containsSensitiveNeedle(content) {
            return .skipped(.sensitiveContent)
        }

        let contentHash = hash(for: content)
        let item = ClipItem(
            id: "clip_\(contentHash.prefix(12))",
            content: content,
            contentHash: contentHash,
            contentType: detectType(for: content),
            sourceAppName: sourceAppName,
            sourceBundleID: sourceBundleID,
            createdAt: now,
            updatedAt: now,
            lastCopiedAt: now
        )
        return .accepted(item)
    }

    public func hash(for content: String) -> String {
        let digest = SHA256.hash(data: Data(content.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public func hash(for data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public func detectType(for content: String) -> ClipContentType {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowered = trimmed.lowercased()

        if isHTTPURL(trimmed) {
            return .url
        }

        if isJSON(trimmed) {
            return .json
        }

        if looksLikeShell(lowered) {
            return .shell
        }

        if looksLikeLog(lowered) {
            return .log
        }

        if looksLikeCode(trimmed, lowered: lowered) {
            return .code
        }

        if lowered.contains("prompt:") || lowered.contains("system prompt") {
            return .prompt
        }

        return .text
    }

    private func containsSensitiveNeedle(_ content: String) -> Bool {
        let lowered = content.lowercased()
        return sensitiveNeedles.contains { lowered.contains($0) }
    }

    private func isHTTPURL(_ value: String) -> Bool {
        guard let url = URL(string: value),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil
        else {
            return false
        }
        return true
    }

    private func isJSON(_ value: String) -> Bool {
        guard value.hasPrefix("{") || value.hasPrefix("["),
              let data = value.data(using: .utf8)
        else {
            return false
        }
        return (try? JSONSerialization.jsonObject(with: data)) != nil
    }

    private func looksLikeShell(_ lowered: String) -> Bool {
        let prefixes = [
            "git ",
            "docker ",
            "kubectl ",
            "npm ",
            "pnpm ",
            "yarn ",
            "swift ",
            "xcodebuild "
        ]
        return prefixes.contains { lowered.hasPrefix($0) }
    }

    private func looksLikeLog(_ lowered: String) -> Bool {
        let needles = ["error", "exception", "traceback", "stack trace", "failed"]
        return needles.contains { lowered.contains($0) }
    }

    private func looksLikeCode(_ value: String, lowered: String) -> Bool {
        let needles = ["func ", "import ", "class ", "const ", "def ", "var ", "=>"]
        return needles.contains { lowered.contains($0) } || value.contains("{") && value.contains("}")
    }
}

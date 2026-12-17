import Foundation

public enum ClipContentType: String, Codable, CaseIterable, Equatable, Sendable {
    case text
    case code
    case json
    case url
    case shell
    case log
    case prompt
    case image
}

public struct ClipItem: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var content: String
    public var contentHash: String
    public var contentType: ClipContentType
    public var sourceAppName: String?
    public var sourceBundleID: String?
    public var createdAt: Date
    public var updatedAt: Date
    public var lastCopiedAt: Date
    public var lastPastedAt: Date?
    public var copyCount: Int
    public var pasteCount: Int
    public var isPinned: Bool
    public var isFavorite: Bool
    public var tags: [String]
    public var aiSummary: String?
    public var metadataJSON: String?

    public init(
        id: String,
        content: String,
        contentHash: String,
        contentType: ClipContentType,
        sourceAppName: String? = nil,
        sourceBundleID: String? = nil,
        createdAt: Date,
        updatedAt: Date,
        lastCopiedAt: Date,
        lastPastedAt: Date? = nil,
        copyCount: Int = 1,
        pasteCount: Int = 0,
        isPinned: Bool = false,
        isFavorite: Bool = false,
        tags: [String] = [],
        aiSummary: String? = nil,
        metadataJSON: String? = nil
    ) {
        self.id = id
        self.content = content
        self.contentHash = contentHash
        self.contentType = contentType
        self.sourceAppName = sourceAppName
        self.sourceBundleID = sourceBundleID
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.lastCopiedAt = lastCopiedAt
        self.lastPastedAt = lastPastedAt
        self.copyCount = copyCount
        self.pasteCount = pasteCount
        self.isPinned = isPinned
        self.isFavorite = isFavorite
        self.tags = tags
        self.aiSummary = aiSummary
        self.metadataJSON = metadataJSON
    }

    enum CodingKeys: String, CodingKey {
        case id
        case content
        case contentHash = "content_hash"
        case contentType = "content_type"
        case sourceAppName = "source_app"
        case sourceBundleID = "source_bundle_id"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case lastCopiedAt = "last_copied_at"
        case lastPastedAt = "last_pasted_at"
        case copyCount = "copy_count"
        case pasteCount = "paste_count"
        case isPinned = "is_pinned"
        case isFavorite = "is_favorite"
        case tags
        case aiSummary = "ai_summary"
        case metadataJSON = "metadata_json"
    }
}

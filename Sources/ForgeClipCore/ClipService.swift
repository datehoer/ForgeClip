import Foundation

public enum ClipServiceError: Error, Equatable {
    case imageStoreUnavailable
}

public final class ClipService {
    private let store: ClipStore
    private let processor: ClipProcessor
    private let imageStore: ClipImageStoring?
    private let maxHistoryCount: Int
    private let maxImageByteCount: Int
    private let settingsProvider: (() -> ForgeClipSettings)?

    public init(
        store: ClipStore,
        processor: ClipProcessor,
        imageStore: ClipImageStoring? = nil,
        maxHistoryCount: Int = ForgeClipSettings.defaultMaxHistoryCount,
        maxImageByteCount: Int = 20_000_000,
        settingsProvider: (() -> ForgeClipSettings)? = nil
    ) {
        self.store = store
        self.processor = processor
        self.imageStore = imageStore
        self.maxHistoryCount = max(0, maxHistoryCount)
        self.maxImageByteCount = max(0, maxImageByteCount)
        self.settingsProvider = settingsProvider
    }

    @discardableResult
    public func record(
        content: String,
        sourceAppName: String? = nil,
        sourceBundleID: String? = nil,
        now: Date = Date()
    ) throws -> ClipProcessingResult {
        let settings = settingsProvider?()
        let currentProcessor = settings.map {
            ClipProcessor(maxContentLength: $0.maxContentLength, skipSensitiveContent: $0.shouldSkipSensitiveContent)
        } ?? processor
        let result = currentProcessor.process(
            content: content,
            sourceAppName: sourceAppName,
            sourceBundleID: sourceBundleID,
            now: now
        )

        guard case let .accepted(newItem) = result else {
            return result
        }

        if var existing = try store.item(contentHash: newItem.contentHash) {
            existing.updatedAt = now
            existing.lastCopiedAt = now
            existing.copyCount += 1
            existing.sourceAppName = sourceAppName ?? existing.sourceAppName
            existing.sourceBundleID = sourceBundleID ?? existing.sourceBundleID
            try store.save(existing)
            try cleanup(maxHistoryCount: settings?.maxHistoryCount ?? maxHistoryCount)
            return .accepted(existing)
        }

        try store.save(newItem)
        try cleanup(maxHistoryCount: settings?.maxHistoryCount ?? maxHistoryCount)
        return .accepted(newItem)
    }

    @discardableResult
    public func record(
        image: ClipboardImageContent,
        sourceAppName: String? = nil,
        sourceBundleID: String? = nil,
        now: Date = Date()
    ) throws -> ClipProcessingResult {
        guard !image.data.isEmpty else {
            return .skipped(.emptyContent)
        }

        guard image.data.count <= maxImageByteCount else {
            return .skipped(.tooLong)
        }

        let contentHash = processor.hash(for: image.data)
        if var existing = try store.item(contentHash: contentHash) {
            existing.updatedAt = now
            existing.lastCopiedAt = now
            existing.copyCount += 1
            existing.sourceAppName = sourceAppName ?? existing.sourceAppName
            existing.sourceBundleID = sourceBundleID ?? existing.sourceBundleID
            try store.save(existing)
            try cleanup(maxHistoryCount: settingsProvider?().maxHistoryCount ?? maxHistoryCount)
            return .accepted(existing)
        }

        guard let imageStore else {
            throw ClipServiceError.imageStoreUnavailable
        }

        let storedImage = try imageStore.saveImage(
            data: image.data,
            contentHash: contentHash,
            fileExtension: image.fileExtension
        )
        let metadata = ImageClipMetadata(
            relativePath: storedImage.relativePath,
            pasteboardType: image.pasteboardType,
            fileExtension: image.fileExtension,
            byteCount: storedImage.byteCount,
            width: image.width,
            height: image.height
        )

        let item = ClipItem(
            id: "clip_\(contentHash.prefix(12))",
            content: imageSummary(for: image, byteCount: storedImage.byteCount),
            contentHash: contentHash,
            contentType: .image,
            sourceAppName: sourceAppName,
            sourceBundleID: sourceBundleID,
            createdAt: now,
            updatedAt: now,
            lastCopiedAt: now,
            metadataJSON: try metadata.encodedJSONString()
        )

        try store.save(item)
        try cleanup(maxHistoryCount: settingsProvider?().maxHistoryCount ?? maxHistoryCount)
        return .accepted(item)
    }

    public func latestCopies(limit: Int) throws -> [ClipItem] {
        try store.latestCopies(limit: limit)
    }

    public func recent(limit: Int) throws -> [ClipItem] {
        try recent(limit: limit, offset: 0)
    }

    public func recent(limit: Int, offset: Int) throws -> [ClipItem] {
        try store.recentItems(limit: limit, offset: offset)
    }

    public func counts(query: String) throws -> ClipCounts {
        try store.counts(query: query)
    }

    public func count() throws -> Int {
        try store.itemCount()
    }

    public func count(query: String) throws -> Int {
        try store.searchItemCount(query: query)
    }

    public func get(id: String) throws -> ClipItem? {
        try store.item(id: id)
    }

    @discardableResult
    public func delete(id: String) throws -> Bool {
        let item = try store.item(id: id)
        let deleted = try store.delete(id: id)
        if deleted, let item {
            try deleteImageAssetIfNeeded(for: item)
        }
        return deleted
    }

    @discardableResult
    public func clear(
        olderThan cutoff: Date? = nil,
        includePinned: Bool = false
    ) throws -> Int {
        let candidates = try store.allItems().filter { item in
            if !includePinned && item.isPinned {
                return false
            }

            if let cutoff {
                return item.lastCopiedAt < cutoff
            }

            return true
        }

        return try delete(candidates)
    }

    public func search(query: String, limit: Int) throws -> [ClipItem] {
        try search(query: query, limit: limit, offset: 0)
    }

    public func search(query: String, limit: Int, offset: Int) throws -> [ClipItem] {
        try store.searchItems(query: query, limit: limit, offset: offset)
    }

    @discardableResult
    public func setPinned(id: String, isPinned: Bool) throws -> ClipItem? {
        guard var item = try store.item(id: id) else {
            return nil
        }

        item.isPinned = isPinned
        item.updatedAt = Date()
        try store.save(item)
        return item
    }

    @discardableResult
    public func recordPaste(id: String, now: Date = Date()) throws -> ClipItem? {
        guard var item = try store.item(id: id) else {
            return nil
        }

        item.pasteCount += 1
        item.lastPastedAt = now
        item.updatedAt = now
        try store.save(item)
        return item
    }

    @discardableResult
    public func cleanup(maxHistoryCount: Int? = nil) throws -> Int {
        let limit = max(0, maxHistoryCount ?? settingsProvider?().maxHistoryCount ?? self.maxHistoryCount)
        let overflowCount = max(0, try store.unpinnedItemCount() - limit)
        guard overflowCount > 0 else { return 0 }
        return try delete(store.oldestUnpinnedItems(limit: overflowCount))
    }

    private func delete(_ items: [ClipItem]) throws -> Int {
        var deletedCount = 0
        for item in items {
            if try delete(id: item.id) {
                deletedCount += 1
            }
        }
        return deletedCount
    }

    private func imageSummary(for image: ClipboardImageContent, byteCount: Int) -> String {
        var parts = ["Image", image.fileExtension.uppercased()]
        if let width = image.width, let height = image.height {
            parts.append("\(width)x\(height)")
        }
        parts.append("\(byteCount) bytes")
        return parts.joined(separator: " - ")
    }

    private func deleteImageAssetIfNeeded(for item: ClipItem) throws {
        guard item.contentType == .image,
              let metadataJSON = item.metadataJSON,
              let imageStore
        else {
            return
        }

        let metadata = try ImageClipMetadata(jsonString: metadataJSON)
        try imageStore.deleteImage(relativePath: metadata.relativePath)
    }

}

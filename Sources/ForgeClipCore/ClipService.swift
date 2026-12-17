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

        let item = try store.recordCopy(
            hash: newItem.contentHash, source: SourceApplication(name: sourceAppName, bundleID: sourceBundleID),
            at: now, limit: settings?.maxHistoryCount ?? maxHistoryCount
        ) { newItem }
        sweepImages()
        return .accepted(item)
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

        defer { sweepImages() }
        let contentHash = processor.hash(for: image.data)
        let item = try store.recordCopy(
            hash: contentHash, source: SourceApplication(name: sourceAppName, bundleID: sourceBundleID),
            at: now, limit: settingsProvider?().maxHistoryCount ?? maxHistoryCount
        ) {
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

            return ClipItem(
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
        }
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
        try remove(.id(id)) > 0
    }

    @discardableResult
    public func clear(
        olderThan cutoff: Date? = nil,
        includePinned: Bool = false
    ) throws -> Int {
        try remove(.clear(olderThan: cutoff, includePinned: includePinned))
    }

    public func search(query: String, limit: Int) throws -> [ClipItem] {
        try search(query: query, limit: limit, offset: 0)
    }

    public func search(query: String, limit: Int, offset: Int) throws -> [ClipItem] {
        try store.searchItems(query: query, limit: limit, offset: offset)
    }

    @discardableResult
    public func setPinned(id: String, isPinned: Bool) throws -> ClipItem? {
        try store.setPinned(id: id, isPinned: isPinned, at: Date())
    }

    @discardableResult
    public func recordPaste(id: String, now: Date = Date()) throws -> ClipItem? {
        try store.recordPaste(id: id, at: now)
    }

    @discardableResult
    public func cleanup(maxHistoryCount: Int? = nil) throws -> Int {
        let limit = max(0, maxHistoryCount ?? settingsProvider?().maxHistoryCount ?? self.maxHistoryCount)
        return try remove(.overflow(limit: limit))
    }

    private func remove(_ selection: ClipRemoval) throws -> Int {
        let count = try store.remove(selection)
        sweepImages()
        return count
    }

    // Rows have committed. A file error must never cause a copy to be counted twice.
    // The durable queue retries on the next mutation or storage open.
    private func sweepImages() {
        if let imageStore { try? store.flushDeletedImages(using: imageStore) }
    }

    private func imageSummary(for image: ClipboardImageContent, byteCount: Int) -> String {
        var parts = ["Image", image.fileExtension.uppercased()]
        if let width = image.width, let height = image.height {
            parts.append("\(width)x\(height)")
        }
        parts.append("\(byteCount) bytes")
        return parts.joined(separator: " - ")
    }
}

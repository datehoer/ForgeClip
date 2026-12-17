import Foundation

public enum PasteMode: Equatable {
    case normal
    case plainText
}

public enum PasteResult: Equatable {
    case missingClip(id: String)
    case pasted(ClipItem)
}

public enum PasteServiceError: Error, Equatable {
    case pasteboardWriteFailed
    case pasteTriggerUnavailable
    case imageDataUnavailable
}

public protocol PasteboardWriting: AnyObject {
    var writtenRevision: Int? { get }
    func writeString(_ content: String, mode: PasteMode) throws
    func writeImage(_ data: Data, pasteboardType: String) throws
}

public extension PasteboardWriting {
    var writtenRevision: Int? { nil }

    func writeImage(_ data: Data, pasteboardType: String) throws {
        throw PasteServiceError.pasteboardWriteFailed
    }
}

public protocol PasteTriggering: AnyObject {
    func triggerPaste() throws
}

public final class PasteService {
    private let clipService: ClipService
    private let pasteboardWriter: PasteboardWriting
    private let pasteTrigger: PasteTriggering
    private let acknowledgeWrite: (Int) -> Void
    private let imageStore: ClipImageStoring?

    public init(
        clipService: ClipService,
        pasteboardWriter: PasteboardWriting,
        pasteTrigger: PasteTriggering,
        imageStore: ClipImageStoring? = nil,
        acknowledgeWrite: @escaping (Int) -> Void = { _ in }
    ) {
        self.clipService = clipService
        self.pasteboardWriter = pasteboardWriter
        self.pasteTrigger = pasteTrigger
        self.imageStore = imageStore
        self.acknowledgeWrite = acknowledgeWrite
    }

    @discardableResult
    public func paste(
        id: String,
        mode: PasteMode = .normal,
        shouldTriggerPaste: Bool = true,
        now: Date = Date()
    ) throws -> PasteResult {
        guard let item = try clipService.get(id: id) else {
            return .missingClip(id: id)
        }

        if item.contentType == .image {
            try writeImage(item)
        } else {
            try pasteboardWriter.writeString(item.content, mode: mode)
        }
        if let revision = pasteboardWriter.writtenRevision { acknowledgeWrite(revision) }
        guard let updated = try clipService.recordPaste(id: id, now: now) else {
            return .missingClip(id: id)
        }

        if shouldTriggerPaste {
            try pasteTrigger.triggerPaste()
        }

        return .pasted(updated)
    }

    private func writeImage(_ item: ClipItem) throws {
        guard let metadataJSON = item.metadataJSON,
              let imageStore
        else {
            throw PasteServiceError.imageDataUnavailable
        }

        let metadata = try ImageClipMetadata(jsonString: metadataJSON)
        guard let data = try imageStore.imageData(relativePath: metadata.relativePath) else {
            throw PasteServiceError.imageDataUnavailable
        }

        try pasteboardWriter.writeImage(data, pasteboardType: metadata.pasteboardType)
    }
}

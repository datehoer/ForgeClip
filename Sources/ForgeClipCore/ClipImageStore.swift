import Foundation

public struct StoredImageAsset: Equatable {
    public var relativePath: String
    public var byteCount: Int

    public init(relativePath: String, byteCount: Int) {
        self.relativePath = relativePath
        self.byteCount = byteCount
    }
}

public protocol ClipImageStoring {
    func saveImage(data: Data, contentHash: String, fileExtension: String) throws -> StoredImageAsset
    func imageData(relativePath: String) throws -> Data?
    func deleteImage(relativePath: String) throws
    func absoluteURL(for relativePath: String) -> URL
}

public enum ClipImageStoreError: Error, Equatable {
    case emptyImageData
    case invalidRelativePath(String)
}

public final class FileClipImageStore: ClipImageStoring {
    public static let imageDirectoryName = "Images"

    private let rootDirectory: URL
    private let fileManager: FileManager

    public init(
        rootDirectory: URL,
        fileManager: FileManager = .default
    ) throws {
        self.rootDirectory = rootDirectory
        self.fileManager = fileManager
        try fileManager.createDirectory(at: imageDirectory, withIntermediateDirectories: true)
    }

    public func saveImage(
        data: Data,
        contentHash: String,
        fileExtension: String
    ) throws -> StoredImageAsset {
        guard !data.isEmpty else {
            throw ClipImageStoreError.emptyImageData
        }

        let sanitizedExtension = sanitizeExtension(fileExtension)
        let fileName = "\(contentHash).\(sanitizedExtension)"
        let relativePath = "\(Self.imageDirectoryName)/\(fileName)"
        try validate(relativePath: relativePath)
        let url = absoluteURL(for: relativePath)

        if !fileManager.fileExists(atPath: url.path) {
            try data.write(to: url, options: [.atomic])
        }

        return StoredImageAsset(relativePath: relativePath, byteCount: data.count)
    }

    public func imageData(relativePath: String) throws -> Data? {
        try validate(relativePath: relativePath)
        let url = absoluteURL(for: relativePath)
        guard fileManager.fileExists(atPath: url.path) else {
            return nil
        }
        return try Data(contentsOf: url)
    }

    public func deleteImage(relativePath: String) throws {
        try validate(relativePath: relativePath)
        let url = absoluteURL(for: relativePath)
        do {
            let attributes = try fileManager.attributesOfItem(atPath: url.path)
            guard attributes[.type] as? FileAttributeType == .typeRegular else {
                throw ClipImageStoreError.invalidRelativePath(relativePath)
            }
            try fileManager.removeItem(at: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            // An earlier sweep can already have removed the asset before its transaction committed.
            return
        }
    }

    public func absoluteURL(for relativePath: String) -> URL {
        relativePath
            .split(separator: "/")
            .reduce(rootDirectory) { partial, component in
                partial.appendingPathComponent(String(component))
            }
    }

    private var imageDirectory: URL {
        rootDirectory.appendingPathComponent(Self.imageDirectoryName, isDirectory: true)
    }

    private func validate(relativePath: String) throws {
        let parts = relativePath.components(separatedBy: "/")
        let url = absoluteURL(for: relativePath)
        guard parts.count == 2, parts[0] == Self.imageDirectoryName,
              !parts[1].isEmpty, parts[1] != ".", parts[1] != "..",
              !url.pathExtension.isEmpty,
              (try? rootDirectory.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true,
              (try? imageDirectory.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true,
              (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true,
              (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true
        else {
            throw ClipImageStoreError.invalidRelativePath(relativePath)
        }
    }

    private func sanitizeExtension(_ fileExtension: String) -> String {
        let allowed = fileExtension
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
        return allowed.isEmpty ? "img" : String(allowed)
    }
}

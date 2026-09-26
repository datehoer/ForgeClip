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
        guard fileManager.fileExists(atPath: url.path) else {
            return
        }
        try fileManager.removeItem(at: url)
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
        guard !relativePath.isEmpty,
              !relativePath.hasPrefix("/"),
              !relativePath.split(separator: "/").contains("..")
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

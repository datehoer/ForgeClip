import Foundation

public struct ClipboardImageContent: Equatable, Sendable {
    public var data: Data
    public var pasteboardType: String
    public var fileExtension: String
    public var width: Int?
    public var height: Int?

    public init(
        data: Data,
        pasteboardType: String,
        fileExtension: String,
        width: Int? = nil,
        height: Int? = nil
    ) {
        self.data = data
        self.pasteboardType = pasteboardType
        self.fileExtension = fileExtension
        self.width = width
        self.height = height
    }
}

public struct ImageClipMetadata: Codable, Equatable {
    public var relativePath: String
    public var pasteboardType: String
    public var fileExtension: String
    public var byteCount: Int
    public var width: Int?
    public var height: Int?

    public init(
        relativePath: String,
        pasteboardType: String,
        fileExtension: String,
        byteCount: Int,
        width: Int? = nil,
        height: Int? = nil
    ) {
        self.relativePath = relativePath
        self.pasteboardType = pasteboardType
        self.fileExtension = fileExtension
        self.byteCount = byteCount
        self.width = width
        self.height = height
    }

    public init(jsonString: String) throws {
        let data = Data(jsonString.utf8)
        self = try JSONDecoder().decode(Self.self, from: data)
    }

    public func encodedJSONString() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        return String(decoding: data, as: UTF8.self)
    }

    public var dimensionsLabel: String? {
        guard let width, let height else {
            return nil
        }
        return "\(width)x\(height)"
    }
}

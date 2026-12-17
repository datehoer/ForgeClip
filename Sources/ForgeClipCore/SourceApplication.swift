import Foundation

public struct SourceApplication: Equatable, Sendable {
    public var name: String?
    public var bundleID: String?

    public init(name: String? = nil, bundleID: String? = nil) {
        self.name = name
        self.bundleID = bundleID
    }
}

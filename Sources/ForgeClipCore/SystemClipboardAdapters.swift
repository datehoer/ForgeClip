#if canImport(AppKit)
import AppKit
import Foundation

public final class SystemPasteboardReader: PasteboardReading {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public var changeCount: Int {
        pasteboard.changeCount
    }

    public func stringContent() -> String? {
        pasteboard.string(forType: .string)
    }

    public func imageContent() -> ClipboardImageContent? {
        let candidates: [(NSPasteboard.PasteboardType, String)] = [
            (NSPasteboard.PasteboardType("public.png"), "png"),
            (NSPasteboard.PasteboardType("public.tiff"), "tiff")
        ]

        for (type, fileExtension) in candidates {
            guard let data = pasteboard.data(forType: type), !data.isEmpty else {
                continue
            }

            let dimensions = imageDimensions(for: data)
            return ClipboardImageContent(
                data: data,
                pasteboardType: type.rawValue,
                fileExtension: fileExtension,
                width: dimensions.width,
                height: dimensions.height
            )
        }

        guard let image = NSImage(pasteboard: pasteboard),
              let data = image.tiffRepresentation,
              !data.isEmpty
        else {
            return nil
        }

        let dimensions = imageDimensions(for: data)
        return ClipboardImageContent(
            data: data,
            pasteboardType: NSPasteboard.PasteboardType("public.tiff").rawValue,
            fileExtension: "tiff",
            width: dimensions.width,
            height: dimensions.height
        )
    }

    private func imageDimensions(for data: Data) -> (width: Int?, height: Int?) {
        guard let image = NSImage(data: data) else {
            return (nil, nil)
        }

        if let representation = image.representations.first,
           representation.pixelsWide > 0,
           representation.pixelsHigh > 0 {
            return (representation.pixelsWide, representation.pixelsHigh)
        }

        return (Int(image.size.width), Int(image.size.height))
    }
}

public struct WorkspaceSourceApplicationProvider: SourceApplicationProviding {
    public init() {}

    public func currentSourceApplication() -> SourceApplication? {
        guard let application = NSWorkspace.shared.frontmostApplication else {
            return nil
        }

        return SourceApplication(
            name: application.localizedName,
            bundleID: application.bundleIdentifier
        )
    }
}
#endif

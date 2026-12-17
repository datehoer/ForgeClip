#if canImport(AppKit)
import AppKit
import CoreGraphics
import Foundation

public final class SystemPasteboardWriter: PasteboardWriting {
    public private(set) var writtenRevision: Int?
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public func writeString(_ content: String, mode: PasteMode) throws {
        let revision = pasteboard.clearContents()
        guard pasteboard.setString(content, forType: .string) else {
            throw PasteServiceError.pasteboardWriteFailed
        }
        writtenRevision = revision
    }

    public func writeImage(_ data: Data, pasteboardType: String) throws {
        let revision = pasteboard.clearContents()
        let type = NSPasteboard.PasteboardType(pasteboardType)
        guard pasteboard.setData(data, forType: type) else {
            throw PasteServiceError.pasteboardWriteFailed
        }
        writtenRevision = revision
    }
}

public final class SystemPasteTrigger: PasteTriggering {
    private let virtualKeyV: CGKeyCode = 0x09

    public init() {}

    public func triggerPaste() throws {
        guard let keyDown = CGEvent(
            keyboardEventSource: nil,
            virtualKey: virtualKeyV,
            keyDown: true
        ),
        let keyUp = CGEvent(
            keyboardEventSource: nil,
            virtualKey: virtualKeyV,
            keyDown: false
        ) else {
            throw PasteServiceError.pasteTriggerUnavailable
        }

        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }
}
#endif

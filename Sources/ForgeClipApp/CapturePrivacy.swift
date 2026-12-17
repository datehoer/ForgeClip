import AppKit
import ForgeClipCore

/// The hit list is for selecting windows. Privacy also covers floating windows,
/// partially covered windows and windows that cannot be selected.
struct CapturePrivacy {
    struct Window {
        let bounds: CGRect
        let id: CGWindowID
        let owner: SourceApplication?
    }

    let windows: [Window]

    // Rectangles cannot prove that a window behind another one is completely hidden.
    // Keep the explicit output but decline to archive ambiguous overlaps.
    func sources(in rect: CGRect) -> [SourceApplication]? {
        var sources: [SourceApplication] = []
        for window in windows where !window.bounds.intersection(rect).isEmpty {
            guard let owner = window.owner, owner.bundleID?.isEmpty == false else { return nil }
            if !sources.contains(owner) { sources.append(owner) }
        }
        return sources.isEmpty ? nil : sources
    }

    func owner(of id: CGWindowID?) -> SourceApplication? {
        guard let id else { return nil }
        return windows.first { $0.id == id }?.owner
    }
}

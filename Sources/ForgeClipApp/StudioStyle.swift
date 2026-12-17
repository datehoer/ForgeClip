import AppKit
import SwiftUI

// Shared by the 2.0 history, settings and capture surfaces. The menu uses the same base colors.
typealias Studio = MenuPalette

extension MenuPalette {
    static let surface = ForgeClipStyle.adaptiveColor(light: 0xFFFFFF, dark: 0x14171F)
    static let canvas = ForgeClipStyle.adaptiveColor(light: 0xEFF1F6, dark: 0x0B0C10)
    static let elevated = ForgeClipStyle.adaptiveColor(light: 0xEFF1F6, dark: 0x1A1E29)
    static let selection = ForgeClipStyle.adaptiveColor(light: 0xEEF0FF, dark: 0x1E2340)
    static let muted = ForgeClipStyle.adaptiveColor(light: 0x6E7891, dark: 0x6E7891)
    static let danger = ForgeClipStyle.adaptiveColor(light: 0xE11D48, dark: 0xFB7185)
    static let amber = ForgeClipStyle.adaptiveColor(light: 0xD97706, dark: 0xFBBF24)
    static let blue = ForgeClipStyle.adaptiveColor(light: 0x2563EB, dark: 0x60A5FA)
    static let pink = ForgeClipStyle.adaptiveColor(light: 0xDB2777, dark: 0xF472B6)
    static let violet = ForgeClipStyle.adaptiveColor(light: 0x9333EA, dark: 0xC084FC)
}

@MainActor
enum StudioArt {
    private static var cache: [String: NSImage] = [:]
    static func image(_ name: String) -> NSImage? {
        if let icon = cache[name] { return icon }
        let shared: [String: MenuGlyph] = [
            "running": .activeDark, "runningLight": .activeLight,
            "gear": .settings, "code": .code, "shell": .shell, "image": .image,
        ]
        if let glyph = shared[name] { return glyph.icon }
        guard let url = Bundle.module.url(forResource: name, withExtension: "svg", subdirectory: "StudioAssets"),
            let icon = NSImage(contentsOf: url)
        else { return nil }
        cache[name] = icon
        return icon
    }
}

struct StudioIcon: View {
    var name: String
    @Environment(\.colorScheme) private var scheme
    init(_ name: String) { self.name = name }
    var body: some View {
        let paired = ["search", "camera", "gear", "image", "pinSmall", "pinned", "trash", "running"].contains(name)
        if let icon = StudioArt.image(name + (paired && scheme == .light ? "Light" : "")) {
            Image(nsImage: icon).renderingMode(.original).fixedSize().accessibilityHidden(true)
        }
    }
}

extension View {
    func studioBox(_ fill: Color = Studio.control, stroke: Color = Studio.border, radius: CGFloat = 6) -> some View
    {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        return background(fill, in: shape).overlay(shape.strokeBorder(stroke, lineWidth: 1).allowsHitTesting(false))
    }
}
struct StudioButton: ButtonStyle {
    var primary = false
    var height: CGFloat = 30
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 12).frame(height: height)
            .foregroundStyle(primary ? .white : Studio.primary)
            .studioBox(primary ? Studio.accent : Studio.control, stroke: primary ? .clear : Studio.border)
            .opacity(enabled ? (configuration.isPressed ? 0.65 : 1) : 0.5)
    }
}
struct StudioSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack {
                configuration.label
                Spacer()
                StudioIcon(configuration.isOn ? "switchOn" : "switchOff")
            }
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityValue(configuration.isOn ? "开启" : "关闭")
    }
}

struct StudioSegments<Value: Hashable>: View {
    let values: [Value]
    @Binding var selected: Value
    var disabled: Value? = nil
    var height: CGFloat = 34
    let title: (Value) -> String
    var body: some View {
        HStack(spacing: 0) {
            ForEach(values, id: \.self) { choice in
                Button {
                    selected = choice
                } label: {
                    Text(title(choice)).font(.system(size: height < 30 ? 11 : 12, weight: .medium))
                        .foregroundStyle(selected == choice ? .white : Studio.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                        .background(
                            selected == choice ? Studio.accent : .clear,
                            in: RoundedRectangle(cornerRadius: height < 30 ? 4 : 6))
                }.buttonStyle(.plain).disabled(disabled == choice).opacity(disabled == choice ? 0.4 : 1)
                    .accessibilityAddTraits(selected == choice ? .isSelected : [])
            }
        }.padding(3).frame(height: height).studioBox(Studio.control, radius: 8)
    }
}

// The controls act on their own hosting window even when the app remains inactive.
struct StudioLights: NSViewRepresentable {
    var settings = false
    func makeNSView(context: Context) -> NSView {
        let view = NSImageView()
        view.image = StudioArt.image(settings ? "settingsTraffic" : "traffic")
        view.imageScaling = .scaleNone
        for i in 0..<3 {
            let button = NSButton(title: "", target: context.coordinator, action: #selector(Actions.click(_:)))
            button.frame = NSRect(x: (settings ? 4 : 0) + 16 * i, y: settings ? 12 : 0, width: 10, height: 10)
            button.tag = i
            button.isBordered = false
            button.refusesFirstResponder = true
            button.setAccessibilityLabel(["关闭", "最小化", "缩放"][i])
            view.addSubview(button)
        }
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
    func makeCoordinator() -> Actions { Actions() }
    @MainActor final class Actions: NSObject {
        @objc func click(_ button: NSButton) {
            guard let window = button.window else { return }
            switch button.tag {
            case 0: window.performClose(nil)
            case 1: window.miniaturize(nil)
            default: window.zoom(nil)
            }
        }
    }
}

@MainActor func installStudioChrome(_ window: NSWindow, size: CGSize) {
    window.titlebarAppearsTransparent = true
    window.initialFirstResponder = window.contentView
    window.titleVisibility = .hidden
    window.isMovableByWindowBackground = true
    window.isRestorable = false
    window.contentMinSize = size
    window.setContentSize(size)
    for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
        window.standardWindowButton(kind)?.isHidden = true
    }
}

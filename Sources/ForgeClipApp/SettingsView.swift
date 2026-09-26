import ForgeClipAppSupport
@preconcurrency import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: SettingsEditorModel
    @State private var selectedTab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            ScrollView {
                Group {
                    switch selectedTab {
                    case .general:
                        GeneralSettingsPane(model: model)
                    case .privacy:
                        PrivacySettingsPane(model: model)
                    }
                }
                .padding(.horizontal, 54)
                .padding(.vertical, 34)
                .frame(maxWidth: .infinity)
            }

            SettingsActionBar(model: model)
        }
        .frame(width: 640, height: 520)
        .background(.regularMaterial)
    }

    private var header: some View {
        HStack {
            Spacer()

            Picker("Settings Section", selection: $selectedTab) {
                ForEach(SettingsTab.allCases) { tab in
                    Label(tab.title, systemImage: tab.systemImage)
                        .tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 320)

            Spacer()
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 20)
        .background(ForgeClipStyle.surface.opacity(0.58))
    }
}

private enum SettingsTab: CaseIterable, Identifiable {
    case general
    case privacy

    var id: Self { self }

    var title: String {
        switch self {
        case .general:
            return "General"
        case .privacy:
            return "Privacy"
        }
    }

    var systemImage: String {
        switch self {
        case .general:
            return "gearshape"
        case .privacy:
            return "lock.shield"
        }
    }
}

private struct GeneralSettingsPane: View {
    @ObservedObject var model: SettingsEditorModel

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            SettingsSection(title: "Behavior") {
                SettingsInputRow(
                    title: "Maximum history size",
                    subtitle: "Number of items to keep before deleting oldest.",
                    value: $model.maxHistoryCountText,
                    suffix: "clips"
                )

                SettingsInputRow(
                    title: "Maximum content length",
                    subtitle: "Skip copied text longer than this character count.",
                    value: $model.maxContentLengthText,
                    suffix: "chars"
                )

                SettingsShortcutRow()

                SettingsToggleRow(
                    title: "Auto-paste",
                    subtitle: "Automatically paste content to the active app upon selection.",
                    value: $model.pasteAfterSelection
                )

                SettingsToggleRow(
                    title: "Show Source App",
                    subtitle: "Display the application where each clip was copied from.",
                    value: $model.showSourceApp
                )
            }
        }
    }
}

private struct PrivacySettingsPane: View {
    @ObservedObject var model: SettingsEditorModel

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            SettingsSection(title: "Sensitive Content") {
                SettingsToggleRow(
                    title: "Enable detection",
                    subtitle: "Detect token, password, and private-key-like copied text.",
                    value: $model.enableSensitiveDetection
                )

                SettingsToggleRow(
                    title: "Record sensitive matches",
                    subtitle: "Allow detected sensitive matches to enter local history.",
                    value: $model.recordSensitiveContent
                )
            }

            SettingsSection(title: "Excluded Apps") {
                VStack(alignment: .leading, spacing: 12) {
                    if model.excludedBundleIDs.isEmpty {
                        Text("No excluded bundle IDs")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 80, alignment: .center)
                            .background(ForgeClipStyle.surfaceHigh.opacity(0.58), in: RoundedRectangle(cornerRadius: 10))
                    } else {
                        VStack(spacing: 6) {
                            ForEach(model.excludedBundleIDs, id: \.self) { bundleID in
                                HStack(spacing: 10) {
                                    Image(systemName: "app.dashed")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(.secondary)

                                    Text(bundleID)
                                        .font(.system(size: 12, design: .monospaced))
                                        .lineLimit(1)
                                        .truncationMode(.middle)

                                    Spacer()

                                    ForgeIconButton(title: "Remove", systemImage: "trash", tint: ForgeClipStyle.danger) {
                                        model.removeExcludedBundleID(bundleID)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .frame(height: 38)
                                .background(ForgeClipStyle.surfaceHigh.opacity(0.58), in: RoundedRectangle(cornerRadius: 9))
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("Bundle ID", text: $model.newExcludedBundleID)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13, design: .monospaced))
                            .padding(.horizontal, 10)
                            .frame(height: 34)
                            .background(ForgeClipStyle.surfaceHigh.opacity(0.82), in: RoundedRectangle(cornerRadius: 8))
                            .overlay {
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(ForgeClipStyle.outline.opacity(0.34), lineWidth: 1)
                            }

                        Button {
                            _ = model.addExcludedBundleID()
                        } label: {
                            Label("Add", systemImage: "plus")
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }
}

private struct SettingsSection<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 10)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(ForgeClipStyle.outline.opacity(0.34))
                        .frame(height: 1)
                }

            VStack(spacing: 18) {
                content
            }
        }
    }
}

private struct SettingsInputRow: View {
    var title: String
    var subtitle: String
    @Binding var value: String
    var suffix: String

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            SettingsRowText(title: title, subtitle: subtitle)

            HStack(spacing: 8) {
                TextField(title, text: $value)
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 13, design: .monospaced))
                    .frame(width: 72)

                Text(suffix)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(ForgeClipStyle.surfaceHigh.opacity(0.82), in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(ForgeClipStyle.outline.opacity(0.34), lineWidth: 1)
            }
        }
    }
}

private struct SettingsShortcutRow: View {
    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            SettingsRowText(
                title: "Global Shortcut",
                subtitle: "Shortcut to summon ForgeClip anywhere."
            )

            KeyboardShortcuts.Recorder("", name: .showHistoryPanel)
                .frame(width: 132)
        }
    }
}

private struct SettingsToggleRow: View {
    var title: String
    var subtitle: String
    @Binding var value: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 24) {
            SettingsRowText(title: title, subtitle: subtitle)

            Toggle(title, isOn: $value)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}

private struct SettingsRowText: View {
    var title: String
    var subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SettingsActionBar: View {
    @ObservedObject var model: SettingsEditorModel

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if let error = model.lastErrorMessage {
                    Text(error)
                        .foregroundStyle(ForgeClipStyle.danger)
                } else if let saved = model.lastSavedMessage {
                    Text(saved)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption)
            .lineLimit(1)
            .truncationMode(.tail)

            Spacer()

            Button {
                model.reload()
            } label: {
                Label("Reload", systemImage: "arrow.counterclockwise")
            }

            Button {
                _ = model.save()
            } label: {
                Label("Save", systemImage: "checkmark")
            }
            .keyboardShortcut("s", modifiers: .command)
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(ForgeClipStyle.surface.opacity(0.58))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ForgeClipStyle.outline.opacity(0.34))
                .frame(height: 1)
        }
    }
}

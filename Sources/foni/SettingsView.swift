import ServiceManagement
import SwiftUI

enum SettingsPane: String, CaseIterable, Identifiable {
    case general, style, vocabulary, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .style: "Style"
        case .vocabulary: "Vocabulary"
        case .about: "About"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .style: "textformat"
        case .vocabulary: "character.book.closed.fill"
        case .about: "info"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .style: .orange
        case .vocabulary: .purple
        case .about: .blue
        }
    }
}

/// Shared by the sidebar and the detail pane, which live in separate split-view items.
@MainActor
@Observable
final class SettingsSelection {
    var pane: SettingsPane {
        didSet { UserDefaults.standard.set(pane.rawValue, forKey: "settingsPane") }
    }

    init() {
        pane = SettingsPane(rawValue: UserDefaults.standard.string(forKey: "settingsPane") ?? "") ?? .general
    }
}

/// System Settings–style sidebar: the app's identity on top, then a colored icon tile per pane.
/// It sits in an AppKit sidebar split item, which draws the floating glass panel.
struct SettingsSidebar: View {
    @Bindable var selection: SettingsSelection

    var body: some View {
        List(selection: Binding($selection.pane)) {
            AppIdentityRow()
                .selectionDisabled()
                .padding(.bottom, 6)

            ForEach(SettingsPane.allCases) { pane in
                Label {
                    Text(pane.title)
                } icon: {
                    SettingsIconTile(symbol: pane.symbol, tint: pane.tint)
                }
                .tag(pane)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
    }
}

struct SettingsDetail: View {
    let selection: SettingsSelection
    let controller: DictationController

    var body: some View {
        Group {
            switch selection.pane {
            case .general: GeneralSettings(controller: controller)
            case .style: StyleSettings(controller: controller)
            case .vocabulary: VocabularySettings()
            case .about: AboutSettings()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The rounded-square, top-lit icon System Settings uses for each pane.
private struct SettingsIconTile: View {
    let symbol: String
    let tint: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(tint.gradient, in: .rect(cornerRadius: 6, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(.white.opacity(0.15), lineWidth: 0.5)
            }
            .accessibilityHidden(true)
    }
}

private struct AppIdentityRow: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            Text("foni")
                .font(.system(size: 22, weight: .semibold))
                .tracking(-0.3)
        }
        .padding(.vertical, 4)
    }
}

/// Footer text under a settings group.
private struct Footnote: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - General

private struct GeneralSettings: View {
    let controller: DictationController

    @AppStorage(PreferenceKey.triggerKey) private var triggerKey = TriggerKey.rightOption
    @AppStorage(PreferenceKey.microphoneUID) private var microphoneUID = ""
    @AppStorage(PreferenceKey.appendSpace) private var appendSpace = true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var microphones: [Microphone] = []

    var body: some View {
        Form {
            Section {
                Picker("Dictation key", selection: $triggerKey) {
                    ForEach(TriggerKey.allCases) { key in
                        Text(key.title).tag(key)
                    }
                }
                .onChange(of: triggerKey) { controller.triggerKeyDidChange() }
            } footer: {
                Footnote(
                    "Hold the key while you speak and release it to insert the text. Tap it once to dictate hands-free, then tap again to finish. Press Esc to cancel."
                )
            }

            Section {
                Picker("Microphone", selection: $microphoneUID) {
                    Text("System Default").tag("")
                    if !microphones.isEmpty {
                        Divider()
                        ForEach(microphones) { microphone in
                            Text(microphone.name).tag(microphone.id)
                        }
                    }
                }
                Toggle(isOn: $appendSpace) {
                    Text("Add a space after inserted text")
                    Text("So the next dictation doesn’t run into the last one.")
                }
            } footer: {
                Footnote("French, English, and other European languages are recognized automatically.")
            }

            Section {
                Toggle("Open at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        setLaunchAtLogin(enabled)
                    }
            }

            Section {
                PermissionRow(
                    title: "Microphone",
                    granted: controller.microphoneGranted,
                    actionTitle: "Allow…",
                    action: controller.requestMicrophone)
                PermissionRow(
                    title: "Accessibility",
                    granted: controller.accessibilityGranted,
                    actionTitle: "Open Settings…",
                    action: controller.requestAccessibility)
            } header: {
                Text("Permissions")
            } footer: {
                if !controller.accessibilityGranted {
                    Footnote(
                        "If foni is already switched on under Accessibility but shows as off here, select it in System Settings, remove it with −, then add it again."
                    )
                }
            }

            Section("Speech Model") {
                LabeledContent(ParakeetTranscriber.displayName) {
                    ModelStatusView(controller: controller)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear {
            microphones = AudioRecorder.availableMicrophones()
            // Fall back to the default if the chosen microphone is no longer connected.
            if !microphoneUID.isEmpty, !microphones.contains(where: { $0.id == microphoneUID }) {
                microphoneUID = ""
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

// MARK: - Style

private struct StyleSettings: View {
    let controller: DictationController

    @AppStorage(PreferenceKey.cleanUpEnabled) private var cleanUpEnabled = false
    @AppStorage(PreferenceKey.customInstructions) private var customInstructions = ""
    @AppStorage(PreferenceKey.frenchTypography) private var frenchTypography = false

    var body: some View {
        let unavailableReason = controller.polisher.unavailableReason

        Form {
            Section {
                ForEach(AppCategory.allCases) { category in
                    StyleRow(category: category)
                }
            } header: {
                Text("Writing Style")
            } footer: {
                Footnote(
                    "foni picks the style from the app you’re dictating into. Styles are applied exactly, every time, in every language."
                )
            }

            Section {
                Toggle(isOn: $frenchTypography) {
                    Text("French typography")
                    Text("Spaces before ; : ! ? and « quotation marks », for text dictated in French.")
                }
            }

            Section {
                Toggle(isOn: $cleanUpEnabled) {
                    Text("Clean up dictation")
                    Text(
                        unavailableReason
                            ?? "Removes filler words and repetitions, and fixes grammar with Apple Intelligence, on this Mac. Adds a short delay before the text appears."
                    )
                }
                .disabled(unavailableReason != nil)

                TextField(
                    "Instructions", text: $customInstructions,
                    prompt: Text("Extra instructions, for example: Use British spelling."), axis: .vertical
                )
                .lineLimit(2...5)
                .labelsHidden()
                .disabled(!cleanUpEnabled || unavailableReason != nil)
            } header: {
                Text("Clean-up")
            } footer: {
                Footnote(
                    "The on-device model follows short, simple instructions best, and not every time. Capitals and punctuation are set by the writing style above."
                )
            }
        }
        .formStyle(.grouped)
    }
}

/// One app category: its style picker, and a preview of a sample sentence in that style.
private struct StyleRow: View {
    let category: AppCategory
    @AppStorage private var style: WritingStyle

    init(category: AppCategory) {
        self.category = category
        _style = AppStorage(wrappedValue: .formal, PreferenceKey.style(for: category))
    }

    private var tint: Color {
        switch category {
        case .personal: .green
        case .work: .purple
        case .email: .blue
        case .other: .gray
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                SymbolTile(systemName: category.symbol, color: tint, size: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(category.title)
                    Text(category.examples)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Picker(category.title, selection: $style) {
                    ForEach(WritingStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .labelsHidden()
                .fixedSize()
                .help(style.detail)
            }
            Text(TextRules.applyStyle(style, to: category.sample))
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.fill.quaternary, in: .rect(cornerRadius: 8, style: .continuous))
                .padding(.leading, 32)
                .contentTransition(.opacity)
                .animation(Motion.standard, value: style)
                .accessibilityLabel("Example: \(TextRules.applyStyle(style, to: category.sample))")
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Vocabulary

private struct VocabularySettings: View {
    @State private var entries: [VocabularyEntry] = Preferences.vocabulary
    @FocusState private var focusedEntry: UUID?

    var body: some View {
        Form {
            Section {
                if entries.isEmpty {
                    Text("No Words")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                ForEach($entries) { $entry in
                    HStack(spacing: 8) {
                        TextField("Word", text: $entry.word, prompt: Text("Word"))
                            .focused($focusedEntry, equals: entry.id)
                            .frame(width: 140)
                        TextField("Heard as", text: $entry.heardAs, prompt: Text("Heard as (optional)"))
                        Button {
                            entries.removeAll { $0.id == entry.id }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Remove")
                        .accessibilityLabel("Remove \(entry.word.isEmpty ? "word" : entry.word)")
                    }
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                }
                Button("Add Word", systemImage: "plus") {
                    let entry = VocabularyEntry()
                    entries.append(entry)
                    focusedEntry = entry.id
                }
                .buttonStyle(.borderless)
            } footer: {
                Footnote(
                    "Names and terms foni should always write your way. In “Heard as”, list what foni types instead, separated by commas — for example, word “commit”, heard as “commis, comite”."
                )
            }
        }
        .formStyle(.grouped)
        .onChange(of: entries) { _, newValue in
            Preferences.vocabulary = newValue
        }
    }
}

// MARK: - About

private struct AboutSettings: View {
    private static let studioURL = URL(string: "https://609-research.github.io")!
    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "") (\(info?["CFBundleVersion"] as? String ?? ""))"
    }

    var body: some View {
        // In a scroll view like the other panes, so the title bar behaves the same.
        ScrollView {
            content
                .containerRelativeFrame(.vertical)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var content: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 88, height: 88)
                .accessibilityHidden(true)
            Text("foni")
                .font(.system(size: 22, weight: .semibold))
                .tracking(-0.3)
            Text("Version \(version)")
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Text("Dictation that stays on your Mac.")
                .foregroundStyle(.secondary)
                .padding(.top, 4)

            Spacer().frame(height: 18)

            Text("DESIGNED, CRAFTED\nAND ENGINEERED BY")
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
            // The logo is the link: clicking it opens the studio's website.
            Link(destination: Self.studioURL) {
                // Not resizable: its 1x and 2x files are made for this size, so nothing resamples them.
                Image("609ResearchLogo")
                    .accessibilityLabel("609 Research website")
            }
            .buttonStyle(PressableStyle(scale: 0.96))
            .help("Visit 609 Research")
            .onHover { hovering in
                if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }

            Spacer().frame(height: 18)

            Text("Speech recognition and clean-up run on this Mac.\nThe network is only used to download the speech model.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Spacer().frame(height: 18)

            VStack(spacing: 2) {
                Text("Speech model: Parakeet Ultra, based on NVIDIA Parakeet TDT 0.6B v3 (CC BY 4.0).")
                HStack(spacing: 3) {
                    Text("Speech engine:")
                    Link("FluidAudio", destination: URL(string: "https://github.com/FluidInference/FluidAudio")!)
                        .foregroundStyle(Color(nsColor: .linkColor))
                    Text("(Apache 2.0).")
                }
            }
            .font(.footnote)
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Shared rows

struct PermissionRow: View {
    let title: String
    let granted: Bool
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        LabeledContent(title) {
            if granted {
                StatusLabel("Allowed")
            } else {
                Button(actionTitle, action: action)
            }
        }
    }
}

struct ModelStatusView: View {
    let controller: DictationController

    var body: some View {
        switch controller.modelState {
        case .ready:
            StatusLabel("Ready")
        case .loading(let progress):
            if progress > 0 && progress < 1 {
                ProgressView(value: progress)
                    .frame(width: 120)
                    .accessibilityLabel("Preparing speech model")
            } else {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Preparing speech model")
            }
        case .notDownloaded:
            Button("Download…", action: controller.loadModel)
        case .failed(let message):
            HStack {
                Text(message)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Button("Try Again", action: controller.loadModel)
            }
        }
    }
}

/// A completed state: green check (as in onboarding) and secondary text.
private struct StatusLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Label {
            Text(text)
                .foregroundStyle(.secondary)
        } icon: {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        }
    }
}

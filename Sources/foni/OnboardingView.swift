import SwiftUI

/// First-run window: what foni needs and why, one step at a time, then a place to try it.
struct OnboardingView: View {
    let controller: DictationController
    let onDone: () -> Void
    @AppStorage(PreferenceKey.triggerKey) private var triggerKey = TriggerKey.rightOption
    @State private var practiceText = ""
    @FocusState private var practiceFocused: Bool

    private enum Step: CaseIterable {
        case microphone, accessibility, model
    }

    /// The first step still to do. Its button is the prominent one.
    private var nextStep: Step? {
        if !controller.microphoneGranted { return .microphone }
        if !controller.accessibilityGranted { return .accessibility }
        if controller.modelState != .ready { return .model }
        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 40)
                .padding(.bottom, 28)

            VStack(spacing: 0) {
                row(
                    .microphone,
                    symbol: "mic.fill",
                    title: "Microphone",
                    detail: "Hears you only while you hold the dictation key.",
                    done: controller.microphoneGranted
                ) {
                    Button("Allow…", action: controller.requestMicrophone)
                }
                Divider().padding(.leading, 56)
                row(
                    .accessibility,
                    symbol: "keyboard.fill",
                    title: "Accessibility",
                    detail: controller.accessibilityGranted
                        ? "Notices the dictation key and types the text into the app you’re using."
                        : "Notices the dictation key and types the text into the app you’re using. If foni is already switched on, select it, remove it with −, then add it again.",
                    done: controller.accessibilityGranted
                ) {
                    Button("Open Settings…", action: controller.requestAccessibility)
                }
                Divider().padding(.leading, 56)
                row(
                    .model,
                    symbol: "arrow.down",
                    title: "Speech Model",
                    detail: "A one-time download, \(ParakeetTranscriber.approximateDownloadSize). Then everything runs offline.",
                    done: controller.modelState == .ready
                ) {
                    ModelStatusView(controller: controller)
                }
            }
            .background(.background.secondary, in: .rect(cornerRadius: 12, style: .continuous))
            .padding(.horizontal, 32)

            if controller.isReady {
                tryIt
                    .padding(.horizontal, 32)
                    .padding(.top, 20)
                    .transition(.blurReplace)
            }

            HStack {
                Spacer()
                if controller.isReady {
                    Button("Done", action: onDone)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Finish Later", action: onDone)
                        .keyboardShortcut(.cancelAction)
                }
            }
            .controlSize(.large)
            .padding(24)
        }
        .frame(width: 540)
        .tint(.foni)
        .animation(Motion.standard, value: controller.isReady)
        .animation(Motion.standard, value: nextStep)
        .onChange(of: controller.isReady) { _, ready in
            if ready { practiceFocused = true }
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            Text("Welcome to foni")
                .font(.largeTitle.bold())
            Text("Dictate into any app. Your voice never leaves this Mac.")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    private var tryIt: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Text("Try it: hold")
                KeyCap(key: triggerKey)
                Text("and speak, then release.")
            }
            .font(.headline)
            TextField("Your words appear here.", text: $practiceText, axis: .vertical)
                .lineLimit(3...5)
                .textFieldStyle(.plain)
                .focused($practiceFocused)
                .padding(10)
                .background(.background, in: .rect(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(practiceFocused ? Color.foni : Color(nsColor: .separatorColor))
                }
        }
    }

    private func row<Action: View>(
        _ step: Step, symbol: String, title: String, detail: String, done: Bool,
        @ViewBuilder action: () -> Action
    ) -> some View {
        HStack(spacing: 12) {
            SymbolTile(systemName: symbol, color: done ? .secondary : .foni)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            ZStack(alignment: .trailing) {
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                        .accessibilityLabel("Done")
                        .transition(.blurReplace)
                } else {
                    action()
                        .modifier(StepButtonStyle(isNext: step == nextStep))
                        .transition(.blurReplace)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .animation(Motion.standard, value: done)
    }
}

/// The next step's button is filled with the accent color; the others stay quiet.
private struct StepButtonStyle: ViewModifier {
    let isNext: Bool

    func body(content: Content) -> some View {
        if isNext {
            content.buttonStyle(.borderedProminent)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

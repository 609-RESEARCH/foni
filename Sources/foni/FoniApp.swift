import AppKit
import SwiftUI

struct FoniApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let controller = DictationController.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContent(controller: controller, appDelegate: appDelegate)
        } label: {
            menuBarImage
                .accessibilityLabel("foni")
        }
    }

    /// The logo, except while listening (a microphone) or when setup is unfinished (a warning).
    private var menuBarImage: Image {
        if controller.phase == .recording { return Image(systemName: "mic.fill") }
        if controller.needsSetup { return Image(systemName: "exclamationmark.triangle") }
        return Image("MenuBarIcon")
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = DictationController.shared
    private var overlay: OverlayController?
    private var onboardingWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.registerDefaults()
        controller.start()
        overlay = OverlayController(controller: controller)
        if !Preferences.didCompleteOnboarding || !controller.microphoneGranted || !controller.accessibilityGranted {
            showOnboarding()
        }
    }

    func showOnboarding() {
        if onboardingWindow == nil {
            let window = NSWindow(
                contentRect: .zero,
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false)
            window.title = "Welcome to foni"
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isReleasedWhenClosed = false
            window.contentViewController = NSHostingController(
                rootView: OnboardingView(controller: controller) { [weak self] in
                    Preferences.didCompleteOnboarding = true
                    self?.onboardingWindow?.close()
                })
            window.setContentSize(window.contentViewController?.view.fittingSize ?? .zero)
            window.center()
            onboardingWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        onboardingWindow?.makeKeyAndOrderFront(nil)
        onboardingWindow?.orderFrontRegardless()
    }
}

/// The menu shown from the menu bar icon.
struct MenuContent: View {
    let controller: DictationController
    let appDelegate: AppDelegate
    @AppStorage(PreferenceKey.triggerKey) private var triggerKey = TriggerKey.rightOption

    var body: some View {
        Text(statusText)

        if controller.needsSetup {
            Button("Finish Setup…") {
                appDelegate.showOnboarding()
            }
        }

        Divider()

        Button("Settings…") {
            SettingsWindowController.shared.show()
        }
        .keyboardShortcut(",")

        Divider()

        Button("Quit") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private var statusText: String {
        switch controller.modelState {
        case .loading(let progress):
            return progress > 0 && progress < 1
                ? "Preparing Speech Model… \(Int(progress * 100))%"
                : "Preparing Speech Model…"
        case .failed:
            return "Speech Model Unavailable"
        case .notDownloaded:
            return "Setup Required"
        case .ready:
            break
        }
        guard controller.isReady else { return "Setup Required" }
        switch controller.phase {
        case .recording: return "Listening…"
        case .transcribing: return "Transcribing…"
        case .idle: return "Hold \(triggerKey.shortTitle) to Dictate"
        }
    }
}

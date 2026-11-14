import AVFoundation
import AppKit
import ApplicationServices

enum Permissions {
    static var microphoneStatus: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .audio)
    }

    static var microphoneGranted: Bool { microphoneStatus == .authorized }

    /// Needed to watch the dictation key and to paste into other apps.
    static var accessibilityGranted: Bool { AXIsProcessTrusted() }

    static func requestMicrophone() async -> Bool {
        if microphoneStatus == .notDetermined {
            return await AVCaptureDevice.requestAccess(for: .audio)
        }
        if !microphoneGranted {
            openSettings(pane: "Privacy_Microphone")
        }
        return microphoneGranted
    }

    /// Adds foni to the Accessibility list and opens that pane in System Settings.
    static func requestAccessibility() {
        // Prompting is what makes macOS add foni to the Accessibility list.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openSettings(pane: "Privacy_Accessibility")
    }

    private static func openSettings(pane: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") else { return }
        NSWorkspace.shared.open(url)
    }
}

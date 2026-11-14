import AppKit
import SwiftUI

extension Color {
    /// foni orange (#FF4419). Used in foni's own surfaces: the overlay and onboarding.
    /// Standard controls (Settings toggles, sidebar selection) follow the user's system
    /// accent color, as in System Settings.
    static let foni = Color(red: 1, green: 0x44 / 255, blue: 0x19 / 255)
}

/// Shared motion and small components, so every surface moves and looks the same way.
enum Motion {
    /// Default for UI that appears or changes on its own: critically damped, no overshoot.
    static let standard = Animation.spring(response: 0.35, dampingFraction: 1)
    /// Quick settle, e.g. a button springing back after a press.
    static let snappy = Animation.spring(response: 0.2, dampingFraction: 1)
    /// For fast-changing values such as the input level.
    static let quick = Animation.spring(response: 0.12, dampingFraction: 1)

    /// With Reduce Motion on, movement becomes a short cross-fade.
    @MainActor static var appearance: Animation {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .easeOut(duration: 0.2) : standard
    }
}

/// Press feedback for image-like buttons: shrinks and dims on press, springs back on release.
struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(configuration.isPressed ? nil : Motion.snappy, value: configuration.isPressed)
    }
}

/// A key drawn as a keycap, e.g. [right ⌥].
struct KeyCap: View {
    let key: TriggerKey

    var body: some View {
        Group {
            if let text = key.keycapText {
                Text(text)
            } else {
                Image(systemName: "globe")
            }
        }
        .font(.callout.weight(.medium))
        .padding(.horizontal, 6)
        .frame(minWidth: 24, minHeight: 22)
        .background(.fill.tertiary, in: .rect(cornerRadius: 5, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(.separator)
        }
        .accessibilityElement()
        .accessibilityLabel(key.shortTitle)
    }
}

/// A rounded, filled tile behind an SF Symbol, as in System Settings.
struct SymbolTile: View {
    let systemName: String
    var color: Color = .foni
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: .rect(cornerRadius: size * 0.25, style: .continuous))
            .accessibilityHidden(true)
    }
}

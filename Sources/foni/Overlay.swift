import AppKit
import SwiftUI

@MainActor
@Observable
final class OverlayPresentation {
    var isVisible = false
}

/// The small floating pill shown while listening or transcribing.
/// It never takes focus, so typing continues in the app being dictated into.
@MainActor
final class OverlayController {
    private let controller: DictationController
    private let presentation = OverlayPresentation()
    private var panel: NSPanel?
    private var showTask: Task<Void, Never>?
    private var hideTask: Task<Void, Never>?

    /// Right Option is also used for typing accented letters (⌥E…); waiting this long
    /// before showing keeps those key combos from flashing the pill.
    private static let showDelay: Duration = .milliseconds(120)
    private static let panelSize = NSSize(width: 380, height: 88)

    init(controller: DictationController) {
        self.controller = controller
        observe()
    }

    private var shouldShow: Bool { controller.phase != .idle || controller.notice != nil }

    private func observe() {
        withObservationTracking {
            _ = controller.phase
            _ = controller.notice
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.update()
                self?.observe()
            }
        }
    }

    private func update() {
        if shouldShow {
            // Coming back while still leaving: retarget from where the pill is now.
            hideTask?.cancel()
            hideTask = nil
            if presentation.isVisible {
                return
            }
            if panel?.isVisible == true {
                present()
                return
            }
            guard showTask == nil else { return }
            showTask = Task {
                try? await Task.sleep(for: Self.showDelay)
                showTask = nil
                guard !Task.isCancelled, shouldShow else { return }
                present()
            }
        } else {
            showTask?.cancel()
            showTask = nil
            guard presentation.isVisible else { return }
            withAnimation(Motion.appearance) { presentation.isVisible = false }
            hideTask = Task {
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled else { return }
                panel?.orderOut(nil)
            }
        }
    }

    private func present() {
        let panel = panel ?? makePanel()
        self.panel = panel
        if !panel.isVisible {
            let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
            if let visible = screen?.visibleFrame {
                panel.setFrameOrigin(NSPoint(x: visible.midX - Self.panelSize.width / 2, y: visible.minY + 28))
            }
            panel.orderFrontRegardless()
        }
        // Next run loop, so the hidden state is on screen before animating away from it.
        DispatchQueue.main.async { [presentation] in
            withAnimation(Motion.appearance) { presentation.isVisible = true }
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: Self.panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = NSHostingView(
            rootView: OverlayView(controller: controller, presentation: presentation))
        return panel
    }
}

struct OverlayView: View {
    let controller: DictationController
    let presentation: OverlayPresentation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shown = presentation.isVisible
        // Materializes: rises from the bottom while scale and blur settle together,
        // and leaves the way it came. Reduce Motion keeps only the fade.
        OverlayPill(controller: controller)
            .scaleEffect(shown || reduceMotion ? 1 : 0.86, anchor: .bottom)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .blur(radius: shown || reduceMotion ? 0 : 8)
            .opacity(shown ? 1 : 0)
            .padding(.bottom, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
}

private struct OverlayPill: View {
    let controller: DictationController
    @AppStorage(PreferenceKey.triggerKey) private var triggerKey = TriggerKey.rightOption
    @Environment(\.colorSchemeContrast) private var contrast

    private enum Content: Equatable {
        case listening(locked: Bool)
        case transcribing
        case notice(String)
    }

    private var content: Content {
        if let notice = controller.notice, controller.phase == .idle { return .notice(notice) }
        if controller.phase == .transcribing { return .transcribing }
        return .listening(locked: controller.isLocked)
    }

    var body: some View {
        HStack(spacing: 10) {
            // The leading badge stays in place across states; only what's inside changes.
            badge
                .frame(width: 28, height: 28)
            label
        }
        .font(.callout.weight(.medium))
        .lineLimit(1)
        .fixedSize()
        .padding(.leading, 6)
        .padding(.trailing, 16)
        .frame(height: 40)
        .glassEffect(.regular, in: .capsule)
        // Glass takes on the colors behind it, so over white it can almost disappear.
        // A hairline edge and a soft shadow keep the pill's outline on any background.
        .overlay {
            Capsule()
                .strokeBorder(.primary.opacity(contrast == .increased ? 0.35 : 0.12), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.18), radius: 10, y: 3)
        .animation(Motion.standard, value: content)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder private var badge: some View {
        ZStack {
            switch content {
            case .listening:
                Circle().fill(.fill.secondary)
                Image(systemName: "mic.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.foni)
                    .transition(.blurReplace)
            case .transcribing:
                Circle().fill(.fill.secondary)
                ProgressView()
                    .controlSize(.small)
                    .transition(.blurReplace)
            case .notice:
                Circle().fill(.fill.secondary)
                Image(systemName: "exclamationmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.secondary)
                    .transition(.blurReplace)
            }
        }
    }

    @ViewBuilder private var label: some View {
        switch content {
        case .listening(let locked):
            HStack(spacing: 10) {
                WaveformView(levels: controller.levels)
                if locked {
                    HStack(spacing: 5) {
                        Text("Tap")
                        KeyCap(key: triggerKey)
                        Text("to finish")
                    }
                    .foregroundStyle(.secondary)
                    .transition(.blurReplace)
                }
            }
            .transition(.blurReplace)
        case .transcribing:
            Text("Transcribing")
                .transition(.blurReplace)
        case .notice(let text):
            Text(text)
                .transition(.blurReplace)
        }
    }

    private var accessibilityLabel: String {
        switch content {
        case .listening(let locked): locked ? "Listening. Tap \(triggerKey.shortTitle) to finish." : "Listening"
        case .transcribing: "Transcribing"
        case .notice(let text): text
        }
    }
}

private struct WaveformView: View {
    let levels: [Float]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// foni orange flowing into a warm amber, painted across all the bars as one surface.
    private static let gradient = LinearGradient(
        colors: [Color.foni, Color(red: 1, green: 0.62, blue: 0.24)],
        startPoint: .leading, endPoint: .trailing)

    var body: some View {
        Self.gradient
            .mask {
                HStack(spacing: 3) {
                    ForEach(levels.indices, id: \.self) { index in
                        Capsule()
                            // Louder bars are brighter, so the wave reads at a glance.
                            .opacity(0.65 + 0.35 * Double(levels[index]))
                            .frame(width: 3, height: 4 + CGFloat(levels[index]) * 18)
                    }
                }
            }
            .frame(width: CGFloat(levels.count) * 6 - 3, height: 22)
        .animation(reduceMotion ? nil : Motion.quick, value: levels)
        .accessibilityHidden(true)
    }
}

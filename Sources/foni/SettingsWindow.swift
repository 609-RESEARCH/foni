import AppKit
import SwiftUI

/// The Settings window, built like System Settings: an AppKit sidebar split item (which macOS
/// draws as the floating glass panel) next to a detail pane, with the pane's name as the title.
@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate {
    static let shared = SettingsWindowController()

    private let selection = SettingsSelection()

    private init() {
        let controller = DictationController.shared
        let split = NSSplitViewController()

        let sidebar = NSSplitViewItem(
            sidebarWithViewController: NSHostingController(rootView: SettingsSidebar(selection: selection)))
        sidebar.canCollapse = false
        sidebar.minimumThickness = 230
        sidebar.maximumThickness = 230
        split.addSplitViewItem(sidebar)

        let detail = NSSplitViewItem(
            viewController: NSHostingController(rootView: SettingsDetail(selection: selection, controller: controller)))
        split.addSplitViewItem(detail)

        let window = NSWindow(contentViewController: split)
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.setContentSize(NSSize(width: 780, height: 560))
        window.titleVisibility = .visible
        window.toolbarStyle = .unified
        window.collectionBehavior = [.managed, .participatesInCycle, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        super.init(window: window)

        let toolbar = NSToolbar(identifier: "FoniSettings")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        window.delegate = self
        observeTitle()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Shows the window, optionally on a given pane. While it is open foni becomes a regular
    /// app (Dock icon, ⌘-Tab) so the window can take focus like any other.
    func show(_ pane: SettingsPane? = nil) {
        if let pane { selection.pane = pane }
        NSApp.setActivationPolicy(.regular)
        if window?.isVisible != true { window?.center() }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    private func observeTitle() {
        window?.title = selection.pane.title
        withObservationTracking {
            _ = selection.pane
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeTitle() }
        }
    }

    // The tracking separator lines the title up with the detail pane, past the sidebar.
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.sidebarTrackingSeparator]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.sidebarTrackingSeparator]
    }

    func toolbar(
        _ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        nil
    }
}

import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private weak var store: PersistenceStore?
    private weak var tunnelManager: TunnelManager?
    private var openWindow: (() -> Void)?

    func applicationWillTerminate(_ notification: Notification) {
        tunnelManager?.disconnectAll()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        store?.config.settings.keepRunningAfterWindowClose == false
    }

    func configure(
        store: PersistenceStore,
        tunnelManager: TunnelManager,
        openWindow: @escaping () -> Void
    ) {
        self.store = store
        self.tunnelManager = tunnelManager
        self.openWindow = openWindow

        popover.behavior = .transient
        popover.contentSize = NSSize(width: 460, height: 560)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPanel(openWindow: openWindow)
                .environmentObject(store)
                .environmentObject(tunnelManager)
        )

        applyMenuBarVisibility(store.config.settings.showMenuBarIcon)
    }

    func applyMenuBarVisibility(_ visible: Bool) {
        if visible {
            ensureStatusItem()
        } else if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func ensureStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(
            systemSymbolName: "point.3.connected.trianglepath.dotted",
            accessibilityDescription: "tunnelist"
        )
        item.button?.target = self
        item.button?.action = #selector(togglePopover(_:))
        statusItem = item
    }

    @objc private func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        }
    }
}

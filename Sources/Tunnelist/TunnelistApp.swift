import AppKit
import SwiftUI

@main
struct TunnelistApp: App {
    @StateObject private var store = PersistenceStore()
    @StateObject private var tunnelManager = TunnelManager()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environmentObject(store)
                .environmentObject(tunnelManager)
                .frame(minWidth: 980, minHeight: 640)
                .onAppear {
                    appDelegate.configure(store: store, tunnelManager: tunnelManager) {
                        openWindow(id: "main")
                        NSApp.activate(ignoringOtherApps: true)
                    }
                    applyDockPolicy(store.config.settings)
                    autoConnectIfNeeded()
                }
                .onChange(of: store.config.settings) { _, settings in
                    applyDockPolicy(settings)
                    appDelegate.applyMenuBarVisibility(settings.showMenuBarIcon)
                }
        }
        .windowStyle(.titleBar)
    }

    private func applyDockPolicy(_ settings: AppSettings) {
        NSApp.setActivationPolicy(settings.showDockIcon ? .regular : .accessory)
    }

    private func autoConnectIfNeeded() {
        guard store.config.settings.autoConnectOnAppStart else { return }
        for tunnel in store.config.tunnels where tunnel.autoConnect {
            tunnelManager.connect(tunnel, server: store.server(for: tunnel), openBrowserOnSuccess: false)
        }
    }
}

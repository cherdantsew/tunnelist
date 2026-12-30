import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: PersistenceStore
    @EnvironmentObject private var tunnelManager: TunnelManager
    @State private var selection: SidebarSelection = .all
    @State private var sheet: EditorSheet?

    var body: some View {
        NavigationSplitView {
            Sidebar(selection: $selection, sheet: $sheet)
                .navigationSplitViewColumnWidth(min: 220, ideal: 248)
        } detail: {
            if selection == .settings {
                SettingsView()
            } else {
                TunnelListView(selection: $selection, sheet: $sheet)
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .server(let server):
                ServerEditor(server: server)
            case .tunnel(let tunnel):
                TunnelEditor(tunnel: tunnel, initialSelection: selection)
            case .folder(let folder):
                FolderEditor(folder: folder)
            case .log(let tunnel):
                TunnelLogView(tunnel: tunnel)
            }
        }
    }
}

struct Sidebar: View {
    @EnvironmentObject private var store: PersistenceStore
    @Binding var selection: SidebarSelection
    @Binding var sheet: EditorSheet?

    var body: some View {
        List(selection: $selection) {
            Section {
                Label("All Tunnels", systemImage: "switch.2").tag(SidebarSelection.all)
                Label("Favorites", systemImage: "star").tag(SidebarSelection.favorites)
                Label("Ungrouped", systemImage: "tray").tag(SidebarSelection.ungrouped)
            }

            Section("Servers") {
                ForEach(store.config.servers) { server in
                    HStack(spacing: 8) {
                        Label(server.name, systemImage: "server.rack")
                        Spacer()
                        if let issue = store.privateKeyIssue(for: server) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .foregroundStyle(.orange)
                                .help(issue)
                        }
                    }
                    .tag(SidebarSelection.server(server.id))
                }
                Button {
                    sheet = .server(nil)
                } label: {
                    Label("Add Server", systemImage: "plus")
                }
                .buttonStyle(.plain)
            }

            Section("Folders") {
                ForEach(store.config.folders) { folder in
                    Label(folder.name, systemImage: "folder").tag(SidebarSelection.folder(folder.id))
                }
                Button {
                    sheet = .folder(nil)
                } label: {
                    Label("Add Folder", systemImage: "plus")
                }
                .buttonStyle(.plain)
            }

            Section {
                Label("Settings", systemImage: "gearshape").tag(SidebarSelection.settings)
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button {
                    sheet = .tunnel(nil)
                } label: {
                    Label("New Tunnel", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }
}

struct TunnelListView: View {
    @EnvironmentObject private var store: PersistenceStore
    @EnvironmentObject private var tunnelManager: TunnelManager
    @Binding var selection: SidebarSelection
    @Binding var sheet: EditorSheet?

    private var tunnels: [Tunnel] {
        store.tunnels(for: selection)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HeaderView(
                title: title,
                subtitle: subtitle,
                connectLabel: connectLabel,
                disconnectLabel: disconnectLabel,
                showsBulkActions: showsBulkActions,
                connectAction: connectVisible,
                disconnectAction: disconnectVisible,
                secondaryActions: {
                    headerActions
                }
            )

            if tunnels.isEmpty {
                EmptyStateView(selection: selection, sheet: $sheet)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(tunnels) { tunnel in
                            TunnelRow(tunnel: tunnel, sheet: $sheet)
                        }
                    }
                    .padding(24)
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var title: String {
        switch selection {
        case .all: "All Tunnels"
        case .favorites: "Favorites"
        case .ungrouped: "Ungrouped"
        case .server(let id): "Server: \(store.config.servers.first { $0.id == id }?.name ?? "Unknown")"
        case .folder(let id): "Folder: \(store.config.folders.first { $0.id == id }?.name ?? "Unknown")"
        case .settings: "Settings"
        }
    }

    private var subtitle: String {
        switch selection {
        case .all: "\(tunnels.count) tunnels across \(store.config.servers.count) servers."
        case .favorites: "\(tunnels.count) favorite tunnels."
        case .ungrouped: "\(tunnels.count) tunnels without manual folders."
        case .server: tunnels.isEmpty ? "No tunnels configured for this server yet." : "\(tunnels.count) tunnels grouped by this SSH server."
        case .folder: "Manual collection. Folder membership does not change SSH routing."
        case .settings: ""
        }
    }

    private var connectLabel: String {
        switch selection {
        case .folder: "Connect in folder"
        default: "Connect all tunnels"
        }
    }

    private var disconnectLabel: String {
        switch selection {
        case .folder: "Disconnect folder"
        default: "Disconnect all"
        }
    }

    private var showsBulkActions: Bool {
        if case .server = selection {
            return false
        }
        return true
    }

    private func connectVisible() {
        guard tunnels.isEmpty == false else { return }
        for tunnel in tunnels {
            tunnelManager.connect(tunnel, server: store.server(for: tunnel))
        }
    }

    private func disconnectVisible() {
        guard tunnels.isEmpty == false else { return }
        for tunnel in tunnels {
            tunnelManager.disconnect(tunnel)
        }
    }

    @ViewBuilder
    private var headerActions: some View {
        switch selection {
        case .server(let id):
            if let server = store.config.servers.first(where: { $0.id == id }) {
                ServerHeaderActions(
                    server: server,
                    keyIssue: store.privateKeyIssue(for: server),
                    testStatus: tunnelManager.testStatus(for: server),
                    testAction: { tunnelManager.testConnection(server) },
                    editAction: { sheet = .server(server) },
                    deleteAction: { deleteServer(server) },
                    newTunnelAction: { sheet = .tunnel(Tunnel(serverID: server.id)) }
                )
            }
        case .folder(let id):
            if let folder = store.config.folders.first(where: { $0.id == id }) {
                Button("Edit Folder") { sheet = .folder(folder) }
                Button("New Tunnel") { sheet = .tunnel(nil) }
            }
        default:
            Button("New Tunnel") { sheet = .tunnel(nil) }
        }
    }

    private func deleteServer(_ server: Server) {
        for tunnel in store.config.tunnels where tunnel.serverID == server.id {
            tunnelManager.disconnect(tunnel)
        }
        store.deleteServer(server)
        selection = .all
    }
}

struct HeaderView: View {
    let title: String
    let subtitle: String
    let connectLabel: String
    let disconnectLabel: String
    let showsBulkActions: Bool
    let connectAction: () -> Void
    let disconnectAction: () -> Void
    @ViewBuilder let secondaryActions: () -> AnyView

    init<SecondaryActions: View>(
        title: String,
        subtitle: String,
        connectLabel: String,
        disconnectLabel: String,
        showsBulkActions: Bool = true,
        connectAction: @escaping () -> Void,
        disconnectAction: @escaping () -> Void,
        @ViewBuilder secondaryActions: @escaping () -> SecondaryActions
    ) {
        self.title = title
        self.subtitle = subtitle
        self.connectLabel = connectLabel
        self.disconnectLabel = disconnectLabel
        self.showsBulkActions = showsBulkActions
        self.connectAction = connectAction
        self.disconnectAction = disconnectAction
        self.secondaryActions = { AnyView(secondaryActions()) }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title2.bold())
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .layoutPriority(1)

            Spacer()

            if showsBulkActions {
                Button(connectLabel, action: connectAction)
                    .buttonStyle(.borderedProminent)
                Button(disconnectLabel, action: disconnectAction)
                    .buttonStyle(.bordered)
            }

            HStack {
                secondaryActions()
            }
            .frame(width: 240, alignment: .trailing)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
        Divider()
    }
}

struct TunnelRow: View {
    @EnvironmentObject private var store: PersistenceStore
    @EnvironmentObject private var tunnelManager: TunnelManager
    let tunnel: Tunnel
    @Binding var sheet: EditorSheet?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tunnel.name.isEmpty ? "Untitled tunnel" : tunnel.name)
                        .font(.headline)
                    Text(verbatim: "\(tunnelManager.displayLocalEndpoint(for: tunnel)) -> \(tunnel.remoteHost):\(tunnel.remotePort)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .frame(minWidth: 150, maxWidth: .infinity, alignment: .leading)

                Badge(text: store.server(for: tunnel)?.name ?? "No server", color: .blue, minWidth: 86, maxWidth: 132)
                StatusBadge(status: tunnelManager.status(for: tunnel))

                Button {
                    openURL()
                } label: {
                    Label("Open", systemImage: "globe")
                }
                .disabled(isDisabledByServerKey || tunnelManager.safeBrowserURL(for: tunnel) == nil || tunnelManager.status(for: tunnel) != .connected)
                .help(openHelpText)

                Toggle("", isOn: Binding(
                    get: { tunnelManager.status(for: tunnel).isActive },
                    set: { _ in tunnelManager.toggle(tunnel, server: store.server(for: tunnel)) }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
                .disabled(isDisabledByServerKey)

                ActionMenuButton(help: "Tunnel actions") {
                    Button("Edit Tunnel") { sheet = .tunnel(tunnel) }
                    if tunnelManager.runtime(for: tunnel).log.isEmpty == false {
                        Button("View Log") { sheet = .log(tunnel) }
                    }
                    Button(tunnel.isFavorite ? "Remove Favorite" : "Add Favorite") {
                        var edited = tunnel
                        edited.isFavorite.toggle()
                        store.upsertTunnel(edited)
                    }
                    Divider()
                    Button("Delete", role: .destructive) {
                        tunnelManager.disconnect(tunnel)
                        store.deleteTunnel(tunnel)
                    }
                }
                .disabled(isDisabledByServerKey)
            }

            if let serverKeyIssue {
                KeyMissingInlineView(message: serverKeyIssue)
            }

            let runtime = tunnelManager.runtime(for: tunnel)
            if let lastError = runtime.lastError, runtime.status == .failed {
                HStack(alignment: .top, spacing: 10) {
                    Text(lastError)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 8)

                    if store.config.settings.enableProcessKillActions, runtime.portConflict?.pid != nil {
                        Button("Kill process", role: .destructive) {
                            confirmKillPortOwner(runtime.portConflict)
                        }
                        .controlSize(.small)
                        .help("Send SIGTERM to the process that currently owns this local port.")
                    }
                }
            }
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
        )
        .opacity(isDisabledByServerKey ? 0.45 : 1)
        .help(isDisabledByServerKey ? "Choose a private key for this server before connecting tunnels." : "")
    }

    private func openURL() {
        guard let url = tunnelManager.safeBrowserURL(for: tunnel) else { return }
        NSWorkspace.shared.open(url)
    }

    private func confirmKillPortOwner(_ conflict: PortConflict?) {
        guard let conflict else { return }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Kill process using port \(conflict.port)?"
        alert.informativeText = "This will send SIGTERM to \(conflict.ownerDescription). Only continue if you recognize this process and do not need it."
        alert.addButton(withTitle: "Kill Process")
        alert.addButton(withTitle: "Cancel")

        if alert.runModal() == .alertFirstButtonReturn {
            tunnelManager.killPortOwner(for: tunnel)
        }
    }

    private var serverKeyIssue: String? {
        guard let server = store.server(for: tunnel) else {
            return "Server is missing. Edit this tunnel and choose a server."
        }
        return store.privateKeyIssue(for: server)
    }

    private var isDisabledByServerKey: Bool {
        serverKeyIssue != nil
    }

    private var openHelpText: String {
        if isDisabledByServerKey {
            return "Choose a private key for this server before opening this tunnel."
        }
        return tunnelManager.status(for: tunnel) == .connected ? "Open local URL in browser" : "Connect this tunnel before opening the local URL"
    }
}

struct Badge: View {
    let text: String
    let color: Color
    let minWidth: CGFloat?
    let maxWidth: CGFloat?

    init(text: String, color: Color, minWidth: CGFloat? = nil, maxWidth: CGFloat? = nil) {
        self.text = text
        self.color = color
        self.minWidth = minWidth
        self.maxWidth = maxWidth
    }

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(minWidth: minWidth ?? 0, maxWidth: maxWidth, alignment: .center)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
    }
}

struct StatusBadge: View {
    let status: TunnelStatus

    var body: some View {
        Badge(text: status.rawValue, color: color)
    }

    private var color: Color {
        switch status {
        case .connected: .green
        case .connecting: .orange
        case .disconnected: .secondary
        case .failed: .red
        }
    }
}

struct ConnectionTestInlineView: View {
    let status: ConnectionTestStatus

    var body: some View {
        if let message = status.message {
            Label(message, systemImage: iconName)
                .font(.caption)
                .foregroundStyle(color)
                .lineLimit(2)
                .frame(maxWidth: 260, alignment: .leading)
        }
    }

    private var iconName: String {
        switch status {
        case .idle: "circle"
        case .testing: "hourglass"
        case .success: "checkmark.circle"
        case .failure: "xmark.octagon"
        }
    }

    private var color: Color {
        switch status {
        case .idle: .secondary
        case .testing: .orange
        case .success: .green
        case .failure: .red
        }
    }
}

struct KeyMissingInlineView: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.circle.fill")
            .font(.caption)
            .foregroundStyle(.orange)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct ActionMenuButton<Content: View>: View {
    let help: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        Menu {
            content()
        } label: {
            Image(systemName: "ellipsis.circle.fill")
                .font(.system(size: 28, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .frame(width: 38, height: 38)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .help(help)
    }
}

struct ServerHeaderActions: View {
    let server: Server
    let keyIssue: String?
    let testStatus: ConnectionTestStatus
    let testAction: () -> Void
    let editAction: () -> Void
    let deleteAction: () -> Void
    let newTunnelAction: () -> Void

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if let keyIssue {
                KeyMissingInlineView(message: keyIssue)
                    .frame(maxWidth: 360, alignment: .trailing)
            } else {
                ConnectionTestInlineView(status: testStatus)
                    .frame(maxWidth: 360, alignment: .trailing)
            }

            HStack(spacing: 8) {
                Button("New Tunnel", action: newTunnelAction)
                    .buttonStyle(.borderedProminent)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                ActionMenuButton(help: "Server actions") {
                    Button("Test SSH Connection", action: testAction)
                        .disabled(keyIssue != nil)
                    Button("Edit Server", action: editAction)
                    Divider()
                    Button("Delete Server", role: .destructive, action: deleteAction)
                }
            }
            .frame(width: 190, alignment: .trailing)
        }
        .frame(width: 240, alignment: .trailing)
    }
}

struct EmptyStateView: View {
    @EnvironmentObject private var store: PersistenceStore
    let selection: SidebarSelection
    @Binding var sheet: EditorSheet?

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: iconName)
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title2.bold())
            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            emptyActions
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var iconName: String {
        switch selection {
        case .favorites: "star"
        case .ungrouped: "tray"
        case .server: "server.rack"
        case .folder: "folder"
        default: "point.3.connected.trianglepath.dotted"
        }
    }

    private var title: String {
        switch selection {
        case .favorites: "No favorites yet"
        case .ungrouped: "No ungrouped tunnels"
        case .server: "No tunnels on this server"
        case .folder: "No tunnels in this folder"
        default: "Create your first tunnel"
        }
    }

    private var message: String {
        switch selection {
        case .favorites: "Mark important tunnels as favorites from the row menu."
        case .ungrouped: "Tunnels assigned to folders disappear from this view."
        case .server: "Create a tunnel from this server to automatically group it here."
        case .folder: "Edit the folder and select existing tunnels to show them here."
        default: "Add a server, choose an SSH key, then create tunnels for Grafana, Elasticsearch, databases, or internal services."
        }
    }

    @ViewBuilder
    private var emptyActions: some View {
        switch selection {
        case .server:
            Button("Add Tunnel") { sheet = .tunnel(nil) }
                .buttonStyle(.borderedProminent)
        case .folder:
            HStack {
                Button("Edit Folder") {
                    if let folder = selectedFolder {
                        sheet = .folder(folder)
                    }
                }
                Button("Add Tunnel") { sheet = .tunnel(nil) }
                    .buttonStyle(.borderedProminent)
            }
        default:
            HStack {
                if store.config.servers.isEmpty {
                    Button("Add Server") { sheet = .server(nil) }
                }
                Button("Add Tunnel") { sheet = .tunnel(nil) }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var selectedFolder: TunnelFolder? {
        guard case .folder(let id) = selection else { return nil }
        return store.config.folders.first { $0.id == id }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: PersistenceStore
    @State private var settings = AppSettings()
    @State private var configMessage: String?
    @State private var configMessageIsWarning = false

    var body: some View {
        Form {
            Section("Application behavior") {
                Toggle("Show menu bar icon", isOn: $settings.showMenuBarIcon)
                Toggle("Show Dock icon", isOn: $settings.showDockIcon)
                Toggle("Keep tunnels running after window closes", isOn: $settings.keepRunningAfterWindowClose)
            }
            Section("Automation") {
                Toggle("Launch tunnelist when logging into macOS", isOn: $settings.launchAtLogin)
                Toggle("Auto-connect enabled tunnels on app start", isOn: $settings.autoConnectOnAppStart)
                Text("Launch at login is stored now; full login item registration is added when the app is packaged as a .app bundle.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Security defaults") {
                Toggle("Enable Kill process actions", isOn: $settings.enableProcessKillActions)
                Text("Keep this off unless you want tunnelist to show a destructive action for stopping another process that owns a local port.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("New tunnels bind to 127.0.0.1 by default. Private key contents are not copied into tunnelist config.")
                    .foregroundStyle(.secondary)
                Text("Config path: \(store.configPath)")
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
            Section("Config") {
                HStack {
                    Button("Export Config") { exportConfig() }
                    Button("Import Config") { importConfig() }
                }
                Text("Export saves servers, tunnels, folders and settings. Private key files and passphrases are not included.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Private key paths are removed from exported configs. After import, choose each private key again on that Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Import replaces the current config. Servers with missing private keys are marked until you choose keys on this Mac.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let configMessage {
                    Label(configMessage, systemImage: configMessageIsWarning ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(configMessageIsWarning ? .orange : .green)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .formStyle(.grouped)
        .padding(24)
        .onAppear { settings = store.config.settings }
        .onChange(of: settings) { _, newValue in
            store.updateSettings(newValue)
            LoginItemService.setEnabled(newValue.launchAtLogin)
        }
    }

    private func exportConfig() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "tunnelist-config.tunnelist.json"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                try store.exportConfig(to: url)
                configMessage = "Config exported to \(url.lastPathComponent). Private key files were not included."
                configMessageIsWarning = false
            } catch {
                configMessage = "Export failed: \(error.localizedDescription)"
                configMessageIsWarning = true
            }
        }
    }

    private func importConfig() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                let keyIssues = try store.importConfig(from: url)
                settings = store.config.settings
                if keyIssues.isEmpty {
                    configMessage = "Config imported. All private key paths are readable on this Mac."
                    configMessageIsWarning = false
                } else {
                    configMessage = "Config imported. \(keyIssues.count) server(s) need private keys."
                    configMessageIsWarning = true
                }
            } catch {
                configMessage = "Import failed: \(error.localizedDescription)"
                configMessageIsWarning = true
            }
        }
    }
}

struct ServerEditor: View {
    @EnvironmentObject private var store: PersistenceStore
    @EnvironmentObject private var tunnelManager: TunnelManager
    @Environment(\.dismiss) private var dismiss
    @State private var server: Server
    @State private var validationMessage: String?

    init(server: Server?) {
        _server = State(initialValue: server ?? Server(name: "dev"))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(server.name.isEmpty ? "Add Server" : "Edit Server")
                .font(.title2.bold())

            serverField(
                title: "Server name",
                help: "Your label for this VPS, for example DEV, PROD, or Client A."
            ) {
                TextField("DEV", text: $server.name)
            }

            serverField(
                title: "SSH host / IP",
                help: "Public IP or DNS name of the VPS you connect to over SSH."
            ) {
                TextField("ssh.example.com", text: $server.sshHost)
            }

            serverField(
                title: "SSH user",
                help: "Linux user on the VPS, for example root, ubuntu, deploy. This is not your Mac profile name unless your server uses the same username."
            ) {
                TextField("root", text: $server.sshUser)
            }

            serverField(
                title: "SSH port",
                help: "SSH port on the VPS. Usually 22 unless you changed sshd_config."
            ) {
                TextField("22", value: $server.sshPort, format: .number.grouping(.never))
            }

            serverField(
                title: "Private key",
                help: "Path to the private key file used for this SSH user. The key contents are not copied into tunnelist."
            ) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField("~/.ssh/id_ed25519", text: $server.privateKeyPath)
                            .onChange(of: server.privateKeyPath) { _, _ in
                                validationMessage = nil
                            }
                        Button("Choose Key") { chooseKey() }
                    }
                    if let keyIssue {
                        Label(keyIssue, systemImage: "exclamationmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let validationMessage {
                Label(validationMessage, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("Passphrase is requested by ssh-agent or stored in Keychain if enabled by macOS.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(alignment: .top, spacing: 12) {
                Button("Test SSH Connection") {
                    tunnelManager.testConnection(server)
                }
                .disabled(server.sshHost.isEmpty || server.sshUser.isEmpty || keyIssue != nil)

                ConnectionTestInlineView(status: tunnelManager.testStatus(for: server))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack {
                if store.config.servers.contains(where: { $0.id == server.id }) {
                    Button("Delete Server", role: .destructive) {
                        store.deleteServer(server)
                        dismiss()
                    }
                }
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save Server") {
                    saveServer()
                }
                .buttonStyle(.borderedProminent)
                .disabled(server.name.isEmpty || server.sshHost.isEmpty || server.sshUser.isEmpty || keyIssue != nil)
            }
        }
        .padding(24)
        .frame(width: 640)
    }

    private var keyIssue: String? {
        store.privateKeyIssue(for: server)
    }

    private func saveServer() {
        if let keyIssue {
            validationMessage = keyIssue
            return
        }
        store.upsertServer(server)
        dismiss()
    }

    private func chooseKey() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            server.privateKeyPath = url.path(percentEncoded: false)
        }
    }

    @ViewBuilder
    private func serverField<Content: View>(
        title: String,
        help: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            content()
            Text(help)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct TunnelEditor: View {
    @EnvironmentObject private var store: PersistenceStore
    @EnvironmentObject private var tunnelManager: TunnelManager
    @Environment(\.dismiss) private var dismiss
    @State private var tunnel: Tunnel
    @State private var browserURLWasEdited = false
    @State private var validationError: String?
    private let originalTunnel: Tunnel?

    init(tunnel: Tunnel?, initialSelection: SidebarSelection) {
        var draft = tunnel ?? Tunnel()
        if case .server(let serverID) = initialSelection, draft.serverID == nil {
            draft.serverID = serverID
        }
        self.originalTunnel = tunnel
        _tunnel = State(initialValue: draft)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(tunnel.name.isEmpty ? "Add Tunnel" : "Edit Tunnel")
                    .font(.title2.bold())
                Text("A tunnel maps one address on your Mac to one address that is reachable from the selected VPS/server.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            labeledField(
                title: "Tunnel name",
                help: "Human-readable name shown in the list, for example Grafana dev or Elasticsearch prod."
            ) {
                TextField("Grafana dev", text: $tunnel.name)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Server")
                    .font(.headline)
                Picker("Server", selection: $tunnel.serverID) {
                    Text("No server").tag(Optional<UUID>.none)
                    ForEach(store.config.servers) { server in
                        Text(server.name).tag(Optional(server.id))
                    }
                }
                Text(serverHelpText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            endpointCard(
                title: "Local endpoint on this Mac",
                subtitle: "This is what you will open locally. Keep host as 127.0.0.1 unless you intentionally want other devices on your network to use this tunnel."
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Use a random free local port on every connect", isOn: $tunnel.useRandomLocalPort)
                        .onChange(of: tunnel.useRandomLocalPort) { _, enabled in
                            validationError = nil
                            if enabled {
                                updateBrowserURLFromLocalEndpoint(force: true)
                            } else {
                                updateBrowserURLFromLocalEndpoint()
                            }
                        }

                    HStack(alignment: .top, spacing: 12) {
                        labeledField(title: "Local bind host", help: "Address on your Mac. Safe default: 127.0.0.1.") {
                            TextField("127.0.0.1", text: $tunnel.localBindHost)
                                .onChange(of: tunnel.localBindHost) { _, _ in
                                    validationError = nil
                                    updateBrowserURLFromLocalEndpoint()
                                }
                        }
                        labeledField(
                            title: "Local port",
                            help: tunnel.useRandomLocalPort
                                ? "Disabled in random mode. Tunnelist will choose a free port from \(PortAvailability.randomPortRange.lowerBound)-\(PortAvailability.randomPortRange.upperBound) when connecting."
                                : "Port opened on your Mac, for example 3000."
                        ) {
                            TextField("3000", value: $tunnel.localPort, format: .number.grouping(.never))
                                .disabled(tunnel.useRandomLocalPort)
                                .onChange(of: tunnel.localPort) { _, _ in
                                    validationError = nil
                                    updateBrowserURLFromLocalEndpoint()
                                }
                        }
                    }

                    if tunnel.useRandomLocalPort {
                        Text("Each new connection gets a free high port. The Open button will use the actual selected port after the tunnel connects.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let validationError {
                Label(validationError, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            endpointCard(
                title: "Remote endpoint reachable from the server",
                subtitle: "This is where SSH connects after logging into the selected server. Use 127.0.0.1 for services running on that VPS, or an internal DNS/IP reachable from it."
            ) {
                HStack(alignment: .top, spacing: 12) {
                    labeledField(title: "Remote host", help: "Address as seen from the VPS: 127.0.0.1, elastic.internal, 10.0.0.5, etc.") {
                        TextField("127.0.0.1", text: $tunnel.remoteHost)
                    }
                    labeledField(title: "Remote port", help: "Service port on the VPS/internal target, for example 3000, 5601, 9200.") {
                        TextField("3000", value: $tunnel.remotePort, format: .number.grouping(.never))
                    }
                }
            }

            endpointCard(
                title: "Browser URL",
                subtitle: tunnel.useRandomLocalPort
                    ? "In random-port mode Tunnelist opens localhost with the selected runtime port. You can still keep a path in this URL."
                    : "This is opened by the globe Open button. Usually it points to localhost plus the local port above."
            ) {
                labeledField(title: "URL opened from this Mac", help: browserURLHelpText) {
                    TextField("http://localhost:\(tunnel.localPort)", text: $tunnel.browserURL)
                        .onChange(of: tunnel.browserURL) { _, _ in
                            browserURLWasEdited = true
                        }
                }
            }

            Text(commandPreview)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 10) {
                Toggle("Auto connect when the app starts", isOn: $tunnel.autoConnect)
                Toggle("Open browser after manual connect", isOn: $tunnel.openAfterConnect)
                Toggle("Favorite", isOn: $tunnel.isFavorite)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save Tunnel") {
                    saveTunnel()
                }
                .buttonStyle(.borderedProminent)
                .disabled(tunnel.name.isEmpty || tunnel.serverID == nil)
            }
        }
        .padding(24)
        .frame(width: 720)
        .onAppear {
            if tunnel.browserURL == "http://localhost:3000" && tunnel.localPort != 3000 {
                updateBrowserURLFromLocalEndpoint(force: true)
            }
        }
    }

    private var selectedServer: Server? {
        guard let serverID = tunnel.serverID else { return nil }
        return store.config.servers.first { $0.id == serverID }
    }

    private var serverHelpText: String {
        guard let selectedServer else {
            return "Choose which VPS/server SSH should connect to before creating the local port forward."
        }
        return "SSH target: \(selectedServer.sshUser)@\(selectedServer.sshHost):\(selectedServer.sshPort)"
    }

    private var commandPreview: String {
        let server = selectedServer
        let destination = server.map { "\($0.sshUser)@\($0.sshHost)" } ?? "<ssh-user>@<server-host>"
        let sshPort = server.map { String($0.sshPort) } ?? "22"
        let localPort = tunnel.useRandomLocalPort ? "<random \(PortAvailability.randomPortRange.lowerBound)-\(PortAvailability.randomPortRange.upperBound)>" : String(tunnel.localPort)
        return "ssh -N -L \(tunnel.localBindHost):\(localPort):\(tunnel.remoteHost):\(tunnel.remotePort) -p \(sshPort) \(destination)"
    }

    private var browserURLHelpText: String {
        if tunnel.useRandomLocalPort {
            return "Example with path: http://localhost/d/grafana. The runtime port is inserted automatically on connect."
        }
        return "Example: http://localhost:3000 or http://localhost:3000/d/grafana."
    }

    private func updateBrowserURLFromLocalEndpoint(force: Bool = false) {
        guard force || browserURLWasEdited == false else { return }
        let host = tunnel.localBindHost == "127.0.0.1" ? "localhost" : tunnel.localBindHost
        if tunnel.useRandomLocalPort {
            if var components = URLComponents(string: tunnel.browserURL), components.scheme != nil {
                components.host = host
                components.port = nil
                tunnel.browserURL = components.string ?? "http://\(host)"
            } else {
                tunnel.browserURL = "http://\(host)"
            }
            return
        }
        tunnel.browserURL = "http://\(host):\(tunnel.localPort)"
    }

    private func saveTunnel() {
        if let error = localEndpointValidationError() {
            validationError = error
            return
        }
        if let error = browserURLValidationError() {
            validationError = error
            return
        }
        let shouldRestart = originalTunnel.map { tunnelManager.status(for: $0).isActive } ?? false
        store.upsertTunnel(tunnel)
        if shouldRestart {
            tunnelManager.restart(tunnel, server: store.server(for: tunnel))
        }
        dismiss()
    }

    private func localEndpointValidationError() -> String? {
        if tunnel.useRandomLocalPort == false {
            if let duplicate = store.config.tunnels.first(where: {
                $0.id != tunnel.id &&
                $0.useRandomLocalPort == false &&
                $0.localBindHost == tunnel.localBindHost &&
                $0.localPort == tunnel.localPort
            }) {
                return "Another tunnel already uses \(tunnel.localBindHost):\(tunnel.localPort): \(duplicate.name). Pick another local port."
            }
            if originalTunnelIsActiveWithSameLocalEndpoint {
                return nil
            }
            return PortAvailability.check(host: tunnel.localBindHost, port: tunnel.localPort)
        }
        return nil
    }

    private func browserURLValidationError() -> String? {
        let value = tunnel.browserURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.isEmpty == false else {
            return "Browser URL is required."
        }
        guard let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              components.host?.isEmpty == false else {
            return "Browser URL must use http:// or https://."
        }
        return nil
    }

    private var originalTunnelIsActiveWithSameLocalEndpoint: Bool {
        guard let originalTunnel else { return false }
        guard tunnelManager.status(for: originalTunnel).isActive else { return false }
        return originalTunnel.localBindHost == tunnel.localBindHost && originalTunnel.localPort == tunnel.localPort
    }

    @ViewBuilder
    private func endpointCard<Content: View>(
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func labeledField<Content: View>(
        title: String,
        help: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            content()
            Text(help)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FolderEditor: View {
    @EnvironmentObject private var store: PersistenceStore
    @Environment(\.dismiss) private var dismiss
    @State private var folder: TunnelFolder

    init(folder: TunnelFolder?) {
        _folder = State(initialValue: folder ?? TunnelFolder(name: "Observability"))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(folder.name.isEmpty ? "Add Folder" : "Edit Folder")
                .font(.title2.bold())
            TextField("Folder name", text: $folder.name)
            List(store.config.tunnels) { tunnel in
                Toggle(tunnel.name, isOn: Binding(
                    get: { folder.tunnelIDs.contains(tunnel.id) },
                    set: { isOn in
                        if isOn {
                            if folder.tunnelIDs.contains(tunnel.id) == false {
                                folder.tunnelIDs.append(tunnel.id)
                            }
                        } else {
                            folder.tunnelIDs.removeAll { $0 == tunnel.id }
                        }
                    }
                ))
            }
            .frame(height: 220)

            HStack {
                if store.config.folders.contains(where: { $0.id == folder.id }) {
                    Button("Delete Folder", role: .destructive) {
                        store.deleteFolder(folder)
                        dismiss()
                    }
                }
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Save Folder") {
                    store.upsertFolder(folder)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(folder.name.isEmpty)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}

struct TunnelLogView: View {
    @EnvironmentObject private var store: PersistenceStore
    @EnvironmentObject private var tunnelManager: TunnelManager
    @Environment(\.dismiss) private var dismiss
    let tunnel: Tunnel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tunnel.name)
                        .font(.title2.bold())
                    Text(routeText)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StatusBadge(status: runtime.status)
            }

            if let error = runtime.lastError {
                Text(error)
                    .foregroundStyle(.red)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            ScrollView {
                Text(runtime.log.isEmpty ? "No SSH output yet." : runtime.log)
                    .font(.caption.monospaced())
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(12)
            }
            .frame(width: 680, height: 320)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
            )

            HStack {
                Button("Copy Log") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(runtime.log, forType: .string)
                }
                Spacer()
                Button("Close") { dismiss() }
            }
        }
        .padding(24)
    }

    private var runtime: TunnelRuntime {
        tunnelManager.runtime(for: tunnel)
    }

    private var routeText: String {
        let serverName = store.server(for: tunnel)?.name ?? "No server"
        return "\(serverName): \(tunnelManager.displayLocalEndpoint(for: tunnel)) -> \(tunnel.remoteHost):\(tunnel.remotePort)"
    }
}

struct MenuBarPanel: View {
    @EnvironmentObject private var store: PersistenceStore
    @EnvironmentObject private var tunnelManager: TunnelManager
    let openWindow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("tunnelist")
                    .font(.headline)
                Spacer()
                Text("\(connectedCount) connected")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.green.opacity(0.12), in: Capsule())
            }

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(store.config.servers) { server in
                        Text(server.name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ForEach(store.config.tunnels.filter { $0.serverID == server.id }) { tunnel in
                            MenuBarTunnelRow(tunnel: tunnel)
                        }
                    }
                    let noServer = store.config.tunnels.filter { $0.serverID == nil }
                    if noServer.isEmpty == false {
                        Text("No server")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        ForEach(noServer) { tunnel in
                            MenuBarTunnelRow(tunnel: tunnel)
                        }
                    }
                }
            }
            .frame(maxHeight: 360)

            Divider()

            HStack {
                Button("Connect all") {
                    for tunnel in store.config.tunnels {
                        tunnelManager.connect(tunnel, server: store.server(for: tunnel))
                    }
                }
                Button("Disconnect all") {
                    tunnelManager.disconnectAll()
                }
                Button("Open window") {
                    openWindow()
                }
            }
            HStack {
                Button("Preferences") { openWindow() }
                Spacer()
                Button("Quit tunnelist") {
                    tunnelManager.disconnectAll()
                    NSApp.terminate(nil)
                }
            }
            .font(.caption)
        }
        .padding(16)
        .frame(width: 460)
    }

    private var connectedCount: Int {
        store.config.tunnels.filter { tunnelManager.status(for: $0) == .connected }.count
    }
}

struct MenuBarTunnelRow: View {
    @EnvironmentObject private var store: PersistenceStore
    @EnvironmentObject private var tunnelManager: TunnelManager
    let tunnel: Tunnel

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tunnel.name)
                    .font(.subheadline.weight(.medium))
                Text(tunnelManager.browserURL(for: tunnel).replacingOccurrences(of: "http://", with: ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            StatusBadge(status: tunnelManager.status(for: tunnel))
            Button {
                if let url = tunnelManager.safeBrowserURL(for: tunnel) {
                    NSWorkspace.shared.open(url)
                }
            } label: {
                Label("Open", systemImage: "globe")
            }
            .disabled(tunnelManager.status(for: tunnel) != .connected || tunnelManager.safeBrowserURL(for: tunnel) == nil)
            Toggle("", isOn: Binding(
                get: { tunnelManager.status(for: tunnel).isActive },
                set: { _ in tunnelManager.toggle(tunnel, server: store.server(for: tunnel)) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
        }
        .padding(8)
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
        )
    }
}

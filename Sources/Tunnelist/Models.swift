import Foundation

struct TunnelConfig: Codable, Equatable {
    var servers: [Server]
    var tunnels: [Tunnel]
    var folders: [TunnelFolder]
    var settings: AppSettings

    static let empty = TunnelConfig(
        servers: [],
        tunnels: [],
        folders: [],
        settings: AppSettings()
    )
}

struct Server: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var sshHost: String
    var sshUser: String
    var sshPort: Int
    var privateKeyPath: String

    init(
        id: UUID = UUID(),
        name: String = "",
        sshHost: String = "",
        sshUser: String = NSUserName(),
        sshPort: Int = 22,
        privateKeyPath: String = ""
    ) {
        self.id = id
        self.name = name
        self.sshHost = sshHost
        self.sshUser = sshUser
        self.sshPort = sshPort
        self.privateKeyPath = privateKeyPath
    }
}

struct Tunnel: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var serverID: UUID?
    var localBindHost: String
    var localPort: Int
    var remoteHost: String
    var remotePort: Int
    var browserURL: String
    var autoConnect: Bool
    var openAfterConnect: Bool
    var isFavorite: Bool

    init(
        id: UUID = UUID(),
        name: String = "",
        serverID: UUID? = nil,
        localBindHost: String = "127.0.0.1",
        localPort: Int = 3000,
        remoteHost: String = "127.0.0.1",
        remotePort: Int = 3000,
        browserURL: String = "http://localhost:3000",
        autoConnect: Bool = false,
        openAfterConnect: Bool = false,
        isFavorite: Bool = false
    ) {
        self.id = id
        self.name = name
        self.serverID = serverID
        self.localBindHost = localBindHost
        self.localPort = localPort
        self.remoteHost = remoteHost
        self.remotePort = remotePort
        self.browserURL = browserURL
        self.autoConnect = autoConnect
        self.openAfterConnect = openAfterConnect
        self.isFavorite = isFavorite
    }
}

struct TunnelFolder: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var tunnelIDs: [UUID]

    init(id: UUID = UUID(), name: String = "", tunnelIDs: [UUID] = []) {
        self.id = id
        self.name = name
        self.tunnelIDs = tunnelIDs
    }
}

struct AppSettings: Codable, Equatable {
    var showMenuBarIcon: Bool = true
    var showDockIcon: Bool = true
    var keepRunningAfterWindowClose: Bool = true
    var launchAtLogin: Bool = false
    var autoConnectOnAppStart: Bool = false
}

enum TunnelStatus: String, Codable {
    case disconnected = "Disconnected"
    case connecting = "Connecting"
    case connected = "Connected"
    case failed = "Failed"

    var isActive: Bool {
        self == .connecting || self == .connected
    }
}

struct TunnelRuntime: Equatable {
    var status: TunnelStatus = .disconnected
    var log: String = ""
    var startedAt: Date?
    var lastError: String?
}

enum SidebarSelection: Hashable {
    case all
    case favorites
    case ungrouped
    case server(UUID)
    case folder(UUID)
    case settings
}

enum EditorSheet: Identifiable {
    case server(Server?)
    case tunnel(Tunnel?)
    case folder(TunnelFolder?)
    case log(Tunnel)

    var id: String {
        switch self {
        case .server(let server): "server-\(server?.id.uuidString ?? "new")"
        case .tunnel(let tunnel): "tunnel-\(tunnel?.id.uuidString ?? "new")"
        case .folder(let folder): "folder-\(folder?.id.uuidString ?? "new")"
        case .log(let tunnel): "log-\(tunnel.id.uuidString)"
        }
    }
}

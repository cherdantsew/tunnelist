import Foundation

struct TunnelConfig: Codable, Equatable, Sendable {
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

struct Server: Codable, Identifiable, Hashable, Sendable {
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
        sshUser: String = "",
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

struct Tunnel: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var name: String
    var serverID: UUID?
    var localBindHost: String
    var localPort: Int
    var useRandomLocalPort: Bool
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
        useRandomLocalPort: Bool = false,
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
        self.useRandomLocalPort = useRandomLocalPort
        self.remoteHost = remoteHost
        self.remotePort = remotePort
        self.browserURL = browserURL
        self.autoConnect = autoConnect
        self.openAfterConnect = openAfterConnect
        self.isFavorite = isFavorite
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case serverID
        case localBindHost
        case localPort
        case useRandomLocalPort
        case remoteHost
        case remotePort
        case browserURL
        case autoConnect
        case openAfterConnect
        case isFavorite
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        serverID = try container.decodeIfPresent(UUID.self, forKey: .serverID)
        localBindHost = try container.decode(String.self, forKey: .localBindHost)
        localPort = try container.decode(Int.self, forKey: .localPort)
        useRandomLocalPort = try container.decodeIfPresent(Bool.self, forKey: .useRandomLocalPort) ?? false
        remoteHost = try container.decode(String.self, forKey: .remoteHost)
        remotePort = try container.decode(Int.self, forKey: .remotePort)
        browserURL = try container.decode(String.self, forKey: .browserURL)
        autoConnect = try container.decode(Bool.self, forKey: .autoConnect)
        openAfterConnect = try container.decode(Bool.self, forKey: .openAfterConnect)
        isFavorite = try container.decode(Bool.self, forKey: .isFavorite)
    }
}

struct TunnelFolder: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var name: String
    var tunnelIDs: [UUID]

    init(id: UUID = UUID(), name: String = "", tunnelIDs: [UUID] = []) {
        self.id = id
        self.name = name
        self.tunnelIDs = tunnelIDs
    }
}

struct AppSettings: Codable, Equatable, Sendable {
    var showMenuBarIcon: Bool = true
    var showDockIcon: Bool = true
    var keepRunningAfterWindowClose: Bool = true
    var launchAtLogin: Bool = false
    var autoConnectOnAppStart: Bool = false
    var enableProcessKillActions: Bool = false

    private enum CodingKeys: String, CodingKey {
        case showMenuBarIcon
        case showDockIcon
        case keepRunningAfterWindowClose
        case launchAtLogin
        case autoConnectOnAppStart
        case enableProcessKillActions
    }

    init(
        showMenuBarIcon: Bool = true,
        showDockIcon: Bool = true,
        keepRunningAfterWindowClose: Bool = true,
        launchAtLogin: Bool = false,
        autoConnectOnAppStart: Bool = false,
        enableProcessKillActions: Bool = false
    ) {
        self.showMenuBarIcon = showMenuBarIcon
        self.showDockIcon = showDockIcon
        self.keepRunningAfterWindowClose = keepRunningAfterWindowClose
        self.launchAtLogin = launchAtLogin
        self.autoConnectOnAppStart = autoConnectOnAppStart
        self.enableProcessKillActions = enableProcessKillActions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        showMenuBarIcon = try container.decodeIfPresent(Bool.self, forKey: .showMenuBarIcon) ?? true
        showDockIcon = try container.decodeIfPresent(Bool.self, forKey: .showDockIcon) ?? true
        keepRunningAfterWindowClose = try container.decodeIfPresent(Bool.self, forKey: .keepRunningAfterWindowClose) ?? true
        launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        autoConnectOnAppStart = try container.decodeIfPresent(Bool.self, forKey: .autoConnectOnAppStart) ?? false
        enableProcessKillActions = try container.decodeIfPresent(Bool.self, forKey: .enableProcessKillActions) ?? false
    }
}

enum TunnelStatus: String, Codable, Sendable {
    case disconnected = "Disconnected"
    case connecting = "Connecting"
    case connected = "Connected"
    case failed = "Failed"

    var isActive: Bool {
        self == .connecting || self == .connected
    }
}

struct TunnelRuntime: Equatable, Sendable {
    var status: TunnelStatus = .disconnected
    var log: String = ""
    var startedAt: Date?
    var lastError: String?
    var portConflict: PortConflict?
    var activeLocalHost: String?
    var activeLocalPort: Int?
    var activeBrowserURL: String?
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

enum ConnectionTestStatus: Equatable, Sendable {
    case idle
    case testing
    case success(String)
    case failure(String)

    var message: String? {
        switch self {
        case .idle:
            nil
        case .testing:
            "Testing SSH connection..."
        case .success(let message), .failure(let message):
            message
        }
    }
}

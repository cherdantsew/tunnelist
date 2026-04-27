import Foundation

@MainActor
final class PersistenceStore: ObservableObject {
    @Published private(set) var config: TunnelConfig

    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let directory = support.appending(path: "tunnelist", directoryHint: .isDirectory)
        self.fileURL = directory.appending(path: "config.json")
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? decoder.decode(TunnelConfig.self, from: data) {
            self.config = decoded
        } else {
            self.config = .empty
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? saveConfig(.empty)
        }
    }

    var configPath: String {
        fileURL.path(percentEncoded: false)
    }

    func save() {
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? saveConfig(config)
    }

    func upsertServer(_ server: Server) {
        if let index = config.servers.firstIndex(where: { $0.id == server.id }) {
            config.servers[index] = server
        } else {
            config.servers.append(server)
        }
        save()
    }

    func deleteServer(_ server: Server) {
        let tunnelIDs = Set(config.tunnels.filter { $0.serverID == server.id }.map(\.id))
        config.servers.removeAll { $0.id == server.id }
        config.tunnels.removeAll { tunnelIDs.contains($0.id) }
        for index in config.folders.indices {
            config.folders[index].tunnelIDs.removeAll { tunnelIDs.contains($0) }
        }
        save()
    }

    func upsertTunnel(_ tunnel: Tunnel) {
        if let index = config.tunnels.firstIndex(where: { $0.id == tunnel.id }) {
            config.tunnels[index] = tunnel
        } else {
            config.tunnels.append(tunnel)
        }
        save()
    }

    func deleteTunnel(_ tunnel: Tunnel) {
        config.tunnels.removeAll { $0.id == tunnel.id }
        for index in config.folders.indices {
            config.folders[index].tunnelIDs.removeAll { $0 == tunnel.id }
        }
        save()
    }

    func upsertFolder(_ folder: TunnelFolder) {
        if let index = config.folders.firstIndex(where: { $0.id == folder.id }) {
            config.folders[index] = folder
        } else {
            config.folders.append(folder)
        }
        save()
    }

    func deleteFolder(_ folder: TunnelFolder) {
        config.folders.removeAll { $0.id == folder.id }
        save()
    }

    func updateSettings(_ settings: AppSettings) {
        config.settings = settings
        save()
    }

    func server(for tunnel: Tunnel) -> Server? {
        guard let serverID = tunnel.serverID else { return nil }
        return config.servers.first { $0.id == serverID }
    }

    func tunnels(for selection: SidebarSelection) -> [Tunnel] {
        switch selection {
        case .all:
            return config.tunnels
        case .favorites:
            return config.tunnels.filter(\.isFavorite)
        case .ungrouped:
            let grouped = Set(config.folders.flatMap(\.tunnelIDs))
            return config.tunnels.filter { !grouped.contains($0.id) }
        case .server(let id):
            return config.tunnels.filter { $0.serverID == id }
        case .folder(let id):
            guard let folder = config.folders.first(where: { $0.id == id }) else { return [] }
            let ids = Set(folder.tunnelIDs)
            return config.tunnels.filter { ids.contains($0.id) }
        case .settings:
            return []
        }
    }

    func addSampleData() {
        let dev = Server(name: "dev", sshHost: "203.0.113.12", sshUser: "deploy", privateKeyPath: "~/.ssh/dev_ed25519")
        let prod = Server(name: "prod", sshHost: "198.51.100.5", sshUser: "deploy", privateKeyPath: "~/.ssh/prod_ed25519")
        let grafana = Tunnel(name: "Grafana dev", serverID: dev.id, localPort: 3000, remotePort: 3000, browserURL: "http://localhost:3000", autoConnect: true)
        let elastic = Tunnel(name: "Elasticsearch dev", serverID: dev.id, localPort: 9200, remoteHost: "elastic.internal", remotePort: 9200, browserURL: "http://localhost:9200", autoConnect: true)
        let kibana = Tunnel(name: "Kibana prod", serverID: prod.id, localPort: 5602, remotePort: 5601, browserURL: "http://localhost:5602")
        let folder = TunnelFolder(name: "Observability", tunnelIDs: [grafana.id, elastic.id, kibana.id])
        config.servers = [dev, prod]
        config.tunnels = [grafana, elastic, kibana]
        config.folders = [folder]
        save()
    }

    private func saveConfig(_ config: TunnelConfig) throws {
        let data = try encoder.encode(config)
        try data.write(to: fileURL, options: [.atomic])
    }
}

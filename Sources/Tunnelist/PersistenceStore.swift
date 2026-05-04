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

    func privateKeyIssue(for server: Server) -> String? {
        let path = server.privateKeyPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if path.isEmpty {
            return "Private key is missing. Open Edit Server and choose a private key."
        }
        let expanded = NSString(string: path).expandingTildeInPath
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: expanded, isDirectory: &isDirectory), isDirectory.boolValue == false else {
            return "Private key file was not found. Open Edit Server and choose a private key."
        }
        guard FileManager.default.isReadableFile(atPath: expanded) else {
            return "Private key file is not readable. Check file permissions or choose another key."
        }
        return nil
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

    func exportConfig(to destinationURL: URL) throws {
        let data = try encoder.encode(redactedConfigForExport())
        try data.write(to: destinationURL, options: [.atomic])
    }

    func importConfig(from sourceURL: URL) throws -> [String] {
        let data = try Data(contentsOf: sourceURL)
        let imported = try decoder.decode(TunnelConfig.self, from: data)
        config = imported
        save()
        return config.servers.compactMap { server in
            privateKeyIssue(for: server).map { "\(server.name): \($0)" }
        }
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

    private func saveConfig(_ config: TunnelConfig) throws {
        let data = try encoder.encode(config)
        try data.write(to: fileURL, options: [.atomic])
    }

    private func redactedConfigForExport() -> TunnelConfig {
        var exported = config
        for index in exported.servers.indices {
            exported.servers[index].privateKeyPath = ""
        }
        return exported
    }
}

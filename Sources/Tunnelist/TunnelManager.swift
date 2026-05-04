import AppKit
import Foundation

private enum SSHRunResult: Sendable {
    case success
    case failure(String)
}

private func runSSH(arguments: [String]) -> SSHRunResult {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
    process.arguments = arguments

    let outputPipe = Pipe()
    let errorPipe = Pipe()
    process.standardOutput = outputPipe
    process.standardError = errorPipe

    do {
        try process.run()
        process.waitUntilExit()
        let output = outputPipe.fileHandleForReading.readDataToEndOfFile()
        let error = errorPipe.fileHandleForReading.readDataToEndOfFile()
        let text = [
            String(data: output, encoding: .utf8),
            String(data: error, encoding: .utf8)
        ]
        .compactMap { $0 }
        .joined(separator: "\n")
        .trimmingCharacters(in: .whitespacesAndNewlines)

        return process.terminationStatus == 0 ? .success : .failure(text.isEmpty ? "ssh exited with status \(process.terminationStatus)" : text)
    } catch {
        return .failure("Failed to start ssh: \(error.localizedDescription)")
    }
}

@MainActor
final class TunnelManager: ObservableObject {
    @Published private(set) var runtimes: [UUID: TunnelRuntime] = [:]
    @Published private(set) var serverTests: [UUID: ConnectionTestStatus] = [:]

    private var processes: [UUID: Process] = [:]
    private var pipes: [UUID: [Pipe]] = [:]
    private var localEndpoints: [UUID: (host: String, port: Int)] = [:]

    func runtime(for tunnel: Tunnel) -> TunnelRuntime {
        runtimes[tunnel.id] ?? TunnelRuntime()
    }

    func status(for tunnel: Tunnel) -> TunnelStatus {
        runtime(for: tunnel).status
    }

    func connect(_ tunnel: Tunnel, server: Server?, openBrowserOnSuccess: Bool = true) {
        guard status(for: tunnel).isActive == false else { return }
        guard let server else {
            setFailed(tunnel.id, "No server selected for this tunnel.")
            return
        }
        guard FileManager.default.isReadableFile(atPath: expandedPath(server.privateKeyPath)) else {
            setFailed(tunnel.id, "Private key is not readable: \(server.privateKeyPath)")
            return
        }

        let localHost = tunnel.localBindHost
        let localPort: Int
        if tunnel.useRandomLocalPort {
            guard let randomPort = PortAvailability.randomFreePort(host: localHost) else {
                setFailed(tunnel.id, "Could not find a free local port in \(PortAvailability.randomPortRange.lowerBound)-\(PortAvailability.randomPortRange.upperBound).")
                return
            }
            localPort = randomPort
        } else {
            localPort = tunnel.localPort
        }

        if let portError = PortAvailability.check(host: localHost, port: localPort) {
            setFailed(tunnel.id, portError, portConflict: PortAvailability.conflict(host: localHost, port: localPort))
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        process.arguments = sshArguments(tunnel: tunnel, server: server, localPort: localPort)

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe
        pipes[tunnel.id] = [outputPipe, errorPipe]

        outputPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard data.isEmpty == false, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in self?.appendLog(tunnel.id, text) }
        }
        errorPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard data.isEmpty == false, let text = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in self?.appendLog(tunnel.id, text) }
        }

        process.terminationHandler = { [weak self] terminated in
            Task { @MainActor in
                self?.handleTermination(tunnelID: tunnel.id, status: terminated.terminationStatus)
            }
        }

        runtimes[tunnel.id] = TunnelRuntime(
            status: .connecting,
            log: "$ /usr/bin/ssh \(redactedSSHArguments(tunnel: tunnel, server: server, localPort: localPort).joined(separator: " "))\n",
            startedAt: Date(),
            lastError: nil,
            activeLocalHost: localHost,
            activeLocalPort: localPort,
            activeBrowserURL: browserURL(for: tunnel, localHost: localHost, localPort: localPort)
        )

        do {
            try process.run()
            processes[tunnel.id] = process
            localEndpoints[tunnel.id] = (localHost, localPort)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                guard let self, self.processes[tunnel.id]?.isRunning == true else { return }
                var runtime = self.runtime(for: tunnel)
                if runtime.status == .connecting {
                    runtime.status = .connected
                    self.runtimes[tunnel.id] = runtime
                    if openBrowserOnSuccess, tunnel.openAfterConnect, let url = self.safeBrowserURL(for: tunnel) {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        } catch {
            setFailed(tunnel.id, "Failed to start ssh: \(error.localizedDescription)")
        }
    }

    func disconnect(_ tunnel: Tunnel) {
        disconnect(tunnel.id)
    }

    func disconnect(_ tunnelID: UUID) {
        guard let process = processes[tunnelID] else {
            setDisconnected(tunnelID)
            return
        }
        process.terminate()
        cleanup(tunnelID)
        setDisconnected(tunnelID)
    }

    func disconnectAll() {
        for tunnelID in Array(processes.keys) {
            disconnect(tunnelID)
        }
    }

    func restart(_ tunnel: Tunnel, server: Server?) {
        disconnect(tunnel.id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.connect(tunnel, server: server, openBrowserOnSuccess: false)
        }
    }

    func toggle(_ tunnel: Tunnel, server: Server?) {
        if status(for: tunnel).isActive {
            disconnect(tunnel)
        } else {
            connect(tunnel, server: server)
        }
    }

    func killPortOwner(for tunnel: Tunnel) {
        let conflict = runtime(for: tunnel).portConflict ?? PortAvailability.conflict(host: tunnel.localBindHost, port: tunnel.localPort)
        guard let conflict, let pid = conflict.pid else {
            setFailed(tunnel.id, "No process ID was found for local port \(tunnel.localPort).")
            return
        }

        let kill = Process()
        kill.executableURL = URL(fileURLWithPath: "/bin/kill")
        kill.arguments = ["-TERM", String(pid)]

        do {
            try kill.run()
            kill.waitUntilExit()
            if kill.terminationStatus == 0 {
                var runtime = runtime(for: tunnel)
                runtime.status = .disconnected
                runtime.portConflict = nil
                runtime.lastError = "Sent SIGTERM to \(conflict.ownerDescription). Try connecting the tunnel again."
                runtime.log += runtime.lastError.map { $0 + "\n" } ?? ""
                runtimes[tunnel.id] = runtime
            } else {
                setFailed(tunnel.id, "Could not kill \(conflict.ownerDescription). macOS returned status \(kill.terminationStatus).", portConflict: conflict)
            }
        } catch {
            setFailed(tunnel.id, "Could not kill \(conflict.ownerDescription): \(error.localizedDescription)", portConflict: conflict)
        }
    }

    func testConnection(_ server: Server) {
        guard FileManager.default.isReadableFile(atPath: expandedPath(server.privateKeyPath)) else {
            serverTests[server.id] = .failure("Private key is not readable: \(server.privateKeyPath)")
            return
        }

        serverTests[server.id] = .testing
        let arguments = testConnectionArguments(server: server)
        let serverID = server.id

        Task.detached {
            let result = runSSH(arguments: arguments)
            await MainActor.run {
                switch result {
                case .success:
                    self.serverTests[serverID] = .success("Connection successful. SSH login works for this server.")
                case .failure(let message):
                    self.serverTests[serverID] = .failure(self.friendlyError(from: message, fallback: message))
                }
            }
        }
    }

    func browserURL(for tunnel: Tunnel) -> String {
        runtime(for: tunnel).activeBrowserURL ?? browserURL(for: tunnel, localHost: tunnel.localBindHost, localPort: tunnel.localPort)
    }

    func safeBrowserURL(for tunnel: Tunnel) -> URL? {
        let urlString = browserURL(for: tunnel)
        guard let components = URLComponents(string: urlString),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let url = components.url else {
            return nil
        }
        return url
    }

    func displayLocalEndpoint(for tunnel: Tunnel) -> String {
        let runtime = runtime(for: tunnel)
        if let activeHost = runtime.activeLocalHost, let activePort = runtime.activeLocalPort {
            return "\(activeHost):\(activePort)"
        }
        if tunnel.useRandomLocalPort {
            return "\(tunnel.localBindHost):random"
        }
        return "\(tunnel.localBindHost):\(tunnel.localPort)"
    }

    func sshArguments(tunnel: Tunnel, server: Server, localPort: Int? = nil) -> [String] {
        let selectedLocalPort = localPort ?? tunnel.localPort
        return [
            "-N",
            "-o", "ExitOnForwardFailure=yes",
            "-o", "ServerAliveInterval=30",
            "-o", "ServerAliveCountMax=3",
            "-L", "\(tunnel.localBindHost):\(selectedLocalPort):\(tunnel.remoteHost):\(tunnel.remotePort)",
            "-i", expandedPath(server.privateKeyPath),
            "-p", String(server.sshPort),
            "\(server.sshUser)@\(server.sshHost)"
        ]
    }

    func redactedSSHArguments(tunnel: Tunnel, server: Server, localPort: Int? = nil) -> [String] {
        let selectedLocalPort = localPort ?? tunnel.localPort
        return [
            "-N",
            "-o", "ExitOnForwardFailure=yes",
            "-o", "ServerAliveInterval=30",
            "-o", "ServerAliveCountMax=3",
            "-L", "\(tunnel.localBindHost):\(selectedLocalPort):\(tunnel.remoteHost):\(tunnel.remotePort)",
            "-i", "<private-key>",
            "-p", String(server.sshPort),
            "\(server.sshUser)@<server-host>"
        ]
    }

    func testStatus(for server: Server) -> ConnectionTestStatus {
        serverTests[server.id] ?? .idle
    }

    private func testConnectionArguments(server: Server) -> [String] {
        [
            "-T",
            "-o", "BatchMode=yes",
            "-o", "ConnectTimeout=8",
            "-o", "ServerAliveInterval=5",
            "-o", "ServerAliveCountMax=1",
            "-i", expandedPath(server.privateKeyPath),
            "-p", String(server.sshPort),
            "\(server.sshUser)@\(server.sshHost)",
            "true"
        ]
    }

    private func expandedPath(_ path: String) -> String {
        NSString(string: path).expandingTildeInPath
    }

    private func browserURL(for tunnel: Tunnel, localHost: String, localPort: Int) -> String {
        let browserHost = localHost == "127.0.0.1" ? "localhost" : localHost
        guard var components = URLComponents(string: tunnel.browserURL), components.scheme != nil else {
            return "http://\(browserHost):\(localPort)"
        }
        components.host = browserHost
        components.port = localPort
        return components.string ?? "http://\(browserHost):\(localPort)"
    }

    private func appendLog(_ tunnelID: UUID, _ text: String) {
        var runtime = runtimes[tunnelID] ?? TunnelRuntime()
        runtime.log += text
        runtimes[tunnelID] = runtime
    }

    private func setFailed(_ tunnelID: UUID, _ message: String, portConflict: PortConflict? = nil) {
        cleanup(tunnelID)
        var runtime = runtimes[tunnelID] ?? TunnelRuntime()
        runtime.status = .failed
        runtime.lastError = message
        runtime.portConflict = portConflict
        runtime.activeLocalHost = nil
        runtime.activeLocalPort = nil
        runtime.activeBrowserURL = nil
        runtime.log += message + "\n"
        runtimes[tunnelID] = runtime
    }

    private func setDisconnected(_ tunnelID: UUID) {
        var runtime = runtimes[tunnelID] ?? TunnelRuntime()
        runtime.status = .disconnected
        runtime.portConflict = nil
        runtime.activeLocalHost = nil
        runtime.activeLocalPort = nil
        runtime.activeBrowserURL = nil
        runtimes[tunnelID] = runtime
    }

    private func handleTermination(tunnelID: UUID, status: Int32) {
        let endpoint = localEndpoints[tunnelID]
        cleanup(tunnelID)
        var runtime = runtimes[tunnelID] ?? TunnelRuntime()
        if runtime.status == .disconnected {
            runtimes[tunnelID] = runtime
            return
        }
        if status == 0 {
            runtime.status = .disconnected
        } else {
            runtime.status = .failed
            let conflict = endpoint.flatMap { PortAvailability.conflict(host: $0.host, port: $0.port) }
            runtime.portConflict = conflict
            runtime.lastError = friendlyError(from: runtime.log, fallback: "ssh exited with status \(status)", portConflict: conflict)
            runtime.log += "ssh exited with status \(status)\n"
        }
        runtimes[tunnelID] = runtime
    }

    private func friendlyError(from log: String, fallback: String, portConflict: PortConflict? = nil) -> String {
        let lowercased = log.lowercased()
        if lowercased.contains("address already in use") || lowercased.contains("cannot listen to port") {
            if let portConflict {
                return portConflict.message
            }
            return "Local port is already in use. Change the local port or stop the conflicting process."
        }
        if lowercased.contains("permission denied") {
            return "SSH authentication failed. Check user, private key, passphrase, and server access."
        }
        if lowercased.contains("host key verification failed") || lowercased.contains("no hostkey alg") {
            return "SSH host key verification failed. Connect once in Terminal or update known_hosts."
        }
        if lowercased.contains("could not resolve hostname") {
            return "SSH host could not be resolved. Check the server host/IP."
        }
        if lowercased.contains("connection refused") {
            return "SSH connection was refused. Check host, SSH port, and firewall rules."
        }
        if lowercased.contains("operation timed out") || lowercased.contains("connection timed out") {
            return "SSH connection timed out. Check network access and firewall rules."
        }
        return fallback
    }

    private func cleanup(_ tunnelID: UUID) {
        processes.removeValue(forKey: tunnelID)
        localEndpoints.removeValue(forKey: tunnelID)
        pipes[tunnelID]?.forEach {
            $0.fileHandleForReading.readabilityHandler = nil
        }
        pipes.removeValue(forKey: tunnelID)
    }
}

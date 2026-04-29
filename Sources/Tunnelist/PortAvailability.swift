import Darwin
import Foundation

struct PortConflict: Equatable, Sendable {
    let host: String
    let port: Int
    let pid: Int32?
    let processName: String?
    let executablePath: String?
    let listenerName: String?
    let isLikelyTunnel: Bool

    var ownerDescription: String {
        var parts = [String]()
        if let processName, processName.isEmpty == false {
            parts.append(processName)
        } else {
            parts.append("unknown process")
        }
        if let pid {
            parts.append("PID \(pid)")
        }
        if let executablePath, executablePath != processName {
            parts.append(executablePath)
        }
        if isLikelyTunnel {
            parts.append("likely an existing SSH tunnel")
        }
        if let listenerName {
            parts.append(listenerName)
        }
        return parts.joined(separator: ", ")
    }

    var message: String {
        "Local port \(port) on \(host) is already in use on this Mac. Current listener: \(ownerDescription). Pick another local port before saving or connecting this tunnel."
    }
}

enum PortAvailability {
    static let randomPortRange = 49152...65535

    static func check(host: String, port: Int) -> String? {
        guard (1...65535).contains(port) else {
            return "Local port must be between 1 and 65535."
        }

        let normalizedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let address = socketAddress(host: normalizedHost, port: port) else {
            return "Local bind host must be an IPv4 address such as 127.0.0.1. Use 127.0.0.1 unless you intentionally expose the tunnel."
        }

        if listenerExists(at: address) {
            return conflict(host: normalizedHost, port: port)?.message ?? occupiedMessage(host: normalizedHost, port: port)
        }

        let bindSocket = socket(AF_INET, SOCK_STREAM, 0)
        guard bindSocket >= 0 else {
            return "Could not create a socket to validate local port \(port)."
        }
        defer { close(bindSocket) }

        var bindAddress = address

        let bindResult = withUnsafePointer(to: &bindAddress) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(bindSocket, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        if bindResult == 0 {
            return nil
        }

        if errno == EADDRINUSE {
            return conflict(host: normalizedHost, port: port)?.message ?? occupiedMessage(host: normalizedHost, port: port)
        }

        return "Local port \(port) cannot be used: \(String(cString: strerror(errno)))."
    }

    static func randomFreePort(host: String, attempts: Int = 80) -> Int? {
        let candidates = Array(randomPortRange).shuffled().prefix(attempts)
        for port in candidates where check(host: host, port: port) == nil {
            return port
        }

        return randomPortRange.first { check(host: host, port: $0) == nil }
    }

    static func conflict(host: String, port: Int) -> PortConflict? {
        guard (1...65535).contains(port) else { return nil }
        let displayHost = normalizedDisplayHost(host)
        guard let owner = portOwner(host: displayHost, port: port) ?? portOwner(host: nil, port: port) else {
            return nil
        }
        return owner
    }

    private static func socketAddress(host: String, port: Int) -> sockaddr_in? {
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = UInt16(port).bigEndian

        let probeHost: String
        if host.isEmpty || host == "localhost" || host == "0.0.0.0" {
            probeHost = "127.0.0.1"
        } else {
            probeHost = host
        }

        guard inet_pton(AF_INET, probeHost, &address.sin_addr) == 1 else {
            return nil
        }
        return address
    }

    private static func listenerExists(at address: sockaddr_in) -> Bool {
        let connectSocket = socket(AF_INET, SOCK_STREAM, 0)
        guard connectSocket >= 0 else { return false }
        defer { close(connectSocket) }

        var probeAddress = address
        let result = withUnsafePointer(to: &probeAddress) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(connectSocket, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        return result == 0
    }

    private static func occupiedMessage(host: String, port: Int) -> String {
        let displayHost = normalizedDisplayHost(host)
        let owner = conflict(host: displayHost, port: port)?.ownerDescription
        let ownerText = owner.map { " Current listener: \($0)." } ?? " Current listener could not be identified by lsof."
        return "Local port \(port) on \(displayHost) is already in use on this Mac.\(ownerText) Pick another local port before saving or connecting this tunnel."
    }

    private static func normalizedDisplayHost(_ host: String) -> String {
        host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "127.0.0.1" : host.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func portOwner(host: String?, port: Int) -> PortConflict? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        if let host {
            process.arguments = ["-nP", "-iTCP@\(host):\(port)", "-sTCP:LISTEN", "-F", "pcn"]
        } else {
            process.arguments = ["-nP", "-iTCP:\(port)", "-sTCP:LISTEN", "-F", "pcn"]
        }

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8), output.isEmpty == false else { return nil }

            var pid: String?
            var command: String?
            var name: String?
            for line in output.split(separator: "\n") {
                if line.hasPrefix("p") { pid = String(line.dropFirst()) }
                if line.hasPrefix("c") { command = String(line.dropFirst()) }
                if line.hasPrefix("n") { name = String(line.dropFirst()) }
            }

            if let command, let pid {
                let pidValue = Int32(pid)
                let details = processDetails(pid: pid)
                return PortConflict(
                    host: host ?? "0.0.0.0",
                    port: port,
                    pid: pidValue,
                    processName: details.displayName ?? command,
                    executablePath: details.executable,
                    listenerName: name,
                    isLikelyTunnel: command == "ssh" || details.displayName == "ssh"
                )
            }
            return nil
        } catch {
            return nil
        }
    }

    private static func processDetails(pid: String) -> (displayName: String?, executable: String?) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-p", pid, "-o", "comm="]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return (nil, nil) }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let executable = String(data: data, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard let executable, executable.isEmpty == false else { return (nil, nil) }
            let displayName = URL(fileURLWithPath: executable).lastPathComponent
            return (displayName, executable)
        } catch {
            return (nil, nil)
        }
    }
}

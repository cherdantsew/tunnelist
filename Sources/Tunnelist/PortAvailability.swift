import Darwin
import Foundation

enum PortAvailability {
    static func check(host: String, port: Int) -> String? {
        guard (1...65535).contains(port) else {
            return "Local port must be between 1 and 65535."
        }

        let normalizedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let address = socketAddress(host: normalizedHost, port: port) else {
            return "Local bind host must be an IPv4 address such as 127.0.0.1. Use 127.0.0.1 unless you intentionally expose the tunnel."
        }

        if listenerExists(at: address) {
            return occupiedMessage(host: normalizedHost, port: port)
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
            return occupiedMessage(host: normalizedHost, port: port)
        }

        return "Local port \(port) cannot be used: \(String(cString: strerror(errno)))."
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
        let displayHost = host.isEmpty ? "127.0.0.1" : host
        let owner = portOwnerDescription(host: displayHost, port: port)
        let ownerText = owner.map { " Current listener: \($0)." } ?? ""
        return "Local port \(port) on \(displayHost) is already in use on this Mac.\(ownerText) Pick another local port before saving or connecting this tunnel."
    }

    private static func portOwnerDescription(host: String, port: Int) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        process.arguments = ["-nP", "-iTCP@\(host):\(port)", "-sTCP:LISTEN", "-F", "pcn"]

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
                let details = processDetails(pid: pid)
                var parts = [String]()
                if let displayName = details.displayName {
                    parts.append(displayName)
                } else {
                    parts.append(command)
                }
                parts.append("pid \(pid)")
                if let executable = details.executable, executable != details.displayName {
                    parts.append(executable)
                }
                if command == "ssh" {
                    parts.append("likely an existing SSH tunnel")
                }
                if let name {
                    parts.append(name)
                }
                return parts.joined(separator: ", ")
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

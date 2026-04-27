import Darwin
import Foundation

enum PortAvailability {
    static func check(host: String, port: Int) -> String? {
        guard (1...65535).contains(port) else {
            return "Local port must be between 1 and 65535."
        }

        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else {
            return "Could not create a socket to validate local port \(port)."
        }
        defer { close(fd) }

        var reuse = Int32(1)
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &reuse, socklen_t(MemoryLayout<Int32>.size))

        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = UInt16(port).bigEndian

        let normalizedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalizedHost.isEmpty || normalizedHost == "localhost" {
            inet_pton(AF_INET, "127.0.0.1", &address.sin_addr)
        } else if inet_pton(AF_INET, normalizedHost, &address.sin_addr) != 1 {
            return "Local bind host must be an IPv4 address such as 127.0.0.1. Use 127.0.0.1 unless you intentionally expose the tunnel."
        }

        let bindResult = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        if bindResult == 0 {
            return nil
        }

        if errno == EADDRINUSE {
            return "Local port \(port) on \(normalizedHost.isEmpty ? "127.0.0.1" : normalizedHost) is already in use on this Mac. Pick another local port before saving this tunnel."
        }

        return "Local port \(port) cannot be used: \(String(cString: strerror(errno)))."
    }
}

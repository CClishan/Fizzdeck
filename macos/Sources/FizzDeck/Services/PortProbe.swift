import Darwin
import Foundation

enum PortProbe {
    static func isOpen(_ port: Int) -> Bool {
        guard port > 0, port < 65_536 else { return false }
        return connects(port, family: AF_INET) || connects(port, family: AF_INET6)
    }

    static func canBind(_ port: Int) -> Bool {
        guard (1...65535).contains(port), !isOpen(port) else { return false }
        return [AF_INET, AF_INET6].allSatisfy { family in
            let descriptor = socket(family, SOCK_STREAM, IPPROTO_TCP)
            guard descriptor >= 0 else { return false }
            defer { close(descriptor) }
            var flag: Int32 = 1
            let size = socklen_t(MemoryLayout<Int32>.size)
            if family == AF_INET6 { setsockopt(descriptor, IPPROTO_IPV6, IPV6_V6ONLY, &flag, size) }
            return withAddress(port, family: family, loopback: false) {
                Darwin.bind(descriptor, $0, $1) == 0 && listen(descriptor, 1) == 0
            }
        }
    }

    private static func connects(_ port: Int, family: Int32) -> Bool {
        let descriptor = socket(family, SOCK_STREAM, IPPROTO_TCP)
        guard descriptor >= 0 else { return false }
        defer { close(descriptor) }

        _ = fcntl(descriptor, F_SETFL, O_NONBLOCK)
        let result = withAddress(port, family: family, loopback: true) {
            connect(descriptor, $0, $1)
        }
        if result == 0 { return true }
        guard errno == EINPROGRESS else { return false }

        var pollDescriptor = pollfd(fd: descriptor, events: Int16(POLLOUT), revents: 0)
        let ready = poll(&pollDescriptor, 1, 400)
        guard ready > 0 else { return false }

        var socketError: Int32 = 0
        var length = socklen_t(MemoryLayout<Int32>.size)
        getsockopt(descriptor, SOL_SOCKET, SO_ERROR, &socketError, &length)
        return socketError == 0
    }

    private static func withAddress<T>(
        _ port: Int, family: Int32, loopback: Bool, _ use: (UnsafePointer<sockaddr>, socklen_t) -> T
    ) -> T {
        let networkPort = UInt16(port).bigEndian
        if family == AF_INET6 {
            let size = socklen_t(MemoryLayout<sockaddr_in6>.size)
            var address = sockaddr_in6()
            address.sin6_len = UInt8(size)
            address.sin6_family = sa_family_t(family)
            address.sin6_port = networkPort
            address.sin6_addr = loopback ? in6addr_loopback : in6addr_any
            return withUnsafePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { use($0, size) }
            }
        }
        let size = socklen_t(MemoryLayout<sockaddr_in>.size)
        var address = sockaddr_in()
        address.sin_len = UInt8(size)
        address.sin_family = sa_family_t(family)
        address.sin_port = networkPort
        address.sin_addr = in_addr(s_addr: loopback ? inet_addr("127.0.0.1") : INADDR_ANY)
        return withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { use($0, size) }
        }
    }
}

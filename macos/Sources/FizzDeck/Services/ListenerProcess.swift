import Darwin
import Foundation

/// An exec or PID reuse changes the kernel's pidversion. A PID alone is never a stop handle.
struct ListenerIdentity: Hashable, Sendable {
    let pid: Int32
    let uid: uid_t
    let version: UInt32
    let executable: String

    private static func token(for pid: Int32) -> audit_token_t? {
        guard pid > 1, pid != getpid() else { return nil }
        var port: mach_port_name_t = 0
        guard task_name_for_pid(mach_task_self_, pid, &port) == KERN_SUCCESS else { return nil }
        defer { mach_port_deallocate(mach_task_self_, port) }
        var token = audit_token_t()
        let words = MemoryLayout<audit_token_t>.size / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(words)
        let result = withUnsafeMutablePointer(to: &token) {
            $0.withMemoryRebound(to: integer_t.self, capacity: words) {
                task_info(port, task_flavor_t(TASK_AUDIT_TOKEN), $0, &count)
            }
        }
        // Darwin audit token: effective UID, real UID, PID and pidversion.
        guard result == KERN_SUCCESS, count == words, token.val.5 == UInt32(pid),
              token.val.1 == geteuid(), token.val.3 == getuid(), token.val.1 == token.val.3
        else { return nil }
        return token
    }

    static func read(_ pid: Int32) -> Self? {
        guard var token = token(for: pid) else { return nil }
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        guard proc_pidpath_audittoken(&token, &path, UInt32(path.count)) > 0 else { return nil }
        return Self(pid: pid, uid: token.val.1, version: token.val.7, executable: String(cString: path))
    }

    func sendTERM() -> Bool {
        guard var token = Self.token(for: pid), token.val.1 == uid, token.val.7 == version else { return false }
        return proc_signal_with_audittoken(&token, SIGTERM) == 0
    }
}

/// `ProjectActions.launch` gives its direct child the project cwd and the dev log as stdout/stderr.
/// Tests, arbitrary scripts, other apps, and an unrelated copy of FizzDeck do not share that launch proof.
struct PreviewProject: Equatable, Sendable {
    let path: String
    let title: String
    let port: Int
    let logPath: String

    @MainActor static func from(_ project: RepoProject, actions: ProjectActions) -> Self? {
        guard let port = actions.developmentPort(for: project), (1...65535).contains(port) else { return nil }
        return Self(path: project.path, title: project.displayName, port: port, logPath: actions.logPath(for: project))
    }

    func owns(listener pid: Int32, launchedBy rootPID: Int32? = nil) -> Bool {
        Self.owner(of: pid, among: [self], launchedBy: rootPID) != nil
    }

    /// Display-only attribution. A matching directory and port do not confer launch ownership.
    static func match(_ identity: ListenerIdentity, on port: Int, among projects: [Self]) -> Self? {
        let configured = projects.filter { $0.port == port }
        guard !configured.isEmpty, identity.uid == getuid(), identity.uid == geteuid() else { return nil }
        var cwd = proc_vnodepathinfo()
        let bytes = Int32(MemoryLayout.size(ofValue: cwd))
        guard proc_pidinfo(identity.pid, PROC_PIDVNODEPATHINFO, 0, &cwd, bytes) == bytes else { return nil }
        let matches = configured.filter { sameFile(cwd.pvi_cdir.vip_vi.vi_stat, path: $0.path) }
        guard matches.count == 1, ListenerIdentity.read(identity.pid) == identity else { return nil }
        return matches[0]
    }

    static func owner(of pid: Int32, among projects: [Self], launchedBy rootPID: Int32? = nil) -> Self? {
        guard !projects.isEmpty else { return nil }
        var current = pid
        var seen = Set<Int32>()
        while current > 1, current != getpid(), seen.insert(current).inserted {
            guard let info = ListenerIdentity.bsdInfo(current), info.pbi_uid == geteuid(), info.pbi_ruid == getuid()
            else { return nil }
            if info.pbi_ppid == UInt32(getpid()) {
                if let rootPID, current != rootPID { return nil }
                var cwd = proc_vnodepathinfo()
                let bytes = Int32(MemoryLayout.size(ofValue: cwd))
                guard proc_pidinfo(current, PROC_PIDVNODEPATHINFO, 0, &cwd, bytes) == bytes else { return nil }
                let outputs = [STDOUT_FILENO, STDERR_FILENO].compactMap { fd -> vinfo_stat? in
                    var file = vnode_fdinfowithpath()
                    let bytes = Int32(MemoryLayout.size(ofValue: file))
                    guard proc_pidfdinfo(current, fd, PROC_PIDFDVNODEPATHINFO, &file, bytes) == bytes else { return nil }
                    return file.pvip.vip_vi.vi_stat
                }
                guard outputs.count == 2 else { return nil }
                let matches = projects.filter { project in
                    sameFile(cwd.pvi_cdir.vip_vi.vi_stat, path: project.path)
                        && outputs.allSatisfy { sameFile($0, path: project.logPath) }
                }
                return matches.count == 1 ? matches[0] : nil
            }
            current = Int32(info.pbi_ppid)
        }
        return nil
    }

    private static func sameFile(_ actual: vinfo_stat, path: String) -> Bool {
        var expected = stat()
        return stat(path, &expected) == 0 && actual.vst_ino == expected.st_ino
            && actual.vst_dev == UInt32(bitPattern: expected.st_dev)
    }

}

extension ListenerIdentity {
    static func bsdInfo(_ pid: Int32) -> proc_bsdinfo? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout.size(ofValue: info))
        guard pid > 0, proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size, info.pbi_pid == UInt32(pid) else { return nil }
        return info
    }

    /// KERN_PROCARGS2 also contains the environment; consume exactly argc arguments, never display it.
    static func command(for pid: Int32) -> String? {
        var mib = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 4, size <= 2 * 1024 * 1024 else { return nil }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &bytes, &size, nil, 0) == 0 else { return nil }
        let argc = bytes.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) }
        let data = bytes.prefix(size)
        guard argc > 0, let end = data.dropFirst(4).firstIndex(of: 0),
              let start = data[end...].firstIndex(where: { $0 != 0 }) else { return nil }
        var args: [String] = []
        var offset = start
        for _ in 0..<argc {
            guard offset < size, let end = data[offset...].firstIndex(of: 0) else { return nil }
            args.append(String(decoding: data[offset..<end], as: UTF8.self))
            offset = end + 1
        }
        return args.joined(separator: " ")
    }

    static func cwdPath(for pid: Int32) -> String? {
        guard pid > 1, let info = bsdInfo(pid), info.pbi_uid == geteuid(), info.pbi_ruid == getuid() else {
            return nil
        }
        var pathInfo = proc_vnodepathinfo()
        let size = Int32(MemoryLayout.size(ofValue: pathInfo))
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &pathInfo, size) == size else { return nil }
        return withUnsafePointer(to: &pathInfo.pvi_cdir.vip_path) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) { path in
                let value = String(cString: path)
                return value.isEmpty ? nil : PathTools.canonical(value)
            }
        }
    }

    /// Parent working directories often contain the project when npm/pnpm/vite run from a wrapper process.
    static func ancestorCwdPaths(for pid: Int32, limit: Int = 4) -> [String] {
        var paths: [String] = []
        var seen = Set<String>()
        var current = pid
        for _ in 0..<max(0, limit) {
            guard let info = bsdInfo(current) else { break }
            let parent = Int32(info.pbi_ppid)
            guard parent > 1, parent != getpid(),
                  let parentInfo = bsdInfo(parent),
                  parentInfo.pbi_uid == geteuid(), parentInfo.pbi_ruid == getuid(),
                  let path = cwdPath(for: parent), seen.insert(path).inserted
            else { break }
            paths.append(path)
            current = parent
        }
        return paths
    }
}

struct PortAttributionProject: Equatable, Sendable {
    let path: String
    let port: Int?
}

struct PortAttributionListener: Equatable, Sendable {
    let port: Int
    let pid: Int32
    var cwdPath: String?
    var command: String?
    var ancestorCwds: [String] = []
    var managedOwnerPath: String?
}

/// Resolves a listening port to projects by process ownership, never by configuration alone.
enum PortAttributionResolver {
    static func resolve(
        projects: [PortAttributionProject],
        listeners: [PortAttributionListener]
    ) -> [String: PortState] {
        var states = Dictionary(uniqueKeysWithValues: projects.map { project in
            let validPort = project.port.map { (1...65535).contains($0) } ?? false
            return (project.path, validPort ? PortState.stopped : .noPreview)
        })
        let canonicalProjects = projects.map { project in
            (project: project, canonical: PathTools.canonical(project.path))
        }

        for listener in listeners {
            guard (1...65535).contains(listener.port) else { continue }
            if let owner = listener.managedOwnerPath.map(PathTools.canonical),
               let managed = canonicalProjects.first(where: { $0.canonical == owner }) {
                states[managed.project.path] = .running
                continue
            }

            let configured = canonicalProjects.filter { $0.project.port == listener.port }
            guard !configured.isEmpty else { continue }

            if let cwd = listener.cwdPath.map(PathTools.canonical) {
                if let exact = configured.first(where: { $0.canonical == cwd }) {
                    states[exact.project.path] = .running
                    continue
                }
                if let descendant = deepest(
                    configured.filter { isDescendant(cwd, of: $0.canonical) }
                ) {
                    states[descendant.project.path] = .running
                    continue
                }
            }

            var matches: [(project: PortAttributionProject, canonical: String)] = []
            if let command = listener.command {
                matches.append(contentsOf: configured.filter {
                    commandContains(command, path: $0.canonical)
                })
            }
            for ancestor in listener.ancestorCwds.map(PathTools.canonical) {
                matches.append(contentsOf: configured.filter {
                    $0.canonical == ancestor || isDescendant(ancestor, of: $0.canonical)
                })
            }
            if let deepest = deepest(matches) {
                states[deepest.project.path] = .running
            }
        }
        return states
    }

    private static func deepest(
        _ projects: [(project: PortAttributionProject, canonical: String)]
    ) -> (project: PortAttributionProject, canonical: String)? {
        var seen = Set<String>()
        return projects
            .filter { seen.insert($0.project.path).inserted }
            .max { depth($0.canonical) < depth($1.canonical) }
    }

    private static func depth(_ path: String) -> Int {
        path.split(separator: "/", omittingEmptySubsequences: true).count
    }

    private static func isDescendant(_ path: String, of parent: String) -> Bool {
        path != parent && path.hasPrefix(parent.hasSuffix("/") ? parent : parent + "/")
    }

    private static func commandContains(_ command: String, path: String) -> Bool {
        guard !path.isEmpty else { return false }
        var searchStart = command.startIndex
        while let range = command.range(of: path, range: searchStart..<command.endIndex) {
            let before = range.lowerBound == command.startIndex ? nil : command[command.index(before: range.lowerBound)]
            let after = range.upperBound == command.endIndex ? nil : command[range.upperBound]
            let boundary = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
            if before.map({ !boundary.contains($0.unicodeScalars.first!) }) ?? true,
               after.map({ !boundary.contains($0.unicodeScalars.first!) }) ?? true {
                return true
            }
            searchStart = command.index(after: range.lowerBound)
        }
        return false
    }
}

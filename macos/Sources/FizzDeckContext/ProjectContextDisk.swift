import Darwin
import Foundation

package struct ProjectContextDisk: Sendable {
    package enum ReadError: Error {
        case notAuthorized, snapshotUnavailable, transcriptsNotShared, memoryNotShared, memoryLimit
    }

    package struct Grant: Codable, Sendable, Equatable {
        package let id: UUID
        fileprivate let device: UInt64
        fileprivate let inode: UInt64
        package fileprivate(set) var transcriptScope: UUID? = nil
        package fileprivate(set) var memories: [ProjectMemory.Selection]? = nil
    }

    private let stateDirectory: URL
    private var directory: URL { stateDirectory.appendingPathComponent("agent-context", isDirectory: true) }
    private var grantsFile: URL { directory.appendingPathComponent("grants.json") }
    private static let metadataBytes = 2 * 1024 * 1024
    private static let snapshotBytes = 1024 * 1024
    private static let transcriptFileBytes = 14 * 1024 * 1024

    package init(stateDirectory: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".repodeck", isDirectory: true)) {
        self.stateDirectory = stateDirectory
    }

    package func grants() throws -> [String: Grant] {
        do {
            try checkMode(of: directory, type: .typeDirectory, mode: 0o700)
            try checkMode(of: grantsFile, type: .typeRegular, mode: 0o600)
            return try JSONDecoder().decode([String: Grant].self, from: read(grantsFile, limit: Self.metadataBytes))
        } catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
            return [:]
        }
    }

    package func setSharing(_ enabled: Bool, for project: String) throws -> [String: Grant] {
        var grants = try grants()
        if enabled {
            guard isManaged(project), let identity = directoryIdentity(project) else { throw ReadError.notAuthorized }
            if let previous = grants[project], previous.device == identity.device, previous.inode == identity.inode {
                return grants
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                    attributes: [.posixPermissions: 0o700])
            try checkMode(of: directory, type: .typeDirectory, mode: 0o700)
            let previous = grants.updateValue(Grant(id: UUID(), device: identity.device, inode: identity.inode), forKey: project)
            try write(grants, to: grantsFile, limit: Self.metadataBytes)
            if let previous { removeExports(previous) }
        } else if let previous = grants.removeValue(forKey: project) {
            try write(grants, to: grantsFile, limit: Self.metadataBytes)
            removeExports(previous)
        }
        return grants
    }

    package func setTranscriptSharing(_ enabled: Bool, for project: String) throws -> Grant {
        var saved = try grants()
        guard var grant = saved[project], activeGrant(for: project) == grant else { throw ReadError.notAuthorized }
        if enabled == (grant.transcriptScope != nil) { return grant }
        let previous = grant.transcriptScope
        grant.transcriptScope = enabled ? UUID() : nil
        saved[project] = grant
        try write(saved, to: grantsFile, limit: Self.metadataBytes)
        if let previous { remove(transcriptFile(previous)) }
        return grant
    }

    package func saveMemory(project: String, path: String, text: String, date: Date = Date()) throws -> Grant {
        var saved = try grants()
        guard var grant = saved[project], activeGrant(for: project) == grant else { throw ReadError.notAuthorized }
        let bytes = text.utf8.count
        guard bytes <= ProjectMemory.maxBytes else { throw CocoaError(.fileReadTooLarge) }
        let existing = grant.memories ?? []
        let retained = existing.filter { $0.path != path }
        guard retained.count < ProjectMemory.limit else { throw ReadError.memoryLimit }
        let selection = ProjectMemory.Selection(id: UUID(), path: path, addedAt: date, bytes: bytes)
        let destination = memoryFile(selection.id)
        try write(ProjectMemory(project: project, grant: grant.id, id: selection.id, text: text),
                  to: destination, limit: Self.metadataBytes)
        grant.memories = [selection] + retained
        saved[project] = grant
        do { try write(saved, to: grantsFile, limit: Self.metadataBytes) }
        catch { remove(destination); throw error }
        for replaced in existing where replaced.path == path { remove(memoryFile(replaced.id)) }
        return grant
    }

    package func removeMemory(project: String, id: UUID) throws -> Grant {
        var saved = try grants()
        guard var grant = saved[project], activeGrant(for: project) == grant else { throw ReadError.notAuthorized }
        guard grant.memories?.contains(where: { $0.id == id }) == true else { throw ReadError.memoryNotShared }
        grant.memories = grant.memories?.filter { $0.id != id }
        saved[project] = grant
        try write(saved, to: grantsFile, limit: Self.metadataBytes)
        remove(memoryFile(id))
        return grant
    }

    package func activeGrant(for project: String) -> Grant? {
        guard let grant = (try? grants())?[project], isManaged(project),
              let identity = directoryIdentity(project), grant.device == identity.device, grant.inode == identity.inode else { return nil }
        return grant
    }

    package func publish(_ snapshot: ProjectContext) throws {
        guard activeGrant(for: snapshot.project)?.id == snapshot.grant else { throw ReadError.notAuthorized }
        let file = snapshotFile(snapshot.grant)
        try write(snapshot, to: file, limit: Self.snapshotBytes)
        let listing = ProjectContextListing(project: snapshot.project, grant: snapshot.grant,
                                            snapshotAt: snapshot.snapshotAt,
                                            lastActivityAt: snapshot.sessions.records.first?.updatedAt,
                                            indexedSessionCount: snapshot.sessions.indexedAt.map { _ in snapshot.sessions.records.count },
                                            sessionCountTruncated: snapshot.sessions.truncated)
        let listingURL = listingFile(snapshot.grant)
        try write(listing, to: listingURL, limit: 16 * 1024)
        if activeGrant(for: snapshot.project)?.id != snapshot.grant {
            remove(file)
            remove(listingURL)
        }
    }

    package func listProjects(containing cwd: String?) throws -> [ProjectContextListing] {
        let saved = (try? grants()) ?? [:]
        guard !saved.isEmpty else {
            if cwd != nil { throw ReadError.notAuthorized }
            return []
        }
        let registered = Set(savedRoots())
        let roots = cwd != nil || !Set(saved.keys).isSubset(of: registered)
            ? Set(registered.compactMap(Self.canonical)) : registered
        let candidates: [String]
        if let cwd {
            guard let root = Self.nearestRoot(containing: cwd, roots: roots), saved[root] != nil else { throw ReadError.notAuthorized }
            candidates = [root]
        } else { candidates = Array(saved.keys) }
        let listings: [ProjectContextListing] = candidates.compactMap { project in
            guard roots.contains(project), let grant = saved[project], let identity = directoryIdentity(project),
                  grant.device == identity.device, grant.inode == identity.inode else { return nil }
            if let summary: ProjectContextListing = try? readExport(listingFile(grant.id), limit: 16 * 1024),
               summary.grant == grant.id, summary.project == project { return summary }
            return .init(project: project, grant: grant.id, snapshotAt: nil, lastActivityAt: nil,
                         indexedSessionCount: nil, sessionCountTruncated: false)
        }
        let current = (try? grants()) ?? [:]
        let latest = Set(savedRoots())
        let currentRoots = latest == registered ? roots : Set(latest.compactMap(Self.canonical))
        let visible = listings.filter { entry in
            guard currentRoots.contains(entry.project), let grant = current[entry.project], grant.id == entry.grant,
                  let identity = directoryIdentity(entry.project) else { return false }
            return grant.device == identity.device && grant.inode == identity.inode
        }
        if let cwd, Self.nearestRoot(containing: cwd, roots: currentRoots) != visible.first?.project { throw ReadError.notAuthorized }
        if cwd != nil, visible.isEmpty { throw ReadError.notAuthorized }
        return visible
    }

    package func containsDocument(_ path: String, in project: String) -> Bool {
        Self.nearestRoot(containing: path, roots: Set(savedRoots().compactMap(Self.canonical))) == project
    }

    package func publishTranscripts(_ archive: ProjectTranscripts) throws {
        guard activeGrant(for: archive.project)?.transcriptScope == archive.scope else { throw ReadError.notAuthorized }
        let file = transcriptFile(archive.scope)
        try write(archive, to: file, limit: Self.transcriptFileBytes)
        if activeGrant(for: archive.project)?.transcriptScope != archive.scope { remove(file) }
    }

    package func loadTranscripts(project: String) throws -> ProjectTranscripts {
        guard let grant = activeGrant(for: project) else { throw ReadError.notAuthorized }
        guard let scope = grant.transcriptScope else { throw ReadError.transcriptsNotShared }
        let archive: ProjectTranscripts? = try? readExport(transcriptFile(scope), limit: Self.transcriptFileBytes)
        guard let current = activeGrant(for: project), current.id == grant.id else { throw ReadError.notAuthorized }
        guard current.transcriptScope == scope else { throw ReadError.transcriptsNotShared }
        guard let archive, archive.project == project, archive.scope == scope else { throw ReadError.snapshotUnavailable }
        return archive
    }

    package func loadMemory(project: String, id: UUID) throws -> (ProjectMemory.Selection, String) {
        guard let grant = activeGrant(for: project) else { throw ReadError.notAuthorized }
        guard let selection = grant.memories?.first(where: { $0.id == id }) else { throw ReadError.memoryNotShared }
        let item: ProjectMemory? = try? readExport(memoryFile(id), limit: Self.metadataBytes)
        guard let current = activeGrant(for: project), current.id == grant.id else { throw ReadError.notAuthorized }
        guard current.memories?.contains(selection) == true, let item,
              item.id == id, item.project == project, item.grant == grant.id else { throw ReadError.memoryNotShared }
        return (selection, item.text)
    }

    package func load(project: String) throws -> ProjectContext {
        guard let grant = activeGrant(for: project) else { throw ReadError.notAuthorized }
        let file = snapshotFile(grant.id)
        let snapshot: ProjectContext
        do {
            snapshot = try readExport(file, limit: Self.snapshotBytes)
        } catch {
            guard activeGrant(for: project)?.id == grant.id else { throw ReadError.notAuthorized }
            throw ReadError.snapshotUnavailable
        }
        guard activeGrant(for: project)?.id == grant.id else { throw ReadError.notAuthorized }
        guard snapshot.schemaVersion == ProjectContext.version, snapshot.grant == grant.id, snapshot.project == project else {
            throw ReadError.snapshotUnavailable
        }
        return snapshot
    }

    private func isManaged(_ project: String) -> Bool {
        let roots = savedRoots()
        return roots.contains(project) || roots.contains { Self.canonical($0) == project }
    }

    private func savedRoots() -> [String] {
        guard let data = try? read(stateDirectory.appendingPathComponent("roots.json"), limit: Self.metadataBytes) else { return [] }
        return (try? JSONDecoder().decode([String].self, from: data)) ?? []
    }

    private static func nearestRoot(containing path: String, roots: Set<String>) -> String? {
        guard let physical = canonical(path) else { return nil }
        return roots.filter { physical == $0 || physical.hasPrefix($0 == "/" ? "/" : $0 + "/") }
            .max { $0.utf8.count < $1.utf8.count }
    }

    package static func canonical(_ path: String) -> String? {
        // Match a shell's physical path. Foundation can spell /private/tmp as /tmp.
        guard path.hasPrefix("/"), path.utf8.count <= 4096, !path.utf8.contains(0),
              let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(validatingCString: resolved)
    }

    private func directoryIdentity(_ path: String) -> (device: UInt64, inode: UInt64)? {
        guard Self.canonical(path) == path,
              let attributes = try? FileManager.default.attributesOfItem(atPath: path),
              attributes[.type] as? FileAttributeType == .typeDirectory,
              let device = (attributes[.systemNumber] as? NSNumber)?.uint64Value,
              let inode = (attributes[.systemFileNumber] as? NSNumber)?.uint64Value else { return nil }
        return (device, inode)
    }

    private func snapshotFile(_ grant: UUID) -> URL {
        directory.appendingPathComponent("\(grant.uuidString).json")
    }

    private func listingFile(_ id: UUID) -> URL { directory.appendingPathComponent("\(id.uuidString)-listing.json") }
    private func transcriptFile(_ id: UUID) -> URL { directory.appendingPathComponent("\(id.uuidString)-messages.json") }
    private func memoryFile(_ id: UUID) -> URL { directory.appendingPathComponent("\(id.uuidString)-memory.json") }

    private func removeExports(_ grant: Grant) {
        remove(snapshotFile(grant.id))
        remove(listingFile(grant.id))
        if let scope = grant.transcriptScope { remove(transcriptFile(scope)) }
        for item in grant.memories ?? [] { remove(memoryFile(item.id)) }
    }

    private func remove(_ file: URL) { try? FileManager.default.removeItem(at: file) }

    private func readExport<T: Decodable>(_ file: URL, limit: Int) throws -> T {
        try checkMode(of: file, type: .typeRegular, mode: 0o600)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return try decoder.decode(T.self, from: read(file, limit: limit))
    }

    private func checkMode(of url: URL, type: FileAttributeType, mode: Int) throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        guard attributes[.type] as? FileAttributeType == type,
              (attributes[.ownerAccountID] as? NSNumber)?.uint32Value == geteuid(),
              let permissions = attributes[.posixPermissions] as? NSNumber,
              permissions.intValue == mode else { throw CocoaError(.fileReadNoPermission) }
    }

    private func read(_ file: URL, limit: Int) throws -> Data {
        guard try FileManager.default.attributesOfItem(atPath: file.path)[.type] as? FileAttributeType == .typeRegular else {
            throw CocoaError(.fileReadNoPermission)
        }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: limit + 1) ?? Data()
        guard data.count <= limit else { throw CocoaError(.fileReadTooLarge) }
        return data
    }

    private func write<T: Encodable>(_ value: T, to file: URL, limit: Int) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        encoder.outputFormatting = [.withoutEscapingSlashes]
        let data = try encoder.encode(value)
        guard data.count <= limit else { throw CocoaError(.fileWriteOutOfSpace) }
        let temporary = directory.appendingPathComponent(".\(UUID().uuidString).tmp")
        let manager = FileManager.default
        defer { try? manager.removeItem(at: temporary) }
        guard manager.createFile(atPath: temporary.path, contents: data, attributes: [.posixPermissions: 0o600]),
              rename(temporary.path, file.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
    }
}

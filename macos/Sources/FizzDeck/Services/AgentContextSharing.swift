import FizzDeckContext
import Foundation
import Observation
import os

struct AgentContextSources {
    var gitAt: Date?
    var gitPresent: Bool?
    var indexedAt: Date?
    var configurationAt: Date?
    var port: (number: Int, isOpen: Bool, observedAt: Date)?
    var lightweightDoctorAt: Date?
}

@MainActor
@Observable
final class AgentContextSharing {
    private let disk: ProjectContextDisk
    private(set) var sharedProjects: Set<String> = []
    private var grants: [String: ProjectContextDisk.Grant] = [:]
    @ObservationIgnored private var transcriptStamps: [String: TranscriptStamp] = [:]
    @ObservationIgnored private var pending: Set<String> = []
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private weak var actions: ProjectActions?
    private static let logger = Logger(subsystem: "com.a003.fizzdeck", category: "AgentContext")

    private struct TranscriptStamp: Equatable, Sendable {
        let scope: UUID
        let indexedAt: Date?
        let linked: Bool
    }

    init(disk: ProjectContextDisk = ProjectContextDisk()) { self.disk = disk }

    func attach(_ actions: ProjectActions) {
        guard self.actions == nil else { return }
        self.actions = actions
        if let saved = try? disk.grants() {
            update(saved.filter { disk.activeGrant(for: $0.key) == $0.value })
        }
    }

    func set(_ enabled: Bool, project: String, store: RepositoryStore) throws {
        guard let root = enabled ? ProjectContextDisk.canonical(project) : sharedRoot(for: project) else {
            throw ProjectContextDisk.ReadError.notAuthorized
        }
        let saved = try disk.setSharing(enabled, for: root)
        if enabled, let grant = saved[root] {
            grants[root] = grant
            sharedProjects.insert(root)
            schedule(store, paths: [project])
        } else {
            grants[root] = nil
            sharedProjects.remove(root)
            pending.remove(root)
            transcriptStamps[root] = nil
        }
    }

    func grant(for project: String) -> ProjectContextDisk.Grant? {
        sharedRoot(for: project).flatMap { grants[$0] }
    }

    func setTranscripts(_ enabled: Bool, project: String, store: RepositoryStore) throws {
        guard let root = sharedRoot(for: project) else { throw ProjectContextDisk.ReadError.notAuthorized }
        grants[root] = try disk.setTranscriptSharing(enabled, for: root)
        transcriptStamps[root] = nil
        if enabled { schedule(store, paths: [project]) }
    }

    func addMemory(at file: URL, project: String) throws {
        guard let root = sharedRoot(for: project) else { throw ProjectContextDisk.ReadError.notAuthorized }
        guard disk.containsDocument(file.path, in: root) else { throw CocoaError(.fileReadNoPermission) }
        let entry = try AgentDocuments.memory(at: file.path, root: root)
        grants[root] = try disk.saveMemory(project: root, path: entry.path, text: entry.text)
    }

    func removeMemory(_ id: UUID, project: String) throws {
        guard let root = sharedRoot(for: project) else { throw ProjectContextDisk.ReadError.notAuthorized }
        grants[root] = try disk.removeMemory(project: root, id: id)
    }

    func sharedRoot(for project: String) -> String? {
        guard !sharedProjects.isEmpty else { return nil }
        if sharedProjects.contains(project) { return project }
        guard let root = ProjectContextDisk.canonical(project), sharedProjects.contains(root) else { return nil }
        return root
    }

    func forget(_ project: String, store: RepositoryStore) {
        guard sharedRoot(for: project) != nil else { return }
        do { try set(false, project: project, store: store) }
        catch { Self.logger.error("Could not remove the context grant for a removed project") }
    }

    func schedule(_ store: RepositoryStore, paths: [String]? = nil) {
        guard !sharedProjects.isEmpty else { return }
        if let paths {
            // The store normally uses canonical paths. Known aliases only matter for the small set of shared projects.
            pending.formUnion(paths.filter { sharedProjects.contains($0) })
            if paths.count == 1, let path = paths.first, !sharedProjects.contains(path),
               let root = ProjectContextDisk.canonical(path), sharedProjects.contains(root) { pending.insert(root) }
        } else { pending.formUnion(sharedProjects) }
        guard task == nil, !pending.isEmpty else { return }
        task = Task(priority: .utility) { [weak self, weak store] in
            guard let self else { return }
            defer { task = nil }
            while !pending.isEmpty, let store {
                try? await Task.sleep(for: .milliseconds(300))
                let roots = pending
                pending.removeAll()
                let known = Set(store.roots)
                let allPaths = Dictionary(store.projects.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
                for root in roots {
                    guard let grant = grants[root],
                          let project = allPaths[root] ?? store.projects.first(where: { known.contains($0.path) && ProjectContextDisk.canonical($0.path) == root }) else { continue }
                    let input = store.agentContextInput(for: project, root: root, grant: grant.id, trackedLaunch: actions.map {
                        $0.hasTrackedDevelopmentLaunch(at: project.path)
                    })
                    let stamp = grant.transcriptScope.map {
                        TranscriptStamp(scope: $0, indexedAt: input.indexedAt, linked: input.localSessionsLinked)
                    }
                    let exportTranscripts = stamp != nil && stamp != transcriptStamps[root] && (input.indexedAt != nil || !input.localSessionsLinked)
                    let disk = disk
                    let result = await Task.detached(priority: .utility) {
                        do {
                            let previous = try? disk.load(project: input.root)
                            try disk.publish(input.snapshot(previous: previous))
                            if exportTranscripts, let stamp {
                                try disk.publishTranscripts(input.transcripts(scope: stamp.scope))
                            }
                            return true
                        } catch ProjectContextDisk.ReadError.notAuthorized { return false }
                        catch { return false }
                    }.value
                    if result, exportTranscripts, grants[root]?.transcriptScope == stamp?.scope {
                        transcriptStamps[root] = stamp
                    } else if !result, grants[root] == grant {
                        Self.logger.error("Could not publish an Agent context snapshot")
                    }
                }
            }
        }
    }

    private func update(_ value: [String: ProjectContextDisk.Grant]) {
        grants = value
        sharedProjects = Set(value.keys)
    }
}

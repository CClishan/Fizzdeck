import Foundation

enum DiscoveryScopeCategory: String, Codable, Sendable {
    case suggested
    case systemProtected
    case home
    case volume
    case custom
}

struct DiscoveryScope: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let path: String
    let maxDepth: Int
    let category: DiscoveryScopeCategory
    var selectedByDefault: Bool
    var detail: String?
}

struct DiscoveryProgress: Sendable {
    let discoveredCount: Int
    let scannedFolders: Int
    let currentPath: String
    var scopeID: String? = nil
    var projects: [DiscoveredProject] = []
}

struct DiscoveryIssue: Identifiable, Sendable {
    let path: String
    let scopeID: String
    let remainingDepth: Int
    let permissionDenied: Bool

    var id: String { path }

    var retryScope: DiscoveryScope {
        DiscoveryScope(id: scopeID, title: PathTools.displayPath(path), path: path,
                       maxDepth: remainingDepth, category: .custom, selectedByDefault: true)
    }
}

struct DiscoveryReport: Sendable {
    let projects: [DiscoveredProject]
    let issues: [DiscoveryIssue]
    let cancelled: Bool
    let reachedLimit: Bool
    var readScopeIDs: Set<String> = []

    var permissionDeniedPaths: [String] { issues.filter(\.permissionDenied).map(\.path) }

    func replacingIssue(_ issue: DiscoveryIssue, with retry: DiscoveryReport) -> DiscoveryReport {
        var seen = Set(projects.map(\.path))
        let extra = retry.projects.filter { seen.insert($0.path).inserted }
        var remaining = Set<String>()
        let updated = (issues.filter { $0.id != issue.id } + retry.issues)
            .filter { remaining.insert($0.id).inserted }
        return DiscoveryReport(projects: projects + extra, issues: updated, cancelled: false,
                               reachedLimit: reachedLimit || retry.reachedLimit,
                               readScopeIDs: readScopeIDs.union(retry.readScopeIDs))
    }
}

struct DiscoveredProject: Identifiable, Hashable, Sendable {
    enum Group: CaseIterable, Identifiable {
        case git, project, unconfirmed
        var id: Self { self }
    }

    let path: String
    let markers: [String]
    var kind: ProjectKind = .other
    var tools: [DetectedTool] = []
    var highConfidence: Bool = true
    var scopeID: String?
    var sessionCount: Int = 0
    var lastSessionAt: Date? = nil
    var discoveredViaAgentHistory: Bool = false

    var id: String { path }
    var name: String { URL(fileURLWithPath: path).lastPathComponent }
    var hasGit: Bool { markers.contains(".git") }
    var group: Group { hasGit ? .git : highConfidence ? .project : .unconfirmed }

    init(
        path: String,
        markers: [String],
        kind: ProjectKind = .other,
        tools: [DetectedTool] = [],
        highConfidence: Bool = true,
        scopeID: String? = nil,
        sessionCount: Int = 0,
        lastSessionAt: Date? = nil,
        discoveredViaAgentHistory: Bool = false
    ) {
        self.path = path
        self.markers = markers
        self.kind = kind
        self.tools = tools
        self.highConfidence = highConfidence
        self.scopeID = scopeID
        self.sessionCount = sessionCount
        self.lastSessionAt = lastSessionAt
        self.discoveredViaAgentHistory = discoveredViaAgentHistory
    }
}

enum ProjectDiscovery {
    private static let strongFileMarkers = [
        "package.json",
        "pnpm-workspace.yaml",
        "pom.xml",
        "build.gradle",
        "build.gradle.kts",
        "settings.gradle",
        "settings.gradle.kts",
        "Cargo.toml",
        "go.mod",
        "pyproject.toml",
        "requirements.txt",
        "Pipfile",
        "Gemfile",
        "composer.json",
        "mix.exs",
        "Package.swift",
        "pubspec.yaml",
        "project.config.json",
        "project.godot",
    ]

    private static let weakDocMarkers = [
        "CLAUDE.md",
        "AGENTS.md",
        "SKILL.md",
        "GEMINI.md",
    ]

    private static let fileMarkers = strongFileMarkers + weakDocMarkers

    private static let generatedDirectories: Set<String> = [
        "node_modules", "Pods", "Carthage", "DerivedData",
        "build", "dist", "out", "target", "coverage",
        "vendor", "venv", ".venv", "__pycache__", "bin", "obj",
        "Library", "Applications", "System", "private", "Trash",
    ]

    private static let homeOnlySkippedDirectories: Set<String> = [
        "Downloads", "Desktop", "Documents", "Public",
        "Pictures", "Movies", "Music", "Trash",
    ]

    static func suggestedScopes(
        homeDirectory: URL = AppPaths.home,
        volumesRoot: URL = URL(fileURLWithPath: "/Volumes", isDirectory: true)
    ) -> [DiscoveryScope] {
        var scopes: [DiscoveryScope] = []
        var seenCanonical = Set<String>()

        func appendScope(
            url: URL,
            title: String? = nil,
            maxDepth: Int,
            category: DiscoveryScopeCategory,
            selectedByDefault: Bool,
            detail: String? = nil
        ) {
            if category == .systemProtected {
                // Probe these only after the person selects them and starts scanning.
                guard seenCanonical.insert(PathTools.normalize(url.path)).inserted else { return }
                scopes.append(DiscoveryScope(id: "protected:\(url.path)", title: title ?? PathTools.displayPath(url.path),
                                             path: url.path, maxDepth: maxDepth, category: category,
                                             selectedByDefault: false, detail: detail))
                return
            }
            guard FileTools.isDirectory(url) else { return }
            let normalized = PathTools.normalize(url.path)
            let canonical = PathTools.canonical(url.path)
            guard category != .suggested || canonical == PathTools.canonical(homeDirectory.path) + "/" + url.lastPathComponent else { return }
            guard seenCanonical.insert(canonical).inserted else { return }
            scopes.append(DiscoveryScope(
                id: "\(category.rawValue):\(normalized)",
                title: title ?? PathTools.displayPath(normalized),
                path: normalized,
                maxDepth: maxDepth,
                category: category,
                selectedByDefault: selectedByDefault,
                detail: detail
            ))
        }

        let commonNames = [
            "Projects", "Workspace", "Workspaces", "Code", "Dev", "Developer", "Repos", "Sites",
        ]
        for name in commonNames {
            appendScope(
                url: homeDirectory.appendingPathComponent(name, isDirectory: true),
                maxDepth: 4,
                category: .suggested,
                selectedByDefault: true,
                detail: FizzL10n.text("常见开发目录（深度 4）", "Common development folder (4 levels deep)")
            )
        }

        for child in FileTools.childDirectories(of: homeDirectory)
            .sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }) {
            let name = child.lastPathComponent
            let lower = name.lowercased()
            guard !name.hasPrefix("."),
                  lower == "workspace" || lower.hasSuffix("-workspace") || lower.hasSuffix("_workspace")
            else { continue }
            appendScope(
                url: child,
                maxDepth: 4,
                category: .suggested,
                selectedByDefault: true,
                detail: FizzL10n.text("工作区目录（深度 4）", "Workspace folder (4 levels deep)")
            )
        }

        for name in ["Documents", "Desktop", "Downloads"] {
            appendScope(
                url: homeDirectory.appendingPathComponent(name, isDirectory: true),
                maxDepth: 4,
                category: .systemProtected,
                selectedByDefault: false,
                detail: FizzL10n.text("系统受保护目录，勾选后可能请求文件权限", "Protected system folder; selecting it may prompt for access")
            )
        }

        appendScope(
            url: homeDirectory,
            title: FizzL10n.text("主目录 (~)", "Home (~)"),
            maxDepth: 3,
            category: .home,
            selectedByDefault: false,
            detail: FizzL10n.text("浅扫主目录 3 层（跳过 Library / 系统 / 媒体目录）", "Scan 3 levels of Home, skipping Library, system and media folders")
        )

        if FileTools.isDirectory(volumesRoot) {
            for volume in FileTools.childEntries(of: volumesRoot)
                .sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }) {
                let name = volume.lastPathComponent
                guard !name.hasPrefix("."),
                      !name.localizedCaseInsensitiveContains("Time Machine")
                else { continue }
                let values = try? volume.resourceValues(forKeys: [
                    .isDirectoryKey,
                    .isSymbolicLinkKey,
                    .volumeIsRootFileSystemKey,
                    .volumeIsReadOnlyKey,
                ])
                guard values?.isDirectory == true,
                      values?.isSymbolicLink != true,
                      values?.volumeIsRootFileSystem != true,
                      values?.volumeIsReadOnly != true
                else { continue }
                appendScope(
                    url: volume,
                    title: FizzL10n.text("卷：\(name)", "Volume: \(name)"),
                    maxDepth: 3,
                    category: .volume,
                    selectedByDefault: false,
                    detail: FizzL10n.text("外置挂载卷（深度 3）", "External volume (3 levels deep)")
                )
            }
        }

        return scopes
    }

    static func discover(
        in folder: URL,
        maxDepth: Int = 3,
        limit: Int = 200,
        evidenceIndex: ToolEvidenceIndex = .empty
    ) -> [DiscoveredProject] {
        guard FileTools.isDirectory(folder) else { return [] }

        var results: [DiscoveredProject] = []
        var seen = Set<String>()
        var issues: [DiscoveryIssue] = []
        var scannedFolders = 0
        let basePath = PathTools.normalize(folder.path)
        let isHome = PathTools.canonical(basePath) == PathTools.canonical(AppPaths.home.path)

        _ = walk(
            URL(fileURLWithPath: basePath, isDirectory: true),
            depth: 0,
            maxDepth: max(0, min(maxDepth, 10)),
            limit: max(1, limit),
            skipHomeFolders: isHome,
            scopeID: nil,
            evidenceIndex: evidenceIndex,
            results: &results,
            seen: &seen,
            issues: &issues,
            scannedFolders: &scannedFolders,
            shouldCancel: { false },
            onDiscover: nil
        )

        let baseDepth = URL(fileURLWithPath: basePath).pathComponents.count
        return results.sorted {
            let leftDepth = URL(fileURLWithPath: $0.path).pathComponents.count - baseDepth
            let rightDepth = URL(fileURLWithPath: $1.path).pathComponents.count - baseDepth
            if leftDepth != rightDepth { return leftDepth < rightDepth }
            return $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }
    }

    static func discoverStreaming(
        scopes: [DiscoveryScope],
        limit: Int = 300,
        evidenceIndex: ToolEvidenceIndex? = .empty,
        homeDirectory: URL = AppPaths.home,
        excludedCwd: URL? = AppPaths.llmWorkdir,
        agentHistoryTools: Set<DetectedTool>? = nil,
        onProgress: @Sendable @escaping (DiscoveryProgress) async -> Void
    ) async -> DiscoveryReport {
        let (stream, updates) = AsyncStream<DiscoveryProgress>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let work = Task.detached(priority: .userInitiated) {
            defer { updates.finish() }
            let index = evidenceIndex ?? ToolEvidenceIndex.build()
            var results: [DiscoveredProject] = []
            var seen = Set<String>()
            var issues: [DiscoveryIssue] = []
            var scannedFolders = 0
            var readScopeIDs = Set<String>()
            let cappedLimit = max(1, limit)
            let clock = ContinuousClock()
            var nextUpdate = clock.now

            for scope in scopes {
                if Task.isCancelled || results.count >= cappedLimit { break }
                let folder = URL(fileURLWithPath: scope.path, isDirectory: true)

                let scopeRead = walk(
                    folder,
                    depth: 0,
                    maxDepth: max(0, min(scope.maxDepth, 10)),
                    limit: cappedLimit,
                    skipHomeFolders: scope.category == .home,
                    scopeID: scope.id,
                    evidenceIndex: index,
                    results: &results,
                    seen: &seen,
                    issues: &issues,
                    scannedFolders: &scannedFolders,
                    shouldCancel: { Task.isCancelled },
                    onDiscover: { currentPath, projects, folders in
                        let now = clock.now
                        if now >= nextUpdate {
                            nextUpdate = now + .milliseconds(125)
                            updates.yield(DiscoveryProgress(
                                discoveredCount: projects.count,
                                scannedFolders: folders,
                                currentPath: currentPath,
                                scopeID: scope.id,
                                projects: projects
                            ))
                        }
                    }
                )
                if scopeRead {
                    readScopeIDs.insert(scope.id)
                }
            }

            let agentProjects = agentHistoryTools.map {
                discoverFromAgentHistory(
                    homeDirectory: homeDirectory,
                    excludedCwd: excludedCwd,
                    allowedTools: $0,
                    limit: cappedLimit
                )
            } ?? []
            let merged = Array(merge(folderProjects: results, agentProjects: agentProjects).prefix(cappedLimit))
            updates.yield(DiscoveryProgress(
                discoveredCount: merged.count,
                scannedFolders: scannedFolders,
                currentPath: "",
                // The UI may only receive this snapshot when the scan fits into a single batch.
                projects: agentHistoryTools == nil ? results : merged
            ))
            var issuePaths = Set<String>()
            return DiscoveryReport(
                projects: merged,
                issues: issues.sorted { $0.path < $1.path }.filter { issuePaths.insert($0.path).inserted },
                cancelled: Task.isCancelled,
                reachedLimit: merged.count >= cappedLimit,
                readScopeIDs: readScopeIDs
            )
        }
        return await withTaskCancellationHandler {
            for await progress in stream {
                guard !Task.isCancelled else { break }
                await onProgress(progress)
            }
            return await work.value
        } onCancel: {
            work.cancel()
            updates.finish()
        }
    }

    static func discoverFromAgentHistory(
        homeDirectory: URL = AppPaths.home,
        excludedCwd: URL? = AppPaths.llmWorkdir,
        allowedTools: Set<DetectedTool>? = nil,
        limit: Int = 300
    ) -> [DiscoveredProject] {
        let cappedLimit = max(1, limit)
        var results: [DiscoveredProject] = []
        for summary in SessionIndex.discoverAgentHistoryProjects(
            homeDirectory: homeDirectory,
            excludedCwd: excludedCwd
        ) {
            guard results.count < cappedLimit else { break }
            let historyTools = allowedTools.map { tools in summary.tools.filter(tools.contains) } ?? summary.tools
            guard !historyTools.isEmpty else { continue }
            let directory = URL(fileURLWithPath: summary.path, isDirectory: true)
            guard FileTools.isDirectory(directory) else { continue }

            let names = Set(FileTools.childEntries(of: directory).map(\.lastPathComponent))
            let markers = detectMarkers(in: directory, names: names)
            let evidenceTools = ToolEvidenceDetector.detect(directory: directory, entryNames: names)
            let tools = DetectedTool.allCases.filter {
                historyTools.contains($0) || evidenceTools.contains($0)
            }
            results.append(DiscoveredProject(
                path: summary.path,
                markers: markers,
                kind: ProjectKindDetector.detect(directory: directory, entryNames: names),
                tools: tools,
                highConfidence: hasStrongMarker(markers),
                scopeID: "agent-history",
                sessionCount: summary.sessionCount,
                lastSessionAt: summary.lastActiveAt,
                discoveredViaAgentHistory: true
            ))
        }
        return results.sorted(by: projectSort)
    }

    static func merge(
        folderProjects: [DiscoveredProject],
        agentProjects: [DiscoveredProject]
    ) -> [DiscoveredProject] {
        var merged: [DiscoveredProject] = []
        var indexByPath: [String: Int] = [:]

        for project in folderProjects {
            let key = PathTools.canonical(project.path)
            if let index = indexByPath[key] {
                merged[index] = merging(merged[index], with: project)
            } else {
                indexByPath[key] = merged.count
                merged.append(project)
            }
        }
        for project in agentProjects {
            let key = PathTools.canonical(project.path)
            if let index = indexByPath[key] {
                merged[index] = merging(merged[index], with: project)
            } else {
                indexByPath[key] = merged.count
                merged.append(project)
            }
        }
        return merged.sorted(by: projectSort)
    }

    static func hasStrongProjectMarker(at directory: URL) -> Bool {
        guard FileTools.isDirectory(directory) else { return false }
        let names = Set(FileTools.childEntries(of: directory).map(\.lastPathComponent))
        return hasStrongMarker(detectMarkers(in: directory, names: names))
    }

    private static func merging(_ current: DiscoveredProject, with incoming: DiscoveredProject) -> DiscoveredProject {
        let markers = current.markers + incoming.markers.filter { !current.markers.contains($0) }
        let tools = DetectedTool.allCases.filter {
            current.tools.contains($0) || incoming.tools.contains($0)
        }
        return DiscoveredProject(
            path: current.path,
            markers: markers,
            kind: current.kind == .other ? incoming.kind : current.kind,
            tools: tools,
            highConfidence: current.highConfidence || incoming.highConfidence,
            scopeID: current.scopeID ?? incoming.scopeID,
            sessionCount: max(current.sessionCount, incoming.sessionCount),
            lastSessionAt: [current.lastSessionAt, incoming.lastSessionAt].compactMap { $0 }.max(),
            discoveredViaAgentHistory: current.discoveredViaAgentHistory || incoming.discoveredViaAgentHistory
        )
    }

    private static func projectSort(_ left: DiscoveredProject, _ right: DiscoveredProject) -> Bool {
        if left.highConfidence != right.highConfidence {
            return left.highConfidence && !right.highConfidence
        }
        if left.lastSessionAt != right.lastSessionAt {
            return (left.lastSessionAt ?? .distantPast) > (right.lastSessionAt ?? .distantPast)
        }
        return left.path.localizedStandardCompare(right.path) == .orderedAscending
    }

    static func defaultSelection(
        projects: [DiscoveredProject],
        excluding managedPaths: Set<String>,
        highConfidenceOnly: Bool = true
    ) -> Set<String> {
        let available = projects.filter {
            !managedPaths.contains($0.path) && (!highConfidenceOnly || $0.highConfidence)
        }
        let paths = Set(available.map(\.path))
        return Set(available.compactMap { project in
            let hasSelectedParent = paths.contains { candidate in
                candidate != project.path && isDescendant(project.path, of: candidate)
            }
            return hasSelectedParent ? nil : project.path
        })
    }

    static func toggling(_ path: String, in selection: Set<String>) -> Set<String> {
        if selection.contains(path) {
            return selection.subtracting([path])
        }
        return selecting(path, in: selection)
    }

    static func selecting(_ path: String, in selection: Set<String>) -> Set<String> {
        guard !selection.contains(path) else { return selection }
        let nonOverlapping = selection.filter { existing in
            !isDescendant(existing, of: path) && !isDescendant(path, of: existing)
        }
        return nonOverlapping.union([path])
    }

    static func addingDefaultSelection(
        for projects: [DiscoveredProject],
        to selection: Set<String>,
        excluding managedPaths: Set<String>
    ) -> Set<String> {
        defaultSelection(projects: projects, excluding: managedPaths)
            .reduce(selection) { selecting($1, in: $0) }
    }

    private static func isDescendant(_ path: String, of parent: String) -> Bool {
        path != parent && path.hasPrefix(parent + "/")
    }

    private static func walk(
        _ directory: URL,
        depth: Int,
        maxDepth: Int,
        limit: Int,
        skipHomeFolders: Bool,
        scopeID: String?,
        evidenceIndex: ToolEvidenceIndex,
        results: inout [DiscoveredProject],
        seen: inout Set<String>,
        issues: inout [DiscoveryIssue],
        scannedFolders: inout Int,
        shouldCancel: () -> Bool,
        onDiscover: ((String, [DiscoveredProject], Int) -> Void)?
    ) -> Bool {
        guard !shouldCancel(), results.count < limit else { return false }
        scannedFolders += 1
        let currentFolderCount = scannedFolders

        let entries: [URL]
        let read = FileTools.readChildEntries(of: directory)
        switch read {
        case let .entries(list):
            entries = list
        case .permissionDenied, .unreadable:
            if let scopeID {
                let denied = if case .permissionDenied = read { true } else { false }
                issues.append(DiscoveryIssue(path: PathTools.normalize(directory.path), scopeID: scopeID,
                                             remainingDepth: maxDepth - depth, permissionDenied: denied))
            }
            return false
        }

        let names = Set(entries.map(\.lastPathComponent))
        let markers = detectMarkers(in: directory, names: names)

        if !markers.isEmpty {
            let path = PathTools.canonical(directory.path)
            if seen.insert(path).inserted {
                let kind = ProjectKindDetector.detect(directory: directory, entryNames: names)
                let tools = ToolEvidenceDetector.detect(
                    directory: directory,
                    entryNames: names,
                    index: evidenceIndex
                )
                let highConfidence = hasStrongMarker(markers)
                results.append(DiscoveredProject(
                    path: path,
                    markers: markers,
                    kind: kind,
                    tools: tools,
                    highConfidence: highConfidence,
                    scopeID: scopeID
                ))
            }
        }
        onDiscover?(directory.path, results, currentFolderCount)

        guard depth < maxDepth else { return true }
        for child in entries.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard !shouldCancel(), results.count < limit else { return true }
            let name = child.lastPathComponent
            guard !shouldSkip(directory: name, depth: depth, skipHomeFolders: skipHomeFolders) else { continue }
            guard let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                  values.isDirectory == true,
                  values.isSymbolicLink != true
            else { continue }
            _ = walk(
                child,
                depth: depth + 1,
                maxDepth: maxDepth,
                limit: limit,
                skipHomeFolders: skipHomeFolders,
                scopeID: scopeID,
                evidenceIndex: evidenceIndex,
                results: &results,
                seen: &seen,
                issues: &issues,
                scannedFolders: &scannedFolders,
                shouldCancel: shouldCancel,
                onDiscover: onDiscover
            )
        }
        return true
    }

    private static func detectMarkers(in directory: URL, names: Set<String>) -> [String] {
        let lowercased = Set(names.map { $0.lowercased() })
        var markers = fileMarkers.filter { lowercased.contains($0.lowercased()) }

        if names.contains(".git") {
            markers.insert(".git", at: 0)
        }
        if names.contains(where: { $0.hasSuffix(".xcodeproj") }) {
            markers.append(".xcodeproj")
        } else if names.contains(where: { $0.hasSuffix(".xcworkspace") }) {
            markers.append(".xcworkspace")
        }
        if names.contains(where: { $0.lowercased().hasSuffix(".uproject") }) {
            markers.append(".uproject")
        }
        if names.contains("ProjectSettings"),
           FileTools.exists(directory.appendingPathComponent("ProjectSettings/ProjectVersion.txt")) {
            markers.append("ProjectSettings/ProjectVersion.txt")
        }
        return markers
    }

    private static func hasStrongMarker(_ markers: [String]) -> Bool {
        let weakSet = Set(weakDocMarkers.map { $0.lowercased() })
        return markers.contains { !weakSet.contains($0.lowercased()) }
    }

    private static func shouldSkip(directory name: String, depth: Int, skipHomeFolders: Bool) -> Bool {
        if name.hasPrefix(".") { return true }
        if generatedDirectories.contains(name) { return true }
        if skipHomeFolders && depth == 0 && homeOnlySkippedDirectories.contains(name) { return true }
        return name.hasPrefix("dist-")
    }
}

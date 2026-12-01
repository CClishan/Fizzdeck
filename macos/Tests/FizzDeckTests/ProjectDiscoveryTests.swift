import XCTest
@testable import FizzDeck

final class ProjectDiscoveryTests: XCTestCase {
    func testDiscoversNestedProjectsByMarkers() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        try createFile("AGENTS.md", in: root)
        let packageProject = try makeDirectory("alpha", in: root)
        try createFile("package.json", in: packageProject)
        let claudeProject = try makeDirectory("beta", in: root)
        try createFile("Claude.md", in: claudeProject)
        let nested = try makeDirectory("nested", in: root)
        let goProject = try makeDirectory("gamma", in: nested)
        try createFile("go.mod", in: goProject)

        let found = ProjectDiscovery.discover(in: root, maxDepth: 3)

        XCTAssertEqual(
            found.map(\.path),
            [
                root.path,
                packageProject.path,
                claudeProject.path,
                goProject.path,
            ]
        )
        XCTAssertEqual(found.first?.markers, ["AGENTS.md"])
        XCTAssertEqual(found[2].markers, ["CLAUDE.md"])
    }

    func testSkipsGeneratedAndHiddenDirectories() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        try createFile("package.json", in: root)
        let nodeModules = try makeDirectory("node_modules", in: root)
        let installed = try makeDirectory("installed", in: nodeModules)
        try createFile("package.json", in: installed)
        let build = try makeDirectory("build", in: root)
        try createFile("package.json", in: build)
        let hidden = try makeDirectory(".cache", in: root)
        let cached = try makeDirectory("project", in: hidden)
        try createFile("package.json", in: cached)

        let found = ProjectDiscovery.discover(in: root, maxDepth: 4)

        XCTAssertEqual(found.map(\.path), [root.path])
    }

    func testRespectsDepthLimit() throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        let levelOne = try makeDirectory("one", in: root)
        let levelTwo = try makeDirectory("two", in: levelOne)
        try createFile("package.json", in: levelTwo)

        XCTAssertTrue(ProjectDiscovery.discover(in: root, maxDepth: 1).isEmpty)
        XCTAssertEqual(
            ProjectDiscovery.discover(in: root, maxDepth: 2).map(\.path),
            [levelTwo.path]
        )
    }

    func testDefaultSelectionPrefersTopLevelProjects() {
        let projects = [
            DiscoveredProject(path: "/work", markers: ["package.json"]),
            DiscoveredProject(path: "/work/packages/a", markers: ["package.json"]),
            DiscoveredProject(path: "/work/packages/b", markers: ["package.json"]),
        ]

        XCTAssertEqual(
            ProjectDiscovery.defaultSelection(projects: projects, excluding: []),
            ["/work"]
        )
        XCTAssertEqual(
            ProjectDiscovery.defaultSelection(projects: projects, excluding: ["/work"]),
            ["/work/packages/a", "/work/packages/b"]
        )
    }

    func testSelectionAvoidsParentChildOverlap() {
        var selection: Set<String> = []

        selection = ProjectDiscovery.selecting("/work", in: selection)
        selection = ProjectDiscovery.selecting("/work/packages/a", in: selection)
        XCTAssertEqual(selection, ["/work/packages/a"])

        selection = ProjectDiscovery.selecting("/work/packages/b", in: selection)
        XCTAssertEqual(selection, ["/work/packages/a", "/work/packages/b"])

        selection = ProjectDiscovery.selecting("/work/packages/a/nested", in: selection)
        XCTAssertEqual(selection, ["/work/packages/a/nested", "/work/packages/b"])

        selection = ProjectDiscovery.toggling("/work", in: selection)
        XCTAssertEqual(selection, ["/work"])
    }

    func testSuggestedScopesRespectsDefaultsAndFindsWorkspaceFolders() throws {
        let home = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: home) }

        _ = try makeDirectory("Projects", in: home)
        _ = try makeDirectory("custom-workspace", in: home)
        _ = try makeDirectory("Documents", in: home)
        _ = try makeDirectory("Desktop", in: home)

        let scopes = ProjectDiscovery.suggestedScopes(
            homeDirectory: home,
            volumesRoot: home.appendingPathComponent("missing-volumes")
        )

        let defaultPaths = Set(scopes.filter(\.selectedByDefault).map(\.path))
        XCTAssertTrue(defaultPaths.contains(PathTools.normalize(home.appendingPathComponent("Projects").path)))
        XCTAssertTrue(defaultPaths.contains(PathTools.normalize(home.appendingPathComponent("custom-workspace").path)))
        XCTAssertFalse(defaultPaths.contains(PathTools.normalize(home.appendingPathComponent("Documents").path)))
        XCTAssertFalse(defaultPaths.contains(PathTools.normalize(home.appendingPathComponent("Desktop").path)))
    }

    func testDefaultSelectionExcludesWeakDocOnlyProjects() {
        let projects = [
            DiscoveredProject(path: "/work/strong", markers: ["package.json"], highConfidence: true),
            DiscoveredProject(path: "/work/weak", markers: ["AGENTS.md"], highConfidence: false),
        ]

        let selected = ProjectDiscovery.defaultSelection(
            projects: projects,
            excluding: [],
            highConfidenceOnly: true
        )
        XCTAssertEqual(selected, ["/work/strong"])
    }

    func testRetryAddsOnlyNewConfirmedProjectsAndPreservesExistingChoices() {
        let existing = Set(["/work/already-selected"])
        let recovered = [
            DiscoveredProject(path: "/work/recovered", markers: ["package.json"]),
            DiscoveredProject(path: "/work/review", markers: ["AGENTS.md"], highConfidence: false),
            DiscoveredProject(path: "/work/managed", markers: ["Cargo.toml"]),
        ]
        let selected = ProjectDiscovery.addingDefaultSelection(
            for: recovered,
            to: existing,
            excluding: ["/work/managed"]
        )
        XCTAssertEqual(selected, ["/work/already-selected", "/work/recovered"])
    }

    func testStreamingDiscoveryCapsAt300WithinBudget() async throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }

        for i in 0..<320 {
            let dir = try makeDirectory(String(format: "proj-%03d", i), in: root)
            try createFile("package.json", in: dir)
        }

        let scope = DiscoveryScope(
            id: "test",
            title: "Test",
            path: root.path,
            maxDepth: 4,
            category: .suggested,
            selectedByDefault: true,
            detail: nil
        )
        let started = Date()
        let report = await ProjectDiscovery.discoverStreaming(
            scopes: [scope],
            limit: 300,
            evidenceIndex: .empty
        ) { _ in }
        let elapsed = Date().timeIntervalSince(started)

        XCTAssertEqual(report.projects.count, 300)
        XCTAssertTrue(report.reachedLimit)
        XCTAssertFalse(report.cancelled)
        XCTAssertEqual(report.readScopeIDs, [scope.id])
        XCTAssertTrue(report.projects.allSatisfy { $0.scopeID == scope.id })
        XCTAssertLessThan(elapsed, 3.0)
    }

    func testStreamingDiscoveryReportsPermissionDeniedDirectories() async throws {
        let root = try makeTemporaryDirectory()
        let locked = try makeDirectory("locked", in: root)
        try createFile("package.json", in: locked)
        let readable = try makeDirectory("readable", in: root)
        try createFile("Package.swift", in: readable)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
            try? FileManager.default.removeItem(at: root)
        }

        let scope = DiscoveryScope(
            id: "test-perm",
            title: "Test",
            path: root.path,
            maxDepth: 2,
            category: .suggested,
            selectedByDefault: true,
            detail: nil
        )
        let report = await ProjectDiscovery.discoverStreaming(
            scopes: [scope],
            limit: 50,
            evidenceIndex: .empty
        ) { _ in }

        let issue = try XCTUnwrap(report.issues.first)
        XCTAssertTrue(issue.permissionDenied)
        XCTAssertEqual(PathTools.canonical(issue.path), PathTools.canonical(locked.path))
        XCTAssertEqual(report.projects.map(\.name), ["readable"])
        XCTAssertEqual(report.readScopeIDs, [scope.id])

        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
        let retry = await ProjectDiscovery.discoverStreaming(scopes: [issue.retryScope]) { _ in }
        let combined = report.replacingIssue(issue, with: retry)
        XCTAssertEqual(combined.projects.map(\.name), ["readable", "locked"])
        XCTAssertEqual(combined.projects.map(\.scopeID), [scope.id, scope.id])
        XCTAssertTrue(combined.issues.isEmpty)
    }

    func testStreamingDiscoveryMarksReadableEmptyScopesAsRead() async throws {
        let root = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let scope = DiscoveryScope(
            id: "test-empty",
            title: "Empty",
            path: root.path,
            maxDepth: 2,
            category: .suggested,
            selectedByDefault: true,
            detail: nil
        )

        let report = await ProjectDiscovery.discoverStreaming(
            scopes: [scope],
            evidenceIndex: .empty
        ) { _ in }

        XCTAssertTrue(report.projects.isEmpty)
        XCTAssertTrue(report.issues.isEmpty)
        XCTAssertEqual(report.readScopeIDs, [scope.id])
    }

    func testFastStreamingKeepsDiscoveryOrderInProgressAndSortsTheReport() async throws {
        let parent = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: parent) }
        let folders = try ["Zulu", "Alpha", "Maple"].map { name in
            let folder = try makeDirectory(name, in: parent)
            try createFile("package.json", in: folder)
            return DiscoveryScope(id: name, title: name, path: folder.path, maxDepth: 0,
                                  category: .custom, selectedByDefault: true)
        }
        let snapshots = LastDiscoverySnapshot()
        let report = await ProjectDiscovery.discoverStreaming(scopes: folders) { update in
            await snapshots.capture(update)
        }
        let last = await snapshots.names
        XCTAssertEqual(last, ["Zulu", "Alpha", "Maple"])
        XCTAssertEqual(report.projects.map(\.name), ["Alpha", "Maple", "Zulu"])
    }

    func testVisualQueueKeepsKnownSlotsAndBoundsABurstAfterCancellation() {
        let baseTime = ContinuousClock.now
        let projects = (0..<300).map { DiscoveredProject(path: "/isolated/project-\($0)", markers: [".git"]) }
        var order = DiscoveryRevealOrder()
        order.record(Array(projects.prefix(2)), at: baseTime)
        let previous = order.arrivals.map(\.startsAt)

        // A later snapshot can contain old paths and a large number of newly discovered repositories.
        let nextTime = baseTime + .milliseconds(40)
        order.record(projects, at: nextTime)
        XCTAssertEqual(order.arrivals.map(\.id), projects.map(\.path))
        XCTAssertEqual(Array(order.arrivals.map(\.startsAt).prefix(2)), previous)
        XCTAssertTrue(zip(order.arrivals.prefix(6), order.arrivals.dropFirst()).allSatisfy { $0.0.startsAt < $0.1.startsAt })
        XCTAssertLessThanOrEqual(order.arrivals.last?.startsAt ?? baseTime, nextTime + .milliseconds(650))

        order.retain(Array(projects.prefix(2)))
        XCTAssertEqual(order.arrivals.map(\.startsAt), previous)
        order.record([projects[2]], at: baseTime + .seconds(1))
        XCTAssertEqual(order.arrivals.map(\.id), Array(projects.prefix(3)).map(\.path))
        XCTAssertEqual(order.arrivals.last?.startsAt, baseTime + .seconds(1))
    }

    func testStreamingDiscoveryDoesNotMarkCompletelyDeniedScopeAsRead() async throws {
        let parent = try makeTemporaryDirectory()
        let denied = try makeDirectory("denied", in: parent)
        try createFile("package.json", in: denied)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: denied.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: denied.path)
            try? FileManager.default.removeItem(at: parent)
        }
        let scope = DiscoveryScope(
            id: "test-denied",
            title: "Denied",
            path: denied.path,
            maxDepth: 2,
            category: .suggested,
            selectedByDefault: true,
            detail: nil
        )

        let report = await ProjectDiscovery.discoverStreaming(
            scopes: [scope],
            evidenceIndex: .empty
        ) { _ in }

        XCTAssertTrue(report.projects.isEmpty)
        XCTAssertEqual(report.issues.map(\.scopeID), [scope.id])
        XCTAssertTrue(report.readScopeIDs.isEmpty)
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("FizzDeckDiscoveryTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func makeDirectory(_ name: String, in directory: URL) throws -> URL {
        let child = directory.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: child, withIntermediateDirectories: true)
        return child
    }

    private func createFile(_ name: String, in directory: URL) throws {
        try "test".write(
            to: directory.appendingPathComponent(name),
            atomically: true,
            encoding: .utf8
        )
    }
}

private actor LastDiscoverySnapshot {
    private(set) var names: [String] = []

    func capture(_ progress: DiscoveryProgress) {
        names = progress.projects.map(\.name)
    }
}

import XCTest
@testable import FizzDeck

final class PortAttributionTests: XCTestCase {
    func testOnlyTheOwningProjectOnASharedPortIsRunning() {
        let projects = (0..<5).map {
            PortAttributionProject(path: "/work/project-\($0)", port: 5173)
        }
        let states = PortAttributionResolver.resolve(
            projects: projects,
            listeners: [.init(port: 5173, pid: 101, cwdPath: "/work/project-3")]
        )
        XCTAssertEqual(states["/work/project-3"], .running)
        for index in 0..<5 where index != 3 {
            XCTAssertEqual(states["/work/project-\(index)"], .stopped)
        }
    }

    func testDeepestMonorepoDirectoryWins() {
        let projects = [
            PortAttributionProject(path: "/work/repo-dashboard", port: 5173),
            PortAttributionProject(path: "/work/repo-dashboard/apps/web", port: 5173),
            PortAttributionProject(path: "/work/other", port: 5173),
        ]
        let states = PortAttributionResolver.resolve(
            projects: projects,
            listeners: [.init(port: 5173, pid: 102, cwdPath: "/work/repo-dashboard/apps/web")]
        )
        XCTAssertEqual(states["/work/repo-dashboard/apps/web"], .running)
        XCTAssertEqual(states["/work/repo-dashboard"], .stopped)
        XCTAssertEqual(states["/work/other"], .stopped)
    }

    func testUnrelatedCwdCommandAndAncestorsDoNotClaimProjects() {
        let projects = (0..<5).map {
            PortAttributionProject(path: "/work/project-\($0)", port: 5173)
        }
        let states = PortAttributionResolver.resolve(
            projects: projects,
            listeners: [.init(
                port: 5173,
                pid: 103,
                cwdPath: "/tmp/other",
                command: "node /tmp/other/server.js",
                ancestorCwds: ["/tmp"]
            )]
        )
        XCTAssertTrue(states.values.allSatisfy { $0 == .stopped })
    }

    func testDistinctPortsAttributeIndependently() {
        let projects = [
            PortAttributionProject(path: "/work/a", port: 5173),
            PortAttributionProject(path: "/work/b", port: 3000),
            PortAttributionProject(path: "/work/c", port: 3000),
        ]
        let states = PortAttributionResolver.resolve(
            projects: projects,
            listeners: [
                .init(port: 5173, pid: 104, cwdPath: "/work/a"),
                .init(port: 3000, pid: 105, cwdPath: "/work/c"),
            ]
        )
        XCTAssertEqual(states, ["/work/a": .running, "/work/b": .stopped, "/work/c": .running])
    }

    func testManagedAlternatePortAndAncestorCwdOutrankAmbiguousConfiguration() {
        let projects = [
            PortAttributionProject(path: "/work/a", port: 5173),
            PortAttributionProject(path: "/work/b", port: 3000),
            PortAttributionProject(path: "/work/c", port: 3000),
        ]
        let managed = PortAttributionResolver.resolve(
            projects: projects,
            listeners: [.init(port: 4319, pid: 106, cwdPath: "/work/b", managedOwnerPath: "/work/b")]
        )
        XCTAssertEqual(managed["/work/b"], .running)
        XCTAssertEqual(managed["/work/a"], .stopped)

        let ancestor = PortAttributionResolver.resolve(
            projects: projects,
            listeners: [.init(port: 3000, pid: 107, cwdPath: "/work/c/apps/site",
                              ancestorCwds: ["/work/c"])]
        )
        XCTAssertEqual(ancestor["/work/c"], .running)
        XCTAssertEqual(ancestor["/work/b"], .stopped)
    }

    func testInvalidPortsNeverBecomeRunningAndCommandUsesPathBoundaries() {
        let projects = [
            PortAttributionProject(path: "/work/repo", port: nil),
            PortAttributionProject(path: "/work/repo-two", port: 5173),
        ]
        let states = PortAttributionResolver.resolve(
            projects: projects,
            listeners: [.init(port: 5173, pid: 108, command: "vite --root /work/repo-two")]
        )
        XCTAssertEqual(states["/work/repo"], .noPreview)
        XCTAssertEqual(states["/work/repo-two"], .running)

        let boundary = PortAttributionResolver.resolve(
            projects: projects,
            listeners: [.init(port: 5173, pid: 109, command: "vite --root /work/repo-two-backup")]
        )
        XCTAssertEqual(boundary["/work/repo-two"], .stopped)
    }
}

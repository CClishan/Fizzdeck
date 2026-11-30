import XCTest
@testable import FizzDeck

final class ProjectInspectorSelectionTests: XCTestCase {
    func testSelectionsHaveStableUniqueIdentities() {
        let change = GitChange(
            path: "Sources/App.swift",
            originalPath: nil,
            indexStatus: " ",
            worktreeStatus: "M",
            untracked: false,
            conflicted: false
        )
        let branch = BranchInfo(name: "main", date: "today", upstream: "origin/main")
        let commit = Commit(hash: "abc123", date: nil, subject: "Update", author: "Ada")
        let session = SessionRecord(
            tool: "codex",
            id: "session-1",
            cwd: "/work/project",
            startedAt: Date(timeIntervalSince1970: 1_000),
            modified: Date(timeIntervalSince1970: 2_000)
        )
        let mark = SessionMark(
            id: "mark-1",
            projectPath: "/work/project",
            createdAt: Date(timeIntervalSince1970: 3_000),
            kind: .gitSnapshot
        )
        let document = DocFile(
            file: "README.md",
            title: "README",
            bytes: 42,
            modified: nil,
            lines: 2
        )
        let script = ProjectScript(
            id: "npm:build",
            name: "build",
            command: "npm run build",
            source: .npm
        )
        let selections: [ProjectInspectorSelection] = [
            .file(change),
            .branch(branch),
            .commit(commit),
            .session(session),
            .mark(mark),
            .document(document),
            .service(.development),
            .service(.tests),
            .service(.script(script)),
        ]

        XCTAssertEqual(Set(selections.map(\.id)).count, selections.count)
        XCTAssertEqual(ProjectInspectorSelection.mark(mark).id, "mark:mark-1:")
        XCTAssertEqual(ProjectInspectorSelection.file(change).id, "file:Sources/App.swift")
        XCTAssertTrue(selections[0].isSameSelection(as: .file(change)))
        XCTAssertFalse(selections[0].isSameSelection(as: .document(document)))
    }

    func testMarkIdentitySurvivesMutableCheckpointState() {
        let original = SessionMark(
            id: "mark-2",
            projectPath: "/work/project",
            createdAt: Date(timeIntervalSince1970: 3_000),
            kind: .gitSnapshot
        )
        var updated = original
        updated.pinned = true

        XCTAssertNotEqual(original, updated)
        XCTAssertEqual(
            ProjectInspectorSelection.mark(original).id,
            ProjectInspectorSelection.mark(updated).id
        )
        XCTAssertTrue(
            ProjectInspectorSelection.mark(original)
                .isSameSelection(as: .mark(updated))
        )
    }

    func testInspectorWidthKeepsReferenceWindowContentUsable() {
        XCTAssertGreaterThanOrEqual(
            ProjectInspectorLayoutPolicy.idealColumnWidth,
            ProjectInspectorLayoutPolicy.minColumnWidth
        )
        XCTAssertLessThanOrEqual(
            ProjectInspectorLayoutPolicy.idealColumnWidth,
            ProjectInspectorLayoutPolicy.maxColumnWidth
        )
        let sidebar = SidebarLayout.expandedWidth + SidebarLayout.outerInset
        let dividerAndCardInsets = 1 + 2 * (FizzSpacing.page + FizzSpacing.panel)
        let narrow = ProjectInspectorLayoutPolicy.mainContentWidth(windowWidth: 1_000, sidebarWidth: sidebar)
        let wide = ProjectInspectorLayoutPolicy.mainContentWidth(windowWidth: 1_320, sidebarWidth: sidebar,
                                                                 columnWidth: ProjectInspectorLayoutPolicy.minColumnWidth)
        XCTAssertLessThan(narrow - dividerAndCardInsets, ProjectDetailLayoutPolicy.wideHeroMinimumWidth)
        XCTAssertGreaterThanOrEqual(wide - dividerAndCardInsets, ProjectDetailLayoutPolicy.wideHeroMinimumWidth)
    }
}

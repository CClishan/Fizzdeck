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

    func testHandoffSelectionKeepsAStableIdentityAndAWiderColumn() {
        XCTAssertEqual(ProjectInspectorSelection.handoff().id, "handoff:resume")
        XCTAssertEqual(ProjectInspectorSelection.handoff(.fixError).id, "handoff:fixError")
        XCTAssertEqual(ProjectInspectorSelection.handoff(.notes).id, "handoff:notes")
        XCTAssertTrue(ProjectInspectorSelection.handoff().isSameSelection(as: .handoff(.resume)))
        XCTAssertFalse(ProjectInspectorSelection.handoff(.resume).isSameSelection(as: .handoff(.notes)))
        XCTAssertEqual(ProjectInspectorSelection.handoff().symbol, "doc.on.clipboard")
        XCTAssertEqual(ProjectInspectorLayoutPolicy.columnWidth(for: .handoff()), 364)
        XCTAssertEqual(ProjectInspectorLayoutPolicy.columnWidth(for: .handoff(.fixError)), 364)
        XCTAssertEqual(ProjectInspectorLayoutPolicy.columnWidth(for: .version(.status)), ProjectInspectorLayoutPolicy.idealColumnWidth)
        XCTAssertEqual(ProjectInspectorLayoutPolicy.idealColumnWidth, 336)
    }

    func testProjectInfoBentoUsesThreeColumnsOnlyWhenWide() {
        XCTAssertEqual(ProjectInfoBentoColumns.count(width: 900, items: 3), 3)
        XCTAssertEqual(ProjectInfoBentoColumns.count(width: 780, items: 3), 3)
        XCTAssertEqual(ProjectInfoBentoColumns.count(width: 779, items: 3), 2)
        XCTAssertEqual(ProjectInfoBentoColumns.count(width: 520, items: 3), 2)
        XCTAssertEqual(ProjectInfoBentoColumns.count(width: 519, items: 3), 1)
        XCTAssertEqual(ProjectInfoBentoColumns.count(width: 900, items: 1), 1)
    }

    func testInspectorWidthKeepsReferenceWindowContentUsable() {
        let sidebar = SidebarLayout.expandedWidth + SidebarLayout.outerInset
        let pageInsets = 2 * FizzSpacing.page
        let narrow = ProjectInspectorLayoutPolicy.mainContentWidth(windowWidth: 1_000, sidebarWidth: sidebar)
        let wide = ProjectInspectorLayoutPolicy.mainContentWidth(windowWidth: 1_320, sidebarWidth: sidebar)
        XCTAssertGreaterThanOrEqual(narrow - pageInsets, 334)
        XCTAssertLessThan(narrow - pageInsets, ProjectDetailLayoutPolicy.wideHeroMinimumWidth)
        XCTAssertGreaterThanOrEqual(wide - pageInsets, ProjectDetailLayoutPolicy.wideHeroMinimumWidth)
    }
}

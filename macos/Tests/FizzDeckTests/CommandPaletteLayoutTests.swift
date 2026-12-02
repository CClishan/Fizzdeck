import SwiftUI
import XCTest
@testable import FizzDeck

final class CommandPaletteLayoutTests: XCTestCase {
    func testAllGroupsFitAtNaturalHeight() {
        let sizes = [1, 2, 3]
        let expected = CommandPaletteLayout.contentPadding
            + CommandPaletteLayout.sectionHeight * 3
            + CommandPaletteLayout.rowHeight * 6

        XCTAssertEqual(CommandPaletteLayout.resultsHeight(groupSizes: sizes), expected)
    }

    func testPartialGroupEndsAfterVisibleRows() {
        let height = CommandPaletteLayout.resultsHeight(groupSizes: [2, 8, 10])
        let fixed = CommandPaletteLayout.contentPadding + CommandPaletteLayout.sectionHeight * 2

        XCTAssertLessThanOrEqual(height, CommandPaletteLayout.maxHeight)
        XCTAssertGreaterThanOrEqual((height - fixed) / CommandPaletteLayout.rowHeight, 2)
        XCTAssertEqual((height - fixed).truncatingRemainder(dividingBy: CommandPaletteLayout.rowHeight), 0)
    }

    func testOrphanHeaderIsDroppedWhenNoRowsFit() {
        let height = CommandPaletteLayout.resultsHeight(groupSizes: [9, 1])
        let fullFirstGroup = CommandPaletteLayout.contentPadding
            + CommandPaletteLayout.sectionHeight
            + CommandPaletteLayout.rowHeight * 9

        XCTAssertGreaterThan(fullFirstGroup, CommandPaletteLayout.maxHeight)
        XCTAssertEqual(height, CommandPaletteLayout.contentPadding + CommandPaletteLayout.sectionHeight + CommandPaletteLayout.rowHeight * 8)
    }

    func testDualColumnOpensOnlyForAWideWindowWithAPreview() {
        XCTAssertFalse(CommandPaletteLayout.showsDualColumn(availableWidth: 919, hasPreview: true))
        XCTAssertFalse(CommandPaletteLayout.showsDualColumn(availableWidth: 920, hasPreview: true))
        XCTAssertFalse(CommandPaletteLayout.showsDualColumn(availableWidth: 943, hasPreview: true))
        XCTAssertTrue(CommandPaletteLayout.showsDualColumn(availableWidth: 944, hasPreview: true))
        XCTAssertFalse(CommandPaletteLayout.showsDualColumn(availableWidth: 1_200, hasPreview: false))
        XCTAssertEqual(
            CommandPaletteLayout.panelWidth(availableWidth: 944, hasPreview: true),
            CommandPaletteLayout.singleColumnWidth + CommandPaletteLayout.previewWidth
        )
        XCTAssertEqual(CommandPaletteLayout.panelWidth(availableWidth: 920, hasPreview: true), CommandPaletteLayout.singleColumnWidth)
        XCTAssertEqual(CommandPaletteLayout.panelWidth(availableWidth: 800, hasPreview: true), CommandPaletteLayout.singleColumnWidth)
        XCTAssertGreaterThanOrEqual(
            CommandPaletteLayout.dualColumnMinimumWidth - CommandPaletteLayout.singleColumnWidth - CommandPaletteLayout.previewWidth,
            32
        )
        XCTAssertEqual(CommandPaletteLayout.singleColumnWidth, 620)
        XCTAssertEqual(CommandPaletteLayout.previewWidth, 288)
    }

    func testPreviewTargetsStayOnProjectsSessionsAndRecentCopies() {
        let project = PaletteEntry(
            id: "project./tmp/app",
            group: "Projects",
            title: "App",
            subtitle: nil,
            symbol: "folder.fill",
            tint: .secondary,
            shortcut: nil,
            keywords: "app",
            previewTarget: .project("/tmp/app")
        ) {}
        let session = PaletteEntry(
            id: "session.1",
            group: "Conversations",
            title: "Chat",
            subtitle: nil,
            symbol: "bubble.left.and.bubble.right",
            tint: .secondary,
            shortcut: nil,
            keywords: "chat",
            previewTarget: .session(projectPath: "/tmp/app", sessionID: "codex:1")
        ) {}
        let action = PaletteEntry(
            id: "command.home",
            group: "Commands",
            title: "Home",
            subtitle: nil,
            symbol: "square.grid.2x2",
            tint: .secondary,
            shortcut: "⌘0",
            keywords: "home"
        ) {}

        XCTAssertEqual(project.previewTarget, .project("/tmp/app"))
        XCTAssertEqual(project.inGroup("Recent").previewTarget, .project("/tmp/app"))
        XCTAssertEqual(session.previewTarget, .session(projectPath: "/tmp/app", sessionID: "codex:1"))
        XCTAssertNil(action.previewTarget)
        XCTAssertNil(action.inGroup("Recent").previewTarget)
    }
}

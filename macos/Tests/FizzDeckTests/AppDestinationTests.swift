import XCTest
@testable import FizzDeck

final class AppDestinationTests: XCTestCase {
    func testDestinationHelpersReportActiveCase() {
        XCTAssertTrue(AppDestination.dashboard.isDashboard)
        XCTAssertFalse(AppDestination.dashboard.isLibrary)
        XCTAssertNil(AppDestination.dashboard.projectPath)

        let query = LibraryQuery(group: "网页", dirtyOnly: true)
        let library = AppDestination.library(query)
        XCTAssertTrue(library.isLibrary)
        XCTAssertEqual(library.libraryQuery, query)
        XCTAssertNil(library.projectPath)

        XCTAssertTrue(AppDestination.conversations.isConversations)
        XCTAssertFalse(AppDestination.conversations.isDashboard)
        XCTAssertTrue(AppDestination.cleanup.isCleanup)
        XCTAssertEqual(AppDestination.project("/tmp/app").projectPath, "/tmp/app")
    }

    @MainActor
    func testCommandFourOpensStatisticsAndClearsProjectContext() throws {
        let store = RepositoryStore()
        for (language, expected) in [(FizzLanguage.chinese, "统计"), (.english, "Statistics")] {
            try FizzL10n.$languageOverride.withValue(language) {
                let commands = AppDestination.workspaceCommands
                XCTAssertEqual(Set(commands.map(\.key)).count, commands.count)
                let command = try XCTUnwrap(commands.first { $0.key == "4" })
                XCTAssertEqual(command.title, expected)
                store.selectedPath = "/fixture/detail"
                store.requestedTab = .run
                store.requestedSessionID = "previous-session"
                store.isCommandPalettePresented = true
                store.openWorkspace(command.destination)
                XCTAssertEqual(store.destination, .recap)
                XCTAssertNil(store.selectedPath)
                XCTAssertNil(store.selectedHomeFilter)
                XCTAssertNil(store.requestedTab)
                XCTAssertNil(store.requestedSessionID)
                XCTAssertFalse(store.isCommandPalettePresented)
                store.openConversations()
                store.openRecap()
                XCTAssertEqual(store.destination, command.destination)
            }
        }
    }

    func testLibraryQueryTracksAndClearsFilters() {
        var query = LibraryQuery()
        XCTAssertFalse(query.hasActiveFilters)

        query.searchText = "  "
        XCTAssertFalse(query.hasActiveFilters)

        query.commitDayKey = "2026-11-20"
        XCTAssertTrue(query.hasActiveFilters)

        query.starredOnly = true
        query.group = "网页"
        query.clearFilters()
        XCTAssertFalse(query.hasActiveFilters)
        XCTAssertEqual(query, LibraryQuery())
    }

    @MainActor
    func testRepositoryStoreNavigationAndSelectedPathBridge() {
        let store = RepositoryStore()
        XCTAssertEqual(store.destination, .dashboard)
        XCTAssertEqual(store.selectedPath, RepositoryStore.homeSelection)

        store.openLibrary(LibraryQuery(group: "工具"))
        XCTAssertEqual(store.destination, .library(LibraryQuery(group: "工具")))
        XCTAssertNil(store.selectedPath)

        store.openConversations()
        XCTAssertEqual(store.destination, .conversations)
        XCTAssertNil(store.selectedPath)

        store.openCleanup()
        XCTAssertEqual(store.destination, .cleanup)
        XCTAssertNil(store.selectedPath)

        store.selectedPath = "/tmp/demo"
        XCTAssertEqual(store.destination, .project("/tmp/demo"))
        XCTAssertEqual(store.selectedPath, "/tmp/demo")

        store.selectedPath = RepositoryStore.selection(for: .dirty)
        XCTAssertEqual(store.destination, .library(LibraryQuery(dirtyOnly: true)))

        store.openDashboard()
        XCTAssertEqual(store.destination, .dashboard)
    }
}

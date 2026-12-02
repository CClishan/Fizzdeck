import XCTest
@testable import FizzDeck

final class MarkCassetteTests: XCTestCase {
    func testComparisonSplitsTheBarBetweenTheCheckpointAndCurrentChanges() {
        let comparison = MarkCassetteComparison.make(markedFiles: 4, dirtyCount: 2)

        XCTAssertEqual(comparison.markedCount, 4)
        XCTAssertEqual(comparison.dirtyCount, 2)
        XCTAssertEqual(comparison.markedShare, 4.0 / 6.0, accuracy: 0.000_1)
        XCTAssertEqual(comparison.dirtyShare, 2.0 / 6.0, accuracy: 0.000_1)
    }

    func testAnEmptyCheckpointAndCleanTreeLeaveTheBarEmpty() {
        let chinese = FizzL10n.$languageOverride.withValue(.chinese) {
            MarkCassetteComparison.make(markedFiles: 0, dirtyCount: 0)
        }
        XCTAssertEqual(chinese.markedShare, 0)
        XCTAssertEqual(chinese.dirtyShare, 0)
        XCTAssertEqual(chinese.summary, "当时和现在都没有未提交改动")

        let english = FizzL10n.$languageOverride.withValue(.english) {
            MarkCassetteComparison.make(markedFiles: 0, dirtyCount: 0)
        }
        XCTAssertEqual(english.summary, "Nothing was changed then, and nothing is uncommitted now")
    }

    func testOneSideFillsTheBar() {
        let marked = MarkCassetteComparison.make(markedFiles: 3, dirtyCount: 0)
        XCTAssertEqual(marked.markedShare, 1)
        XCTAssertEqual(marked.dirtyShare, 0)

        let dirty = MarkCassetteComparison.make(markedFiles: 0, dirtyCount: 5)
        XCTAssertEqual(dirty.markedShare, 0)
        XCTAssertEqual(dirty.dirtyShare, 1)

        let clamped = MarkCassetteComparison.make(markedFiles: -2, dirtyCount: 5)
        XCTAssertEqual(clamped.markedCount, 0)
        XCTAssertEqual(clamped.dirtyShare, 1)
    }

    func testSummaryNamesBothCounts() {
        let chinese = FizzL10n.$languageOverride.withValue(.chinese) {
            MarkCassetteComparison.make(markedFiles: 4, dirtyCount: 2)
        }
        XCTAssertEqual(chinese.summary, "当时 4 个文件，当前 2 个未提交")

        let onlyThen = FizzL10n.$languageOverride.withValue(.english) {
            MarkCassetteComparison.make(markedFiles: 1, dirtyCount: 0)
        }
        XCTAssertEqual(onlyThen.summary, "1 file then, nothing uncommitted now")

        let onlyNow = FizzL10n.$languageOverride.withValue(.english) {
            MarkCassetteComparison.make(markedFiles: 0, dirtyCount: 2)
        }
        XCTAssertEqual(onlyNow.summary, "No files then, 2 uncommitted files now")
    }
}

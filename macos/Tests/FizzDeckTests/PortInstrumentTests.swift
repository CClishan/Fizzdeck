import XCTest
@testable import FizzDeck

final class PortInstrumentTests: XCTestCase {
    func testTailKeepsTheLastFourLinesAndHighlightsFailures() {
        XCTAssertEqual(PortInstrumentLog.tail(""), [])
        XCTAssertEqual(PortInstrumentLog.tail(" \n\t\n "), [])
        XCTAssertEqual(PortInstrumentLog.tail("\n\n"), [])

        let many = (1...6).map { "line \($0)" }.joined(separator: "\n")
        let lines = PortInstrumentLog.tail(many + "\n")
        XCTAssertEqual(lines.map(\.text), ["line 3", "line 4", "line 5", "line 6"])
        XCTAssertTrue(lines.allSatisfy { !$0.highlighted })

        let mixed = """
        ready
        Build failed
        warning only
        NullPointerException: boom
        ERROR while binding
        """
        let highlighted = PortInstrumentLog.tail(mixed)
        XCTAssertEqual(highlighted.map(\.highlighted), [true, false, true, true])
        XCTAssertEqual(highlighted.map(\.text), ["Build failed", "warning only", "NullPointerException: boom", "ERROR while binding"])
    }

    func testTailClipsAnOverlongLineWithoutDroppingItsHighlight() {
        let marker = "error"
        let long = String(repeating: "a", count: 400) + marker
        let lines = PortInstrumentLog.tail(long)
        let line = lines.first
        XCTAssertEqual(lines.count, 1)
        XCTAssertEqual(line?.text.count, PortInstrumentLog.maxLineLength + 1)
        XCTAssertTrue(line?.text.hasPrefix(String(repeating: "a", count: 20)) == true)
        XCTAssertTrue(line?.text.hasSuffix("…") == true)
        XCTAssertFalse(line?.text.contains(marker) == true)
        XCTAssertEqual(line?.highlighted, true)
    }
}

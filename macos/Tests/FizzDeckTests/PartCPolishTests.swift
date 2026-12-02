import SwiftUI
import XCTest
@testable import FizzDeck

final class PartCPolishTests: XCTestCase {
    func testCommitHeatmapLayoutFitsNarrowAndWideWidths() {
        for range in HeatmapRange.allCases {
            let cols = range == .weeks26 ? 26 : 53
            for width in [CGFloat(220), CGFloat(300), CGFloat(360), CGFloat(520), CGFloat(900), CGFloat(1440)] {
                let metrics = CommitHeatmapLayout.metrics(
                    availableWidth: width,
                    columnCount: cols,
                    range: range
                )
                let totalWidth = CGFloat(cols) * metrics.dotSize
                    + CGFloat(max(0, cols - 1)) * metrics.spacing
                XCTAssertGreaterThanOrEqual(metrics.dotSize, 3.0)
                XCTAssertGreaterThanOrEqual(metrics.spacing, 1.0)
                XCTAssertLessThanOrEqual(
                    totalWidth,
                    width + 0.5,
                    "Heatmap overflowed width=\(width) range=\(range.rawValue)"
                )
                if width >= 360 {
                    XCTAssertEqual(totalWidth, width, accuracy: 0.5, "Heatmap left a gap at width=\(width) range=\(range.rawValue)")
                }
            }
        }

        let wide = CommitHeatmapLayout.metrics(availableWidth: 640, columnCount: 26, range: .weeks26)
        XCTAssertGreaterThanOrEqual(wide.dotSize, 10)
        XCTAssertLessThanOrEqual(wide.dotSize, 10.5)
        let wideTotal = 26 * wide.dotSize + 25 * wide.spacing
        XCTAssertEqual(wideTotal, 640, accuracy: 0.5)
        let rowSpacing = CommitHeatmapLayout.rowSpacing(
            dotSize: wide.dotSize,
            columnSpacing: wide.spacing,
            range: .weeks26
        )
        XCTAssertEqual(rowSpacing, 3.5, accuracy: 0.001)
        XCTAssertLessThanOrEqual(CommitHeatmapTransition.contentHeight(
            columns: heatmapColumns(columnCount: 26, rowCount: 7),
            range: .weeks26,
            matrixWidth: 900
        ), 100)

        let year = CommitHeatmapLayout.metrics(availableWidth: 640, columnCount: 52, range: .months12)
        let yearTotal = 52 * year.dotSize + 51 * year.spacing
        XCTAssertEqual(yearTotal, 640, accuracy: 0.5)
        XCTAssertLessThanOrEqual(year.dotSize, 8.5)
        XCTAssertEqual(CommitHeatmapLayout.rowSpacing(
            dotSize: year.dotSize,
            columnSpacing: year.spacing,
            range: .months12
        ), 2.5, accuracy: 0.001)
    }

    func testCommitHeatmapHitTestingUsesColumnAndRowSlots() {
        let hit = CommitHeatmapLayout.hitCell(
            at: CGPoint(x: 16, y: 5),
            columnCount: 26,
            rowCount: 7,
            dotSize: 10,
            spacing: 4
        )
        XCTAssertEqual(hit?.column, 1)
        XCTAssertEqual(hit?.row, 0)
        XCTAssertNil(CommitHeatmapLayout.hitCell(
            at: CGPoint(x: -1, y: 0),
            columnCount: 26,
            rowCount: 7,
            dotSize: 10,
            spacing: 4
        ))
        let last = CommitHeatmapLayout.hitCell(
            at: CGPoint(x: 359, y: 40),
            columnCount: 26,
            rowCount: 7,
            dotSize: 10,
            spacing: 4
        )
        XCTAssertEqual(last?.column, 25)
        XCTAssertEqual(last?.row, 2)

        let compactRows = CommitHeatmapLayout.hitCell(
            at: CGPoint(x: 5, y: 18),
            columnCount: 26,
            rowCount: 7,
            dotSize: 10,
            spacing: 20,
            rowSpacing: 3
        )
        XCTAssertEqual(compactRows?.column, 0)
        XCTAssertEqual(compactRows?.row, 1)
        XCTAssertNil(CommitHeatmapLayout.hitCell(
            at: CGPoint(x: 5, y: 89),
            columnCount: 26,
            rowCount: 7,
            dotSize: 10,
            spacing: 20,
            rowSpacing: 3
        ))
    }

    func testWideWeekBubbleSharesTheDotOrigin() {
        let width: CGFloat = 640
        let metrics = CommitHeatmapLayout.metrics(availableWidth: width, columnCount: 26, range: .weeks26)
        let leading = CommitHeatmapLayout.columnLeadingX(
            matrixWidth: width,
            columnCount: 26,
            dotSize: metrics.dotSize,
            spacing: metrics.spacing
        )
        XCTAssertEqual(leading, 0, accuracy: 0.01)
        let column = 4
        let stride = metrics.dotSize + metrics.spacing
        let dotCenter = leading + CGFloat(column) * stride + metrics.dotSize / 2
        let bubbleWidth: CGFloat = 160
        let inset: CGFloat = 16
        let bubble = CommitHeatmapLayout.hoverBubbleOriginX(
            column: column,
            columnCount: 26,
            matrixWidth: width,
            dotSize: metrics.dotSize,
            spacing: metrics.spacing,
            bubbleWidth: bubbleWidth,
            containerWidth: width + inset * 2,
            contentInset: inset
        )
        XCTAssertEqual(bubble + bubbleWidth / 2, inset + dotCenter, accuracy: 0.5)
        let hit = CommitHeatmapLayout.hitCell(
            at: CGPoint(x: dotCenter, y: metrics.dotSize / 2),
            columnCount: 26,
            rowCount: 7,
            dotSize: metrics.dotSize,
            spacing: metrics.spacing,
            originX: leading
        )
        XCTAssertEqual(hit?.column, column)
        XCTAssertEqual(hit?.row, 0)
    }

    @MainActor
    func testToastCenterReplacesAndDismissesCleanly() {
        let center = ToastCenter()
        XCTAssertNil(center.current)

        center.show("已复制命令", duration: 0)
        XCTAssertEqual(center.current?.title, "已复制命令")

        center.show("备注已保存", duration: 0)
        XCTAssertEqual(center.current?.title, "备注已保存")

        center.dismiss()
        XCTAssertNil(center.current)
    }

    func testFizzMotionHonorsReduceMotion() {
        XCTAssertNil(FizzMotion.resolved(true, FizzMotion.spring))
        XCTAssertNotNil(FizzMotion.resolved(false, FizzMotion.spring))
        XCTAssertNil(FizzMotion.resolved(true, FizzMotion.morph))
        XCTAssertNotNil(FizzMotion.resolved(false, FizzMotion.morph))
    }

    @MainActor
    func testHeatmapSummaryMemoReusesMatchingInputs() {
        let memo = HeatmapSummaryMemo()
        let first = memo.summary(snapshot: .empty, projects: [], range: .weeks26)
        let second = memo.summary(snapshot: .empty, projects: [], range: .weeks26)
        XCTAssertEqual(first, second)
        XCTAssertEqual(memo.buildCount, 1)
    }

    func testDiscoveryMascotPlaybackOnlyRunsWhileNeeded() {
        XCTAssertTrue(DiscoveryMascotPlayback.needsContinuousPlayback(
            expression: .looking,
            colorScheme: .dark,
            reduceMotion: false
        ))
        XCTAssertFalse(DiscoveryMascotPlayback.needsContinuousPlayback(
            expression: .looking,
            colorScheme: .light,
            reduceMotion: false
        ))
        XCTAssertFalse(DiscoveryMascotPlayback.needsContinuousPlayback(
            expression: .looking,
            colorScheme: .dark,
            reduceMotion: true
        ))
        XCTAssertFalse(DiscoveryMascotPlayback.needsContinuousPlayback(
            expression: .ready,
            colorScheme: .dark,
            reduceMotion: false
        ))
        XCTAssertEqual(DiscoveryMascotPlayback.gazeWindow, 0.30)
        XCTAssertEqual(DiscoveryMascotPlayback.beatWindow, 0.55)
        XCTAssertEqual(DiscoveryMascotPlayback.celebrateWindow, 0.95)
    }

    func testReleaseScriptsStripAfterIntentMetadataExtraction() throws {
        let macosRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        for name in ["build_and_run.sh", "package_dmg.sh"] {
            let source = try String(
                contentsOf: macosRoot.appendingPathComponent("script/\(name)"),
                encoding: .utf8
            )
            XCTAssertTrue(source.contains("-Xlinker -dead_strip"), name)
            let intent = try XCTUnwrap(source.range(of: "bundle_intents.sh"), name)
            let strip = try XCTUnwrap(source.range(of: "strip -x \"$APP_BINARY\"", range: intent.upperBound..<source.endIndex), name)
            XCTAssertGreaterThan(strip.lowerBound, intent.lowerBound, name)
        }
    }

    private func heatmapColumns(columnCount: Int, rowCount: Int) -> [[HeatmapDayCell]] {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        return (0..<columnCount).map { column in
            (0..<rowCount).map { row in
                HeatmapDayCell(
                    id: "\(column)-\(row)",
                    date: start.addingTimeInterval(Double(column * rowCount + row) * 86_400),
                    count: 0,
                    level: 0,
                    isFuture: false,
                    projects: []
                )
            }
        }
    }
}

import AppKit
import SwiftUI
import XCTest
@testable import FizzDeck

final class RasterTests: XCTestCase {
    @MainActor func testMeterClampsFractionsAndKeepsNonzeroAndFullDistinct() {
        let size = CGSize(width: 40, height: 6)
        let cases: [(Double, Int)] = [(.nan, 0), (.infinity, 0), (-.infinity, 0), (-1, 0), (0, 0),
                                      (0.001, 1), (0.4, 4), (0.999, 9), (1, 10), (3, 10)]
        for (fraction, expected) in cases {
            let paths = FizzRasterMeter.paths(fraction: fraction, ticks: 10, in: size)
            for index in 0..<10 {
                let center = CGPoint(x: 4 * index + 2, y: 3)
                XCTAssertEqual(paths.lit.contains(center), index < expected, "\(fraction) at \(index)")
                XCTAssertEqual(paths.unlit.contains(center), index >= expected)
            }
        }

        for (width, ticks) in [(CGFloat.zero, 10), (1, 10), (.infinity, 10), (40, 0), (40, -1)] {
            let paths = FizzRasterMeter.paths(fraction: 0.5, ticks: ticks, in: .init(width: width, height: 6))
            XCTAssertTrue(paths.lit.isEmpty && paths.unlit.isEmpty)
        }
        let narrow = FizzRasterMeter.paths(fraction: 1, ticks: .max, in: .init(width: 9, height: 6)).lit
        XCTAssertEqual(narrow.boundingRect, CGRect(x: 0.75, y: 0, width: 7.5, height: 6))
        XCTAssertFalse(narrow.contains(.init(x: 3, y: 3)))
    }

    @MainActor func testMeterDrawsEvenTwoPointTicksWithTransparentGaps() throws {
        let meter = FizzRasterMeter(fraction: 0.5, ticks: 8, tint: .black)
            .frame(width: 32, height: 6).environment(\.colorScheme, .light)
        let bitmap = try render(meter)
        XCTAssertEqual(bitmap.pixelsWide, 64)
        for x in 0..<64 {
            let alpha = try XCTUnwrap(bitmap.colorAt(x: x, y: 5)).alphaComponent
            if (2..<6).contains(x % 8) {
                if x < 32 { XCTAssertGreaterThan(alpha, 0.95) }
                else { XCTAssertGreaterThan(alpha, 0.02); XCTAssertLessThan(alpha, 0.2) }
            } else {
                XCTAssertLessThan(alpha, 0.01)
            }
        }
    }

    @MainActor func testReducedMotionDrawsFourStaticStaggeredOneAndAHalfPointBars() throws {
        let bitmap = try render(AIWorkingEqualizer.waveform(reduceMotion: true).foregroundStyle(.black))
        XCTAssertEqual(bitmap.pixelsWide, 21)
        XCTAssertEqual(bitmap.pixelsHigh, 16)
        let pixelHeights = try (0..<bitmap.pixelsWide).map { x in
            try (0..<bitmap.pixelsHigh).filter { y in
                try XCTUnwrap(bitmap.colorAt(x: x, y: y)).alphaComponent > 0.5
            }.count
        }
        XCTAssertEqual(pixelHeights, [7, 7, 7, 0, 0, 0, 14, 14, 14, 0, 0, 0, 10, 10, 10, 0, 0, 0, 16, 16, 16])
    }

    @MainActor func testHeatDotsGrowWithActivityAndStayCenteredInTheirHitArea() {
        let rect = CGRect(x: 8, y: 12, width: 9, height: 10)
        let levels = [0, 1, 25, 26, 70, 100, .max].map { FizzHeatmapDot.level(count: $0, peak: 100) }
        XCTAssertEqual(levels, [0, 1, 1, 2, 3, 4, 4])
        var previous: CGFloat = 0
        for level in 0...4 {
            let dot = FizzHeatmapDot(level: level).path(in: rect)
            let bounds = dot.boundingRect
            XCTAssertEqual(bounds.width, bounds.height, accuracy: 0.001)
            XCTAssertEqual(bounds.midX, rect.midX, accuracy: 0.001)
            XCTAssertEqual(bounds.midY, rect.midY, accuracy: 0.001)
            XCTAssertGreaterThan(bounds.width, previous)
            XCTAssertLessThanOrEqual(bounds.width, rect.width)
            XCTAssertFalse(dot.contains(CGPoint(x: bounds.minX + 0.1, y: bounds.minY + 0.1)))
            previous = bounds.width
        }
        XCTAssertEqual(FizzHeatmapDot.level(count: 1, peak: 0), 0)
        XCTAssertTrue(FizzHeatmapDot(level: 4).path(in: .zero).isEmpty)
    }

    func testHeatDaySpeechIncludesYearAndAllProjectsInBothLanguages() {
        let projects = ["One", "Two", "Three", "Four"].map { HeatmapProjectCount(name: $0, path: $0, count: 1) }
        let day = HeatmapDayCell(id: "2001-01-01", date: Date(timeIntervalSinceReferenceDate: 43_200),
                                 count: 4, level: 4, isFuture: false, projects: projects)
        for language: FizzLanguage in [.chinese, .english] {
            FizzL10n.$languageOverride.withValue(language) {
                let label = day.rasterLabel(full: true)
                XCTAssertTrue(label.contains("2001"))
                XCTAssertTrue(label.contains(FizzL10n.text("4 次提交", "Commits: 4")))
                for project in projects { XCTAssertTrue(label.contains("\(project.name) 1")) }
                XCTAssertFalse(day.rasterLabel().contains("Four"))
            }
        }
    }

    func testFiveTickHeaderKeepsAllSevenDaysOfCoverData() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 12)))
        let size = CGSize(width: 20, height: 7)
        for (index, tick) in [0, 1, 2, 2, 3, 4, 4].enumerated() {
            let pattern = ProjectRasterPattern(weekly: ["2026-11-\(23 + index)": 1], sessions: [], now: now, calendar: calendar)
            let full = pattern.bars(in: size), badge = pattern.bars(in: size, ticks: 5)
            XCTAssertEqual(full.count, 42)
            XCTAssertEqual(badge.count, 5)
            XCTAssertEqual(badge.map(\.width), Array(repeating: 2, count: 5))
            XCTAssertEqual(badge.indices.filter { badge[$0].height == full[index * 6].height }, [tick])
        }
    }

    @MainActor private func render(_ view: some View) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
    }
}

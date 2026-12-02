import SwiftUI
import XCTest
@testable import FizzDeck

final class MotionPolishTests: XCTestCase {
    func testFizzMotionFadeStaysShortWhileResolvedStillDropsSpatialMotion() {
        XCTAssertEqual(FizzMotion.reducedFade, FizzMotion.panel)
        XCTAssertEqual(FizzMotion.reducedFade, .easeOut(duration: 0.12))
        XCTAssertEqual(FizzMotion.fade(true, FizzMotion.standard), FizzMotion.reducedFade)
        XCTAssertEqual(FizzMotion.fade(false, FizzMotion.standard), FizzMotion.standard)
        XCTAssertEqual(FizzMotion.fade(true, FizzMotion.quick), FizzMotion.reducedFade)
        XCTAssertNil(FizzMotion.resolved(true, FizzMotion.standard))
        XCTAssertEqual(FizzMotion.resolved(false, FizzMotion.quick), FizzMotion.quick)
        XCTAssertNotEqual(FizzMotion.fade(true, FizzMotion.spring), FizzMotion.resolved(true, FizzMotion.spring) as Animation?)
    }

    func testHeatmapMorphsOnlyWhenTheRangeChanges() {
        XCTAssertTrue(CommitHeatmapTransition.shouldMorph(rangeChanged: true, widthChanged: false))
        XCTAssertFalse(CommitHeatmapTransition.shouldMorph(rangeChanged: true, widthChanged: true))
        XCTAssertFalse(CommitHeatmapTransition.shouldMorph(rangeChanged: false, widthChanged: true))
        XCTAssertFalse(CommitHeatmapTransition.shouldMorph(rangeChanged: false, widthChanged: false))
    }

    func testHeatmapResizeRepaintsTargetGeometryWithoutInterpolation() {
        let skipped = CommitHeatmapTransition.dots(
            columns: heatmapColumns([["a", "future"], ["c"]], future: ["future"]),
            range: .weeks26,
            matrixWidth: 220
        )
        XCTAssertEqual(skipped.map(\.id), ["a", "c"])

        let columns = heatmapColumns((0..<26).map { ["d\($0)"] })
        let narrow = CommitHeatmapTransition.dots(columns: columns, range: .weeks26, matrixWidth: 220)
        let wide = CommitHeatmapTransition.dots(columns: columns, range: .weeks26, matrixWidth: 640)
        XCTAssertEqual(narrow.count, 26)
        XCTAssertGreaterThan(wide[0].dotSize, narrow[0].dotSize)
        XCTAssertNotEqual(wide[25].x, narrow[25].x)
        XCTAssertEqual(narrow[0].x, 0, accuracy: 0.01)
        XCTAssertEqual(wide[0].y, narrow[0].y)

        let settled = CommitHeatmapTransition.render(
            fromColumns: columns,
            toColumns: heatmapColumns([["only-new"]]),
            fromRange: .weeks26,
            toRange: .months12,
            matrixWidth: 640,
            progress: 0.35,
            reduceMotion: false,
            morphing: false
        )
        XCTAssertEqual(settled.map(\.id), ["only-new"])
        XCTAssertEqual(settled[0].opacity, 1)
        XCTAssertEqual(settled[0].role, .shared)
        let painted = CommitHeatmapTransition.dots(
            columns: heatmapColumns([["only-new"]]), range: .months12, matrixWidth: 640
        )
        XCTAssertEqual(settled[0].x, painted[0].x)
        XCTAssertEqual(settled[0].dotSize, painted[0].dotSize)
    }

    func testSharedHeatmapDotsMoveAndUnmatchedColumnsFadeOnTheHalf() {
        let from = [
            CommitHeatmapTransition.Dot(id: "shared", x: 0, y: 4, dotSize: 12, level: 1),
            CommitHeatmapTransition.Dot(id: "leaving", x: 20, y: 4, dotSize: 12, level: 2),
        ]
        let to = [
            CommitHeatmapTransition.Dot(id: "shared", x: 40, y: 10, dotSize: 8, level: 3),
            CommitHeatmapTransition.Dot(id: "arriving", x: 80, y: 0, dotSize: 8, level: 4),
        ]

        let start = CommitHeatmapTransition.samples(from: from, to: to, progress: 0, reduceMotion: false)
        XCTAssertEqual(ids(start), ["shared", "leaving"])
        XCTAssertEqual(sample(start, "shared").x, 0)
        XCTAssertEqual(sample(start, "shared").dotSize, 12)

        let early = CommitHeatmapTransition.samples(from: from, to: to, progress: 0.25, reduceMotion: false)
        XCTAssertEqual(ids(early), ["shared", "leaving"])
        XCTAssertEqual(sample(early, "shared").x, 10, accuracy: 0.001)
        XCTAssertEqual(sample(early, "shared").y, 5.5, accuracy: 0.001)
        XCTAssertEqual(sample(early, "shared").dotSize, 11, accuracy: 0.001)
        XCTAssertEqual(sample(early, "shared").opacity, 1)
        XCTAssertEqual(sample(early, "shared").level, 3)
        XCTAssertEqual(sample(early, "shared").role, .shared)
        XCTAssertEqual(sample(early, "leaving").opacity, 0.5, accuracy: 0.001)
        XCTAssertEqual(sample(early, "leaving").x, 20)
        XCTAssertEqual(sample(early, "leaving").role, .departing)

        let halfway = CommitHeatmapTransition.samples(from: from, to: to, progress: 0.5, reduceMotion: false)
        XCTAssertEqual(ids(halfway), ["shared"])
        XCTAssertEqual(sample(halfway, "shared").x, 20, accuracy: 0.001)
        XCTAssertEqual(sample(halfway, "shared").dotSize, 10, accuracy: 0.001)

        let late = CommitHeatmapTransition.samples(from: from, to: to, progress: 0.75, reduceMotion: false)
        XCTAssertEqual(ids(late), ["shared", "arriving"])
        XCTAssertEqual(sample(late, "shared").x, 30, accuracy: 0.001)
        XCTAssertEqual(sample(late, "shared").dotSize, 9, accuracy: 0.001)
        XCTAssertEqual(sample(late, "arriving").opacity, 0.5, accuracy: 0.001)
        XCTAssertEqual(sample(late, "arriving").x, 80)
        XCTAssertEqual(sample(late, "arriving").dotSize, 8)
        XCTAssertEqual(sample(late, "arriving").role, .arriving)

        let end = CommitHeatmapTransition.samples(from: from, to: to, progress: 1, reduceMotion: false)
        XCTAssertEqual(ids(end), ["shared", "arriving"])
        XCTAssertEqual(sample(end, "shared").x, 40)
        XCTAssertEqual(sample(end, "arriving").opacity, 1)

        XCTAssertEqual(CommitHeatmapTransition.arrivingOpacity(0.5), 0)
        XCTAssertEqual(CommitHeatmapTransition.departingOpacity(0), 1)
        XCTAssertEqual(CommitHeatmapTransition.departingOpacity(0.5), 0)
    }

    func testReducedHeatmapMotionCrossfadesWithoutMovingOrResizingDots() {
        let from = [CommitHeatmapTransition.Dot(id: "shared", x: 0, y: 0, dotSize: 12, level: 1)]
        let to = [CommitHeatmapTransition.Dot(id: "shared", x: 30, y: 6, dotSize: 7, level: 4)]
        let frames = CommitHeatmapTransition.samples(from: from, to: to, progress: 0.5, reduceMotion: true)
        XCTAssertEqual(frames.count, 2)
        XCTAssertEqual(frames[0].x, 0)
        XCTAssertEqual(frames[0].dotSize, 12)
        XCTAssertEqual(frames[0].opacity, 0.5, accuracy: 0.001)
        XCTAssertEqual(frames[0].role, .departing)
        XCTAssertEqual(frames[1].x, 30)
        XCTAssertEqual(frames[1].y, 6)
        XCTAssertEqual(frames[1].dotSize, 7)
        XCTAssertEqual(frames[1].opacity, 0.5, accuracy: 0.001)
        XCTAssertEqual(frames[1].role, .arriving)
        XCTAssertNotEqual(frames[0].dotSize, (frames[0].dotSize + frames[1].dotSize) / 2)
    }

    func testProjectTabDirectionCoversEveryPageAndReduceMotionDropsTheOffset() {
        let tabs = ProjectTab.allCases
        XCTAssertEqual(tabs, [.progress, .run, .version, .info])
        for previous in tabs {
            for next in tabs {
                let direction = ProjectTabTransitionPolicy.direction(from: previous, to: next)
                let start = tabs.firstIndex(of: previous)!
                let end = tabs.firstIndex(of: next)!
                if start == end {
                    XCTAssertEqual(direction, 0)
                } else {
                    XCTAssertEqual(direction, end > start ? 1 : -1)
                }
                XCTAssertEqual(
                    ProjectTabTransitionPolicy.incomingOffset(progress: 0, direction: direction, reduceMotion: true),
                    0
                )
            }
        }

        XCTAssertEqual(ProjectTabTransitionPolicy.direction(from: .progress, to: .run), 1)
        XCTAssertEqual(ProjectTabTransitionPolicy.direction(from: .info, to: .version), -1)
        XCTAssertEqual(ProjectTabTransitionPolicy.direction(from: .run, to: .run), 0)
        XCTAssertEqual(ProjectTabTransitionPolicy.travel, 15)
        XCTAssertGreaterThanOrEqual(ProjectTabTransitionPolicy.travel, 14)
        XCTAssertLessThanOrEqual(ProjectTabTransitionPolicy.travel, 16)

        XCTAssertEqual(ProjectTabTransitionPolicy.incomingOffset(progress: 0, direction: 1, reduceMotion: false), 15)
        XCTAssertEqual(ProjectTabTransitionPolicy.incomingOffset(progress: 0, direction: -1, reduceMotion: false), -15)
        XCTAssertEqual(ProjectTabTransitionPolicy.incomingOffset(progress: 0.5, direction: 1, reduceMotion: false), 7.5)
        XCTAssertEqual(ProjectTabTransitionPolicy.incomingOffset(progress: 1, direction: -1, reduceMotion: false), 0)
        XCTAssertEqual(ProjectTabTransitionPolicy.incomingOpacity(progress: 0), 0)
        XCTAssertEqual(ProjectTabTransitionPolicy.incomingOpacity(progress: 1), 1)

        XCTAssertEqual(ProjectTabTransitionPolicy.outgoingOpacity(progress: 0, reduceMotion: false), 1)
        XCTAssertEqual(ProjectTabTransitionPolicy.outgoingOpacity(progress: 0.15, reduceMotion: false), 0.5, accuracy: 0.001)
        XCTAssertEqual(ProjectTabTransitionPolicy.outgoingOpacity(progress: 0.3, reduceMotion: false), 0)
        XCTAssertEqual(ProjectTabTransitionPolicy.outgoingOpacity(progress: 1, reduceMotion: false), 0)
        XCTAssertEqual(ProjectTabTransitionPolicy.outgoingOpacity(progress: 0.3, reduceMotion: true), 0.7, accuracy: 0.001)
        XCTAssertEqual(ProjectTabTransitionPolicy.outgoingOpacity(progress: 1, reduceMotion: true), 0)
        XCTAssertEqual(ProjectTabTransitionPolicy.animation(reduceMotion: false), FizzMotion.quick)
        XCTAssertEqual(ProjectTabTransitionPolicy.animation(reduceMotion: true), FizzMotion.reducedFade)
    }

    func testAttentionExtrasStaggerForwardAndReverseWithoutMovingTheFirstFour() {
        for index in 0..<4 {
            XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: index, extraCount: 12, expanding: true, reduceMotion: false), 0)
            XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: index, extraCount: 12, expanding: false, reduceMotion: false), 0)
        }
        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 4, extraCount: 9, expanding: true, reduceMotion: false), 0)
        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 5, extraCount: 9, expanding: true, reduceMotion: false), 0.024, accuracy: 0.0001)
        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 12, extraCount: 20, expanding: true, reduceMotion: false), 0.192, accuracy: 0.0001)
        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 30, extraCount: 40, expanding: true, reduceMotion: false), 0.192, accuracy: 0.0001)

        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 12, extraCount: 9, expanding: false, reduceMotion: false), 0)
        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 4, extraCount: 9, expanding: false, reduceMotion: false), 0.192, accuracy: 0.0001)
        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 6, extraCount: 3, expanding: false, reduceMotion: false), 0, accuracy: 0.0001)
        XCTAssertEqual(AttentionQueueExpandMotion.staggerStep(itemIndex: 12), 8)
        XCTAssertEqual(Double(AttentionQueueExpandMotion.maxStaggerSteps) * AttentionQueueExpandMotion.stagger, 0.192, accuracy: 0.0001)

        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 8, extraCount: 10, expanding: true, reduceMotion: true), 0)
        XCTAssertEqual(AttentionQueueExpandMotion.delay(itemIndex: 8, extraCount: 10, expanding: false, reduceMotion: true), 0)
        XCTAssertEqual(AttentionQueueExpandMotion.verticalOffset(reduceMotion: false), 10)
        XCTAssertEqual(AttentionQueueExpandMotion.verticalOffset(reduceMotion: true), 0)
        XCTAssertEqual(AttentionQueueExpandMotion.layoutAnimation(reduceMotion: true), FizzMotion.reducedFade)
        XCTAssertEqual(AttentionQueueExpandMotion.layoutAnimation(reduceMotion: false), FizzMotion.quick)
        XCTAssertEqual(
            AttentionQueueExpandMotion.itemAnimation(itemIndex: 3, extraCount: 6, expanding: true, reduceMotion: false),
            FizzMotion.quick
        )
        XCTAssertEqual(
            AttentionQueueExpandMotion.itemAnimation(itemIndex: 5, extraCount: 6, expanding: true, reduceMotion: false),
            FizzMotion.quick.delay(0.024)
        )
        XCTAssertEqual(
            AttentionQueueExpandMotion.itemAnimation(itemIndex: 9, extraCount: 8, expanding: true, reduceMotion: true),
            FizzMotion.reducedFade
        )
    }

    func testSelectionIslandSecondaryLabelsWaitAndStayAccessibleWithTheMode() {
        XCTAssertEqual(LibrarySelectionIslandMotion.secondaryEnterDelay, 0.18, accuracy: 0.001)
        XCTAssertEqual(LibrarySelectionIslandMotion.secondaryExitDuration, 0.08, accuracy: 0.001)
        XCTAssertEqual(
            LibrarySelectionIslandMotion.secondaryEnterAnimation,
            .easeOut(duration: 0.16).delay(0.18)
        )
        XCTAssertEqual(LibrarySelectionIslandMotion.secondaryExitAnimation, .easeOut(duration: 0.08))

        XCTAssertEqual(LibrarySelectionIslandMotion.secondaryOpacity(motion: .morph, selecting: true, revealed: false), 0)
        XCTAssertEqual(LibrarySelectionIslandMotion.secondaryOpacity(motion: .morph, selecting: true, revealed: true), 1)
        XCTAssertEqual(LibrarySelectionIslandMotion.secondaryOpacity(motion: .morph, selecting: false, revealed: true), 0)
        XCTAssertEqual(LibrarySelectionIslandMotion.secondaryOpacity(motion: .fade, selecting: true, revealed: false), 1)
        XCTAssertEqual(LibrarySelectionIslandMotion.secondaryOpacity(motion: .fade, selecting: false, revealed: true), 1)

        XCTAssertTrue(LibrarySelectionIslandMotion.controlsAccessible(selecting: true))
        XCTAssertFalse(LibrarySelectionIslandMotion.controlsAccessible(selecting: false))
        XCTAssertTrue(LibrarySelectionIslandMotion.controlsAccessible(selecting: true))
    }

    private func ids(_ frames: [CommitHeatmapTransition.Sample]) -> [String] {
        frames.map(\.id)
    }

    private func sample(_ frames: [CommitHeatmapTransition.Sample], _ id: String) -> CommitHeatmapTransition.Sample {
        frames.first { $0.id == id }!
    }

    private func heatmapColumns(_ rows: [[String]], future: Set<String> = []) -> [[HeatmapDayCell]] {
        rows.map { column in
            column.map { id in
                HeatmapDayCell(
                    id: id,
                    date: Date(timeIntervalSinceReferenceDate: 0),
                    count: future.contains(id) ? 0 : 1,
                    level: future.contains(id) ? 0 : 1,
                    isFuture: future.contains(id),
                    projects: []
                )
            }
        }
    }
}

import CoreGraphics
import SwiftUI
import XCTest
@testable import FizzDeck

final class MotionBatch2Tests: XCTestCase {
    func testRightDrawerMotionUsesASpatialSpringAndGuardedExitMath() {
        let width: CGFloat = 348
        let inset: CGFloat = 24
        let offscreen = RightDrawerMotion.offscreenOffset(drawerWidth: width, trailingInset: inset)
        XCTAssertEqual(offscreen, 388, accuracy: 0.001)

        XCTAssertEqual(RightDrawerMotion.dragOffset(42), 42)
        XCTAssertEqual(RightDrawerMotion.dragOffset(-16), -12, accuracy: 0.001)
        XCTAssertEqual(RightDrawerMotion.dragOffset(0), 0)

        XCTAssertFalse(RightDrawerMotion.shouldDismiss(
            translation: 80, predictedEndTranslation: 80, drawerWidth: 360
        ))
        XCTAssertTrue(RightDrawerMotion.shouldDismiss(
            translation: 120, predictedEndTranslation: 120, drawerWidth: 360
        ))
        XCTAssertTrue(RightDrawerMotion.shouldDismiss(
            translation: 40, predictedEndTranslation: 140, drawerWidth: 360
        ))

        XCTAssertEqual(RightDrawerMotion.shadowOpacity(offset: 0, offscreen: offscreen), 1)
        XCTAssertEqual(
            RightDrawerMotion.shadowOpacity(offset: offscreen * 0.65, offscreen: offscreen),
            1,
            accuracy: 0.001
        )
        XCTAssertEqual(
            RightDrawerMotion.shadowOpacity(offset: offscreen * 0.825, offscreen: offscreen),
            0.5,
            accuracy: 0.001
        )
        XCTAssertEqual(RightDrawerMotion.shadowOpacity(offset: offscreen, offscreen: offscreen), 0)

        XCTAssertEqual(
            RightDrawerMotion.enterAnimation(reduceMotion: false),
            .spring(response: 0.34, dampingFraction: 0.88)
        )
        XCTAssertEqual(
            RightDrawerMotion.retargetAnimation(reduceMotion: false),
            RightDrawerMotion.enterAnimation(reduceMotion: false)
        )
        XCTAssertEqual(
            RightDrawerMotion.exitAnimation(reduceMotion: false),
            .timingCurve(0.25, 0.1, 0.25, 1.0, duration: 0.22)
        )
        XCTAssertEqual(
            RightDrawerMotion.exitAnimation(reduceMotion: false, flung: true),
            .spring(response: 0.26, dampingFraction: 0.84)
        )
        XCTAssertEqual(RightDrawerMotion.enterAnimation(reduceMotion: true), FizzMotion.reducedFade)
        XCTAssertEqual(RightDrawerMotion.exitAnimation(reduceMotion: true), FizzMotion.reducedFade)
        XCTAssertEqual(
            RightDrawerMotion.visualOffset(
                offset: 90, offscreen: offscreen, reduceMotion: true, originFlightSuppressed: false
            ),
            0
        )
        XCTAssertEqual(
            RightDrawerMotion.visualOffset(
                offset: 90, offscreen: offscreen, reduceMotion: false, originFlightSuppressed: false
            ),
            90
        )
        XCTAssertEqual(
            RightDrawerMotion.contentOpacity(isPresent: false, reduceMotion: true, explicitOpacity: 0.4),
            0.4,
            accuracy: 0.001
        )
        XCTAssertEqual(RightDrawerMotion.contentOpacity(isPresent: false, reduceMotion: false, explicitOpacity: 1), 0)
    }

    func testInspectorOriginClampsToTheContainerAndFallsBackWhenTheAnchorIsGone() {
        let container = CGRect(x: 0, y: 0, width: 1000, height: 700)
        let column = ProjectInspectorOriginMotion.columnRect(container: container, columnWidth: 336, pageInset: 24)
        XCTAssertEqual(column, CGRect(x: 664, y: 24, width: 312, height: 652))

        let handoff = ProjectInspectorOriginMotion.columnRect(container: container, columnWidth: 364, pageInset: 24)
        XCTAssertEqual(handoff.width, 340, accuracy: 0.001)
        XCTAssertEqual(handoff.minX, 636, accuracy: 0.001)

        let source = CGRect(x: 100, y: 120, width: 220, height: 36)
        let placed = ProjectInspectorOriginMotion.placement(
            source: source, column: column, container: container, reduceMotion: false
        )
        XCTAssertFalse(placed.fellBackToTrailingEdge)
        XCTAssertEqual(placed.scale, ProjectInspectorOriginMotion.startScale)
        let scaledWidth = column.width * placed.scale
        let scaledHeight = column.height * placed.scale
        let origin = CGPoint(x: column.minX + placed.dx, y: column.minY + placed.dy)
        XCTAssertGreaterThanOrEqual(origin.x, container.minX)
        XCTAssertLessThanOrEqual(origin.x + scaledWidth, container.maxX + 0.001)
        XCTAssertGreaterThanOrEqual(origin.y, container.minY)
        XCTAssertLessThanOrEqual(origin.y + scaledHeight, container.maxY + 0.001)
        XCTAssertEqual(origin.y, min(source.minY, container.maxY - scaledHeight), accuracy: 0.001)
        XCTAssertLessThan(placed.dx, 0)

        let missing = ProjectInspectorOriginMotion.placement(
            source: nil, column: column, container: container, reduceMotion: false
        )
        XCTAssertTrue(missing.fellBackToTrailingEdge)
        XCTAssertEqual(missing.dx, ProjectInspectorOriginMotion.trailingFallback)
        XCTAssertEqual(missing.dy, 0)
        XCTAssertEqual(missing.scale, 1)

        let offscreen = CGRect(x: 0, y: -80, width: 120, height: 24)
        XCTAssertFalse(container.intersects(offscreen))
        let fallen = ProjectInspectorOriginMotion.placement(
            source: offscreen, column: column, container: container, reduceMotion: false
        )
        XCTAssertEqual(fallen, missing)

        let reduced = ProjectInspectorOriginMotion.placement(
            source: source, column: column, container: container, reduceMotion: true
        )
        XCTAssertEqual(reduced, .identity)
    }

    func testInspectorFlightKeepsTheHeaderStillAndReopensWithoutGettingStuck() {
        let start = ProjectInspectorOriginMotion.visual(
            placement: ProjectInspectorOriginMotion.Placement(dx: -80, dy: 24, scale: 0.96, fellBackToTrailingEdge: false),
            progress: 0,
            reduceMotion: false,
            spatial: true
        )
        XCTAssertEqual(start.dx, -80)
        XCTAssertEqual(start.dy, 24)
        XCTAssertEqual(start.scale, 0.96)
        XCTAssertEqual(start.opacity, 1)

        let settled = ProjectInspectorOriginMotion.visual(
            placement: ProjectInspectorOriginMotion.Placement(dx: -80, dy: 24, scale: 0.96, fellBackToTrailingEdge: false),
            progress: 1,
            reduceMotion: false,
            spatial: true
        )
        XCTAssertEqual(settled.dx, 0)
        XCTAssertEqual(settled.scale, 1)
        XCTAssertEqual(settled.opacity, 1)

        let reduced = ProjectInspectorOriginMotion.visual(
            placement: ProjectInspectorOriginMotion.Placement(dx: -80, dy: 24, scale: 0.96, fellBackToTrailingEdge: false),
            progress: 0.25,
            reduceMotion: true,
            spatial: true
        )
        XCTAssertEqual(reduced.dx, 0)
        XCTAssertEqual(reduced.dy, 0)
        XCTAssertEqual(reduced.scale, 1)
        XCTAssertEqual(reduced.opacity, 0.25, accuracy: 0.001)

        XCTAssertEqual(ProjectInspectorOriginMotion.secondaryDelay, 0.15, accuracy: 0.001)
        XCTAssertEqual(ProjectInspectorOriginMotion.secondaryOpacity(progress: 0, reduceMotion: false, showsImmediately: false), 0)
        XCTAssertEqual(ProjectInspectorOriginMotion.secondaryOpacity(progress: 0.5, reduceMotion: false, showsImmediately: false), 0)
        XCTAssertEqual(ProjectInspectorOriginMotion.secondaryOpacity(progress: 0.75, reduceMotion: false, showsImmediately: false), 0.5, accuracy: 0.001)
        XCTAssertEqual(ProjectInspectorOriginMotion.secondaryOpacity(progress: 1, reduceMotion: false, showsImmediately: false), 1)
        XCTAssertEqual(ProjectInspectorOriginMotion.secondaryOpacity(progress: 0, reduceMotion: true, showsImmediately: false), 1)
        XCTAssertEqual(ProjectInspectorOriginMotion.secondaryOpacity(progress: 0.2, reduceMotion: false, showsImmediately: true), 1)
        XCTAssertEqual(ProjectInspectorOriginMotion.flightAnimation(reduceMotion: true), FizzMotion.reducedFade)
        XCTAssertEqual(ProjectInspectorOriginMotion.flightAnimation(reduceMotion: false), FizzMotion.drawer)

        var flight = ProjectInspectorFlight.closed
        flight = ProjectInspectorFlight.reduce(flight, event: .present(id: "file:a", originID: "file:a"), reduceMotion: false)
        XCTAssertEqual(flight.phase, .opening)
        XCTAssertTrue(flight.spatial)
        XCTAssertTrue(flight.defersSecondary)
        XCTAssertTrue(flight.suppressesMainLayout)
        flight = ProjectInspectorFlight.reduce(flight, event: .settleOpen, reduceMotion: false)
        XCTAssertEqual(flight.phase, .open)
        XCTAssertFalse(flight.spatial)
        XCTAssertFalse(flight.defersSecondary)

        let switched = ProjectInspectorFlight.reduce(flight, event: .present(id: "commit:b", originID: "commit:b"), reduceMotion: false)
        XCTAssertEqual(switched.phase, .switching)
        XCTAssertFalse(switched.spatial)
        XCTAssertFalse(switched.defersSecondary)
        XCTAssertFalse(switched.suppressesMainLayout)

        let same = ProjectInspectorFlight.reduce(switched, event: .present(id: "commit:b", originID: "commit:b"), reduceMotion: false)
        XCTAssertEqual(same, switched)

        var closing = ProjectInspectorFlight.reduce(flight, event: .dismiss, reduceMotion: false)
        XCTAssertEqual(closing.phase, .closing)
        XCTAssertEqual(closing.selectionID, "file:a")
        XCTAssertTrue(closing.spatial)
        closing = ProjectInspectorFlight.reduce(closing, event: .present(id: "file:a", originID: "file:a"), reduceMotion: false)
        XCTAssertEqual(closing.phase, .opening)
        XCTAssertTrue(closing.keepsMounted)
        closing = ProjectInspectorFlight.reduce(closing, event: .dismiss, reduceMotion: false)
        XCTAssertEqual(closing.phase, .closing)
        XCTAssertEqual(ProjectInspectorFlight.reduce(closing, event: .settleClose, reduceMotion: false), .closed)
        XCTAssertEqual(ProjectInspectorFlight.reduce(.closed, event: .settleClose, reduceMotion: false), .closed)

        let faded = ProjectInspectorFlight.reduce(.closed, event: .present(id: "handoff", originID: ProjectInspectorOrigin.handoff), reduceMotion: true)
        XCTAssertEqual(faded.phase, .opening)
        XCTAssertFalse(faded.spatial)
        XCTAssertFalse(faded.defersSecondary)
        XCTAssertEqual(ProjectInspectorOrigin.id(for: .handoff(.resume)), ProjectInspectorOrigin.handoff)
    }

    func testLibraryMorphCapsVisiblePairsAndSkipsMotionWhenReduced() {
        var cards: [LibraryViewModeTransition.Item] = []
        for index in 0..<40 {
            cards.append(LibraryViewModeTransition.Item(
                id: "p\(index)",
                frame: CGRect(x: CGFloat(index % 4) * 200, y: CGFloat(index / 4) * 20, width: 180, height: 16)
            ))
        }
        let viewport = CGRect(x: 0, y: 0, width: 800, height: 10_000)
        let visible = LibraryViewModeTransition.visible(cards, in: viewport)
        XCTAssertEqual(visible.count, LibraryViewModeTransition.maxAnimatedItems)
        XCTAssertEqual(visible.first?.id, "p0")
        XCTAssertEqual(visible.last?.id, "p17")

        let scrolled = CGRect(x: 0, y: 80, width: 800, height: 40)
        let onScreen = LibraryViewModeTransition.visible(cards, in: scrolled)
        XCTAssertFalse(onScreen.contains { $0.frame.maxY <= 80 || $0.frame.minY >= 120 })
        XCTAssertLessThanOrEqual(onScreen.count, 18)

        let table = CGRect(x: 12, y: 40, width: 600, height: 800)
        let rows = LibraryViewModeTransition.listFrames(
            orderedIDs: (0..<30).map { "p\($0)" },
            tableBounds: table,
            viewport: CGRect(x: 0, y: 0, width: 700, height: 140)
        )
        XCTAssertEqual(rows.first?.frame.minY, table.minY + LibraryViewModeTransition.headerInset)
        XCTAssertEqual(rows[1].frame.minY, rows[0].frame.minY + LibraryViewModeTransition.rowPitch)
        XCTAssertEqual(rows[0].frame.height, LibraryViewModeTransition.rowPitch)
        XCTAssertEqual(rows[0].frame.minX, table.minX)
        XCTAssertTrue(rows.allSatisfy { $0.frame.intersects(CGRect(x: 0, y: 0, width: 700, height: 140)) })

        let tokens = LibraryViewModeTransition.tokens(
            from: [
                .init(id: "a", frame: CGRect(x: 0, y: 0, width: 10, height: 10)),
                .init(id: "b", frame: CGRect(x: 0, y: 20, width: 10, height: 10)),
                .init(id: "c", frame: CGRect(x: 0, y: 40, width: 10, height: 10)),
            ],
            to: [
                .init(id: "b", frame: CGRect(x: 30, y: 70, width: 40, height: 34)),
                .init(id: "c", frame: CGRect(x: 30, y: 104, width: 40, height: 34)),
                .init(id: "d", frame: CGRect(x: 30, y: 138, width: 40, height: 34)),
            ],
            titles: ["b": "Beta", "c": "Gamma"],
            reduceMotion: false
        )
        XCTAssertEqual(tokens.map(\.id), ["b", "c"])
        XCTAssertEqual(tokens[0].title, "Beta")
        XCTAssertEqual(tokens[0].from.minY, 20)
        XCTAssertEqual(tokens[0].to.minY, 70)

        let halfway = LibraryViewModeTransition.interpolate(tokens[0].from, tokens[0].to, 0.5, reduceMotion: false)
        XCTAssertEqual(halfway.minX, 15, accuracy: 0.001)
        XCTAssertEqual(halfway.minY, 45, accuracy: 0.001)
        XCTAssertEqual(halfway.width, 25, accuracy: 0.001)
        let held = LibraryViewModeTransition.interpolate(tokens[0].from, tokens[0].to, 0.25, reduceMotion: true)
        XCTAssertEqual(held, tokens[0].from)

        XCTAssertTrue(LibraryViewModeTransition.tokens(from: cards, to: cards, reduceMotion: true).isEmpty)
    }

    func testCommandPaletteMotionIgnoresTheWidthBreakpoint() {
        XCTAssertTrue(CommandPaletteMotion.animatesPreviewLayout(
            hasPreviewChanged: true, wideEnoughChanged: false, wideEnough: true, reduceMotion: false
        ))
        XCTAssertFalse(CommandPaletteMotion.animatesPreviewLayout(
            hasPreviewChanged: true, wideEnoughChanged: true, wideEnough: true, reduceMotion: false
        ))
        XCTAssertFalse(CommandPaletteMotion.animatesPreviewLayout(
            hasPreviewChanged: false, wideEnoughChanged: true, wideEnough: true, reduceMotion: false
        ))
        XCTAssertFalse(CommandPaletteMotion.animatesPreviewLayout(
            hasPreviewChanged: true, wideEnoughChanged: false, wideEnough: false, reduceMotion: false
        ))
        XCTAssertFalse(CommandPaletteMotion.animatesPreviewLayout(
            hasPreviewChanged: true, wideEnoughChanged: false, wideEnough: true, reduceMotion: true
        ))
        XCTAssertEqual(
            CommandPaletteMotion.layoutAnimation(
                hasPreviewChanged: true, wideEnoughChanged: false, wideEnough: true, reduceMotion: false
            ),
            FizzMotion.quick
        )
        XCTAssertNil(CommandPaletteMotion.layoutAnimation(
            hasPreviewChanged: true, wideEnoughChanged: true, wideEnough: true, reduceMotion: false
        ))
        XCTAssertNil(CommandPaletteMotion.layoutAnimation(
            hasPreviewChanged: true, wideEnoughChanged: false, wideEnough: true, reduceMotion: true
        ))

        let hidden = CommandPaletteMotion.entrance(progress: 0, reduceMotion: false)
        XCTAssertEqual(hidden.offsetY, -10)
        XCTAssertEqual(hidden.scale, 0.985, accuracy: 0.0001)
        XCTAssertEqual(hidden.opacity, 0)
        let shown = CommandPaletteMotion.entrance(progress: 1, reduceMotion: false)
        XCTAssertEqual(shown.offsetY, 0)
        XCTAssertEqual(shown.scale, 1, accuracy: 0.0001)
        XCTAssertEqual(shown.opacity, 1)
        let reduced = CommandPaletteMotion.entrance(progress: 0, reduceMotion: true)
        XCTAssertEqual(reduced.offsetY, 0)
        XCTAssertEqual(reduced.scale, 1)
        XCTAssertEqual(reduced.opacity, 0)
        XCTAssertEqual(CommandPaletteMotion.entrance(progress: 1, reduceMotion: true).opacity, 1)
        XCTAssertFalse(CommandPaletteMotion.repeatsPreviewSlide(paneAlreadyOpen: true))
        XCTAssertTrue(CommandPaletteMotion.repeatsPreviewSlide(paneAlreadyOpen: false))
        XCTAssertEqual(CommandPaletteLayout.dualColumnMinimumWidth, 944)
    }

    func testRecapKeepsThePreviousPeriodAndDropsSpatialMotion() {
        XCTAssertEqual(WeeklyRecapTransition.displayedRange(stored: .week, requested: .month), .week)
        XCTAssertEqual(WeeklyRecapTransition.displayedRange(stored: .quarter, requested: .all), .quarter)
        XCTAssertNil(WeeklyRecapTransition.displayedRange(stored: nil, requested: .week))
        XCTAssertFalse(WeeklyRecapTransition.allowsPolishOrShare(stored: .week, requested: .month))
        XCTAssertFalse(WeeklyRecapTransition.allowsPolishOrShare(stored: nil, requested: .week))
        XCTAssertTrue(WeeklyRecapTransition.allowsPolishOrShare(stored: .month, requested: .month))

        XCTAssertNil(WeeklyRecapTransition.barAnimation(reduceMotion: true))
        XCTAssertEqual(WeeklyRecapTransition.barAnimation(reduceMotion: false), FizzMotion.standard)
        XCTAssertNil(WeeklyRecapTransition.numericAnimation(reduceMotion: true))
        XCTAssertEqual(WeeklyRecapTransition.numericAnimation(reduceMotion: false), FizzMotion.standard)
        XCTAssertEqual(WeeklyRecapTransition.contentFade(reduceMotion: true), FizzMotion.reducedFade)
        XCTAssertEqual(WeeklyRecapTransition.contentFade(reduceMotion: false), FizzMotion.standard)

        let container = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let column = ProjectInspectorOriginMotion.columnRect(
            container: container,
            columnWidth: ProjectInspectorLayoutPolicy.idealColumnWidth,
            pageInset: FizzSpacing.page
        )
        let row = CGRect(x: 40, y: 180, width: 360, height: 44)
        let motion = ProjectInspectorOriginMotion.placement(
            source: row, column: column, container: container, reduceMotion: false
        )
        XCTAssertNotEqual(motion.dx, 0)
        XCTAssertEqual(motion.scale, 0.96, accuracy: 0.001)
        let reduced = ProjectInspectorOriginMotion.placement(
            source: row, column: column, container: container, reduceMotion: true
        )
        XCTAssertEqual(reduced.dx, 0)
        XCTAssertEqual(reduced.scale, 1)
        var flight = ProjectInspectorFlight.reduce(.closed, event: .present(id: "/repo", originID: "/repo"), reduceMotion: false)
        XCTAssertEqual(flight.phase, .opening)
        flight = ProjectInspectorFlight.reduce(flight, event: .dismiss, reduceMotion: true)
        XCTAssertEqual(flight.phase, .closing)
        XCTAssertFalse(flight.spatial)
    }
}

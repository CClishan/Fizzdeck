import CoreGraphics
import SwiftUI
import XCTest
@testable import FizzDeck

@MainActor final class MotionBatch3Tests: XCTestCase {
    func testHandoffMorphSlotMatchesTheTrailingInspectorAndLerpsTheCard() {
        let window = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let destination = HoverPeekHandoffMorph.destination(in: window)
        let width = ProjectInspectorLayoutPolicy.handoffColumnWidth - FizzSpacing.page
        XCTAssertEqual(width, 340, accuracy: 0.001)
        XCTAssertEqual(
            destination,
            CGRect(x: 1076, y: FizzSpacing.row + FizzSpacing.page, width: 340, height: 844)
        )
        XCTAssertEqual(destination.maxX, window.maxX - FizzSpacing.page, accuracy: 0.001)
        XCTAssertEqual(destination.minY, window.minY + FizzSpacing.row + FizzSpacing.page, accuracy: 0.001)
        XCTAssertEqual(destination.maxY, window.maxY - FizzSpacing.page, accuracy: 0.001)

        let shifted = CGRect(x: 16, y: 12, width: 800, height: 600)
        let shiftedSlot = HoverPeekHandoffMorph.destination(in: shifted)
        XCTAssertEqual(shiftedSlot.width, width, accuracy: 0.001)
        XCTAssertEqual(shiftedSlot.maxX, shifted.maxX - FizzSpacing.page, accuracy: 0.001)
        XCTAssertEqual(shiftedSlot.minY, shifted.minY + FizzSpacing.row + FizzSpacing.page, accuracy: 0.001)

        let source = CGRect(x: 40, y: 80, width: 320, height: 180)
        XCTAssertEqual(
            HoverPeekHandoffMorph.frame(source: source, destination: destination, progress: 0, reduceMotion: false),
            source
        )
        XCTAssertEqual(
            HoverPeekHandoffMorph.frame(source: source, destination: destination, progress: 1, reduceMotion: false),
            destination
        )
        let mid = HoverPeekHandoffMorph.frame(source: source, destination: destination, progress: 0.5, reduceMotion: false)
        XCTAssertEqual(mid.minX, (source.minX + destination.minX) / 2, accuracy: 0.001)
        XCTAssertEqual(mid.minY, (source.minY + destination.minY) / 2, accuracy: 0.001)
        XCTAssertEqual(mid.width, (source.width + destination.width) / 2, accuracy: 0.001)
        XCTAssertEqual(mid.height, (source.height + destination.height) / 2, accuracy: 0.001)

        XCTAssertEqual(HoverPeekHandoffMorph.secondaryOpacity(progress: 0), 0)
        XCTAssertEqual(HoverPeekHandoffMorph.secondaryOpacity(progress: 0.5), 0)
        XCTAssertEqual(HoverPeekHandoffMorph.secondaryOpacity(progress: 0.25), 0)
        XCTAssertEqual(HoverPeekHandoffMorph.secondaryOpacity(progress: 0.75), 0.5, accuracy: 0.001)
        XCTAssertEqual(HoverPeekHandoffMorph.secondaryOpacity(progress: 1), 1)
        XCTAssertEqual(HoverPeekHandoffMorph.secondaryOpacity(progress: 1.4), 1)
        XCTAssertEqual(HoverPeekHandoffMorph.secondaryOpacity(progress: -0.2), 0)
    }

    func testHandoffMorphSkipsTheFlightWhenMotionIsReduced() throws {
        let source = CGRect(x: 40, y: 80, width: 320, height: 180)
        let destination = HoverPeekHandoffMorph.destination(in: CGRect(x: 0, y: 0, width: 1440, height: 900))
        let skipped = HoverPeekHandoffMorph.frame(source: source, destination: destination, progress: 0, reduceMotion: true)
        XCTAssertEqual(skipped, destination)
        XCTAssertFalse(HoverPeekHandoffMorph.usesSpatialFlight(reduceMotion: true, source: source))
        XCTAssertFalse(HoverPeekHandoffMorph.usesSpatialFlight(reduceMotion: false, source: .zero))
        XCTAssertTrue(HoverPeekHandoffMorph.usesSpatialFlight(reduceMotion: false, source: source))
        XCTAssertEqual(HoverPeekHandoffMorph.animation(reduceMotion: true), FizzMotion.reducedFade)
        XCTAssertEqual(HoverPeekHandoffMorph.animation(reduceMotion: false), FizzMotion.morph)
        XCTAssertEqual(FizzMotion.reducedFade, FizzMotion.panel)

        let morph = HandoffPeekMorphController()
        XCTAssertFalse(morph.begin(
            projectPath: "/repo",
            title: "Repo",
            scenario: .resume,
            source: source,
            reduceMotion: true
        ))
        XCTAssertNil(morph.flight)
        XCTAssertFalse(morph.isFlying)
        XCTAssertFalse(morph.suppressesOriginFlight(for: "/repo"))

        XCTAssertTrue(morph.begin(
            projectPath: "/repo",
            title: "Repo",
            scenario: .fixError,
            source: source,
            reduceMotion: false
        ))
        let flight = try XCTUnwrap(morph.flight)
        XCTAssertTrue(flight.active)
        XCTAssertEqual(flight.scenario, .fixError)
        XCTAssertEqual(flight.source, source)
        XCTAssertTrue(morph.suppressesOriginFlight(for: "/repo"))
        XCTAssertFalse(morph.suppressesOriginFlight(for: "/other"))
        let token = flight.token
        morph.finish(token: token &+ 1)
        XCTAssertNotNil(morph.flight)
        morph.finish(token: token)
        XCTAssertNil(morph.flight)

        XCTAssertTrue(morph.begin(
            projectPath: "/repo", title: "Repo", scenario: .resume, source: source, reduceMotion: false
        ))
        morph.cancel()
        XCTAssertNil(morph.flight)
        morph.cancel()
        XCTAssertNil(morph.flight)
    }

    func testProjectNavigationTravelsHorizontallyAndReturnsToTheRecordedAnchor() throws {
        let source = CGRect(x: 20, y: 48, width: 200, height: 44)
        let heroX: CGFloat = 320
        let depart = ProjectNavigationTransition.frame(source: source, heroX: heroX, progress: 0, direction: .enter)
        XCTAssertEqual(depart, source)
        let midway = ProjectNavigationTransition.frame(source: source, heroX: heroX, progress: 0.5, direction: .enter)
        XCTAssertEqual(midway.minX, 170, accuracy: 0.001)
        XCTAssertEqual(midway.minY, source.minY)
        XCTAssertEqual(midway.width, source.width)
        XCTAssertEqual(midway.height, source.height)
        let arrived = ProjectNavigationTransition.frame(source: source, heroX: heroX, progress: 1, direction: .enter)
        XCTAssertEqual(arrived.minX, heroX, accuracy: 0.001)
        XCTAssertEqual(arrived.minY, source.minY)

        let backStart = ProjectNavigationTransition.frame(source: source, heroX: heroX, progress: 0, direction: .back)
        XCTAssertEqual(backStart.minX, heroX, accuracy: 0.001)
        XCTAssertEqual(backStart.minY, source.minY)
        XCTAssertEqual(backStart.size, source.size)
        XCTAssertEqual(
            ProjectNavigationTransition.frame(source: source, heroX: heroX, progress: 1, direction: .back),
            source
        )
        XCTAssertEqual(ProjectNavigationTransition.heroX(detailMinX: 300), 300 + FizzSpacing.page, accuracy: 0.001)
        XCTAssertEqual(ProjectNavigationTransition.animation(reduceMotion: true), FizzMotion.reducedFade)
        XCTAssertEqual(ProjectNavigationTransition.animation(reduceMotion: false), FizzMotion.standard)

        let card = CGRect(x: 36, y: 90, width: 240, height: 52)
        let library = CGRect(x: 280, y: 140, width: 180, height: 160)
        let sidebar = CGRect(x: 12, y: 220, width: 200, height: 28)
        let frames: [ProjectNavigationTransition.AnchorKey: CGRect] = [
            .init(kind: .continueCard, projectPath: "/p"): card,
            .init(kind: .libraryCard, projectPath: "/p"): library,
            .init(kind: .sidebarRow, projectPath: "/p"): sidebar,
        ]
        let entered = ProjectNavigationTransition.Anchor(
            projectPath: "/p",
            title: "P",
            sourceKind: .continueCard,
            sourceFrame: card,
            origin: .workbench
        )
        let home = try XCTUnwrap(ProjectNavigationTransition.returnMatch(
            projectPath: "/p", destination: .workbench, lastEntered: entered, frames: frames
        ))
        XCTAssertEqual(home.frame, card)
        XCTAssertEqual(home.kind, .continueCard)
        XCTAssertFalse(home.fellBackToSidebar)

        let shelf = try XCTUnwrap(ProjectNavigationTransition.returnMatch(
            projectPath: "/p",
            destination: .library,
            lastEntered: ProjectNavigationTransition.Anchor(
                projectPath: "/p", title: "P", sourceKind: .libraryCard, sourceFrame: library, origin: .library
            ),
            frames: frames
        ))
        XCTAssertEqual(shelf.frame, library)
        XCTAssertFalse(shelf.fellBackToSidebar)

        var withoutCard = frames
        withoutCard[.init(kind: .continueCard, projectPath: "/p")] = nil
        let fromSidebar = ProjectNavigationTransition.Anchor(
            projectPath: "/p", title: "P", sourceKind: .sidebarRow, sourceFrame: sidebar, origin: .workbench
        )
        let fallback = try XCTUnwrap(ProjectNavigationTransition.returnMatch(
            projectPath: "/p", destination: .workbench, lastEntered: fromSidebar, frames: withoutCard
        ))
        XCTAssertEqual(fallback.kind, .sidebarRow)
        XCTAssertEqual(fallback.frame, sidebar)
        XCTAssertTrue(fallback.fellBackToSidebar)

        let remembered = try XCTUnwrap(ProjectNavigationTransition.returnMatch(
            projectPath: "/p", destination: .workbench, lastEntered: entered, frames: [:]
        ))
        XCTAssertEqual(remembered.frame, card)
        XCTAssertFalse(remembered.fellBackToSidebar)

        XCTAssertNil(ProjectNavigationTransition.returnMatch(
            projectPath: "/other", destination: .workbench, lastEntered: entered, frames: frames
        ))
        XCTAssertNil(ProjectNavigationTransition.returnPlan(
            projectPath: "/p",
            destination: .library,
            lastEntered: fromSidebar,
            frames: [:],
            reduceMotion: false,
            suppressedByHandoffMorph: false
        ))

        let suppressed = try XCTUnwrap(ProjectNavigationTransition.returnPlan(
            projectPath: "/p",
            destination: .workbench,
            lastEntered: entered,
            frames: frames,
            reduceMotion: false,
            suppressedByHandoffMorph: true
        ))
        XCTAssertFalse(suppressed.usesOverlay)
        XCTAssertEqual(suppressed.frame, card)

        let faded = try XCTUnwrap(ProjectNavigationTransition.returnPlan(
            projectPath: "/p",
            destination: .workbench,
            lastEntered: entered,
            frames: frames,
            reduceMotion: true,
            suppressedByHandoffMorph: false
        ))
        XCTAssertFalse(faded.usesOverlay)
        XCTAssertFalse(ProjectNavigationTransition.usesOverlay(
            reduceMotion: true, suppressedByHandoffMorph: false, source: card
        ))
        XCTAssertFalse(ProjectNavigationTransition.usesOverlay(
            reduceMotion: false, suppressedByHandoffMorph: true, source: card
        ))
        XCTAssertTrue(ProjectNavigationTransition.usesOverlay(
            reduceMotion: false, suppressedByHandoffMorph: false, source: card
        ))
    }

    func testFlightControllerRecordsTheEnterAndFallsBackWithoutNotifyingOnAnchorWrites() throws {
        let controller = ProjectNavigationFlightController()
        let notes = ObservationNotes()
        func arm() {
            withObservationTracking {
                _ = controller.flight
            } onChange: {
                notes.increment()
            }
        }

        arm()
        let card = CGRect(x: 16, y: 32, width: 180, height: 40)
        let sidebar = CGRect(x: 8, y: 180, width: 160, height: 28)
        controller.registerAnchor(kind: .continueCard, projectPath: "/p", frame: .zero)
        controller.registerAnchor(kind: .continueCard, projectPath: "/p", frame: card)
        controller.registerAnchor(kind: .continueCard, projectPath: "/p", frame: CGRect(x: 1, y: 1, width: 0, height: 10))
        controller.registerAnchor(kind: .sidebarRow, projectPath: "/p", frame: sidebar)
        controller.noteDetailMinX(260)
        controller.noteDetailMinX(0)
        XCTAssertEqual(notes.value, 0)
        XCTAssertEqual(controller.anchorFrame(kind: .continueCard, projectPath: "/p"), card)
        XCTAssertEqual(controller.detailHeroX, 260 + FizzSpacing.page, accuracy: 0.001)

        XCTAssertFalse(controller.beginEnter(
            projectPath: "/p",
            title: "P",
            kind: .continueCard,
            origin: .workbench,
            reduceMotion: true,
            handoffMorphActive: false
        ))
        XCTAssertNil(controller.flight)
        let reduced = try XCTUnwrap(controller.recordedAnchor())
        XCTAssertEqual(reduced.projectPath, "/p")
        XCTAssertEqual(reduced.title, "P")
        XCTAssertEqual(reduced.sourceKind, .continueCard)
        XCTAssertEqual(reduced.sourceFrame, card)
        XCTAssertEqual(reduced.origin, .workbench)
        XCTAssertEqual(notes.value, 0)

        XCTAssertFalse(controller.beginEnter(
            projectPath: "/p",
            title: "P",
            kind: .continueCard,
            origin: .workbench,
            reduceMotion: false,
            handoffMorphActive: true
        ))
        XCTAssertNil(controller.flight)
        XCTAssertEqual(notes.value, 0)

        XCTAssertTrue(controller.beginEnter(
            projectPath: "/p",
            title: "P",
            kind: .continueCard,
            origin: .workbench,
            reduceMotion: false,
            handoffMorphActive: false
        ))
        XCTAssertEqual(notes.value, 1)
        let flight = try XCTUnwrap(controller.flight)
        XCTAssertEqual(flight.direction, .enter)
        XCTAssertEqual(flight.sourceFrame, card)
        XCTAssertEqual(flight.heroX, controller.detailHeroX, accuracy: 0.001)
        XCTAssertTrue(flight.active)
        let start = ProjectNavigationTransition.frame(
            source: flight.sourceFrame, heroX: flight.heroX, progress: 0, direction: .enter
        )
        let end = ProjectNavigationTransition.frame(
            source: flight.sourceFrame, heroX: flight.heroX, progress: 1, direction: .enter
        )
        XCTAssertEqual(start, card)
        XCTAssertEqual(end.minX, flight.heroX, accuracy: 0.001)
        XCTAssertEqual(end.minY, card.minY)
        XCTAssertGreaterThan(end.minX, start.minX)

        arm()
        controller.registerAnchor(kind: .libraryCard, projectPath: "/p", frame: CGRect(x: 4, y: 4, width: 20, height: 20))
        XCTAssertEqual(notes.value, 1)

        let matched = try XCTUnwrap(controller.beginReturn(
            projectPath: "/p", to: .workbench, reduceMotion: false, handoffMorphActive: false
        ))
        XCTAssertEqual(matched.kind, .continueCard)
        XCTAssertFalse(matched.fellBackToSidebar)
        XCTAssertTrue(matched.usesOverlay)
        XCTAssertEqual(controller.flight?.direction, .back)
        XCTAssertEqual(controller.flight?.sourceFrame, card)
        let backEnd = ProjectNavigationTransition.frame(
            source: matched.frame, heroX: controller.detailHeroX, progress: 1, direction: .back
        )
        XCTAssertEqual(backEnd, card)

        controller.removeAnchor(kind: .continueCard, projectPath: "/p")
        controller.removeAnchor(kind: .libraryCard, projectPath: "/p")
        XCTAssertTrue(controller.beginEnter(
            projectPath: "/p", title: "P", kind: .sidebarRow, origin: .workbench,
            reduceMotion: false, handoffMorphActive: false
        ))
        let sidebarReturn = try XCTUnwrap(controller.beginReturn(
            projectPath: "/p", to: .workbench, reduceMotion: false, handoffMorphActive: false
        ))
        XCTAssertTrue(sidebarReturn.fellBackToSidebar)
        XCTAssertEqual(sidebarReturn.kind, .sidebarRow)
        XCTAssertEqual(sidebarReturn.frame, sidebar)
        XCTAssertEqual(controller.flight?.direction, .back)

        let quiet = try XCTUnwrap(controller.beginReturn(
            projectPath: "/p", to: .workbench, reduceMotion: true, handoffMorphActive: false
        ))
        XCTAssertFalse(quiet.usesOverlay)
        XCTAssertNil(controller.flight)

        XCTAssertTrue(controller.beginEnter(
            projectPath: "/p", title: "P", kind: .sidebarRow, origin: .workbench,
            reduceMotion: false, handoffMorphActive: false
        ))
        let blocked = try XCTUnwrap(controller.beginReturn(
            projectPath: "/p", to: .workbench, reduceMotion: false, handoffMorphActive: true
        ))
        XCTAssertFalse(blocked.usesOverlay)
        XCTAssertNil(controller.flight)

        XCTAssertNil(controller.beginReturn(
            projectPath: nil, to: .workbench, reduceMotion: false, handoffMorphActive: false
        ))
    }

    func testAlignedCardYieldsHorizontallyAndOverlaysDissolveSmoothly() {
        let aligned = CGRect(x: 260, y: 120, width: 220, height: 56)
        let heroX: CGFloat = 260
        let yielded = ProjectNavigationTransition.frame(
            source: aligned,
            heroX: heroX,
            progress: 1,
            direction: .enter
        )
        XCTAssertEqual(
            yielded.minX,
            aligned.minX + ProjectNavigationTransition.alignedYieldOffset,
            accuracy: 0.001
        )
        XCTAssertEqual(yielded.minY, aligned.minY, accuracy: 0.001)

        let backStart = ProjectNavigationTransition.frame(
            source: aligned,
            heroX: heroX,
            progress: 0,
            direction: .back
        )
        let backEnd = ProjectNavigationTransition.frame(
            source: aligned,
            heroX: heroX,
            progress: 1,
            direction: .back
        )
        XCTAssertEqual(backStart.minX, yielded.minX, accuracy: 0.001)
        XCTAssertEqual(backEnd, aligned)

        XCTAssertEqual(HoverPeekHandoffMorph.overlayOpacity(progress: 0), 1, accuracy: 0.001)
        XCTAssertEqual(HoverPeekHandoffMorph.overlayOpacity(progress: 0.68), 1, accuracy: 0.001)
        XCTAssertEqual(HoverPeekHandoffMorph.overlayOpacity(progress: 0.84), 0.5, accuracy: 0.001)
        XCTAssertEqual(HoverPeekHandoffMorph.overlayOpacity(progress: 1), 0, accuracy: 0.001)

        XCTAssertEqual(ProjectNavigationTransition.overlayOpacity(progress: 0, direction: .enter), 1, accuracy: 0.001)
        XCTAssertEqual(ProjectNavigationTransition.overlayOpacity(progress: 0.45, direction: .enter), 1, accuracy: 0.001)
        XCTAssertEqual(ProjectNavigationTransition.overlayOpacity(progress: 1, direction: .enter), 0, accuracy: 0.001)
        XCTAssertEqual(ProjectNavigationTransition.overlayOpacity(progress: 0, direction: .back), 0, accuracy: 0.001)
        XCTAssertEqual(ProjectNavigationTransition.overlayOpacity(progress: 0.5, direction: .back), 1, accuracy: 0.001)
        XCTAssertEqual(ProjectNavigationTransition.overlayOpacity(progress: 1, direction: .back), 0, accuracy: 0.001)
    }

    private final class ObservationNotes: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0

        func increment() {
            lock.lock()
            count += 1
            lock.unlock()
        }

        var value: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }
    }
}

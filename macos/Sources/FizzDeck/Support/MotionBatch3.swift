import CoreGraphics
import SwiftUI

/// Named space for project-navigation anchors and the window-level flight overlays.
/// Frames stay relative to the content column, so a window move does not invalidate them.
enum ProjectNavigationSpace {
    static let name = "fizz.project-navigation"
}

/// Hover-peek card flying into the right-hand handoff inspector slot.
enum HoverPeekHandoffMorph {
    /// Card width inside the handoff column, after the trailing page inset.
    static var slotWidth: CGFloat {
        max(0, ProjectInspectorLayoutPolicy.handoffColumnWidth - FizzSpacing.page)
    }

    /// Right-hand inspector slot in `window`. Top includes the detail row inset plus the card's page inset.
    static func destination(in window: CGRect) -> CGRect {
        let width = slotWidth
        let minY = window.minY + FizzSpacing.row + FizzSpacing.page
        let maxY = window.maxY - FizzSpacing.page
        return CGRect(
            x: window.maxX - FizzSpacing.page - width,
            y: minY,
            width: width,
            height: max(0, maxY - minY)
        )
    }

    /// `progress` is 0 at the peek card and 1 in the inspector slot. Reduce Motion stays on the slot.
    static func frame(source: CGRect, destination: CGRect, progress: CGFloat, reduceMotion: Bool) -> CGRect {
        if reduceMotion { return destination }
        let t = min(1, max(0, progress))
        return CGRect(
            x: source.minX + (destination.minX - source.minX) * t,
            y: source.minY + (destination.minY - source.minY) * t,
            width: source.width + (destination.width - source.width) * t,
            height: source.height + (destination.height - source.height) * t
        )
    }

    /// Secondary inspector body stays hidden until the card is halfway home.
    static func secondaryOpacity(progress: CGFloat) -> CGFloat {
        let settled = min(1, max(0, progress))
        if settled <= 0.5 { return 0 }
        return (settled - 0.5) / 0.5
    }

    /// Keeps the flying surface opaque across most of the morph, then dissolves into the real inspector.
    static func overlayOpacity(progress: CGFloat) -> CGFloat {
        let t = min(1, max(0, progress))
        if t <= 0.68 { return 1 }
        return max(0, 1 - (t - 0.68) / 0.32)
    }

    static func usesSpatialFlight(reduceMotion: Bool, source: CGRect) -> Bool {
        !reduceMotion && isUsable(source)
    }

    static func animation(reduceMotion: Bool) -> Animation {
        reduceMotion ? FizzMotion.reducedFade : FizzMotion.morph
    }

    static func isUsable(_ frame: CGRect) -> Bool {
        frame.width > 1 && frame.height > 1 && frame.minX.isFinite && frame.minY.isFinite
    }
}

/// Signals that a hover peek is morphing into the handoff inspector.
/// Observed only by the window overlay and the project detail that receives the card.
@Observable @MainActor final class HandoffPeekMorphController {
    struct Flight: Equatable {
        var token: Int
        var projectPath: String
        var title: String
        var scenario: HandoffCardScenario
        var source: CGRect
        var active: Bool
    }

    private(set) var flight: Flight?
    @ObservationIgnored private var token = 0

    var isFlying: Bool { flight?.active == true }

    func suppressesOriginFlight(for projectPath: String) -> Bool {
        guard let flight, flight.active else { return false }
        return flight.projectPath == projectPath
    }

    /// Starts the overlay flight. Reduce Motion and a missing card rect open the inspector with a fade only.
    @discardableResult
    func begin(
        projectPath: String,
        title: String,
        scenario: HandoffCardScenario,
        source: CGRect,
        reduceMotion: Bool
    ) -> Bool {
        token += 1
        guard HoverPeekHandoffMorph.usesSpatialFlight(reduceMotion: reduceMotion, source: source) else {
            if flight != nil { flight = nil }
            return false
        }
        flight = Flight(
            token: token,
            projectPath: projectPath,
            title: title,
            scenario: scenario,
            source: source,
            active: true
        )
        return true
    }

    func finish(token: Int) {
        guard flight?.token == token else { return }
        flight = nil
    }

    func cancel() {
        guard flight != nil else { return }
        token += 1
        flight = nil
    }
}

/// Enter and return flights between a project anchor and the detail hero.
enum ProjectNavigationTransition {
    static let minimumHorizontalTravel: CGFloat = 28
    static let alignedYieldOffset: CGFloat = -28

    enum Direction: Equatable {
        case enter, back
    }

    enum SourceKind: Equatable, Hashable {
        case continueCard, libraryCard, sidebarRow
    }

    /// Where the anchor lives, so Back can look up the matching card.
    enum Origin: Equatable, Hashable {
        case workbench, library

        var anchorKind: SourceKind {
            switch self {
            case .workbench: .continueCard
            case .library: .libraryCard
            }
        }
    }

    struct AnchorKey: Equatable, Hashable {
        var kind: SourceKind
        var projectPath: String
    }

    struct Anchor: Equatable {
        var projectPath: String
        var title: String
        var sourceKind: SourceKind
        var sourceFrame: CGRect
        var origin: Origin
    }

    struct ReturnMatch: Equatable {
        var frame: CGRect
        var kind: SourceKind
        var fellBackToSidebar: Bool
    }

    struct ReturnPlan: Equatable {
        var frame: CGRect
        var kind: SourceKind
        var fellBackToSidebar: Bool
        var usesOverlay: Bool
    }

    /// Horizontal move only. The token keeps the anchor's row and size.
    static func frame(source: CGRect, heroX: CGFloat, progress: CGFloat, direction: Direction) -> CGRect {
        let t = min(1, max(0, progress))
        let targetX = abs(heroX - source.minX) >= minimumHorizontalTravel
            ? heroX
            : source.minX + alignedYieldOffset
        let startX = direction == .enter ? source.minX : targetX
        let endX = direction == .enter ? targetX : source.minX
        return CGRect(
            x: startX + (endX - startX) * t,
            y: source.minY,
            width: source.width,
            height: source.height
        )
    }

    /// Smoothly dissolves the overlay token so it never pops off sharply at completion.
    static func overlayOpacity(progress: CGFloat, direction: Direction) -> CGFloat {
        let t = min(1, max(0, progress))
        switch direction {
        case .enter:
            if t <= 0.45 { return 1 }
            return max(0, 1 - (t - 0.45) / 0.55)
        case .back:
            if t < 0.25 { return t / 0.25 }
            if t <= 0.78 { return 1 }
            return max(0, (1 - t) / 0.22)
        }
    }

    static func heroX(detailMinX: CGFloat) -> CGFloat {
        detailMinX + FizzSpacing.page
    }

    static func usesOverlay(reduceMotion: Bool, suppressedByHandoffMorph: Bool, source: CGRect) -> Bool {
        !reduceMotion && !suppressedByHandoffMorph && HoverPeekHandoffMorph.isUsable(source)
    }

    static func animation(reduceMotion: Bool) -> Animation {
        FizzMotion.fade(reduceMotion, FizzMotion.standard)
    }

    /// Destination card when one was recorded, otherwise the visible sidebar row for that project.
    static func returnMatch(
        projectPath: String,
        destination: Origin,
        lastEntered: Anchor?,
        frames: [AnchorKey: CGRect]
    ) -> ReturnMatch? {
        let preferred = destination.anchorKind
        if lastEntered?.projectPath == projectPath,
           let frame = frames[AnchorKey(kind: preferred, projectPath: projectPath)],
           HoverPeekHandoffMorph.isUsable(frame) {
            return ReturnMatch(frame: frame, kind: preferred, fellBackToSidebar: false)
        }
        if lastEntered?.projectPath == projectPath,
           lastEntered?.origin == destination,
           let entered = lastEntered,
           entered.sourceKind == preferred,
           HoverPeekHandoffMorph.isUsable(entered.sourceFrame) {
            return ReturnMatch(frame: entered.sourceFrame, kind: preferred, fellBackToSidebar: false)
        }
        if let sidebar = frames[AnchorKey(kind: .sidebarRow, projectPath: projectPath)],
           HoverPeekHandoffMorph.isUsable(sidebar) {
            return ReturnMatch(frame: sidebar, kind: .sidebarRow, fellBackToSidebar: true)
        }
        return nil
    }

    static func returnPlan(
        projectPath: String,
        destination: Origin,
        lastEntered: Anchor?,
        frames: [AnchorKey: CGRect],
        reduceMotion: Bool,
        suppressedByHandoffMorph: Bool
    ) -> ReturnPlan? {
        guard let match = returnMatch(
            projectPath: projectPath,
            destination: destination,
            lastEntered: lastEntered,
            frames: frames
        ) else { return nil }
        return ReturnPlan(
            frame: match.frame,
            kind: match.kind,
            fellBackToSidebar: match.fellBackToSidebar,
            usesOverlay: usesOverlay(
                reduceMotion: reduceMotion,
                suppressedByHandoffMorph: suppressedByHandoffMorph,
                source: match.frame
            )
        )
    }
}

/// Records anchor rects without publishing them, and publishes only the active flight.
@Observable @MainActor final class ProjectNavigationFlightController {
    struct Flight: Equatable {
        var token: Int
        var direction: ProjectNavigationTransition.Direction
        var projectPath: String
        var title: String
        var sourceFrame: CGRect
        var heroX: CGFloat
        var active: Bool
    }

    /// The only observed state. Anchor bookkeeping stays invisible to SwiftUI.
    private(set) var flight: Flight?

    @ObservationIgnored private var anchorFrames: [ProjectNavigationTransition.AnchorKey: CGRect] = [:]
    @ObservationIgnored private var lastEntered: ProjectNavigationTransition.Anchor?
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var detailMinX: CGFloat = SidebarLayout.expandedWidth + SidebarLayout.outerInset

    var detailHeroX: CGFloat {
        ProjectNavigationTransition.heroX(detailMinX: detailMinX)
    }

    func recordedAnchor() -> ProjectNavigationTransition.Anchor? { lastEntered }

    func anchorFrame(kind: ProjectNavigationTransition.SourceKind, projectPath: String) -> CGRect? {
        anchorFrames[ProjectNavigationTransition.AnchorKey(kind: kind, projectPath: projectPath)]
    }

    /// Layout passes call this on every move. Unusable rects are ignored so disappear cannot erase the origin.
    func registerAnchor(kind: ProjectNavigationTransition.SourceKind, projectPath: String, frame: CGRect) {
        guard HoverPeekHandoffMorph.isUsable(frame) else { return }
        anchorFrames[ProjectNavigationTransition.AnchorKey(kind: kind, projectPath: projectPath)] = frame
    }

    func removeAnchor(kind: ProjectNavigationTransition.SourceKind, projectPath: String) {
        anchorFrames[ProjectNavigationTransition.AnchorKey(kind: kind, projectPath: projectPath)] = nil
    }

    func noteDetailMinX(_ minX: CGFloat) {
        guard minX.isFinite, minX > 0 else { return }
        detailMinX = minX
    }

    @discardableResult
    func beginEnter(
        projectPath: String,
        title: String,
        kind: ProjectNavigationTransition.SourceKind,
        origin: ProjectNavigationTransition.Origin,
        reduceMotion: Bool,
        handoffMorphActive: Bool
    ) -> Bool {
        let source = anchorFrame(kind: kind, projectPath: projectPath) ?? .zero
        lastEntered = ProjectNavigationTransition.Anchor(
            projectPath: projectPath,
            title: title,
            sourceKind: kind,
            sourceFrame: source,
            origin: origin
        )
        let heroX = detailHeroX
        guard ProjectNavigationTransition.usesOverlay(
            reduceMotion: reduceMotion,
            suppressedByHandoffMorph: handoffMorphActive,
            source: source
        ) else {
            if flight != nil { flight = nil }
            return false
        }
        generation += 1
        flight = Flight(
            token: generation,
            direction: .enter,
            projectPath: projectPath,
            title: title,
            sourceFrame: source,
            heroX: heroX,
            active: true
        )
        return true
    }

    @discardableResult
    func beginReturn(
        projectPath: String?,
        to destination: ProjectNavigationTransition.Origin,
        reduceMotion: Bool,
        handoffMorphActive: Bool
    ) -> ProjectNavigationTransition.ReturnPlan? {
        guard let projectPath else { return nil }
        let plan = ProjectNavigationTransition.returnPlan(
            projectPath: projectPath,
            destination: destination,
            lastEntered: lastEntered,
            frames: anchorFrames,
            reduceMotion: reduceMotion,
            suppressedByHandoffMorph: handoffMorphActive
        )
        guard let plan else {
            if flight != nil { flight = nil }
            return nil
        }
        guard plan.usesOverlay else {
            if flight != nil { flight = nil }
            return plan
        }
        generation += 1
        flight = Flight(
            token: generation,
            direction: .back,
            projectPath: projectPath,
            title: lastEntered?.title ?? "",
            sourceFrame: plan.frame,
            heroX: detailHeroX,
            active: true
        )
        return plan
    }

    func finish(token: Int) {
        guard flight?.token == token else { return }
        flight = nil
    }

    func cancel() {
        guard flight != nil else { return }
        generation += 1
        flight = nil
    }
}

extension EnvironmentValues {
    @Entry var projectNavigationFlight: ProjectNavigationFlightController?
    @Entry var handoffPeekMorph: HandoffPeekMorphController?
}

/// Writes a source rect into the flight controller. The write is not observed.
struct ProjectNavigationAnchorProbe: View {
    @Environment(\.projectNavigationFlight) private var flight
    var kind: ProjectNavigationTransition.SourceKind
    var projectPath: String

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named(ProjectNavigationSpace.name))
            } action: { frame in
                flight?.registerAnchor(kind: kind, projectPath: projectPath, frame: frame)
            }
    }
}

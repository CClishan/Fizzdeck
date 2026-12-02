import CoreGraphics
import SwiftUI

enum RightDrawerMotion {
    static let enterResponse: Double = 0.34
    static let enterDamping: Double = 0.88
    static let exitDuration: Double = 0.22
    static let flingResponse: Double = 0.26
    static let flingDamping: Double = 0.84
    static let dismissFraction: CGFloat = 1.0 / 3.0
    static let shadowFadeStart: CGFloat = 0.65
    static let trailingExtra: CGFloat = 16
    static let rubberBandCoefficient: CGFloat = 3

    static func offscreenOffset(drawerWidth: CGFloat, trailingInset: CGFloat) -> CGFloat {
        max(0, drawerWidth) + max(0, trailingInset) + trailingExtra
    }

    static func dragOffset(_ translation: CGFloat) -> CGFloat {
        translation >= 0 ? translation : -sqrt(-translation) * rubberBandCoefficient
    }

    static func shouldDismiss(
        translation: CGFloat,
        predictedEndTranslation: CGFloat,
        drawerWidth: CGFloat
    ) -> Bool {
        let threshold = max(1, drawerWidth) * dismissFraction
        return translation >= threshold || predictedEndTranslation >= threshold
    }

    static func shadowOpacity(offset: CGFloat, offscreen: CGFloat) -> Double {
        guard offscreen > 0 else { return 1 }
        let progress = min(1, max(0, offset / offscreen))
        guard progress > shadowFadeStart else { return 1 }
        return Double(1 - (progress - shadowFadeStart) / (1 - shadowFadeStart))
    }

    static func enterAnimation(reduceMotion: Bool) -> Animation {
        reduceMotion ? FizzMotion.reducedFade : .spring(response: enterResponse, dampingFraction: enterDamping)
    }

    /// Retargeting an in-flight close uses the same spring as a fresh open.
    static func retargetAnimation(reduceMotion: Bool) -> Animation {
        enterAnimation(reduceMotion: reduceMotion)
    }

    static func exitAnimation(reduceMotion: Bool, flung: Bool = false) -> Animation {
        if reduceMotion { return FizzMotion.reducedFade }
        if flung { return .spring(response: flingResponse, dampingFraction: flingDamping) }
        return .timingCurve(0.25, 0.1, 0.25, 1.0, duration: exitDuration)
    }

    static func springBackAnimation() -> Animation {
        .spring(response: flingResponse, dampingFraction: flingDamping)
    }

    static func visualOffset(
        offset: CGFloat,
        offscreen: CGFloat,
        reduceMotion: Bool,
        originFlightSuppressed: Bool
    ) -> CGFloat {
        if reduceMotion { return 0 }
        if originFlightSuppressed { return min(max(0, offset), offscreen) }
        return min(max(0, offset), offscreen)
    }

    static func contentOpacity(isPresent: Bool, reduceMotion: Bool, explicitOpacity: Double) -> Double {
        reduceMotion ? explicitOpacity : (isPresent ? 1 : 0)
    }

    static func headerSwapTransition(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 5)),
            removal: .opacity.combined(with: .offset(y: -4))
        )
    }
}

/// How far the inspector has to travel from the control that opened it.
struct ProjectInspectorOriginMotion {
    /// Subtle scale so the card reads as the same surface, not a shrinking clone of the row.
    static let startScale: CGFloat = 0.96
    /// Used when the source is missing or scrolled out of the column container.
    static let trailingFallback: CGFloat = 36
    /// Drawer response is 0.30s, so the body waits until the card is halfway home.
    static let secondaryDelay: TimeInterval = 0.15
    static let halfway: CGFloat = 0.5

    struct Placement: Equatable {
        var dx: CGFloat
        var dy: CGFloat
        var scale: CGFloat
        var fellBackToTrailingEdge: Bool

        static let identity = Placement(dx: 0, dy: 0, scale: 1, fellBackToTrailingEdge: false)
    }

    struct Visual: Equatable {
        var dx: CGFloat
        var dy: CGFloat
        var scale: CGFloat
        var opacity: CGFloat
    }

    /// Final card frame inside `container`. `columnWidth` includes the trailing page inset.
    static func columnRect(container: CGRect, columnWidth: CGFloat, pageInset: CGFloat) -> CGRect {
        let cardWidth = max(0, columnWidth - pageInset)
        let height = max(0, container.height - pageInset * 2)
        return CGRect(
            x: container.maxX - columnWidth,
            y: container.minY + pageInset,
            width: cardWidth,
            height: height
        )
    }

    /// Top of the card starts at the source row, then the card is clamped inside the container.
    /// Missing or offscreen anchors slide in from the trailing edge instead.
    static func placement(source: CGRect?, column: CGRect, container: CGRect, reduceMotion: Bool) -> Placement {
        if reduceMotion {
            return Placement(dx: 0, dy: 0, scale: 1, fellBackToTrailingEdge: false)
        }
        guard let source, source.width > 1, source.height > 1, container.intersects(source) else {
            return Placement(dx: trailingFallback, dy: 0, scale: 1, fellBackToTrailingEdge: true)
        }
        let scale = startScale
        let scaledSize = CGSize(width: column.width * scale, height: column.height * scale)
        var originX = source.midX - scaledSize.width / 2
        var originY = source.minY
        let minX = container.minX
        let maxX = max(minX, container.maxX - scaledSize.width)
        let minY = container.minY
        let maxY = max(minY, container.maxY - scaledSize.height)
        originX = min(max(originX, minX), maxX)
        originY = min(max(originY, minY), maxY)
        return Placement(
            dx: originX - column.minX,
            dy: originY - column.minY,
            scale: scale,
            fellBackToTrailingEdge: false
        )
    }

    /// `progress` is 0 at the source and 1 in the column. Reduce Motion fades without moving.
    static func visual(placement: Placement, progress: CGFloat, reduceMotion: Bool, spatial: Bool) -> Visual {
        let settled = min(1, max(0, progress))
        if reduceMotion || !spatial {
            return Visual(dx: 0, dy: 0, scale: 1, opacity: reduceMotion ? settled : 1)
        }
        return Visual(
            dx: placement.dx * (1 - settled),
            dy: placement.dy * (1 - settled),
            scale: placement.scale + (1 - placement.scale) * settled,
            opacity: 1
        )
    }

    /// Secondary body stays hidden through the first half of the opening flight.
    static func secondaryOpacity(progress: CGFloat, reduceMotion: Bool, showsImmediately: Bool) -> CGFloat {
        if reduceMotion || showsImmediately { return 1 }
        let settled = min(1, max(0, progress))
        if settled <= halfway { return 0 }
        return (settled - halfway) / (1 - halfway)
    }

    static func flightAnimation(reduceMotion: Bool) -> Animation {
        FizzMotion.fade(reduceMotion, FizzMotion.drawer)
    }
}

/// Open, switch, and close without getting stuck when the requests overlap.
struct ProjectInspectorFlight: Equatable {
    enum Phase: Equatable {
        case closed, opening, open, switching, closing
    }

    var phase: Phase
    var selectionID: String?
    var originID: String?
    var spatial: Bool
    var defersSecondary: Bool

    static let closed = ProjectInspectorFlight(
        phase: .closed,
        selectionID: nil,
        originID: nil,
        spatial: false,
        defersSecondary: false
    )

    enum Event: Equatable {
        case present(id: String, originID: String?)
        case settleOpen
        case dismiss
        case settleClose
    }

    var suppressesMainLayout: Bool {
        phase == .opening || phase == .closing
    }

    var keepsMounted: Bool {
        phase != .closed
    }

    static func reduce(_ state: Self, event: Event, reduceMotion: Bool) -> Self {
        switch event {
        case .settleOpen:
            guard state.phase == .opening else { return state }
            var next = state
            next.phase = .open
            next.spatial = false
            next.defersSecondary = false
            return next
        case .settleClose:
            guard state.phase == .closing else { return state }
            return .closed
        case .dismiss:
            guard state.phase == .opening || state.phase == .open || state.phase == .switching else { return state }
            var next = state
            next.phase = .closing
            next.spatial = !reduceMotion
            next.defersSecondary = false
            return next
        case .present(let id, let originID):
            if state.phase == .opening || state.phase == .open || state.phase == .switching {
                if state.selectionID == id {
                    var next = state
                    next.originID = originID
                    return next
                }
                return ProjectInspectorFlight(
                    phase: .switching,
                    selectionID: id,
                    originID: originID,
                    spatial: false,
                    defersSecondary: false
                )
            }
            return ProjectInspectorFlight(
                phase: .opening,
                selectionID: id,
                originID: originID,
                spatial: !reduceMotion,
                defersSecondary: !reduceMotion
            )
        }
    }
}

enum FizzInspectorEntrance: Equatable {
    case settled, opening, switching, closing
}

private struct FizzInspectorEntranceKey: EnvironmentKey {
    static let defaultValue = FizzInspectorEntrance.settled
}

extension EnvironmentValues {
    var fizzInspectorEntrance: FizzInspectorEntrance {
        get { self[FizzInspectorEntranceKey.self] }
        set { self[FizzInspectorEntranceKey.self] = newValue }
    }
}

enum ProjectInspectorOrigin {
    static let handoff = "handoff"

    static func id(for selection: ProjectInspectorSelection) -> String {
        if case .handoff = selection { handoff } else { selection.id }
    }
}

struct ProjectInspectorOriginKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

extension View {
    /// Publishes the control that should grow into the inspector. `nil` publishes nothing.
    func fizzInspectorOrigin(_ id: String?) -> some View {
        anchorPreference(key: ProjectInspectorOriginKey.self, value: .bounds) { anchor in
            guard let id, !id.isEmpty else { return [:] }
            return [id: anchor]
        }
    }
}

/// Cards and table rows that share a project id, capped to what is actually on screen.
enum LibraryViewModeTransition {
    static let maxAnimatedItems = 18
    static let rowPitch: CGFloat = 34
    static let headerInset: CGFloat = 28

    struct Item: Equatable, Identifiable {
        var id: String
        var frame: CGRect
    }

    struct Token: Equatable, Identifiable {
        var id: String
        var title: String
        var from: CGRect
        var to: CGRect
    }

    /// Top-most intersecting frames, never more than `limit`.
    static func visible(_ items: [Item], in viewport: CGRect, limit: Int = maxAnimatedItems) -> [Item] {
        let ordered = items.sorted { lhs, rhs in
            if abs(lhs.frame.minY - rhs.frame.minY) > 0.5 { return lhs.frame.minY < rhs.frame.minY }
            if abs(lhs.frame.minX - rhs.frame.minX) > 0.5 { return lhs.frame.minX < rhs.frame.minX }
            return lhs.id < rhs.id
        }
        return ordered
            .filter { $0.frame.width > 0 && $0.frame.height > 0 && $0.frame.intersects(viewport) }
            .prefix(limit)
            .map { $0 }
    }

    /// Row frames inside a table, using a fixed pitch so Table cells do not need to be measured.
    static func listFrames(
        orderedIDs: [String],
        tableBounds: CGRect,
        viewport: CGRect,
        limit: Int = maxAnimatedItems
    ) -> [Item] {
        var visible: [Item] = []
        for (index, id) in orderedIDs.enumerated() {
            let frame = CGRect(
                x: tableBounds.minX,
                y: tableBounds.minY + headerInset + CGFloat(index) * rowPitch,
                width: tableBounds.width,
                height: rowPitch
            )
            guard frame.intersects(viewport) else { continue }
            visible.append(Item(id: id, frame: frame))
            if visible.count == limit { break }
        }
        return visible
    }

    /// Pairs the same project id. Reduce Motion skips the overlay and lets the containers fade.
    static func tokens(
        from source: [Item],
        to target: [Item],
        titles: [String: String] = [:],
        reduceMotion: Bool,
        limit: Int = maxAnimatedItems
    ) -> [Token] {
        if reduceMotion { return [] }
        let targetByID = Dictionary(target.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var paired: [Token] = []
        for item in source {
            guard let match = targetByID[item.id] else { continue }
            paired.append(Token(id: item.id, title: titles[item.id] ?? "", from: item.frame, to: match.frame))
            if paired.count == limit { break }
        }
        return paired
    }

    static func interpolate(_ from: CGRect, _ to: CGRect, _ progress: CGFloat, reduceMotion: Bool) -> CGRect {
        if reduceMotion { return progress < 0.5 ? from : to }
        let t = min(1, max(0, progress))
        return CGRect(
            x: from.minX + (to.minX - from.minX) * t,
            y: from.minY + (to.minY - from.minY) * t,
            width: from.width + (to.width - from.width) * t,
            height: from.height + (to.height - from.height) * t
        )
    }
}

enum LibraryBrowserSpace {
    static let name = "fizzdeck.library.browser"
}

enum LibraryScrollSpace {
    static let name = "fizzdeck.library.scroll"
}

struct LibraryCardFrameKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]

    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct LibraryTableOrderKey: PreferenceKey {
    static var defaultValue: [String] = []

    static func reduce(value: inout [String], nextValue: () -> [String]) {
        let next = nextValue()
        if !next.isEmpty { value = next }
    }
}

/// Separates preview-pane motion from the 944pt window breakpoint.
enum CommandPaletteMotion {
    static let entranceOffset: CGFloat = -10
    static let entranceScale: CGFloat = 0.985

    struct Entrance: Equatable {
        var offsetY: CGFloat
        var scale: CGFloat
        var opacity: CGFloat
    }

    /// `progress` is 0 offstage above the search field and 1 at rest.
    static func entrance(progress: CGFloat, reduceMotion: Bool) -> Entrance {
        let settled = min(1, max(0, progress))
        if reduceMotion {
            return Entrance(offsetY: 0, scale: 1, opacity: settled)
        }
        return Entrance(
            offsetY: entranceOffset * (1 - settled),
            scale: entranceScale + (1 - entranceScale) * settled,
            opacity: settled
        )
    }

    /// Width and the preview slide run only when preview presence changes while the window stays wide.
    static func animatesPreviewLayout(
        hasPreviewChanged: Bool,
        wideEnoughChanged: Bool,
        wideEnough: Bool,
        reduceMotion: Bool
    ) -> Bool {
        hasPreviewChanged && !wideEnoughChanged && wideEnough && !reduceMotion
    }

    static func layoutAnimation(
        hasPreviewChanged: Bool,
        wideEnoughChanged: Bool,
        wideEnough: Bool,
        reduceMotion: Bool
    ) -> Animation? {
        animatesPreviewLayout(
            hasPreviewChanged: hasPreviewChanged,
            wideEnoughChanged: wideEnoughChanged,
            wideEnough: wideEnough,
            reduceMotion: reduceMotion
        ) ? FizzMotion.quick : nil
    }

    /// A pane that is already open crossfades the next preview instead of sliding in again.
    static func repeatsPreviewSlide(paneAlreadyOpen: Bool) -> Bool {
        !paneAlreadyOpen
    }

    static func previewTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity)
    }
}

/// Keeps the previous weekly recap on screen, and decides which motions are spatial.
enum WeeklyRecapTransition {
    static func displayedRange(stored: WeeklyRecapRange?, requested: WeeklyRecapRange) -> WeeklyRecapRange? {
        guard stored != nil else {
            _ = requested
            return nil
        }
        return stored
    }

    static func allowsPolishOrShare(stored: WeeklyRecapRange?, requested: WeeklyRecapRange) -> Bool {
        stored == requested
    }

    static func barAnimation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : FizzMotion.standard
    }

    static func numericAnimation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : FizzMotion.standard
    }

    static func contentFade(reduceMotion: Bool) -> Animation {
        FizzMotion.fade(reduceMotion, FizzMotion.standard)
    }
}

struct WeeklyRecapOriginKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

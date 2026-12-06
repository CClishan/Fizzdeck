import Observation
import SwiftUI

enum WorkbenchActionMapLayout {
    struct Columns: Equatable {
        var left: CGFloat
        var right: CGFloat
        var mac: CGFloat
        var gap: CGFloat
        var showsMac: Bool
    }

    /// Wide windows keep the side columns compact and give the leftover to the machine and its curves.
    static func columns(for width: CGFloat) -> Columns {
        let left = min(296, max(236, width * 0.27))
        let right = min(372, max(280, width * 0.34))
        let mac = min(220, max(146, width * 0.16))
        let minimumGap = FizzSpacing.section * 2
        let remaining = width - left - right - mac
        guard remaining >= minimumGap * 2 else {
            return Columns(left: width, right: width, mac: 0, gap: FizzSpacing.grid, showsMac: false)
        }
        return Columns(left: left, right: right, mac: mac, gap: remaining / 2, showsMac: true)
    }
}

/// Hover and gaze live here so the side columns can write them without rebuilding their card trees.
@Observable @MainActor final class WorkbenchHoverState {
    enum Target: Equatable {
        case project(String), attention(String)

        var node: FizzTopologyAnchors.Node {
            switch self {
            case .project(let path): .project(path)
            case .attention: .attention
            }
        }
    }

    var hovered: Target?
    var gaze = WorkbenchMascotGaze.rest

    func track(_ target: Target, isHovering: Bool) {
        if isHovering {
            hovered = target
        } else if hovered == target {
            hovered = nil
        }
    }
}

struct WorkbenchActionMap: View {
    let width: CGFloat
    let viewportHeight: CGFloat
    let attentionItems: [ProjectAttentionItem]
    let now: Date
    let showsTabs: Bool
    let brokenCount: Int

    @State private var hover = WorkbenchHoverState()

    var body: some View {
        let columns = WorkbenchActionMapLayout.columns(for: width)
        let showsMac = columns.showsMac
        let gap = columns.gap
        let mapHeight = min(440, max(0, viewportHeight / 2 - FizzSpacing.page * 2 - FizzSpacing.section))
        let rows: CGFloat = showsTabs ? 4 : 3
        let cardHeight = showsMac ? min(68, max(54, (mapHeight - (rows - 1) * FizzSpacing.row) / rows)) : 54
        let artworkHeight = max(104, min(146, mapHeight * 0.42))
        let logoSize = artworkHeight * 0.72
        let layout = showsMac ? AnyLayout(HStackLayout(alignment: .center, spacing: gap))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))

        // Side columns only write `hover`. The wires and the mascot are the readers.
        layout {
            ContinueWorkSection(minimumCardHeight: cardHeight) { path, isHovering in
                if showsMac { hover.track(.project(path), isHovering: isHovering) }
            }
            .frame(width: showsMac ? columns.left : width)
            if showsMac {
                WorkbenchMascotColumn(
                    hover: hover,
                    artworkHeight: artworkHeight,
                    logoSize: logoSize,
                    attentionItems: attentionItems,
                    now: now,
                    brokenCount: brokenCount
                )
                .frame(width: columns.mac)
            }
            AttentionQueueView(
                showsTabs: showsTabs, workbenchItems: attentionItems, workbenchDate: now,
                bentoWidth: showsMac ? columns.right : width
            ) { id, isHovering in
                if showsMac { hover.track(.attention(id), isHovering: isHovering) }
            }
            .frame(width: showsMac ? columns.right : width)
            .alignmentGuide(VerticalAlignment.center) { bentoAlignmentOffset(height: $0.height) }
            .anchorPreference(key: FizzTopologyAnchors.self, value: .bounds) { [.attention: $0] }
        }
        .backgroundPreferenceValue(FizzTopologyAnchors.self) { anchors in
            WorkbenchHoverLayer(hover: hover, anchors: anchors, showsMac: showsMac)
        }
        .frame(minHeight: showsMac ? mapHeight : nil)
        .onChange(of: showsMac) { _, visible in
            hover.hovered = nil
            if !visible { hover.gaze = .rest }
        }
    }
}

private struct WorkbenchMascotColumn: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var hover: WorkbenchHoverState
    let artworkHeight: CGFloat
    let logoSize: CGFloat
    let attentionItems: [ProjectAttentionItem]
    let now: Date
    let brokenCount: Int

    @State private var lineIndex = 0
    @State private var bubbleVisible = false
    @State private var bubbleToken = 0

    var body: some View {
        let expression = WorkbenchMascotGreeting.expression(
            activeAICount: store.activeAIProjectPaths.count,
            needsAttention: brokenCount > 0 || attentionItems.contains { $0.kind.isCritical }
        )
        let script = greetingScript
        let gaze = hover.gaze
        return FizzMacNode(
            artworkHeight: artworkHeight,
            scanLogo: DiscoveryScanLogo(
                size: logoSize,
                expression: expression,
                scanPulseID: nil,
                foundAt: nil,
                gazeX: gaze.x,
                gazeY: gaze.y,
                onTap: greet
            )
        )
        .padding(.top, MascotDockLayout.workbenchBubbleTopPadding(mascotSize: logoSize))
        .overlay(alignment: .top) {
            if bubbleVisible, script.indices.contains(lineIndex) {
                Text(script[lineIndex])
                    .font(FizzTypography.caption(.medium))
                    .foregroundStyle(FizzTheme.controlInk)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(FizzTheme.elevatedFill.opacity(0.94), in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
                    }
                    .frame(maxWidth: 240)
                    .padding(.top, 2)
                    .allowsHitTesting(false)
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.92, anchor: .bottom)).combined(with: .offset(y: 6)))
            }
        }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: bubbleVisible)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: lineIndex)
        .task(id: bubbleToken) {
            guard bubbleVisible else { return }
            try? await Task.sleep(for: WorkbenchMascotGreeting.visibleDuration)
            guard !Task.isCancelled else { return }
            bubbleVisible = false
        }
    }

    private var greetingScript: [String] {
        WorkbenchMascotGreeting.script(
            activeAICount: store.activeAIProjectPaths.count,
            attentionCount: attentionItems.count,
            hour: Calendar.current.component(.hour, from: now)
        )
    }

    private func greet() {
        let count = greetingScript.count
        guard count > 0 else { return }
        lineIndex = bubbleVisible ? (lineIndex + 1) % count : 0
        bubbleToken += 1
        bubbleVisible = true
    }
}

private struct WorkbenchGazeKey: PreferenceKey {
    static var defaultValue = WorkbenchMascotGaze.rest
    static func reduce(value: inout WorkbenchMascotGaze, nextValue: () -> WorkbenchMascotGaze) {
        value = nextValue()
    }
}

private func bentoAlignmentOffset(height: CGFloat) -> CGFloat {
    // Extra rows should grow down without pulling the Mac and projects below the fold.
    min(height / 2, 148)
}

private struct WorkbenchHoverLayer: View {
    var hover: WorkbenchHoverState
    let anchors: [FizzTopologyAnchors.Node: Anchor<CGRect>]
    let showsMac: Bool

    var body: some View {
        ZStack {
            if showsMac {
                WorkbenchMapWires(anchors: anchors, hover: hover)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                WorkbenchGazeBridge(anchors: anchors, hover: hover)
                    .allowsHitTesting(false)
            }
        }
    }
}

enum WorkbenchGazeQuantization {
    static let steps: Double = 12

    static func quantize(_ gaze: WorkbenchMascotGaze) -> WorkbenchMascotGaze {
        WorkbenchMascotGaze(
            x: (gaze.x * steps).rounded() / steps,
            y: (gaze.y * steps).rounded() / steps
        )
    }
}

private struct WorkbenchGazeBridge: View {
    let anchors: [FizzTopologyAnchors.Node: Anchor<CGRect>]
    var hover: WorkbenchHoverState

    var body: some View {
        Group {
            if hover.hovered == nil {
                Color.clear
            } else {
                GeometryReader { geometry in
                    Color.clear.preference(
                        key: WorkbenchGazeKey.self,
                        value: resolvedGaze(anchors: anchors, geometry: geometry, hovered: hover.hovered)
                    )
                }
            }
        }
        .onAppear {
            if hover.hovered == nil, hover.gaze != .rest { hover.gaze = .rest }
        }
        .onChange(of: hover.hovered) { _, target in
            if target == nil, hover.gaze != .rest { hover.gaze = .rest }
        }
        .onPreferenceChange(WorkbenchGazeKey.self) { value in
            let quantized = WorkbenchGazeQuantization.quantize(value)
            if hover.gaze != quantized { hover.gaze = quantized }
        }
    }

    private func resolvedGaze(
        anchors: [FizzTopologyAnchors.Node: Anchor<CGRect>],
        geometry: GeometryProxy,
        hovered: WorkbenchHoverState.Target?
    ) -> WorkbenchMascotGaze {
        guard let hovered, let machineAnchor = anchors[.machine] else { return .rest }
        let cardAnchor: Anchor<CGRect>? = switch hovered {
        case .project(let path): anchors[.project(path)]
        case .attention: anchors[.attention]
        }
        guard let cardAnchor else { return .rest }
        let machine = geometry[machineAnchor]
        let card = geometry[cardAnchor]
        let leading = if case .project = hovered { true } else { false }
        return .trackingCard(
            machineMidY: machine.midY,
            cardMidY: card.midY,
            span: max(160, machine.height),
            leading: leading
        )
    }
}

private struct WorkbenchMapWires: View {
    let anchors: [FizzTopologyAnchors.Node: Anchor<CGRect>]
    var hover: WorkbenchHoverState

    var body: some View {
        let highlighted = hover.hovered?.node
        GeometryReader { geometry in
            Canvas { context, _ in
                guard let machineAnchor = anchors[.machine] else { return }
                let machine = geometry[machineAnchor]
                var idle = Path()
                var bright = Path()
                func addBranch(_ node: FizzTopologyAnchors.Node, from start: CGPoint, to end: CGPoint) {
                    let midX = (start.x + end.x) / 2
                    let path = Path { path in
                        path.move(to: start)
                        path.addCurve(to: end, control1: CGPoint(x: midX, y: start.y), control2: CGPoint(x: midX, y: end.y))
                    }
                    if node == highlighted { bright.addPath(path) } else { idle.addPath(path) }
                }
                let projects = anchors.compactMap { node, anchor -> (FizzTopologyAnchors.Node, CGRect)? in
                    guard case .project = node else { return nil }
                    return (node, geometry[anchor])
                }.sorted { lhs, rhs in
                    if lhs.1.midY == rhs.1.midY { return String(describing: lhs.0) < String(describing: rhs.0) }
                    return lhs.1.midY < rhs.1.midY
                }
                let span = min(machine.height, 80) * 0.72
                for (index, item) in projects.enumerated() {
                    let offset = projects.count > 1 ? span * (CGFloat(index) / CGFloat(projects.count - 1) - 0.5) : 0
                    let start = CGPoint(x: machine.minX, y: machine.midY + offset)
                    addBranch(item.0, from: start, to: CGPoint(x: item.1.maxX, y: item.1.midY))
                }
                if let attentionAnchor = anchors[.attention] {
                    let attention = geometry[attentionAnchor]
                    let port = CGPoint(x: attention.minX, y: attention.minY + bentoAlignmentOffset(height: attention.height))
                    addBranch(.attention, from: CGPoint(x: machine.maxX, y: machine.midY), to: port)
                }
                let round = StrokeStyle(lineWidth: 1, lineCap: .round)
                context.stroke(idle, with: .color(FizzTheme.controlInk.opacity(0.10)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                context.stroke(idle, with: .color(FizzTheme.controlInk.opacity(0.22)), style: round)
                context.stroke(bright, with: .color(FizzTheme.controlInk.opacity(0.20)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                context.stroke(bright, with: .color(FizzTheme.controlInk.opacity(0.72)), style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
            }
        }
    }
}

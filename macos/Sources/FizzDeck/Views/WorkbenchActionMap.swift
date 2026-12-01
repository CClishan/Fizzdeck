import SwiftUI

struct WorkbenchActionMap: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let width: CGFloat
    let viewportHeight: CGFloat
    let attentionItems: [ProjectAttentionItem]
    let now: Date
    let showsTabs: Bool
    let brokenCount: Int

    @State private var hovered: HoverTarget?
    @State private var gaze = WorkbenchMascotGaze.rest
    @State private var lineIndex = 0
    @State private var bubbleVisible = false
    @State private var bubbleToken = 0

    private enum HoverTarget: Equatable {
        case project(String), attention(String)

        var node: FizzTopologyAnchors.Node {
            switch self {
            case .project(let path): .project(path)
            case .attention: .attention
            }
        }
    }

    var body: some View {
        let gap = FizzSpacing.section * 2
        let macWidth = min(192, max(146, width * 0.18))
        let sideWidth = (width - macWidth - gap * 2) / 2
        let showsMac = sideWidth >= 264
        let cardWidth = showsMac ? sideWidth : width
        let mapHeight = min(440, max(0, viewportHeight / 2 - FizzSpacing.page * 2 - FizzSpacing.section))
        let rows: CGFloat = showsTabs ? 4 : 3
        let cardHeight = showsMac ? min(104, max(56, (mapHeight - (rows - 1) * FizzSpacing.row) / rows)) : 56
        let artworkHeight = max(104, min(146, mapHeight * 0.42))
        let logoSize = artworkHeight * 0.72
        let layout = showsMac ? AnyLayout(HStackLayout(alignment: .center, spacing: gap))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))

        layout {
            ContinueWorkSection(minimumCardHeight: cardHeight) { path, isHovering in
                if showsMac { track(.project(path), isHovering: isHovering) }
            }
            .frame(width: cardWidth)
            if showsMac {
                mascotColumn(artworkHeight: artworkHeight, logoSize: logoSize)
                    .frame(width: macWidth)
            }
            AttentionQueueView(
                showsTabs: showsTabs, workbenchItems: attentionItems, workbenchDate: now, bentoWidth: cardWidth
            ) { id, isHovering in
                if showsMac { track(.attention(id), isHovering: isHovering) }
            }
            .frame(width: cardWidth)
            .alignmentGuide(VerticalAlignment.center) { bentoAlignmentOffset(height: $0.height) }
            .anchorPreference(key: FizzTopologyAnchors.self, value: .bounds) { [.attention: $0] }
        }
        .backgroundPreferenceValue(FizzTopologyAnchors.self) { anchors in
            ZStack {
                if showsMac {
                    WorkbenchMapWires(anchors: anchors, highlighted: hovered?.node)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                GeometryReader { geometry in
                    Color.clear.preference(
                        key: WorkbenchGazeKey.self,
                        value: resolvedGaze(anchors: anchors, geometry: geometry)
                    )
                }
                .allowsHitTesting(false)
            }
        }
        .onPreferenceChange(WorkbenchGazeKey.self) { gaze = $0 }
        .frame(minHeight: showsMac ? mapHeight : nil)
        .onChange(of: showsMac) { _, visible in
            hovered = nil
            if !visible { gaze = .rest }
        }
    }

    private var greetingScript: [String] {
        WorkbenchMascotGreeting.script(
            activeAICount: store.activeAIProjectPaths.count,
            attentionCount: attentionItems.count,
            hour: Calendar.current.component(.hour, from: now)
        )
    }

    private func mascotColumn(artworkHeight: CGFloat, logoSize: CGFloat) -> some View {
        let expression = WorkbenchMascotGreeting.expression(
            activeAICount: store.activeAIProjectPaths.count,
            needsAttention: brokenCount > 0 || attentionItems.contains { $0.kind.isCritical }
        )
        let script = greetingScript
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
        .padding(.top, logoSize * 0.96)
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
                    .transition(reduceMotion ? .identity : .opacity)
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

    private func greet() {
        let count = greetingScript.count
        guard count > 0 else { return }
        lineIndex = bubbleVisible ? (lineIndex + 1) % count : 0
        bubbleToken += 1
        bubbleVisible = true
    }

    private func resolvedGaze(anchors: [FizzTopologyAnchors.Node: Anchor<CGRect>], geometry: GeometryProxy) -> WorkbenchMascotGaze {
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

    private func track(_ target: HoverTarget, isHovering: Bool) {
        if isHovering {
            hovered = target
        } else if hovered == target {
            hovered = nil
        }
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

private struct WorkbenchMapWires: View {
    let anchors: [FizzTopologyAnchors.Node: Anchor<CGRect>]
    let highlighted: FizzTopologyAnchors.Node?

    var body: some View {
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

import SwiftUI

struct WorkbenchActionMap: View {
    let width: CGFloat
    let viewportHeight: CGFloat
    let attentionItems: [ProjectAttentionItem]
    let now: Date
    let showsTabs: Bool

    @State private var hovered: HoverTarget?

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
        let layout = showsMac ? AnyLayout(HStackLayout(alignment: .center, spacing: gap))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))

        layout {
            ContinueWorkSection(minimumCardHeight: cardHeight) { path, isHovering in
                if showsMac { track(.project(path), isHovering: isHovering) }
            }
            .frame(width: cardWidth)
            if showsMac {
                FizzMacNode(artworkHeight: max(104, min(146, mapHeight * 0.42)))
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
            if showsMac {
                WorkbenchMapWires(anchors: anchors, highlighted: hovered?.node)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: showsMac ? mapHeight : nil)
        .onChange(of: showsMac) { hovered = nil }
    }

    private func track(_ target: HoverTarget, isHovering: Bool) {
        if isHovering {
            hovered = target
        } else if hovered == target {
            hovered = nil
        }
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
                let left = CGPoint(x: machine.minX, y: machine.midY)
                let right = CGPoint(x: machine.maxX, y: machine.midY)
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
                for (node, anchor) in anchors {
                    if case .project = node {
                        let card = geometry[anchor]
                        addBranch(node, from: CGPoint(x: card.maxX, y: card.midY), to: left)
                    }
                }
                if let attentionAnchor = anchors[.attention] {
                    let attention = geometry[attentionAnchor]
                    let port = CGPoint(x: attention.minX, y: attention.minY + bentoAlignmentOffset(height: attention.height))
                    addBranch(.attention, from: right, to: port)
                }
                context.stroke(idle, with: .color(FizzTheme.controlInk.opacity(0.22)), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                context.stroke(bright, with: .color(FizzTheme.controlInk.opacity(0.72)), style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
            }
        }
    }
}

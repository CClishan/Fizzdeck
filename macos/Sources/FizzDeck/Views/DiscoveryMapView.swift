import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum DiscoveryFishboneLayout {
    static let maxVisibleChildren = 3

    static func rootSpacing(compact: Bool) -> CGFloat { compact ? 10 : 12 }

    struct Node: Equatable {
        enum Role: Equatable { case root, child }
        var scopeID: String
        var role: Role
        var row: Int
        var column: Int
        var frame: CGRect
    }

    /// Every scan root shares column 0. Up to three children sit in a row on that root's right.
    static func nodes(scopeIDs: [String], childCounts: [String: Int], compact: Bool) -> [Node] {
        let spacing = rootSpacing(compact: compact)
        let rootHeight: CGFloat = compact ? 28 : 36
        let rootWidth: CGFloat = compact ? 148 : 188
        let childWidth: CGFloat = 88
        let childHeight: CGFloat = compact ? 20 : 22
        let branchGap: CGFloat = compact ? 8 : 10
        let childGap: CGFloat = 6
        var placed: [Node] = []
        for (row, id) in scopeIDs.enumerated() {
            let y = CGFloat(row) * (rootHeight + spacing)
            let root = CGRect(x: 0, y: y, width: rootWidth, height: rootHeight)
            placed.append(Node(scopeID: id, role: .root, row: row, column: 0, frame: root))
            let visible = min(maxVisibleChildren, max(0, childCounts[id] ?? 0))
            for index in 0..<visible {
                let x = root.maxX + branchGap + CGFloat(index) * (childWidth + childGap)
                let childY = y + (rootHeight - childHeight) / 2
                placed.append(Node(
                    scopeID: id,
                    role: .child,
                    row: row,
                    column: index + 1,
                    frame: CGRect(x: x, y: childY, width: childWidth, height: childHeight)
                ))
            }
        }
        return placed
    }

    static func fanCurve(from start: CGPoint, to end: CGPoint) -> Path {
        let bend = (end.x - start.x) * 0.58
        var wire = Path()
        wire.move(to: start)
        wire.addCurve(
            to: end,
            control1: CGPoint(x: start.x + bend, y: start.y),
            control2: CGPoint(x: end.x - bend, y: end.y)
        )
        return wire
    }

    struct Twig: Equatable {
        var start: CGPoint
        var end: CGPoint
    }

    /// One short horizontal stub to the first child, then same-row gaps only.
    /// Wrapped capsules get no diagonal, so a line never cuts through a capsule.
    static func childTwigs(folder: CGRect, children: [CGRect], rowTolerance: CGFloat = 6) -> [Twig] {
        guard let first = children.first else { return [] }
        var twigs: [Twig] = []
        if abs(first.midY - folder.midY) <= rowTolerance {
            twigs.append(Twig(
                start: CGPoint(x: folder.maxX, y: folder.midY),
                end: CGPoint(x: first.minX, y: folder.midY)
            ))
        }
        var previous = first
        for child in children.dropFirst() {
            if abs(child.midY - previous.midY) <= rowTolerance {
                let y = previous.midY
                twigs.append(Twig(
                    start: CGPoint(x: previous.maxX, y: y),
                    end: CGPoint(x: child.minX, y: y)
                ))
            }
            previous = child
        }
        return twigs
    }

    static func twig(from start: CGPoint, to end: CGPoint) -> Path {
        var twig = Path()
        twig.move(to: start)
        twig.addLine(to: end)
        return twig
    }

    /// Fan curves from one Mac to a single vertical root column do not cross.
    static func fanCurvesCross(scopeIDs: [String], compact: Bool, mac: CGPoint) -> Bool {
        let roots = nodes(scopeIDs: scopeIDs, childCounts: [:], compact: compact).filter { $0.role == .root }
        guard Set(roots.map(\.frame.minX)).count <= 1 else { return true }
        let samples = roots.map { root in
            curveSamples(from: mac, to: CGPoint(x: root.frame.minX, y: root.frame.midY))
        }
        for left in samples.indices {
            for right in samples.indices where right > left {
                if polylinesCross(samples[left], samples[right]) { return true }
            }
        }
        return false
    }

    private static func curveSamples(from start: CGPoint, to end: CGPoint) -> [CGPoint] {
        let bend = (end.x - start.x) * 0.58
        let control1 = CGPoint(x: start.x + bend, y: start.y)
        let control2 = CGPoint(x: end.x - bend, y: end.y)
        return (0...16).map { step in
            let t = CGFloat(step) / 16
            let u = 1 - t
            let x = u * u * u * start.x + 3 * u * u * t * control1.x + 3 * u * t * t * control2.x + t * t * t * end.x
            let y = u * u * u * start.y + 3 * u * u * t * control1.y + 3 * u * t * t * control2.y + t * t * t * end.y
            return CGPoint(x: x, y: y)
        }
    }

    private static func polylinesCross(_ lhs: [CGPoint], _ rhs: [CGPoint]) -> Bool {
        guard lhs.count > 1, rhs.count > 1 else { return false }
        for left in 0..<(lhs.count - 1) {
            for right in 0..<(rhs.count - 1) {
                if segmentsCross(lhs[left], lhs[left + 1], rhs[right], rhs[right + 1]) { return true }
            }
        }
        return false
    }

    private static func segmentsCross(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Bool {
        func cross(_ p: CGPoint, _ q: CGPoint, _ r: CGPoint) -> CGFloat {
            (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
        }
        let abC = cross(a, b, c)
        let abD = cross(a, b, d)
        let cdA = cross(c, d, a)
        let cdB = cross(c, d, b)
        return abC * abD < 0 && cdA * cdB < 0
    }
}

struct DiscoveryMapView: View {
    let scopes: [DiscoveryScope]
    let projects: [DiscoveredProject]
    let issues: [DiscoveryIssue]
    let activeScopeID: String?
    var compact = false

    private static let folderIcon = NSWorkspace.shared.icon(for: .folder)
    private static let volumeIcon = NSWorkspace.shared.icon(for: .volume)

    var body: some View {
        let groups = Dictionary(grouping: projects, by: \.scopeID)
        let unread = Set(issues.map(\.scopeID))
        VStack(alignment: .leading, spacing: 0) {
            if !compact {
                HStack(spacing: 10) {
                    FizzLogo(size: 28)
                    Text("FizzDeck").font(FizzTypography.font(17, weight: .semibold))
                }
                .padding(FizzSpacing.page)
            }
            GeometryReader { proxy in
                let size = compact ? 86 : min(230, proxy.size.width * 0.39)
                HStack(spacing: compact ? 20 : 36) {
                    device(size: size)
                    if !scopes.isEmpty {
                        ScrollView {
                            scopeGrid(groups: groups, unread: unread)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, compact ? 4 : 8)
                        }
                        .defaultScrollAnchor(.center, for: .alignment)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .padding(.horizontal, FizzSpacing.page)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .backgroundPreferenceValue(MapAnchors.self) { anchors in
                    GeometryReader { geometry in
                        Canvas { context, bounds in
                            guard let mac = anchors[.mac].map({ geometry[$0] }) else { return }
                            for scope in scopes {
                                guard let folder = anchors[.scope(scope.id)].map({ geometry[$0] }) else { continue }
                                let focused = scope.id == activeScopeID
                                let line = focused ? FizzTheme.accent : Color.secondary.opacity(0.42)
                                if (0...bounds.height).contains(folder.midY) {
                                    let start = CGPoint(x: mac.midX, y: mac.midY)
                                    let end = CGPoint(x: folder.minX, y: folder.midY)
                                    context.stroke(
                                        DiscoveryFishboneLayout.fanCurve(from: start, to: end),
                                        with: .color(line),
                                        lineWidth: focused ? 2.5 : 2
                                    )
                                }
                                let childFrames = (groups[scope.id] ?? [])
                                    .lazy
                                    .filter { $0.path != scope.path }
                                    .prefix(DiscoveryFishboneLayout.maxVisibleChildren)
                                    .compactMap { project in
                                        anchors[.project(scope.id, project.path)].map { geometry[$0] }
                                    }
                                for link in DiscoveryFishboneLayout.childTwigs(folder: folder, children: Array(childFrames)) {
                                    context.stroke(
                                        DiscoveryFishboneLayout.twig(from: link.start, to: link.end),
                                        with: .color(FizzTheme.secondaryInk.opacity(0.32)),
                                        lineWidth: 1
                                    )
                                }
                            }
                        }
                    }
                    .allowsHitTesting(false).accessibilityHidden(true)
                }
                .clipped()
            }
        }
        .background {
            FizzTheme.recessedFill.opacity(0.5)
            Canvas { context, size in
                var dots = Path()
                for x in stride(from: 12.0, to: size.width, by: 19.0) {
                    for y in stride(from: 12.0, to: size.height, by: 19.0) {
                        dots.addEllipse(in: CGRect(x: x, y: y, width: 1.5, height: 1.5))
                    }
                }
                context.fill(dots, with: .color(FizzTheme.stroke))
            }
        }
    }

    private func device(size: CGFloat) -> some View {
        let mac = DiscoveryMac.current
        return VStack(spacing: 4) {
            Group {
                if let artwork = mac.artwork {
                    Image(nsImage: artwork).resizable().interpolation(.high).scaledToFit()
                } else {
                    Image(systemName: "desktopcomputer").resizable().scaledToFit().padding(size * 0.18)
                        .foregroundStyle(FizzTheme.blueInk)
                }
            }
            .frame(width: size, height: size)
            .anchorPreference(key: MapAnchors.self, value: .bounds) { [.mac: $0] }
            .accessibilityHidden(true)
            Text(verbatim: mac.name ?? mac.model ?? FizzL10n.text("这台 Mac", "This Mac"))
                .font(compact ? FizzTypography.body(.semibold) : FizzTypography.font(19, weight: .semibold))
            if let chip = mac.chip {
                Text(verbatim: chip).font(FizzTypography.caption).foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(width: size)
        .accessibilityElement(children: .combine)
    }

    private func scopeGrid(groups: [String?: [DiscoveredProject]], unread: Set<String>) -> some View {
        VStack(alignment: .leading, spacing: DiscoveryFishboneLayout.rootSpacing(compact: compact)) {
            ForEach(scopes, id: \.id) { scope in
                branch(scope, projects: groups[scope.id] ?? [], unread: unread.contains(scope.id))
            }
        }
    }

    private func branch(_ scope: DiscoveryScope, projects: [DiscoveredProject], unread: Bool) -> some View {
        let children = projects.filter { $0.path != scope.path }
        return HStack(alignment: .center, spacing: compact ? 8 : 10) {
            folder(scope.path, anchor: .scope(scope.id), size: compact ? 26 : 34, volume: scope.category == .volume) {
                if unread {
                    FizzIcon(.xs, symbol: "exclamationmark.triangle")
                        .accessibilityLabel(FizzL10n.text("未能读取", "Couldn’t read folder"))
                } else if scope.id == activeScopeID {
                    ProgressView().controlSize(.mini)
                }
            }
            .frame(maxWidth: compact ? 148 : 188, alignment: .leading)

            if !children.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(children.prefix(DiscoveryFishboneLayout.maxVisibleChildren)) { project in
                        folder(project.path, anchor: nil, size: compact ? 14 : 16) { EmptyView() }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(FizzTheme.cardFill.opacity(0.92), in: Capsule())
                            .overlay {
                                Capsule().strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
                            }
                            .anchorPreference(key: MapAnchors.self, value: .bounds) {
                                [.project(scope.id, project.path): $0]
                            }
                    }
                    if children.count > DiscoveryFishboneLayout.maxVisibleChildren {
                        Text(FizzL10n.text("另有 \(children.count - DiscoveryFishboneLayout.maxVisibleChildren) 个项目", "\(children.count - DiscoveryFishboneLayout.maxVisibleChildren) more projects"))
                            .font(FizzTypography.caption)
                            .foregroundStyle(FizzTheme.secondaryInk)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(FizzTheme.mutedFill, in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func folder(_ path: String, anchor: MapNode?, size: CGFloat, volume: Bool = false,
                        @ViewBuilder status: () -> some View) -> some View {
        let name = URL(fileURLWithPath: path).lastPathComponent
        return Button { SystemActions.reveal(path) } label: {
            HStack(spacing: 7) {
                Image(nsImage: volume ? Self.volumeIcon : Self.folderIcon)
                    .resizable().interpolation(.high).scaledToFit().frame(width: size, height: size)
                    .accessibilityHidden(true)
                Text(verbatim: name).font(size > 23 ? FizzTypography.body(.medium) : FizzTypography.caption)
                    .lineLimit(1).truncationMode(.middle)
                status()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(PathTools.displayPath(path))
        .accessibilityHint(FizzL10n.text("在访达中显示文件夹", "Show folder in Finder"))
        .anchorPreference(key: MapAnchors.self, value: .bounds) { bounds in
            anchor.map { [$0: bounds] } ?? [:]
        }
    }
}

private enum MapNode: Hashable { case mac, scope(String), project(String, String) }

private struct MapAnchors: PreferenceKey {
    static let defaultValue: [MapNode: Anchor<CGRect>] = [:]
    static func reduce(value: inout [MapNode: Anchor<CGRect>], nextValue: () -> [MapNode: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

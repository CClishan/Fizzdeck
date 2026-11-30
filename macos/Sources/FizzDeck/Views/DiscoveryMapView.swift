import AppKit
import SwiftUI
import UniformTypeIdentifiers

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
                HStack(spacing: compact ? 24 : min(66, proxy.size.width * 0.09)) {
                    device(size: size)
                    if !scopes.isEmpty {
                        ScrollView {
                            VStack(alignment: .leading, spacing: compact ? 12 : 24) {
                                ForEach(scopes) { scope in
                                    branch(scope, projects: groups[scope.id] ?? [], unread: unread.contains(scope.id))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, FizzSpacing.panel)
                        }
                        .defaultScrollAnchor(.center, for: .alignment)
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
                                    let end = CGPoint(x: folder.midX, y: folder.midY)
                                    let bend = (end.x - start.x) * 0.58
                                    var wire = Path()
                                    wire.move(to: start)
                                    wire.addCurve(to: end, control1: CGPoint(x: start.x + bend, y: start.y),
                                                  control2: CGPoint(x: end.x - bend, y: end.y))
                                    context.stroke(wire, with: .color(line), lineWidth: focused ? 2.5 : 2)
                                }
                                for project in (groups[scope.id] ?? []).lazy.filter({ $0.path != scope.path }).prefix(3) {
                                    guard let child = anchors[.project(scope.id, project.path)].map({ geometry[$0] }) else { continue }
                                    var twig = Path()
                                    twig.move(to: CGPoint(x: folder.midX, y: folder.midY))
                                    twig.addLine(to: CGPoint(x: folder.midX, y: child.midY - 8))
                                    twig.addQuadCurve(to: CGPoint(x: folder.midX + 8, y: child.midY),
                                                      control: CGPoint(x: folder.midX, y: child.midY))
                                    twig.addLine(to: CGPoint(x: child.midX, y: child.midY))
                                    context.stroke(twig, with: .color(.secondary.opacity(0.32)), lineWidth: 1.25)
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

    private func branch(_ scope: DiscoveryScope, projects: [DiscoveredProject], unread: Bool) -> some View {
        let children = projects.filter { $0.path != scope.path }
        return VStack(alignment: .leading, spacing: 6) {
            folder(scope.path, anchor: .scope(scope.id), size: compact ? 30 : 44, volume: scope.category == .volume) {
                if unread {
                    FizzIcon(.xs, symbol: "exclamationmark.triangle")
                        .accessibilityLabel(FizzL10n.text("未能读取", "Couldn’t read folder"))
                } else if scope.id == activeScopeID {
                    ProgressView().controlSize(.mini)
                }
            }
            ForEach(children.prefix(3)) { project in
                folder(project.path, anchor: .project(scope.id, project.path), size: 23) { EmptyView() }
                    .padding(.leading, compact ? 28 : 38)
            }
            if children.count > 3 {
                Text(FizzL10n.text("另有 \(children.count - 3) 个项目", "\(children.count - 3) more projects"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary).padding(.leading, compact ? 28 : 38)
            }
        }
    }

    private func folder(_ path: String, anchor: MapNode, size: CGFloat, volume: Bool = false,
                        @ViewBuilder status: () -> some View) -> some View {
        let name = URL(fileURLWithPath: path).lastPathComponent
        return Button { SystemActions.reveal(path) } label: {
            HStack(spacing: 7) {
                Image(nsImage: volume ? Self.volumeIcon : Self.folderIcon)
                    .resizable().interpolation(.high).scaledToFit().frame(width: size, height: size)
                    .anchorPreference(key: MapAnchors.self, value: .bounds) { [anchor: $0] }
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
    }
}

private enum MapNode: Hashable { case mac, scope(String), project(String, String) }

private struct MapAnchors: PreferenceKey {
    static let defaultValue: [MapNode: Anchor<CGRect>] = [:]
    static func reduce(value: inout [MapNode: Anchor<CGRect>], nextValue: () -> [MapNode: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

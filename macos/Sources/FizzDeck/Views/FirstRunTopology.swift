import SwiftUI

struct FirstRunTopology: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let scopes: [DiscoveryScope]
    let arrivals: [DiscoveryRevealOrder.Arrival]
    let selectedIDs: Set<String>
    let filteredIDs: Set<String>?
    @Binding var hoveredID: String?
    let isPlaces: Bool
    let scanning: Bool
    let settled: Bool
    let hasIssues: Bool
    let scanPulseID: UUID?
    let isScanLaunchWindow: Bool
    let ingestion: FirstRunIngestion?
    let celebratedAt: ContinuousClock.Instant?
    let compact: Bool
    var agentHistoryCount: Int = 0
    var agentHistorySelected: Bool = false
    let onSelectTile: (String) -> Void
    let onRevealInFinder: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            if !compact { stageHeader }
            GeometryReader { proxy in
                let size = CGSize(width: proxy.size.width, height: max(0, proxy.size.height - 24))
                let paths = settled ? [] : isPlaces ? scopes.map(\.path) : arrivals.map(\.id)
                let eligible = filteredIDs.map { ids in paths.filter(ids.contains) } ?? paths
                let layout = FirstRunStageMath.layout(in: size, paths: eligible, compact: compact)
                let folders = layout.folders
                let overflow = eligible.count - folders.count
                let visible = Set(folders.map(\.id))
                let last = arrivals.last { visible.contains($0.id) }
                let target = folders.first { $0.id == (hoveredID ?? last?.id) }
                let gaze = target.map {
                    FirstRunStageMath.normalizedGaze(toward: CGPoint(x: $0.rect.midX, y: $0.rect.midY),
                                                     from: layout.gazeOrigin, in: size)
                } ?? .zero
                let deadlines = settled ? [:] : Dictionary(uniqueKeysWithValues: arrivals.filter { visible.contains($0.id) }.map { ($0.id, $0.startsAt) })

                ZStack(alignment: .topLeading) {
                    FizzMacNode(
                        artworkHeight: layout.artworkHeight,
                        scanLogo: DiscoveryScanLogo(
                            size: layout.mascotSize,
                            expression: FirstRunStageMath.resolveExpression(
                                isPlaces: isPlaces, isScanning: scanning, isPermissions: settled,
                                isScanLaunchWindow: isScanLaunchWindow, isIngesting: ingestion != nil, discoveredCount: arrivals.count,
                                selectedCount: selectedIDs.count, hasIssues: hasIssues, delighted: false,
                                isCelebrating: celebratedAt != nil
                            ),
                            scanPulseID: scanPulseID,
                            foundAt: last?.startsAt,
                            gazeX: gaze.x,
                            gazeY: gaze.y
                        ),
                        scanPulseID: scanPulseID,
                        isScanning: scanning,
                        ingestionAt: ingestion?.startedAt
                    )
                    .frame(width: layout.machine.width)
                    .position(x: layout.machine.midX, y: layout.machine.midY)

                    if let celebratedAt, !reduceMotion {
                        FirstRunCelebrationLayer(startedAt: celebratedAt)
                            .frame(width: 180, height: 140)
                            .position(x: layout.machine.midX, y: layout.machine.minY + 6)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }

                    if ingestion == nil {
                        ForEach(folders) { folder in
                            folderTile(folder, startsAt: deadlines[folder.id])
                                .zIndex(hoveredID == folder.id ? 4 : Double(folder.depthTier.rawValue + 1))
                                .transition(
                                    reduceMotion
                                        ? .opacity
                                        : .scale(scale: 0.82, anchor: .center).combined(with: .opacity)
                                )
                        }
                        .animation(
                            reduceMotion ? nil : FizzMotion.standard,
                            value: folders.map(\.id)
                        )
                    }
                }
                .frame(width: size.width, height: size.height)
                .backgroundPreferenceValue(FizzTopologyAnchors.self) { anchors in
                    GeometryReader { geometry in
                        if ingestion == nil, let anchor = anchors[.machine] {
                            let linked = folders.map { !reduceMotion && hoveredID == $0.id ? $0.lifted : $0 }
                            let cables = FirstRunPortBus.cables(from: geometry[anchor], to: linked)
                            ForEach(folders) { folder in
                                if let cable = cables[folder.id] {
                                    DiscoveryWireView(
                                        cable: cable,
                                        startsAt: deadlines[folder.id],
                                        isHovered: hoveredID == folder.id,
                                        isDimmed: hoveredID != nil && hoveredID != folder.id,
                                        isDisconnected: !(settled || selectedIDs.contains(folder.id))
                                    )
                                }
                            }
                        }
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                .overlayPreferenceValue(FizzTopologyAnchors.self) { anchors in
                    if let ingestion, !reduceMotion {
                        GeometryReader { geometry in
                            let machine = anchors[.machine].map { geometry[$0] } ?? layout.machine
                            let cables = FirstRunPortBus.cables(from: machine, to: folders)
                            let saved = folders.filter { ingestion.savedPaths.contains($0.id) }
                            let order = Dictionary(uniqueKeysWithValues: saved.enumerated().map { ($0.element.id, $0.offset) })
                            TimelineView(.animation) { _ in
                                let elapsed = ingestion.elapsed
                                ZStack {
                                    ForEach(folders) { folder in
                                        if let cable = cables[folder.id] {
                                            ingest(folder, along: cable, into: CGPoint(x: machine.midX, y: machine.midY),
                                                   elapsed: elapsed, index: order[folder.id], count: saved.count)
                                        }
                                    }
                                }
                            }
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .overlay(alignment: .bottom) {
                    if overflow > 0, ingestion == nil {
                        Text(isPlaces ? FizzL10n.text("+\(overflow) 个更多位置", "+\(overflow) more folders")
                                      : FizzL10n.text("+\(overflow) 个更多项目", "+\(overflow) more projects"))
                            .font(FizzTypography.caption(.medium))
                            .foregroundStyle(FizzTheme.secondaryInk)
                            .frame(height: 22)
                            .offset(y: 23)
                    }
                }
            }
        }
        .background { stageAtmosphere }
        .clipped()
    }

    private var stageHeader: some View {
        HStack(spacing: 10) {
            FizzLogo(size: 26)
            Text("FizzDeck").font(FizzTypography.font(16, weight: .semibold))
            Spacer(minLength: 0)
            stageStatusPill
        }
        .padding(.horizontal, FizzSpacing.page)
        .padding(.top, FizzSpacing.section)
        .padding(.bottom, FizzSpacing.row)
    }

    private var stageStatusPill: some View {
        let count = arrivals.lazy.filter { selectedIDs.contains($0.id) }.count
        let statusText: String = if scanning {
            FizzL10n.text("正在发现 \(arrivals.count) 个", "Finding \(arrivals.count)")
        } else if settled {
            FizzL10n.text("已加入 \(arrivals.count) 个项目", "\(arrivals.count) added")
        } else if isPlaces {
            if agentHistorySelected && selectedIDs.isEmpty {
                agentHistoryCount > 0
                    ? FizzL10n.text("AI 历史 \(agentHistoryCount) 个项目", "\(agentHistoryCount) agent projects")
                    : FizzL10n.text("等待读取 AI 会话", "Reading agent sessions")
            } else if agentHistorySelected {
                FizzL10n.text(
                    "\(selectedIDs.count) 个位置 · AI \(agentHistoryCount)",
                    "\(selectedIDs.count) folders · \(agentHistoryCount) agent"
                )
            } else {
                FizzL10n.text("已选 \(selectedIDs.count) 个位置", "\(selectedIDs.count) folders")
            }
        } else {
            FizzL10n.text("已选 \(count) / \(arrivals.count)", "\(count) / \(arrivals.count) selected")
        }
        let dotTint = settled ? FizzTheme.greenInk : hasIssues ? FizzTheme.amberInk : FizzTheme.secondaryInk
        return HStack(spacing: 6) {
            Circle().fill(dotTint).frame(width: 6, height: 6)
            Text(statusText)
                .font(FizzTypography.caption(.medium))
                .foregroundStyle(FizzTheme.secondaryInk)
                .contentTransition(reduceMotion ? .identity : .numericText())
        }
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(FizzTheme.cardFill.opacity(0.86), in: Capsule())
        .overlay {
            Capsule().strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth).allowsHitTesting(false)
        }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: statusText)
    }

    private var stageAtmosphere: some View {
        ZStack {
            FizzTheme.recessedFill.opacity(0.54)
            GeometryReader { proxy in
                RadialGradient(colors: [FizzTheme.elevatedFill, FizzTheme.elevatedFill.opacity(0.24), .clear],
                               center: .center, startRadius: 12, endRadius: max(proxy.size.width, proxy.size.height) * 0.56)
            }
            Canvas { context, size in
                var dots = Path()
                for x in stride(from: 14.0, to: size.width, by: 20.0) {
                    for y in stride(from: 14.0, to: size.height, by: 20.0) {
                        dots.addEllipse(in: CGRect(x: x, y: y, width: 1.4, height: 1.4))
                    }
                }
                context.fill(dots, with: .color(FizzTheme.stroke.opacity(0.66)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func folderTile(_ folder: FirstRunStageMath.Folder, startsAt: ContinuousClock.Instant?) -> some View {
        let id = folder.id
        let isHovered = hoveredID == id
        let isSelected = settled || selectedIDs.contains(id)
        let title = folderTitle(id)
        let delay = startsAt.map { $0 + .milliseconds(220) }
        let shape = Rectangle()

        return DiscoveryEntrance(startsAt: delay) { shown in
            Button { onSelectTile(id) } label: {
                folderArtwork(folder, title: title, isHovered: isHovered)
                    .contentShape(shape)
            }
            .buttonStyle(.plain)
            .fizzKeyboardAction { onSelectTile(id) }
            .fizzQuietFocus(radius: FizzRadius.card)
            .contextMenu {
                Button(FizzL10n.text("在访达中显示", "Show in Finder")) { onRevealInFinder(id) }
            }
            .accessibilityAction(named: Text(FizzL10n.text("在访达中显示", "Show in Finder"))) { onRevealInFinder(id) }
            .help(PathTools.displayPath(id))
            .accessibilityLabel(title)
            .accessibilityValue(isSelected ? FizzL10n.text("已选中", "Selected") : FizzL10n.text("未选中", "Not selected"))
            .accessibilityIdentifier("discovery-folder:" + id)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityHidden(!shown)
            .allowsHitTesting(shown)
            .opacity(shown ? folderOpacity(folder, isSelected: isSelected, isHovered: isHovered) : 0)
            .scaleEffect(shown ? (!reduceMotion && isHovered ? FirstRunStageMath.Folder.hoverScale : 1) : 0.72)
            .rotationEffect(.degrees(folder.tilt))
            .onHover { hovering in
                if hovering { hoveredID = id }
                else if hoveredID == id { hoveredID = nil }
            }
            .offset(y: !reduceMotion && isHovered ? -FirstRunStageMath.Folder.hoverLift : 0)
            .position(x: folder.rect.midX, y: folder.rect.midY)
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: isHovered)
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: isSelected)
        }
    }

    private func folderTitle(_ path: String) -> String {
        let name = URL(fileURLWithPath: path).lastPathComponent
        return name.isEmpty ? PathTools.displayPath(path) : name
    }

    private func folderOpacity(_ folder: FirstRunStageMath.Folder, isSelected: Bool, isHovered: Bool) -> Double {
        isHovered ? 1 : folder.depthTier.opacity * (isSelected ? 1 : 0.72)
    }

    private func folderArtwork(_ folder: FirstRunStageMath.Folder, title: String, isHovered: Bool = false) -> some View {
        FizzGlassFolderIcon(width: folder.rect.width, height: folder.rect.height, title: title,
                           isHovered: isHovered, depthTier: folder.depthTier)
    }

    private func ingest(_ folder: FirstRunStageMath.Folder, along cable: FirstRunPortBus.Cable, into center: CGPoint,
                        elapsed: Double, index: Int?, count: Int) -> some View {
        let sample = FirstRunIngestion.sample(elapsed: elapsed, index: index, count: count)
        let selected = index != nil
        let position = sample.position(of: folder, along: cable, into: center)
        let trace = WireTrace(cable: cable, progress: sample.wireLength)
        return ZStack {
            trace.stroke(FizzTheme.controlInk.opacity(selected ? 0.38 : 0.23 * sample.opacity),
                         style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: selected ? [] : [3, 4]))
            if selected, sample.progress > 0, sample.progress < 1 {
                WireTrace(cable: cable, progress: sample.wireLength, tipOnly: true)
                    .fill(FizzTheme.controlInk.opacity(0.75))
                    .shadow(color: FizzTheme.controlInk.opacity(0.54), radius: 5)
            }
            if sample.opacity > 0 {
                folderArtwork(folder, title: folderTitle(folder.id))
                    .drawingGroup()
                    .scaleEffect(sample.scale)
                    .rotationEffect(.degrees(folder.tilt + sample.rotation))
                    .opacity(sample.opacity * folderOpacity(folder, isSelected: selected, isHovered: false))
                    .position(position)
            }
        }
    }
}

private struct DiscoveryWireView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawProgress: CGFloat = 0

    let cable: FirstRunPortBus.Cable
    let startsAt: ContinuousClock.Instant?
    let isHovered: Bool
    let isDimmed: Bool
    let isDisconnected: Bool

    var body: some View {
        let deadline = reduceMotion ? nil : startsAt
        let progress = deadline == nil ? 1 : drawProgress
        let trace = WireTrace(cable: cable, progress: progress)
        let lineWidth: CGFloat = isHovered ? 1.35 : 1
        let ink = FizzTheme.controlInk.opacity(isHovered ? 0.72 : isDimmed ? 0.13 : isDisconnected ? 0.23 : 0.33)
        ZStack {
            if !isDisconnected && !isDimmed {
                trace.stroke(FizzTheme.controlInk.opacity(isHovered ? 0.25 : 0.10),
                             style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .blur(radius: 2)
            }
            trace.stroke(ink, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, dash: isDisconnected ? [3, 4] : []))
            if deadline != nil {
                WireTrace(cable: cable, progress: progress, tipOnly: true)
                    .fill(FizzTheme.controlInk.opacity(0.88))
                    .shadow(color: FizzTheme.controlInk.opacity(0.35), radius: 4)
            }
        }
        .task(id: deadline) {
            guard let deadline else { return }
            guard ContinuousClock.now < deadline + .milliseconds(220) else { drawProgress = 1; return }
            drawProgress = 0
            do { try await Task.sleep(until: deadline, clock: .continuous) }
            catch { return }
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.22)) { drawProgress = 1 }
        }
    }
}

private struct WireTrace: Shape {
    let cable: FirstRunPortBus.Cable
    var progress: CGFloat
    var tipOnly = false

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard progress > 0 else { return Path() }
        let section = cable.prefix(min(1, progress))
        if tipOnly {
            guard progress < 0.995 else { return Path() }
            return Path(ellipseIn: CGRect(x: section.end.x - 2, y: section.end.y - 2, width: 4, height: 4))
        }
        return Path { path in
            path.move(to: section.start)
            path.addCurve(to: section.end, control1: section.control1, control2: section.control2)
        }
    }
}

private struct DiscoveryEntrance<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appearedAt: ContinuousClock.Instant?

    let startsAt: ContinuousClock.Instant?
    @ViewBuilder var content: (Bool) -> Content

    var body: some View {
        let deadline = reduceMotion ? nil : startsAt
        content(deadline == nil || appearedAt == deadline)
            .task(id: deadline) {
                guard let deadline else { return }
                if ContinuousClock.now >= deadline {
                    appearedAt = deadline
                    return
                }
                do { try await Task.sleep(until: deadline, clock: .continuous) }
                catch { return }
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.66)) { appearedAt = deadline }
            }
    }
}

private struct FirstRunCelebrationLayer: View {
    let startedAt: ContinuousClock.Instant

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { _ in
            let elapsed = startedAt.duration(to: .now)
            let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            Canvas { context, size in
                let dots = FirstRunCelebration.dots(elapsed: seconds)
                let center = CGPoint(x: size.width / 2, y: size.height * 0.38)
                let travel = min(1, max(0, seconds / FirstRunCelebration.duration))
                let ringRadius = 16 + 52 * travel
                let ringOpacity = max(0, 0.26 * (1 - travel))
                let ring = Path(ellipseIn: CGRect(
                    x: center.x - ringRadius,
                    y: center.y - ringRadius * 0.46,
                    width: ringRadius * 2,
                    height: ringRadius * 0.92
                ))
                context.stroke(ring, with: .color(FizzTheme.controlInk.opacity(ringOpacity)), lineWidth: 1)
                for dot in dots {
                    let color = dot.star
                        ? ProjectAccentColor.slate.opacity(dot.opacity * 0.85)
                        : FizzTheme.controlInk.opacity(dot.opacity)
                    let point = CGPoint(x: center.x + dot.x, y: center.y + dot.y)
                    if dot.star {
                        context.fill(starPath(center: point, radius: dot.radius + 1.2), with: .color(color))
                    } else {
                        let rect = CGRect(x: point.x - dot.radius, y: point.y - dot.radius, width: dot.radius * 2, height: dot.radius * 2)
                        context.fill(Path(ellipseIn: rect), with: .color(color))
                    }
                }
            }
        }
    }

    private func starPath(center: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        for index in 0..<8 {
            let angle = (CGFloat(index) * .pi / 4) - .pi / 2
            let reach = index.isMultiple(of: 2) ? radius : radius * 0.38
            let point = CGPoint(x: center.x + cos(angle) * reach, y: center.y + sin(angle) * reach)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

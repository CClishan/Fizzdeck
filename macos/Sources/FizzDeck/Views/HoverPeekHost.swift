import SwiftUI

extension EnvironmentValues {
    @Entry var hoverPeek: HoverPeekController?
}

private struct PeekAnchor: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        if let anchor = nextValue() { value = anchor }
    }
}

/// The original row remains the only button at the source, including while its preview is visible.
struct HoverPeekButton<Label: View>: View {
    let target: HoverPeekTarget
    let action: () -> Void
    var hovering: ((Bool) -> Void)? = nil
    @ViewBuilder let label: Label
    @Environment(\.hoverPeek) private var peek
    @State private var source = UUID()
    @FocusState private var focused: Bool

    var body: some View {
        Button(action: activate) { label }
            .buttonStyle(.plain)
            .fizzKeyboardAction(action: activate)
            .focused($focused)
            .onHover { inside in
                if inside { peek?.enter(source, target: target) } else { peek?.leave(source) }
                hovering?(inside)
            }
            .onKeyPress(keys: [.downArrow]) { key in
                guard key.modifiers == .option, peek != nil else { return .ignored }
                openPreview(); return .handled
            }
            .accessibilityAction(named: Text(FizzL10n.text("显示预览", "Show preview")), openPreview)
            .accessibilityHint(FizzL10n.text("按 Option 加下箭头预览", "Press Option–Down Arrow to preview"))
            .background {
                if peek?.visible?.source == source {
                    Color.clear.anchorPreference(key: PeekAnchor.self, value: .bounds) { $0 }
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .onDisappear { peek?.remove(source) }
    }

    private func activate() { peek?.dismiss(); action() }
    private func openPreview() { peek?.showFromKeyboard(source, target: target) { focused = true } }
}

extension View {
    func fizzHoverPeekHost() -> some View { modifier(HoverPeekHost()) }
}

private struct HoverPeekHost: ViewModifier {
    @State private var peek = HoverPeekController()
    // Acquire the existing engine when the window is built, never lazily initialize its disk-backed ledger on hover.
    private let summaries = SummaryEngine.shared
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @Environment(\.handoffPeekMorph) private var handoffMorph
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @State private var handoffSnapshots = HandoffSnapshotMemo()

    func body(content: Content) -> some View {
        content
            .environment(\.hoverPeek, peek)
            .overlayPreferenceValue(PeekAnchor.self) { anchor in
                ZStack {
                    if let anchor, let item = peek.visible {
                        GeometryReader { proxy in
                            let bounds = CGRect(origin: .zero, size: proxy.size), source = proxy[anchor]
                            if bounds.intersects(source), let project = store.projects.first(where: { $0.path == item.target.path }) {
                                switch item.target {
                                case .project:
                                    if let model = HoverPeekModel.make(item.target, project: project, copyMode: copyMode,
                                        summaries: summaries.sessionSummaries,
                                        projectStatus: ProjectFocusPolicy.statusDot(for: project, testRuns: actions.testRunsSnapshot, activeAIProjectPaths: store.activeAIProjectPaths)) {
                                        PeekLayout(source: source, sidebar: true) {
                                            HoverPeekCard(
                                                model: model,
                                                project: project,
                                                copyMode: copyMode,
                                                snapshot: handoffSnapshots.snapshot(for: project, copyMode: copyMode),
                                                item: item,
                                                peek: peek,
                                                onExpand: { source in
                                                    beginHandoffMorph(project: project, scenario: .resume, source: source)
                                                }
                                            ).id(item.source)
                                        }
                                    }
                                case .session(_, let sessionID):
                                    if let ticket = SessionTicket.make(
                                        project: project, sessionID: sessionID,
                                        summaries: summaries.sessionSummaries,
                                        activeSessionIDs: store.activeAISessionIDs
                                    ) {
                                        PeekLayout(source: source, sidebar: false) {
                                            SessionTicketPeek(
                                                ticket: ticket, project: project, item: item, peek: peek,
                                                onFix: { source in
                                                    beginHandoffMorph(project: project, scenario: .fixError, source: source)
                                                }
                                            ).id(item.source)
                                        }
                                    }
                                }
                            }
                        }
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.96)))
                    }
                }
                .animation(FizzMotion.resolved(reduceMotion, FizzMotion.spring), value: peek.visible?.source)
            }
            .overlay {
                HandoffPeekMorphOverlay()
            }
            .onKeyPress(.escape) {
                if handoffMorph?.isFlying == true {
                    handoffMorph?.cancel()
                    if peek.visible != nil { peek.dismiss(returnFocus: true) }
                    return .handled
                }
                guard peek.visible != nil else { return .ignored }
                peek.dismiss(returnFocus: true); return .handled
            }
            .onChange(of: store.destination) {
                peek.dismiss()
                guard let path = handoffMorph?.flight?.projectPath else { return }
                if store.destination.projectPath != path { handoffMorph?.cancel() }
            }
            .onChange(of: store.isCommandPalettePresented) {
                peek.dismiss()
                if store.isCommandPalettePresented { handoffMorph?.cancel() }
            }
            .onChange(of: store.isFolderManagerPresented) {
                peek.dismiss()
                if store.isFolderManagerPresented { handoffMorph?.cancel() }
            }
            .onChange(of: activeState) { if activeState == .inactive { peek.dismiss(); handoffMorph?.cancel() } }
            .onDisappear { peek.dismiss() }
    }

    /// Peek tracking stops first. The overlay then owns the card until the inspector slot catches it.
    private func beginHandoffMorph(project: RepoProject, scenario: HandoffCardScenario, source: CGRect) {
        handoffMorph?.begin(
            projectPath: project.path,
            title: project.displayName,
            scenario: scenario,
            source: source,
            reduceMotion: reduceMotion
        )
        store.openProjectHandoff(project, scenario: scenario)
    }
}

private struct PeekLayout: Layout {
    let source: CGRect
    let sidebar: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let card = subviews.first else { return }
        let size = card.sizeThatFits(ProposedViewSize(width: min(HoverPeekPlacement.cardWidth, max(0, bounds.width - 16)), height: nil))
        let origin = HoverPeekPlacement.origin(source: source.offsetBy(dx: bounds.minX, dy: bounds.minY), card: size, bounds: bounds, sidebar: sidebar)
        card.place(at: origin, anchor: .topLeading, proposal: ProposedViewSize(size))
    }
}

enum HoverPeekPlacement {
    static let cardWidth: CGFloat = 320

    static func origin(source: CGRect, card: CGSize, bounds: CGRect, sidebar: Bool) -> CGPoint {
        let area = bounds.insetBy(dx: 8, dy: 8), gap: CGFloat = 4
        let x = max(area.minX, min(source.midX - card.width / 2, area.maxX - card.width))
        let y = max(area.minY, min(source.minY, area.maxY - card.height))
        let right = CGPoint(x: source.maxX + gap, y: y), left = CGPoint(x: source.minX - gap - card.width, y: y)
        let above = CGPoint(x: x, y: source.minY - gap - card.height), below = CGPoint(x: x, y: source.maxY + gap)
        let candidates = sidebar ? [right, left, below, above] : [above, below, right, left]
        // Even in an undersized viewport keep the original button's hit target clear.
        return candidates.first { area.contains(CGRect(origin: $0, size: card)) } ?? candidates[0]
    }
}

private final class HandoffSnapshotMemo {
    private var path: String?
    private var mode: CopyMode?
    private var snapshot: HandoffCardSnapshot?

    func snapshot(for project: RepoProject, copyMode: CopyMode) -> HandoffCardSnapshot {
        if path == project.path, mode == copyMode, let snapshot {
            return snapshot
        }
        let built = HandoffCardBuilder.snapshot(project: project, copyMode: copyMode)
        path = project.path
        mode = copyMode
        snapshot = built
        return built
    }
}

struct HoverPeekCard: View {
    let model: HoverPeekModel
    let project: RepoProject
    let copyMode: CopyMode
    let snapshot: HandoffCardSnapshot
    let item: HoverPeekController.Item
    let peek: HoverPeekController
    var onExpand: (CGRect) -> Void = { _ in }
    var writeHandoff: (String) -> Void = { markdown in
        SystemActions.copy(markdown)
        ToastCenter.shared.show(FizzL10n.text("接力卡已复制", "Handoff card copied"), symbol: "doc.on.clipboard.fill", tint: .secondary)
    }
    private enum Control { case copy, resume, expand, close }
    @FocusState private var control: Control?
    @State private var resuming = false
    @State private var frames = PeekFrameBox()

    var body: some View {
        VStack(alignment: .leading, spacing: HandoffCompactCopy.sectionSpacing) {
            HandoffVisualCard(
                snapshot: snapshot,
                project: project,
                style: .compact,
                showsSurface: false,
                reservesCloseButton: true
            )
            HStack(spacing: FizzSpacing.grid) {
                FizzActionButton(title: FizzL10n.text("继续对话", "Resume"), height: .compact,
                                 prominence: model.resumeSession != nil ? .primary : .secondary,
                                 keyboardNavigation: true, action: resume)
                    .focused($control, equals: .resume)
                    .disabled(model.resumeSession == nil || resuming)
                    .help(resumeHint).accessibilityHint(resumeHint)
                FizzActionButton(title: FizzL10n.text("复制接力卡", "Copy handoff"), height: .compact,
                                 prominence: model.resumeSession == nil ? .primary : .secondary,
                                 keyboardNavigation: true, action: copyHandoff)
                    .focused($control, equals: .copy)
                Spacer(minLength: FizzSpacing.row)
                FizzActionButton(title: FizzL10n.text("展开", "Expand"), height: .compact,
                                 keyboardNavigation: true, action: expand)
                    .focused($control, equals: .expand)
                    .help(FizzL10n.text("在右侧展开接力卡", "Open the handoff card on the right"))
            }
        }
        .overlay(alignment: .topTrailing) {
            FizzIconButton(title: FizzL10n.text("关闭预览", "Close preview"), symbol: "xmark", height: .compact, action: close)
                .fizzKeyboardAction(action: close)
                .focused($control, equals: .close)
        }
        .modifier(PeekGlass(padding: HandoffCompactCopy.hoverPadding))
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named(ProjectNavigationSpace.name))
        } action: { frames.frame = $0 }
        .contentShape(Rectangle())
        .onHover { peek.cardHover(item.source, inside: $0) }
        .onChange(of: control) { peek.cardFocus(item.source, focused: control != nil) }
        .onKeyPress(.space) {
            guard item.source == HoverPeekController.quickLookSource else { return .ignored }
            peek.dismiss(returnFocus: true)
            return .handled
        }
        .task(id: item.keyboard) {
            if item.keyboard, item.source != HoverPeekController.quickLookSource {
                control = model.resumeSession == nil ? .copy : .resume
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("预览", "Preview"))
    }

    private func close() { peek.dismiss(returnFocus: true) }

    private func expand() {
        let source = frames.frame
        peek.dismiss()
        onExpand(source)
    }

    func copyHandoff() {
        writeHandoff(HandoffCardBuilder.build(project: project, copyMode: copyMode).markdown)
    }

    private var resumeHint: String {
        guard let session = model.resumeSession else { return FizzL10n.text("没有可恢复的对话", "No resumable conversation") }
        let tool = HomeDashboardModel.toolTitle(session.tool), date = Format.shortDate(session.modified)
        return FizzL10n.text("继续 \(tool) 对话 · \(date)", "Resume \(tool) conversation · \(date)")
    }

    private func resume() {
        guard let session = model.resumeSession, !resuming else { return }
        resuming = true
        Task {
            let result = await SessionResumeService.resume(session: session, projectPath: project.path)
            resuming = false
            ToastCenter.shared.show(SecretRedactor.redact(result.message).text,
                symbol: result.success ? "checkmark.circle" : "exclamationmark.triangle", tint: .secondary)
        }
    }
}

private struct SessionTicketPeek: View {
    let ticket: SessionTicket
    let project: RepoProject
    let item: HoverPeekController.Item
    let peek: HoverPeekController
    var onFix: (CGRect) -> Void = { _ in }

    private enum Control { case resume, fix, close }
    @FocusState private var control: Control?
    @State private var resuming = false
    @State private var frames = PeekFrameBox()

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            ZStack(alignment: .topTrailing) {
                SessionTicketPreview(ticket: ticket, reservesCloseButton: true)
                FizzIconButton(title: FizzL10n.text("关闭预览", "Close preview"), symbol: "xmark", height: .compact, action: close)
                    .fizzKeyboardAction(action: close)
                    .focused($control, equals: .close)
            }

            HStack(spacing: FizzSpacing.row) {
                FizzActionButton(
                    title: FizzL10n.text("继续对话", "Resume"),
                    height: .compact,
                    prominence: ticket.canResume ? .primary : .secondary,
                    keyboardNavigation: true,
                    action: resume
                )
                .focused($control, equals: .resume)
                .disabled(!ticket.canResume || resuming)
                .help(resumeHint)
                if ticket.endedWithError {
                    FizzActionButton(
                        title: FizzL10n.text("转成报错接力卡", "Error handoff"),
                        height: .compact,
                        prominence: ticket.canResume ? .secondary : .primary,
                        keyboardNavigation: true,
                        action: convert
                    )
                    .focused($control, equals: .fix)
                }
            }
        }
        .modifier(PeekGlass())
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named(ProjectNavigationSpace.name))
        } action: { frames.frame = $0 }
        .contentShape(Rectangle())
        .onHover { peek.cardHover(item.source, inside: $0) }
        .onChange(of: control) { peek.cardFocus(item.source, focused: control != nil) }
        .onKeyPress(.space) {
            guard item.source == HoverPeekController.quickLookSource else { return .ignored }
            peek.dismiss(returnFocus: true)
            return .handled
        }
        .task(id: item.keyboard) {
            if item.keyboard, item.source != HoverPeekController.quickLookSource {
                control = ticket.canResume ? .resume : ticket.endedWithError ? .fix : .close
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("\(ticket.projectName) 的对话票据", "Session ticket for \(ticket.projectName)"))
    }

    private var resumeHint: String {
        guard ticket.canResume else { return FizzL10n.text("没有可恢复的对话", "No resumable conversation") }
        return FizzL10n.text(
            "继续 \(HomeDashboardModel.toolTitle(ticket.tool)) 对话 · \(ticket.relativeTime)",
            "Resume \(HomeDashboardModel.toolTitle(ticket.tool)) conversation · \(ticket.relativeTime)"
        )
    }

    private func close() { peek.dismiss(returnFocus: true) }

    private func convert() {
        let source = frames.frame
        peek.dismiss()
        onFix(source)
    }

    private func resume() {
        guard ticket.canResume, !resuming else { return }
        resuming = true
        let session = ticket.session
        Task {
            let result = await SessionResumeService.resume(session: session, projectPath: project.path)
            resuming = false
            ToastCenter.shared.show(
                SecretRedactor.redact(result.message).text,
                symbol: result.success ? "checkmark.circle" : "exclamationmark.triangle",
                tint: .secondary
            )
        }
    }
}

struct SessionTicketPreview: View {
    let ticket: SessionTicket
    var reservesCloseButton = false

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            HStack(alignment: .center, spacing: 6) {
                ConversationSessionIcon(tool: ticket.tool, model: ticket.model)
                if ticket.aiWorking {
                    RunningPulseDot()
                }
                Text(verbatim: ticket.timingLine)
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.trailing, reservesCloseButton ? 28 : 0)

            if ticket.question != nil || ticket.conclusion != nil {
                VStack(alignment: .leading, spacing: 4) {
                    if let question = ticket.question {
                        Text(verbatim: question)
                            .font(FizzTypography.micro)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let conclusion = ticket.conclusion {
                        Text(verbatim: conclusion)
                            .font(ticket.endedWithError ? FizzTypography.monoSmall : FizzTypography.micro)
                            .foregroundStyle(ticket.endedWithError ? FizzTheme.statusWarning : .secondary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            if !ticket.files.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(Array(ticket.files.enumerated()), id: \.offset) { _, path in
                            Text(verbatim: URL(fileURLWithPath: path).lastPathComponent)
                                .font(FizzTypography.monoSmall)
                                .lineLimit(1)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(FizzTheme.recessedFill, in: Capsule())
                                .help(path)
                        }
                    }
                }
            }
        }
    }
}

private struct PeekGlass: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var padding: CGFloat = FizzSpacing.card

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                FizzTheme.elevatedFill.opacity(colorScheme == .dark ? 0.90 : 0.86),
                in: .rect(cornerRadius: FizzRadius.card, style: .continuous)
            )
            .glassEffect(
                .regular.tint(FizzTheme.elevatedFill.opacity(colorScheme == .dark ? 0.18 : 0.14)),
                in: .rect(cornerRadius: FizzRadius.card, style: .continuous)
            )
    }
}

extension View {
    /// Publishes a placement anchor while the library Space quick look is showing this target.
    func fizzPeekAnchor(for target: HoverPeekTarget) -> some View {
        modifier(PeekTargetAnchor(target: target))
    }
}

/// Holds the peek card's window rect without publishing a SwiftUI invalidation on layout.
private final class PeekFrameBox {
    var frame: CGRect = .zero
}

/// Non-hit-testing flight from the peek card into the handoff column. Only this view reads the morph.
private struct HandoffPeekMorphOverlay: View {
    @Environment(\.handoffPeekMorph) private var morph

    var body: some View {
        GeometryReader { proxy in
            if let flight = morph?.flight, flight.active {
                HandoffPeekMorphFlight(
                    flight: flight,
                    viewport: proxy.frame(in: .named(ProjectNavigationSpace.name)),
                    viewportSize: proxy.size
                )
                .id(flight.token)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct HandoffPeekMorphFlight: View {
    let flight: HandoffPeekMorphController.Flight
    let viewport: CGRect
    let viewportSize: CGSize
    @Environment(\.handoffPeekMorph) private var morph
    @State private var progress: CGFloat = 0

    var body: some View {
        let window = CGRect(origin: .zero, size: viewportSize)
        let destination = HoverPeekHandoffMorph.destination(in: window)
        let source = flight.source.offsetBy(dx: -viewport.minX, dy: -viewport.minY)
        HandoffMorphAnimatedCard(
            title: flight.title,
            projectPath: flight.projectPath,
            scenario: flight.scenario,
            source: source,
            destination: destination,
            progress: progress
        )
        .allowsHitTesting(false)
        .onAppear(perform: launch)
    }

    /// Defer the 0 → 1 write so SwiftUI does not collapse the flight onto the insertion frame.
    private func launch() {
        let token = flight.token
        let morph = morph
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard morph?.flight?.token == token else { return }
                withAnimation(FizzMotion.morph) {
                    progress = 1
                } completion: {
                    guard morph?.flight?.token == token else { return }
                    morph?.finish(token: token)
                }
            }
        }
    }
}

private struct HandoffMorphAnimatedCard: View, Animatable {
    let title: String
    let projectPath: String
    let scenario: HandoffCardScenario
    let source: CGRect
    let destination: CGRect
    var progress: CGFloat

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let rect = HoverPeekHandoffMorph.frame(
            source: source,
            destination: destination,
            progress: progress,
            reduceMotion: false
        )
        HandoffMorphSurface(title: title, projectPath: projectPath, scenario: scenario)
            .frame(width: max(rect.width, 1), height: max(rect.height, 1))
            .position(x: rect.midX, y: rect.midY)
            .opacity(HoverPeekHandoffMorph.overlayOpacity(progress: progress))
    }
}

/// Identity header that continues the peek surface. No extra glass or blur.
private struct HandoffMorphSurface: View {
    let title: String
    let projectPath: String
    let scenario: HandoffCardScenario

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                ProjectAccentDot(path: projectPath)
                Text(verbatim: title)
                    .font(FizzTypography.sectionTitle)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            Text(scenario == .fixError
                 ? FizzL10n.text("报错接力", "Error handoff")
                 : FizzL10n.text("接力卡", "Handoff"))
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(HandoffCompactCopy.hoverPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            FizzTheme.cardFill,
            in: RoundedRectangle(cornerRadius: FizzRadius.panel, style: .continuous)
        )
        .fizzOutline(radius: FizzRadius.panel)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PeekTargetAnchor: ViewModifier {
    let target: HoverPeekTarget
    @Environment(\.hoverPeek) private var peek

    func body(content: Content) -> some View {
        content.background {
            if peek?.visible?.source == HoverPeekController.quickLookSource, peek?.visible?.target == target {
                Color.clear
                    .anchorPreference(key: PeekAnchor.self, value: .bounds) { $0 }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

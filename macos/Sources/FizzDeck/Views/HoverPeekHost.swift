import SwiftUI

private extension EnvironmentValues {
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
    @ViewBuilder let label: Label
    @Environment(\.hoverPeek) private var peek
    @State private var source = UUID()
    @FocusState private var focused: Bool

    var body: some View {
        Button(action: activate) { label }
            .fizzKeyboardAction(action: activate)
            .focused($focused)
            .onHover { inside in
                if inside { peek?.enter(source, target: target) } else { peek?.leave(source) }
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
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain

    func body(content: Content) -> some View {
        content
            .environment(\.hoverPeek, peek)
            .overlayPreferenceValue(PeekAnchor.self) { anchor in
                ZStack {
                    if let anchor, let item = peek.visible {
                        GeometryReader { proxy in
                            let bounds = CGRect(origin: .zero, size: proxy.size), source = proxy[anchor]
                            if bounds.intersects(source), let project = store.projects.first(where: { $0.path == item.target.path }),
                               let model = HoverPeekModel.make(item.target, project: project, copyMode: copyMode,
                                    summaries: summaries.sessionSummaries,
                                    projectStatus: ProjectFocusPolicy.statusDot(for: project, testRuns: actions.testRunsSnapshot, activeAIProjectPaths: store.activeAIProjectPaths)) {
                                PeekLayout(source: source, sidebar: item.target == .project(project.path)) {
                                    HoverPeekCard(model: model, project: project, copyMode: copyMode, item: item, peek: peek).id(item.source)
                                }
                            }
                        }
                        .transition(reduceMotion ? .identity : .opacity)
                    }
                }
                .animation(FizzMotion.resolved(reduceMotion, FizzMotion.panel), value: peek.visible?.source)
            }
            .onKeyPress(.escape) {
                guard peek.visible != nil else { return .ignored }
                peek.dismiss(returnFocus: true); return .handled
            }
            .onChange(of: store.destination) { peek.dismiss() }
            .onChange(of: store.isCommandPalettePresented) { peek.dismiss() }
            .onChange(of: store.isFolderManagerPresented) { peek.dismiss() }
            .onChange(of: activeState) { if activeState == .inactive { peek.dismiss() } }
            .onDisappear { peek.dismiss() }
    }
}

private struct PeekLayout: Layout {
    let source: CGRect
    let sidebar: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let card = subviews.first else { return }
        let size = card.sizeThatFits(ProposedViewSize(width: min(284, max(0, bounds.width - 16)), height: nil))
        let origin = HoverPeekPlacement.origin(source: source.offsetBy(dx: bounds.minX, dy: bounds.minY), card: size, bounds: bounds, sidebar: sidebar)
        card.place(at: origin, anchor: .topLeading, proposal: ProposedViewSize(size))
    }
}

enum HoverPeekPlacement {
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

struct HoverPeekCard: View {
    let model: HoverPeekModel
    let project: RepoProject
    let copyMode: CopyMode
    let item: HoverPeekController.Item
    let peek: HoverPeekController
    var writeHandoff: (String) -> Void = { markdown in
        SystemActions.copy(markdown)
        ToastCenter.shared.show(FizzL10n.text("接力卡已复制", "Handoff card copied"), symbol: "doc.on.clipboard.fill", tint: .secondary)
    }
    private enum Control { case copy, resume, close }
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var control: Control?
    @State private var resuming = false

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            HStack {
                Text(verbatim: model.title).font(FizzTypography.cardTitle).lineLimit(2)
                Spacer(minLength: 4)
                Button(action: close) {
                    Text(verbatim: "×").font(FizzTypography.sectionTitle)
                        .frame(width: FizzControlHeight.compact.rawValue, height: FizzControlHeight.compact.rawValue)
                        .contentShape(Rectangle())
                }
                    .buttonStyle(.plain).fizzKeyboardAction(action: close)
                    .focused($control, equals: .close)
                    .accessibilityLabel(FizzL10n.text("关闭预览", "Close preview"))
            }
            if !model.metadata.isEmpty { Text(verbatim: model.metadata).font(FizzTypography.micro).foregroundStyle(.secondary).lineLimit(2) }
            if let summary = model.conversationSummary {
                Text(verbatim: FizzL10n.text("最近对话：\(summary)", "Latest conversation: \(summary)"))
                    .font(FizzTypography.body).lineLimit(3)
            } else {
                Text(FizzL10n.text("暂无对话摘要", "No conversation summary available"))
                    .font(FizzTypography.body).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: model.gitStatus)
                Text(verbatim: model.portStatus)
            }
            .font(FizzTypography.caption).foregroundStyle(.secondary)
            HStack(spacing: FizzSpacing.row) {
                FizzActionButton(title: FizzL10n.text("继续对话", "Resume"), height: .compact, keyboardNavigation: true, action: resume)
                    .focused($control, equals: .resume)
                    .disabled(model.resumeSession == nil || resuming)
                    .help(resumeHint).accessibilityHint(resumeHint)
                FizzActionButton(title: FizzL10n.text("复制接力卡", "Copy handoff card"), height: .compact, keyboardNavigation: true, action: copyHandoff)
                .focused($control, equals: .copy)
            }
        }
        .padding(FizzSpacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            FizzTheme.elevatedFill.opacity(colorScheme == .dark ? 0.90 : 0.86),
            in: .rect(cornerRadius: FizzRadius.card, style: .continuous)
        )
        .glassEffect(
            .regular.tint(FizzTheme.elevatedFill.opacity(colorScheme == .dark ? 0.18 : 0.14)),
            in: .rect(cornerRadius: FizzRadius.card, style: .continuous)
        )
        .contentShape(Rectangle())
        .onHover { peek.cardHover(item.source, inside: $0) }
        .onChange(of: control) { peek.cardFocus(item.source, focused: control != nil) }
        .task(id: item.keyboard) { if item.keyboard { control = model.resumeSession == nil ? .copy : .resume } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("预览", "Preview"))
    }

    private func close() { peek.dismiss(returnFocus: true) }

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

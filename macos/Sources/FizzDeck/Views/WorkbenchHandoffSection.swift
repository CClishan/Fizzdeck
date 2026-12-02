import SwiftUI

struct WorkbenchHandoffSection: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("fizzdeck.workbench.handoffGuideCollapsed") private var guideCollapsed = false
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @State private var selectedPath: String?

    let width: CGFloat

    private var selectedProject: RepoProject? {
        store.projects.first { $0.path == selectedPath } ?? defaultProject
    }

    private var defaultProject: RepoProject? {
        let withConversation = store.projects.compactMap { project -> (RepoProject, Date)? in
            let date = project.sessions.recentSessions
                .filter { $0.kind == .conversation }
                .map(\.modified)
                .max()
            return date.map { (project, $0) }
        }
        if let latest = withConversation.max(by: { $0.1 < $1.1 })?.0 { return latest }
        return store.projects.max { ($0.recent ?? .distantPast) < ($1.recent ?? .distantPast) }
    }

    var body: some View {
        Panel(
            title: FizzL10n.text("接力卡", "Handoff card"),
            symbol: "doc.on.clipboard",
            symbolInk: FizzTheme.secondaryInk
        ) {
            if let project = selectedProject {
                if guideCollapsed {
                    compactBar(project)
                } else {
                    guide(project)
                }
            } else {
                Text(FizzL10n.text("添加项目后可在这里生成接力卡。", "Add a project to create handoff cards here."))
                    .font(FizzTypography.body)
                    .foregroundStyle(FizzTheme.secondaryInk)
            }
        } accessory: {
            accessory(project: selectedProject)
        }
        .onAppear(perform: syncSelection)
        .onChange(of: store.projects.map(\.path)) { syncSelection() }
    }

    private func accessory(project: RepoProject?) -> some View {
        HStack(spacing: 6) {
            if store.projects.count > 1, let project {
                FizzMenuPicker(
                    title: FizzL10n.text("选择预览项目", "Choose preview project"),
                    value: project.displayName,
                    selection: Binding(
                        get: { project.path },
                        set: { selectedPath = $0 }
                    )
                ) {
                    ForEach(store.projects) { item in
                        Text(item.displayName).tag(item.path)
                    }
                }
            }
            FizzActionButton(
                title: guideCollapsed
                    ? FizzL10n.text("什么是接力卡", "What is this?")
                    : FizzL10n.text("收起说明", "Hide guide"),
                symbol: guideCollapsed ? "questionmark.circle" : "chevron.up",
                height: .compact
            ) {
                withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) {
                    guideCollapsed.toggle()
                }
            }
        }
    }

    private func guide(_ project: RepoProject) -> some View {
        Group {
            if width >= 640 {
                HStack(alignment: .top, spacing: FizzSpacing.grid) {
                    concept
                    preview(project)
                        .frame(width: min(340, width * 0.46))
                }
            } else {
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    concept
                    preview(project)
                }
            }
        }
    }

    private var concept: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(FizzL10n.text(
                "自动把项目进度、最近 AI 对话目标和上下文脱敏打包成一张卡。换个 AI 工具继续做，或发给队友接手时，复制一贴就能无缝接着干。",
                "Automatically packages project progress, the latest AI goal, and redacted context into one card. Copy and paste it into another AI tool or to a teammate to continue without losing the thread."
            ))
            .font(FizzTypography.body)
            .foregroundStyle(FizzTheme.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)

            Grid(horizontalSpacing: FizzSpacing.row, verticalSpacing: FizzSpacing.row) {
                GridRow {
                    conceptTile(
                        symbol: "arrow.left.arrow.right",
                        title: FizzL10n.text("换工具接着做", "Resume in another tool"),
                        detail: FizzL10n.text("复制 Markdown，粘贴到另一个 AI 工具继续。", "Copy the Markdown and paste it into another AI tool.")
                    )
                    conceptTile(
                        symbol: "exclamationmark.triangle",
                        title: FizzL10n.text("丢给 AI 修报错", "Troubleshoot an error"),
                        detail: FizzL10n.text("带上失败证据和上下文，让 AI 直接排查。", "Hand over the failure evidence and context for a direct fix.")
                    )
                }
                GridRow {
                    conceptTile(
                        symbol: "doc.text",
                        title: FizzL10n.text("写交接说明", "Write handoff notes"),
                        detail: FizzL10n.text("把项目背景和启动方式交给队友。", "Pass the project background and run steps to a teammate.")
                    )
                    conceptTile(
                        symbol: "lock",
                        title: FizzL10n.text("自动脱敏", "Auto-redacted"),
                        detail: FizzL10n.text("支持复制 Markdown 或图片。", "Automatically redacted. Copy Markdown or an image.")
                    )
                }
            }

            FizzActionButton(
                title: FizzL10n.text("知道了，收起说明", "Got it, hide the guide"),
                symbol: "chevron.up",
                height: .compact
            ) {
                withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) {
                    guideCollapsed = true
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func conceptTile(symbol: String, title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                FizzIcon(.sm, symbol: symbol, ink: FizzTheme.secondaryInk)
                    .frame(width: 14)
                    .accessibilityHidden(true)
                Text(title).font(FizzTypography.caption(.medium))
            }
            Text(detail)
                .font(FizzTypography.micro)
                .foregroundStyle(FizzTheme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .background(
            FizzTheme.recessedFill,
            in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous)
                .strokeBorder(FizzTheme.hairline, lineWidth: FizzTheme.hairlineWidth)
                .allowsHitTesting(false)
        }
    }

    private func preview(_ project: RepoProject) -> some View {
        let snapshot = HandoffCardBuilder.snapshot(project: project, copyMode: copyMode)
        return VStack(alignment: .leading, spacing: 10) {
            HandoffVisualCard(snapshot: snapshot, project: project, style: .compact, showsSurface: true)
            HStack(spacing: 6) {
                FizzActionButton(
                    title: FizzL10n.text("复制接力卡", "Copy handoff card"),
                    symbol: "doc.on.clipboard",
                    height: .compact,
                    prominence: .primary
                ) {
                    copy(snapshot, project: project)
                }
                FizzActionButton(
                    title: FizzL10n.text("展开完整接力卡", "Open full card"),
                    symbol: "sidebar.right",
                    height: .compact
                ) {
                    store.openProjectHandoff(project)
                }
            }
        }
    }

    private func compactBar(_ project: RepoProject) -> some View {
        let snapshot = HandoffCardBuilder.snapshot(project: project, copyMode: copyMode)
        let meta = HandoffCompactCopy.identityLine(branch: snapshot.branch, dirtyCount: snapshot.dirtyCount)
        let goal = snapshot.goal.map(HandoffFullCardLayout.cleanDisplayText) ?? FizzL10n.text("未记录当前目标", "No current goal recorded")
        return HStack(spacing: 8) {
            ProjectIdentityIcon(project: project, size: 20, fallback: .monogram)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(verbatim: project.displayName)
                        .font(FizzTypography.cardTitle)
                        .lineLimit(1)
                    if let meta {
                        Text(verbatim: meta)
                            .font(FizzTypography.micro)
                            .foregroundStyle(FizzTheme.secondaryInk)
                            .lineLimit(1)
                    }
                }
                Text(verbatim: goal)
                    .font(FizzTypography.caption)
                    .foregroundStyle(FizzTheme.secondaryInk)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            FizzActionButton(
                title: FizzL10n.text("复制接力卡", "Copy handoff card"),
                symbol: "doc.on.clipboard",
                height: .compact,
                prominence: .primary
            ) {
                copy(snapshot, project: project)
            }
            FizzActionButton(
                title: FizzL10n.text("展开", "Open"),
                symbol: "sidebar.right",
                height: .compact
            ) {
                store.openProjectHandoff(project)
            }
        }
    }

    private func copy(_ snapshot: HandoffCardSnapshot, project: RepoProject) {
        let text = SecretRedactor.redact(snapshot.markdown).text
        SystemActions.copy(text, feedback: nil)
        ToastCenter.shared.show(
            FizzL10n.text("接力卡已复制", "Handoff card copied"),
            symbol: "doc.on.clipboard.fill",
            tint: FizzTheme.statusSuccess,
            subtitle: FizzL10n.text(
                "\(project.displayName) · \(text.count) 字",
                "\(project.displayName) · \(SessionSummaryText.englishCount(text.count, "character"))"
            )
        )
    }

    private func syncSelection() {
        if selectedPath == nil || !store.projects.contains(where: { $0.path == selectedPath }) {
            selectedPath = defaultProject?.path
        }
    }
}

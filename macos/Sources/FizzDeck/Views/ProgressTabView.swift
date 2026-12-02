import SwiftUI

struct ProgressTabView: View {
    private enum ViewMode: String, CaseIterable, Identifiable {
        case timeline
        case allSessions

        var id: String { rawValue }

        var title: String {
            switch self {
            case .timeline: FizzL10n.text("进度", "Progress")
            case .allSessions: FizzL10n.text("全部会话", "All sessions")
            }
        }
    }

    private struct ProjectShare: Identifiable {
        let id: String
        let data: WeeklyRecapShareData
    }

    @Environment(RepositoryStore.self) private var store
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @AppStorage(SummaryPreferences.enabledKey) private var aiSummaryEnabled = false

    let project: RepoProject
    @Binding var inspector: ProjectInspectorSelection?

    @State private var summaryEngine = SummaryEngine.shared
    @State private var viewMode: ViewMode = .timeline
    @State private var markAvailability = SessionMarkAvailabilityCheck.Results()
    @State private var requestedSharePath: String?
    @State private var projectShare: ProjectShare?
    @State private var isCreatingMark = false
    @State private var isRefreshingAISummary = false
    @State private var contentWidth: CGFloat = 0
    @State private var activityPanelHeight: CGFloat = 468

    private var conversations: [SessionRecord] {
        project.sessions.recentSessions
            .filter { $0.kind == .conversation }
            .sorted { $0.modified > $1.modified }
    }

    var body: some View {
        let check = SessionMarkAvailabilityCheck(marks: store.marks(for: project.path), scannedAt: store.scannedAt)
        return VStack(spacing: 0) {
            modeBar
            if viewMode == .allSessions {
                SessionsTabView(project: project)
            } else {
                timelineScrollView
            }
        }
        .onChange(of: project.path) {
            markAvailability = .init()
            requestedSharePath = nil
            projectShare = nil
        }
        .task(id: requestedSharePath) {
            guard let path = requestedSharePath, path == project.path else { return }
            let data = await Task.detached(priority: .userInitiated) { [project] in
                WeeklyRecapShareData(project: project)
            }.value
            guard !Task.isCancelled, requestedSharePath == path else { return }
            projectShare = ProjectShare(id: path, data: data)
            requestedSharePath = nil
        }
        .task(id: project.path) {
            await loadSummaries()
        }
        .task(id: check) {
            let verified = await check.run(reusing: markAvailability)
            if !Task.isCancelled { markAvailability = verified }
        }
        .onChange(of: store.requestedMarkIDForDiff, initial: true) {
            applyRequestedMarkDiff()
        }
        .onChange(of: store.requestedSessionID) { _, requested in
            if requested != nil { viewMode = .timeline }
        }
        .sheet(item: $projectShare) { share in
            WeeklyRecapShareSheet(data: share.data, title: FizzL10n.text("项目战报", "Project recap"))
        }
    }

    private var modeBar: some View {
        HStack(spacing: FizzSpacing.grid) {
            if viewMode == .allSessions {
                Text(FizzL10n.text("共 \(project.sessions.sessionCount) 条会话记录（含工作区摘要）", "\(project.sessions.sessionCount) session \(project.sessions.sessionCount == 1 ? "record" : "records"), including workspace summaries"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            FizzActionButton(title: FizzL10n.text("分享项目", "Share project"), symbol: "photo.on.rectangle", keyboardNavigation: true) {
                requestedSharePath = project.path
            }
            .disabled(requestedSharePath != nil)
            FizzSegmentedCapsule(items: ViewMode.allCases, selection: $viewMode, height: .compact, keyboardNavigation: true) { mode, _ in
                Text(mode.title).font(FizzTypography.caption)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(FizzL10n.text("视图模式", "View mode"))
        }
        .padding(.horizontal, FizzSpacing.page)
        .padding(.top, FizzSpacing.row)
    }

    private var timelineScrollView: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                whereWeLeftOffCard
                progressPanels
            }
            .projectBentoInsets()
        }
        .scrollIndicators(.hidden)
        .fizzTracksScrollPastTop()
    }

    private var progressPanels: some View {
        Group {
            if contentWidth >= 780 {
                let spacing = FizzSpacing.grid
                let available = max(0, contentWidth - spacing)
                HStack(alignment: .top, spacing: spacing) {
                    ProjectSessionsPanel(
                        project: project,
                        inspector: $inspector,
                        markAvailability: markAvailability
                    )
                    .frame(width: available * 0.62, height: activityPanelHeight)
                    ProjectHexActivityPanel(project: project)
                        .frame(width: available * 0.38)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                            if height > 0 { activityPanelHeight = max(440, height) }
                        }
                }
            } else {
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    ProjectSessionsPanel(
                        project: project,
                        inspector: $inspector,
                        markAvailability: markAvailability
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 420)
                    ProjectHexActivityPanel(project: project)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { geometry in
            geometry.size.width
        } action: { width in
            contentWidth = width
        }
    }

    private var whereWeLeftOffCard: some View {
        let cached = aiSummaryEnabled ? summaryEngine.cachedOrRuleBasedProjectSummary(for: project, copyMode: copyMode) : nil
        let projectSummary = cached?.isAIGenerated == true ? cached : nil
        let latest = conversations.first

        return Panel(title: FizzL10n.text("做到哪了", "Where you left off"), symbol: "sparkles.rectangle.stack", fillHeight: true) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                if let projectSummary {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(FizzL10n.text("AI 总结", "AI summary"))
                            .fizzStatus(FizzTheme.violetInk)
                            .font(FizzTypography.caption).foregroundStyle(.secondary)
                        Text(projectSummary.headline)
                            .font(FizzTypography.cardTitle)
                            .foregroundStyle(.primary)
                        if let suggestion = projectSummary.suggestion, !suggestion.isEmpty {
                            Text(FizzL10n.text("建议下一步：\(suggestion)", "Suggested next step: \(suggestion)"))
                                .font(FizzTypography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        FizzTheme.mutedFill,
                        in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                    )
                } else if let latest {
                    latestConversation(latest)
                } else if project.sessionLoadState != .ready && store.localSessionsLinked {
                    ProgressView(FizzL10n.text("正在读取对话…", "Reading conversations…"))
                        .controlSize(.small)
                } else {
                    VStack(alignment: .leading, spacing: FizzSpacing.row) {
                        Text(FizzL10n.text("还没有和 AI 在这里聊过", "No AI conversations here yet"))
                            .font(FizzTypography.sectionTitle)
                        Text(FizzL10n.text("打开终端或编辑器开始一次对话后，这里会自动记下每次想做什么、改了哪些文件。", "Start a conversation in your terminal or editor. Its goal and the files changed will appear here."))
                            .font(FizzTypography.body)
                            .foregroundStyle(.secondary)
                    }
                }

                if projectSummary == nil && (project.changes.total > 0 || project.ahead > 0 || project.behind > 0) {
                    Text(FizzCopy.projectStatusSummary(
                        dirtyCount: project.changes.total,
                        ahead: project.ahead,
                        behind: project.behind,
                        mode: copyMode
                    ))
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
            }
        } accessory: {
            HStack(spacing: FizzSpacing.row) {
                if projectSummary != nil {
                    FizzIconButton(title: FizzL10n.text("重新生成 AI 状态总结", "Regenerate AI status summary"), symbol: "arrow.clockwise", height: .compact) {
                        Task {
                            isRefreshingAISummary = true
                            defer { isRefreshingAISummary = false }
                            _ = await summaryEngine.forceRefreshProjectStatus(project, copyMode: copyMode)
                        }
                    }
                    .disabled(isRefreshingAISummary)
                    .accessibilityValue(isRefreshingAISummary ? FizzL10n.text("重新生成中", "Regenerating") : "")
                }

                if latest != nil, project.dirtyCount > 0 {
                    FizzActionButton(
                        title: isCreatingMark ? FizzL10n.text("记录中…", "Recording…") : FizzL10n.text("标记当前状态", "Mark this point"),
                        symbol: "bookmark",
                        height: .compact
                    ) {
                        Task { await createManualMark() }
                    }
                    .disabled(isCreatingMark)
                }
            }
        }
    }

    private func latestConversation(_ session: SessionRecord) -> some View {
        let tool = HomeDashboardModel.toolTitle(session.tool)
        let lastMessage = session.lastUser?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = lastMessage.flatMap { $0.isEmpty ? nil : $0 } ?? session.primaryIntent
            ?? FizzL10n.text("\(tool) 会话", "\(tool) session")
        let activity = Format.relative(session.modified)
        let selected = inspector?.isSameSelection(as: .session(session)) == true
        let select = { inspector = .session(session) }

        return Button(action: select) {
            HStack(alignment: .top, spacing: FizzSpacing.row) {
                ConversationSessionIcon(record: session)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: title)
                        .font(FizzTypography.cardTitle)
                        .lineLimit(2)
                    Text(tool).font(FizzTypography.caption).foregroundStyle(FizzTheme.secondaryInk)
                }
                Spacer(minLength: 0)
                Text(activity).font(FizzTypography.micro).foregroundStyle(.secondary).fixedSize()
            }
            .padding(FizzSpacing.row)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? FizzTheme.selectedFill : FizzTheme.mutedFill,
                        in: RoundedRectangle(cornerRadius: FizzRadius.control))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: select)
        .fizzQuietFocus()
        .accessibilityLabel(title)
        .accessibilityValue([tool, session.model, activity].compactMap { $0 }.joined(separator: " · "))
        .accessibilityHint(FizzCopy.openInspectorHint)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .fizzInspectorOrigin(ProjectInspectorSelection.session(session).id)
    }

    private func loadSummaries() async {
        guard aiSummaryEnabled else { return }
        _ = await summaryEngine.summarizeProjectStatusIfNeeded(project, copyMode: copyMode)
    }

    private func createManualMark() async {
        isCreatingMark = true
        defer { isCreatingMark = false }
        let mark = await store.createMark(
            for: project,
            session: conversations.first,
            label: SessionMark.manualCheckpointLabel,
            allowGitSnapshot: true
        )
        ToastCenter.shared.show(
            mark.kind == .gitSnapshot ? FizzL10n.text("已记下当前状态", "Recorded the current state") : FizzL10n.text("已添加纯记录标记", "Added a record-only checkpoint"),
            symbol: "bookmark.circle.fill",
            tint: Color.secondary,
            subtitle: mark.kind == .gitSnapshot ? FizzL10n.text("之后随时可在时间线对比或还原", "Compare or restore it later from the timeline.") : nil
        )
    }

    private func applyRequestedMarkDiff() {
        guard let requestedID = store.requestedMarkIDForDiff, !requestedID.isEmpty else { return }
        guard let mark = store.marks(for: project.path).first(where: { $0.id == requestedID }) else { return }
        viewMode = .timeline
        inspector = .mark(mark)
        store.requestedMarkIDForDiff = nil
    }

}

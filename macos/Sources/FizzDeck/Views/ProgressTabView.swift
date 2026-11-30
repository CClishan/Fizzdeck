import SwiftUI

struct ProgressTabView: View {
    private enum ViewMode: String, CaseIterable, Identifiable {
        case timeline
        case allSessions

        var id: String { rawValue }

        var title: String {
            switch self {
            case .timeline: FizzL10n.text("进度时间线", "Timeline")
            case .allSessions: FizzL10n.text("全部会话", "All sessions")
            }
        }
    }

    private struct DayGroup: Identifiable {
        let id: String
        let title: String
        let sessions: [SessionRecord]
    }

    private struct ProjectShare: Identifiable {
        let id: String
        let data: WeeklyRecapShareData
    }

    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openSettings) private var openSettings
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @AppStorage(SummaryPreferences.enabledKey) private var aiSummaryEnabled = false

    let project: RepoProject
    @Binding var inspector: ProjectInspectorSelection?

    @State private var summaryEngine = SummaryEngine.shared
    @State private var viewMode: ViewMode = .timeline
    @State private var highlightedSessionID: String?
    @State private var markAvailability = SessionMarkAvailabilityCheck.Results()
    @State private var requestedSharePath: String?
    @State private var projectShare: ProjectShare?
    @State private var isCreatingMark = false
    @State private var isRefreshingAISummary = false

    private var conversations: [SessionRecord] {
        project.sessions.recentSessions
            .filter { $0.kind == .conversation }
            .sorted { $0.modified > $1.modified }
    }

    private var dayGroups: [DayGroup] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
        let formatter = DateFormatter()
        formatter.locale = FizzL10n.locale
        formatter.dateFormat = FizzL10n.text("M 月 d 日 EEEE", "EEEE, MMM d")

        var grouped: [(key: String, title: String, sessions: [SessionRecord])] = []
        var indexByKey: [String: Int] = [:]

        for session in conversations {
            let day = calendar.startOfDay(for: session.modified)
            let key = String(Int(day.timeIntervalSince1970))
            if let index = indexByKey[key] {
                grouped[index].sessions.append(session)
            } else {
                let title: String
                if calendar.isDate(day, inSameDayAs: today) {
                    title = FizzL10n.text("今天", "Today")
                } else if let yesterday, calendar.isDate(day, inSameDayAs: yesterday) {
                    title = FizzL10n.text("昨天", "Yesterday")
                } else {
                    title = formatter.string(from: day)
                }
                indexByKey[key] = grouped.count
                grouped.append((key: key, title: title, sessions: [session]))
            }
        }
        return grouped.map { DayGroup(id: $0.key, title: $0.title, sessions: $0.sessions) }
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
            highlightedSessionID = nil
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
            FizzActionButton(title: FizzL10n.text("分享项目战报", "Share recap"), symbol: "photo.on.rectangle", keyboardNavigation: true) {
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
        ScrollViewReader { scrollProxy in
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    ProjectBentoGrid {
                        whereWeLeftOffCard
                        ProjectActivityPanel(project: project).id(project.path)
                    }
                    TimelineView(.everyMinute) { clock in
                        timelineSection(now: clock.date)
                    }
                }
                .projectBentoInsets()
            }
            .fizzTracksScrollPastTop()
            .onAppear {
                applyRequestedSession(proxy: scrollProxy)
            }
            .onChange(of: store.requestedSessionID) {
                applyRequestedSession(proxy: scrollProxy)
            }
        }
    }

    private var whereWeLeftOffCard: some View {
        let cached = aiSummaryEnabled ? summaryEngine.cachedOrRuleBasedProjectSummary(for: project, copyMode: copyMode) : nil
        let projectSummary = cached?.isAIGenerated == true ? cached : nil
        let recent = conversations.prefix(3)
        let latest = recent.first
        let previous = projectSummary == nil ? recent.dropFirst() : recent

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
                    recentConversation(latest, featured: true)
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

                FizzSectionDivider()
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    ForEach(previous, id: \.stableID) { session in
                        recentConversation(session)
                    }

                    if let latest, latest.endedWithError, let err = latest.lastError, !err.isEmpty {
                        HStack(spacing: 6) {
                            FizzIcon(.sm, symbol: "exclamationmark.triangle.fill")
                            Text(FizzL10n.text("最近报错：\(err)", "Latest error: \(err)"))
                                .font(FizzTypography.mono)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(FizzTheme.mutedFill, in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous))
                    }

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
                } else if !aiSummaryEnabled {
                    FizzIconButton(title: FizzL10n.text("开启 AI 总结", "Enable AI summaries"), symbol: "sparkles", height: .compact) {
                        openSettings()
                    }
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

    private func recentConversation(_ session: SessionRecord, featured: Bool = false) -> some View {
        let tool = HomeDashboardModel.toolTitle(session.tool)
        let lastMessage = featured ? session.lastUser?.trimmingCharacters(in: .whitespacesAndNewlines) : nil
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
                        .font(featured ? FizzTypography.cardTitle : FizzTypography.body(.medium))
                        .lineLimit(featured ? 2 : 1)
                    if featured {
                        Text(tool).font(FizzTypography.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                Text(activity).font(FizzTypography.micro).foregroundStyle(.secondary).fixedSize()
            }
            .padding(featured ? FizzSpacing.row : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? FizzTheme.selectedFill : featured ? FizzTheme.mutedFill : .clear,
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
    }

    @ViewBuilder
    private func timelineSection(now: Date) -> some View {
        let projectMarks = store.marks(for: project.path)
        let marksBySession = associatedMarksBySession(in: projectMarks)
        let attachedIDs = Set(marksBySession.values.map(\.id))
        let groups = dayGroups
        if !groups.isEmpty || !projectMarks.isEmpty {
            Panel(title: ViewMode.timeline.title, symbol: "clock.arrow.circlepath") {
                LazyVStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    ForEach(projectMarks.filter { !attachedIDs.contains($0.id) }) { mark in
                        markNodeRow(mark, now: now, standalone: true)
                    }
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(group.title)
                                .font(FizzTypography.caption(.semibold)).foregroundStyle(.secondary)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.leading, FizzSpacing.row)
                            ForEach(group.sessions, id: \.stableID) { session in
                                if let mark = marksBySession[session.stableID] {
                                    markNodeRow(mark, now: now)
                                }
                                sessionTimelineRow(session).id(session.id)
                                if session.stableID != group.sessions.last?.stableID {
                                    FizzSectionDivider()
                                        .padding(.horizontal, FizzSpacing.row)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func markNodeRow(_ mark: SessionMark, now: Date, standalone: Bool = false) -> some View {
        let isSnapshot = mark.kind == .gitSnapshot
        let available = markAvailability.byID[mark.id] == true
        let expiry = SessionMarkExpiryPolicy.state(
            for: mark,
            now: now,
            available: available
        )
        let expiringDays: Int? = if case .expiring(let days) = expiry {
            days
        } else {
            nil
        }
        let formatter = DateFormatter()
        formatter.locale = FizzL10n.locale
        formatter.dateFormat = standalone ? FizzL10n.text("M 月 d 日 HH:mm", "MMM d, HH:mm") : "HH:mm"
        let timeText = formatter.string(from: mark.createdAt)
        let selected = inspector?.isSameSelection(as: .mark(mark)) == true

        return Button {
            inspector = .mark(mark)
        } label: {
            HStack(spacing: 8) {
                FizzIcon(.xs, symbol: isSnapshot ? "diamond.fill" : "diamond")
                    .opacity(available ? 1 : 0.65)

                Text("\(mark.projectCheckpointTitle) · \(timeText)")
                    .font(FizzTypography.caption(.medium))
                    .foregroundStyle(available ? .primary : .secondary)
                    .lineLimit(1)

                if !isSnapshot {
                    Text(FizzL10n.text("仅记录，无法还原", "Record only; cannot restore"))
                        .font(FizzTypography.micro)
                        .foregroundStyle(.tertiary)
                } else if markAvailability.byID[mark.id] == false {
                    Text(FizzL10n.text("快照不可用", "Snapshot unavailable"))
                        .font(FizzTypography.micro)
                        .foregroundStyle(.tertiary)
                }

                if let expiringDays {
                    TagChip(
                        text: FizzL10n.text("约 \(expiringDays) 天后过期", "Expires in ~\(expiringDays) \(expiringDays == 1 ? "day" : "days")"),
                        tint: FizzTheme.statusWarning,
                        compact: true
                    )
                    .fixedSize()
                }

                Spacer(minLength: 8)

                FizzIcon(.xs, symbol: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            selected ? FizzTheme.selectedFill : Color.clear,
            in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
        )
        .fizzQuietFocus()
        .accessibilityLabel(FizzL10n.text("查看标记：\(mark.projectCheckpointTitle)", "Inspect checkpoint: \(mark.projectCheckpointTitle)"))
        .accessibilityHint(FizzCopy.openInspectorHint)
    }

    private func sessionTimelineRow(_ session: SessionRecord) -> some View {
        let tool = HomeDashboardModel.toolTitle(session.tool)
        let title = session.primaryIntent ?? FizzL10n.text("\(tool) 会话", "\(tool) session")
        let summary = summaryEngine.cachedOrRuleBasedSessionSummary(for: session, projectName: project.displayName, copyMode: copyMode)
        let live = store.activeAISessionIDs.contains(session.stableID)
        let highlighted = highlightedSessionID == session.id
        let selected = inspector?.isSameSelection(as: .session(session)) == true
        let status = live ? FizzL10n.text("进行中", "In progress") : session.endedWithError ? FizzL10n.text("报错结束", "Ended with an error") : nil
        let duration = session.durationMinutes.flatMap { $0 > 0 ? FizzL10n.text("\($0) 分钟", "\($0) min") : nil }
        let cost = Format.cost(session.costUSD, estimated: session.costIsEstimate ?? false)
        let fileCount = session.touchedFiles.isEmpty ? nil : FizzL10n.text("\(session.touchedFiles.count) 个文件", SessionSummaryText.englishCount(session.touchedFiles.count, "file"))
        let metadata = ([tool, duration, cost, fileCount, status] as [String?]).compactMap { $0 }.joined(separator: " · ")

        return Button {
            inspector = .session(session)
        } label: {
            HStack(alignment: .top, spacing: FizzSpacing.row) {
                ConversationSessionIcon(record: session)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        if status != nil {
                            FizzStatusDot(tint: live ? FizzTheme.statusSuccess : FizzTheme.statusWarning)
                        }
                        Text(verbatim: title).font(FizzTypography.body(.medium)).lineLimit(2)
                    }
                    Text(verbatim: metadata).font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(2)
                    if summary.isAIGenerated, summary.headline != title {
                        Text(verbatim: summary.headline).font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    if session.endedWithError, let error = session.lastError, !error.isEmpty {
                        Text(verbatim: error).font(FizzTypography.monoSmall).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(Format.relative(session.modified)).font(FizzTypography.caption).foregroundStyle(.secondary).fixedSize()
                FizzIcon(.xs, symbol: "chevron.right").foregroundStyle(.tertiary).accessibilityHidden(true)
                    .padding(.top, 3)
            }
            .padding(.horizontal, FizzSpacing.row).padding(.vertical, FizzSpacing.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(selected || highlighted ? FizzTheme.selectedFill : .clear, in: RoundedRectangle(cornerRadius: FizzRadius.control))
        .fizzQuietFocus()
        .accessibilityLabel(FizzL10n.text("\(tool) 会话：\(title)", "\(tool) session: \(title)"))
        .accessibilityValue([metadata, session.model, Format.relative(session.modified)].compactMap { $0 }.joined(separator: " · "))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(FizzCopy.openInspectorHint)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: highlighted || selected)
    }

    private func applyRequestedSession(proxy: ScrollViewProxy) {
        guard let target = store.requestedSessionID, !target.isEmpty else { return }
        highlightedSessionID = target
        withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.spring)) {
            proxy.scrollTo(target, anchor: .center)
        }
        Task { @MainActor in
            await Task.yield()
            if store.requestedSessionID == target {
                store.requestedSessionID = nil
            }
            try? await Task.sleep(for: .seconds(3))
            if highlightedSessionID == target {
                highlightedSessionID = nil
            }
        }
    }

    private func loadSummaries() async {
        guard aiSummaryEnabled else { return }
        _ = await summaryEngine.summarizeProjectStatusIfNeeded(project, copyMode: copyMode)
        for session in conversations.prefix(3) {
            _ = await summaryEngine.summarizeSessionIfNeeded(
                session,
                projectName: project.displayName,
                copyMode: copyMode
            )
        }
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

    private func associatedMarksBySession(in projectMarks: [SessionMark]) -> [String: SessionMark] {
        var usedMarkIDs: Set<String> = []
        var result: [String: SessionMark] = [:]

        for session in conversations {
            if let exact = projectMarks.first(where: { $0.sessionStableID == session.stableID }) {
                result[session.stableID] = exact
                usedMarkIDs.insert(exact.id)
            }
        }

        for session in conversations where result[session.stableID] == nil {
            let anchor = session.startedAt ?? session.modified
            if let candidate = projectMarks.first(where: { mark in
                guard !mark.isProtectionBaseline, !usedMarkIDs.contains(mark.id) else { return false }
                let delta = anchor.timeIntervalSince(mark.createdAt)
                return delta >= -120 && delta <= 900
            }) {
                result[session.stableID] = candidate
                usedMarkIDs.insert(candidate.id)
            }
        }
        return result
    }
}

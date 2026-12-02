import SwiftUI

struct RecapWorkspaceView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Refresh: Equatable {
        let range: WeeklyRecapRange
        let scannedAt: Date?
        let sessionRevision: UInt
        let archiveRevision: UInt
        let magpieRevision: UInt
        let linked: Bool
    }

    private struct Snapshot: Sendable {
        let recap: WeeklyRecap
        let byTool: [CostSegment]
        let byProject: [CostSegment]
        let detailProjects: [WeeklyRecapSessionProject]
    }

    private struct MagpieJob {
        let id = UUID()
        let targets: [MagpiePricing.Target]
    }

    @Environment(\.openSettings) private var openSettings
    @AppStorage(SummaryPreferences.enabledKey) private var aiEnabled = false
    @AppStorage(SummaryPreferences.consentAcceptedKey) private var summaryConsent = false
    @AppStorage(SummaryPreferences.providerKindKey) private var providerKind: SummaryProviderKind = .agentCLI
    @State private var range: WeeklyRecapRange = .week
    @State private var snapshot: Snapshot?
    @State private var chartMetric: WeeklyRecapMetric = .agentTime
    @State private var byWeekday = false
    @State private var hiddenProjects = Set<String>()
    @State private var highlightedProject: String?
    @State private var detailProjectID: String?
    @State private var share: WeeklyRecapShareData?
    @State private var showConsent = false
    @State private var consentFor: SummaryProviderKind?
    @State private var polished: String?
    @State private var polishing = false
    @State private var magpieRevision: UInt = 0
    @State private var magpieJob: MagpieJob?
    @State private var magpieFeedback: String?

    private var snapshotIsCurrent: Bool { snapshot?.recap.range == range }
    private var displayedSnapshot: Snapshot? { snapshot }
    private var displayedRecap: WeeklyRecap? { snapshot?.recap }
    /// Share and polish stay disabled until the visible numbers belong to the selected period.
    private var currentRecap: WeeklyRecap? { snapshotIsCurrent ? snapshot?.recap : nil }

    var body: some View {
        FizzRightDrawerHost(
            item: detailProjectID,
            width: ProjectInspectorLayoutPolicy.idealColumnWidth,
            onDismissRequest: { detailProjectID = nil },
            main: {
                workspace
            },
            drawer: { id in
                if let project = displayedSnapshot?.detailProjects.first(where: { $0.id == id }) {
                    WeeklyRecapProjectInspector(project: project) { detailProjectID = nil }
                        .id(id)
                } else {
                    Color.clear
                }
            }
        )
        .sheet(item: $share) { WeeklyRecapShareSheet(data: $0) }
        .alert(FizzL10n.text("允许润色这份复盘？", "Send recap totals to AI?"), isPresented: $showConsent) {
            Button(FizzL10n.text("取消", "Cancel"), role: .cancel) {}
            Button(FizzL10n.text("同意并润色", "Allow and Edit")) { consentFor = providerKind }
        } message: {
            Text(FizzL10n.text("只向当前 AI 提供方（\(providerKind.title)）发送项目、会话、文件和提交数量及估算费用。不发送名称、路径、复盘原文或聊天内容。仅本次有效。", "\(providerKind.title) will receive only project, session, file, and commit counts and the estimated cost. Names, paths, the recap itself, and chats stay on this Mac. This permission applies once."))
        }
        .onChange(of: aiEnabled && summaryConsent) { if !aiEnabled || !summaryConsent { resetPolish() } }
        .onChange(of: providerKind) { resetPolish() }
        .onChange(of: FizzL10n.isEnglish) { resetPolish() }
        .task(id: Refresh(range: range, scannedAt: store.scannedAt, sessionRevision: store.sessionIndexRevision,
                          archiveRevision: store.archiveStatisticsRevision, magpieRevision: magpieRevision,
                          linked: store.localSessionsLinked)) {
            guard store.localSessionsLinked else {
                snapshot = nil
                detailProjectID = nil
                return
            }
            let selected = range
            let task = Task.detached(priority: .userInitiated) { [projects = store.projects, archives = store.archivedCodexStatistics] in
                let recap = WeeklyRecapService.build(projects: projects, archivedCodex: archives,
                                                    magpie: MagpiePricing.load(), range: selected)
                let usage = SelfUsageLedger.totals(since: selected == .all ? .distantPast : recap.windowStart,
                                                   through: recap.generatedAt)
                return Snapshot(
                    recap: recap,
                    byTool: DashboardMetrics.costBreakdown(ranks: recap.analysis.tools, mode: .byTool, selfUsage: usage),
                    byProject: DashboardMetrics.costBreakdown(ranks: recap.analysis.projectRanks, mode: .byProject),
                    detailProjects: WeeklyRecapSessionProject.group(recap.analysis.sessions)
                )
            }
            let result = await task.value
            if !Task.isCancelled, range == selected {
                if snapshot != nil { resetPolish() }
                let ids = Set(result.recap.analysis.projects.map(\.id))
                hiddenProjects.formIntersection(ids)
                if let highlightedProject, !ids.contains(highlightedProject) { self.highlightedProject = nil }
                if let detailProjectID, !result.detailProjects.contains(where: { $0.id == detailProjectID }) {
                    self.detailProjectID = nil
                }
                if snapshot == nil, result.recap.analysis.totals.value(chartMetric) == nil { chartMetric = .sessions }
                withAnimation(WeeklyRecapTransition.contentFade(reduceMotion: reduceMotion)) {
                    snapshot = result
                }
            }
        }
        .task(id: magpieJob?.id) {
            guard let job = magpieJob else { return }
            defer { if magpieJob?.id == job.id { magpieJob = nil } }
            do {
                let result = try await MagpiePricing.refresh(job.targets)
                guard !Task.isCancelled else { return }
                magpieRevision &+= 1
                magpieFeedback = FizzL10n.text("本次对账：\(result.api) 次估算，\(result.subscription) 次订阅，\(result.unmatched) 次未匹配。",
                                               "Checked: \(result.api) API, \(result.subscription) subscription, \(result.unmatched) unmatched.")
            } catch {
                guard !Task.isCancelled else { return }
                magpieFeedback = FizzL10n.text("未能完成 Magpie 对账，保留上次结果。", "Couldn’t complete the Magpie check. Previous results are unchanged.")
            }
        }
        .task(id: consentFor) {
            guard let consentFor, let recap = currentRecap else { return }
            polishing = true
            let result = await WeeklyRecapService.polish(WeeklyRecapFigures(recap), consentFor: consentFor)
            guard !Task.isCancelled, self.consentFor == consentFor, range == recap.range else { return }
            SummaryEngine.shared.refreshUsageTotals()
            polished = result
            polishing = false
            if result == nil { self.consentFor = nil }
        }
    }

    private var workspace: some View {
        GeometryReader { viewport in
            let width = max(0, viewport.size.width - 2 * FizzSpacing.page)
            let wide = width >= 880
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                        FizzPageHeader(title: FizzCopy.statisticsNavTitle, subtitle: periodSubtitle) {
                            if store.localSessionsLinked {
                                if wide { periodPicker }
                                shareActions
                            }
                        }
                        if !wide && store.localSessionsLinked { periodPicker }
                        if !store.localSessionsLinked {
                            ContentUnavailableView {
                                Label(FizzL10n.text("尚未关联本机对话", "Local conversations aren’t linked"), fizzSymbol: "bubble.left.and.bubble.right", size: .lg)
                            } description: {
                                Text(FizzL10n.text("关联后，可按项目查看对话、用量和费用。", "Link local tool records to see conversations, usage, and costs by project."))
                            } actions: {
                                FizzActionButton(title: FizzL10n.text("关联本机对话", "Link local conversations"), prominence: .primary, action: store.linkLocalSessions)
                            }
                            .frame(maxWidth: .infinity, minHeight: 280)
                        } else if let snapshot = displayedSnapshot,
                                  snapshot.recap.range == range && snapshot.recap.sessionCount == 0 && store.isLoadingLocalSessions {
                            ProgressView(FizzL10n.text("正在汇总本机记录…", "Gathering local activity…"))
                                .frame(maxWidth: .infinity, minHeight: 280)
                        } else if let snapshot = displayedSnapshot {
                            dashboard(snapshot, width: width)
                        } else {
                            ProgressView(FizzL10n.text("正在汇总本机记录…", "Gathering local activity…"))
                                .frame(maxWidth: .infinity, minHeight: 280)
                        }
                    }
                    .frame(width: width, alignment: .leading)
                    .padding(FizzSpacing.page)
                }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(.top, for: .sizeChanges)
                .onChange(of: width) { oldWidth, newWidth in
                    // Opening the pane can wrap cards and move the project row below the viewport.
                    if newWidth < oldWidth, let detailProjectID { scroll.scrollTo(detailProjectID) }
                }
            }
        }
    }

    private var periodPicker: some View {
        FizzSegmentedCapsule(items: WeeklyRecapRange.allCases, selection: Binding(
            get: { range }, set: { selected in
                guard range != selected else { return }
                resetPolish()
                highlightedProject = nil
                range = selected
            }
        ), keyboardNavigation: true) { item, _ in
            Text(item.shortTitle)
                .font(FizzTypography.caption)
                .accessibilityLabel(item.periodTitle)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("统计周期", "Statistics period"))
    }

    private var periodSubtitle: String {
        guard let recap = displayedRecap else { return range.periodTitle }
        let span = dateSpan(recap.windowStart, recap.generatedAt)
        guard let previous = recap.analysis.previousStart,
              let end = Calendar.current.date(byAdding: .day, value: -1, to: recap.windowStart) else {
            return FizzL10n.text("\(span) · 全部已索引历史", "\(span) · All indexed history")
        }
        return FizzL10n.text("\(span) · 较上期 \(dateSpan(previous, end))", "\(span) · Compared with \(dateSpan(previous, end))")
    }

    private func dateSpan(_ first: Date, _ last: Date) -> String {
        let style = Date.FormatStyle().month(.abbreviated).day().locale(FizzL10n.locale)
        let firstStyle = Calendar.current.isDate(first, equalTo: last, toGranularity: .year) ? style : style.year()
        let lastStyle = Calendar.current.isDate(last, equalTo: Date(), toGranularity: .year) ? style : style.year()
        return "\(first.formatted(firstStyle))–\(last.formatted(lastStyle))"
    }

    @ViewBuilder private func dashboard(_ snapshot: Snapshot, width: CGFloat) -> some View {
        let recap = snapshot.recap
        let analysis = recap.analysis
        RecapMetricBand(analysis: analysis, range: range, wide: width >= 880,
                        magpieBusy: magpieJob != nil, magpieFeedback: magpieFeedback,
                        refreshMagpie: recap.magpieTargets.isEmpty ? nil : {
                            guard magpieJob == nil else { return }
                            magpieFeedback = nil
                            magpieJob = MagpieJob(targets: recap.magpieTargets)
                        })

        if recap.sessionCount == 0 {
            Panel(title: FizzL10n.text("这个周期没有对话", "No sessions in this period"), symbol: "bubble.left.and.bubble.right") {
                Text(FizzL10n.text("切换到更长的周期，可以查看此前已索引的本机对话。", "Choose a longer period to see earlier sessions indexed on this Mac."))
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
            }
        } else {
            let columnWidth = OverviewLayoutPolicy.activityPairColumnWidth(contentWidth: width)
            let rhythm = columnWidth != nil ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
                                            : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))
            rhythm {
                WeeklyRecapRhythmPanel(analysis: analysis).frame(width: columnWidth ?? width)
                WeeklyRecapDistributionPanel(analysis: analysis, byWeekday: $byWeekday).frame(width: columnWidth ?? width)
            }
            WeeklyRecapTrendPanel(analysis: analysis, compact: width < 540, metric: $chartMetric,
                                  hiddenProjects: $hiddenProjects, highlightedProject: $highlightedProject)
        }
        WeeklyRecapAgentCostCards(recap: recap, byTool: snapshot.byTool, byProject: snapshot.byProject, width: width)
        if recap.sessionCount > 0 {
            let ranks = width >= 820 ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
                                     : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))
            ranks {
                WeeklyRecapRankingPanel(group: .agent, entries: analysis.tools)
                WeeklyRecapRankingPanel(group: .project, entries: analysis.projectRanks)
                WeeklyRecapRankingPanel(group: .model, entries: analysis.modelRanks)
            }
            if !snapshot.detailProjects.isEmpty {
                WeeklyRecapDetails(projects: snapshot.detailProjects, selection: $detailProjectID)
            }
        }
        if recap.hasActivity { polishControls }
    }

    private func resetPolish() {
        showConsent = false
        consentFor = nil
        polished = nil
        polishing = false
    }

    private var polishControls: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            HStack(spacing: FizzSpacing.row) {
                Toggle(FizzL10n.text("AI 润色", "Edit with AI"), isOn: Binding(get: { consentFor != nil }, set: { on in
                    if on { showConsent = true } else { resetPolish() }
                }))
                .fizzSwitchStyle()
                .controlSize(.small)
                .fizzKeyboardAction { if consentFor != nil { resetPolish() } else { showConsent = true } }
                .disabled(!aiEnabled || !summaryConsent || !snapshotIsCurrent)
                if !aiEnabled || !summaryConsent {
                    FizzActionButton(title: FizzL10n.text("设置 AI 总结…", "Set Up AI Summaries…"), height: .compact) { openSettings() }
                        .fizzKeyboardAction { openSettings() }
                }
            }
            if polishing {
                ProgressView(FizzL10n.text("正在润色复盘…", "Editing recap…")).controlSize(.small)
            }
            if let polished {
                Text(verbatim: polished)
                    .font(FizzTypography.body)
                    .textSelection(.enabled)
            }
        }
    }

    private var shareActions: some View {
        HStack(spacing: FizzSpacing.row) {
            FizzActionButton(title: FizzL10n.text("复制 Markdown", "Copy Markdown"), symbol: "doc.on.clipboard", action: copyMarkdown)
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .fizzKeyboardAction(action: copyMarkdown)
            FizzActionButton(title: FizzL10n.text("分享卡", "Share Card"), symbol: "photo.on.rectangle", prominence: .primary, action: openShare)
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .fizzKeyboardAction(action: openShare)
        }
        .disabled(!WeeklyRecapTransition.allowsPolishOrShare(stored: snapshot?.recap.range, requested: range) || snapshot?.recap.hasActivity != true)
    }

    private func openShare() {
        guard WeeklyRecapTransition.allowsPolishOrShare(stored: snapshot?.recap.range, requested: range) else { return }
        share = WeeklyRecapShareData(sharing: currentRecap)
    }

    private func copyMarkdown() {
        guard WeeklyRecapTransition.allowsPolishOrShare(stored: snapshot?.recap.range, requested: range), let recap = currentRecap else { return }
        SystemActions.copy(recap.markdown(polishedSummary: polished), feedback: FizzL10n.text("复盘已复制", "Recap copied"), microViz: .compact(state: .done))
    }

}

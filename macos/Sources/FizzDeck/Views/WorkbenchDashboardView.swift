import SwiftUI

struct WorkbenchDashboardView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain

    @State private var freeDiskBytes: Int64?
    @State private var scrolledPastTop = false
    @State private var now = Date()
    @State private var markAvailability = SessionMarkAvailabilityCheck.Results()
    let onShowRecap: () -> Void

    private var focusPartition: FocusPartition {
        ProjectFocusPolicy.partition(projects: store.projects, now: now)
    }

    private func brokenCount(in focus: FocusPartition) -> Int {
        focus.focused.filter { entry in
            ProjectFocusPolicy.statusDot(
                for: entry.project,
                testRuns: actions.testRuns,
                activeAIProjectPaths: store.activeAIProjectPaths
            ) == .broken
        }.count
    }

    private var continueItems: [ContinueWorkItem] {
        guard store.localSessionsLinked else { return [] }
        return DashboardMetrics.continueWorkItems(
            projects: store.projects,
            limit: copyMode == .plain ? 3 : 4
        )
    }

    private var runningProjects: [RepoProject] {
        store.projects
            .filter { $0.port == .running }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    private var healthAlerts: [HealthAlert] {
        DashboardMetrics.healthAlerts(projects: store.projects, freeDiskBytes: freeDiskBytes)
    }

    private var timelineColumns: [TimelineDayColumn] {
        DashboardMetrics.weeklyTimeline(
            projects: store.projects,
            commitActivity: store.commitActivity,
            copyMode: copyMode
        )
    }

    var body: some View {
        let focus = focusPartition
        let focusedPaths = focus.focusedPaths
        let candidates = SessionMarkExpiryPolicy.attentionCandidates(in: store.marks, focusedPaths: focusedPaths, now: now)
        let check = SessionMarkAvailabilityCheck(marks: candidates.map(\.mark), scannedAt: store.scannedAt)
        let items = ProjectAttentionQueue.items(
            projects: store.projects, testRuns: actions.testRuns, focusedPaths: copyMode == .plain ? focusedPaths : nil,
            copyMode: copyMode, doctorReports: store.doctorReports,
            expiringMarks: markAvailability.confirmed(candidates)
        )
        let attentionCount = items.filter { !store.isAttentionSuppressed(for: $0.project, kind: $0.kind, at: now) }.count
        return Group {
            if store.projects.isEmpty {
                emptyState
            } else {
                GeometryReader { proxy in
                    let outerWidth = max(320, proxy.size.width)
                    let contentWidth = max(260, outerWidth - FizzSpacing.page * 2)
                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                            header(focus: focus, attentionCount: attentionCount)
                            actionPanels(width: contentWidth, items: items)
                            activityPanels(width: contentWidth)
                            WorkbenchStatusCard(
                                runningProjects: runningProjects,
                                cloudProjects: focus.focused.map(\.project).filter { $0.behind > 0 && !store.isAttentionSuppressed(for: $0, kind: .behind) },
                                healthAlerts: healthAlerts
                            )
                        }
                        .frame(width: contentWidth, alignment: .leading)
                        .padding(FizzSpacing.page)
                    }
                    .frame(width: outerWidth, height: proxy.size.height)
                    .fizzTracksScrollPastTop()
                    .overlay(alignment: .top) {
                        FizzScrollTopHairline(
                            visible: scrolledPastTop
                        )
                    }
                }
            }
        }
        .task(id: check) {
            let verified = await check.run(reusing: markAvailability)
            if !Task.isCancelled { markAvailability = verified }
        }
        .task {
            let url = URL(fileURLWithPath: NSHomeDirectory())
            let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            freeDiskBytes = values?.volumeAvailableCapacityForImportantUsage
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                if !Task.isCancelled { now = Date() }
            }
        }
        .onPreferenceChange(FizzScrollPastTopKey.self) { value in
            scrolledPastTop = value
        }
    }

    private func header(focus: FocusPartition, attentionCount: Int) -> some View {
        let heading = Text(FizzCopy.dashboardStatusLine(
            activeCount: focus.focused.count, brokenCount: brokenCount(in: focus),
            attentionCount: attentionCount, mode: copyMode
        ))
        .font(FizzTypography.pageTitle)
        .accessibilityAddTraits(.isHeader)
        .fixedSize(horizontal: false, vertical: true)
        let summary = Self.weeklySummary(
            linked: store.localSessionsLinked, loading: store.isLoadingLocalSessions,
            totals: DashboardMetrics.weeklyConversationTotals(projects: store.projects, now: now)
        )
        let recap = Button(action: onShowRecap) {
            HStack(spacing: 6) {
                Text(summary).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Text(FizzL10n.text("复盘", "Recap")).font(FizzTypography.caption(.medium)).fixedSize()
                    .foregroundStyle(FizzTheme.controlInk)
                FizzIcon(.xs, symbol: "arrow.up.right").accessibilityHidden(true)
            }
            .font(FizzTypography.caption)
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: onShowRecap)
        .accessibilityLabel(FizzL10n.text("复盘", "Recap"))
        .accessibilityValue(summary)

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: FizzSpacing.grid) {
                heading.fixedSize()
                Spacer(minLength: 0)
                recap.fixedSize()
            }
            VStack(alignment: .leading, spacing: 2) {
                heading
                recap
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    static func weeklySummary(linked: Bool, loading: Bool, totals readTotals: @autoclosure () -> WeeklyRecapTotals) -> String {
        guard linked else { return FizzL10n.text("近 7 天 · 未关联本机对话", "Past 7 days · Local conversations not linked") }
        guard !loading else { return FizzL10n.text("近 7 天 · 正在索引本机对话…", "Past 7 days · Indexing local conversations…") }
        let totals = readTotals()
        var parts = [FizzL10n.text("近 7 天 \(totals.sessions) 次对话", "Past 7 days: \(SessionSummaryText.englishCount(totals.sessions, "conversation"))")]
        if let amount = totals.cost.amount { parts.append(WeeklyRecapMetric.cost.label(amount)) }
        if let tokens = totals.value(.tokens) { parts.append("\(WeeklyRecapMetric.tokens.label(tokens)) tokens") }
        return parts.joined(separator: " · ")
    }

    private func actionPanels(width: CGFloat, items: [ProjectAttentionItem]) -> some View {
        let sideBySide = width >= 660
        let layout = sideBySide ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))
        let columns = OverviewLayoutPolicy.splitWidths(totalWidth: width, spacing: FizzSpacing.grid, leadingRatio: 0.52)
        return layout {
            ContinueWorkSection(items: continueItems)
                .frame(width: sideBySide ? columns.leading : width)
            AttentionQueueView(showsTabs: copyMode == .pro, fillHeight: true, workbenchItems: items, workbenchDate: now)
                .frame(width: sideBySide ? columns.trailing : width)
        }
    }

    private func activityPanels(width: CGFloat) -> some View {
        let sideBySide = width >= 960
        let layout = sideBySide ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))
        let columns = OverviewLayoutPolicy.splitWidths(totalWidth: width, spacing: FizzSpacing.grid, leadingRatio: 0.64)
        return layout {
            WeeklyTimelineCard(columns: timelineColumns, copyMode: copyMode) { path in
                if let project = store.projects.first(where: { $0.path == path }) {
                    store.openProject(project, tab: .progress)
                }
            }
            .frame(width: sideBySide ? columns.leading : width)
            CommitHeatmapCard(snapshot: store.commitActivity, projects: store.projects) { dayKey in
                store.openLibrary(LibraryQuery(commitDayKey: dayKey))
            }
            .frame(width: sideBySide ? columns.trailing : width)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if store.phase == .scanning {
            VStack(spacing: 12) {
                FizzRasterTexture()
                Text(FizzL10n.text("正在扫描本机项目…", "Scanning local projects…"))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView {
                VStack(spacing: FizzSpacing.row) {
                    FizzRasterTexture()
                    Text(FizzL10n.text("还没有项目", "No projects yet")).font(FizzTypography.sectionTitle)
                }
            } description: {
                Text(FizzL10n.text("扫描常用目录或手动添加文件夹，FizzDeck 会分析 Git、AI 会话和体积。", "Scan for projects or add a folder to see Git status, AI sessions, and disk usage."))
            } actions: {
                HStack(spacing: FizzSpacing.row) {
                    FizzActionButton(title: FizzL10n.text("手动添加文件夹", "Add a folder…")) {
                        Task { await store.addRoot() }
                    }
                    FizzActionButton(title: FizzL10n.text("扫描本机项目", "Scan for projects"), prominence: .primary) {
                        store.presentFirstRunScan()
                    }
                }
            }
        }
    }
}

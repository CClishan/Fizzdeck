import SwiftUI

struct WorkbenchDashboardView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain

    @State private var freeDiskBytes: Int64?
    @State private var scrolledPastTop = false
    @State private var now = Date()
    @State private var markAvailability = SessionMarkAvailabilityCheck.Results()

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

    private var runningProjects: [RepoProject] {
        store.projects
            .filter { $0.port == .running }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    private var healthAlerts: [HealthAlert] {
        DashboardMetrics.healthAlerts(projects: store.projects, freeDiskBytes: freeDiskBytes)
    }

    var body: some View {
        let activityNow = Date()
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
                            WorkbenchActionMap(
                                width: contentWidth, viewportHeight: proxy.size.height,
                                attentionItems: items, now: now, showsTabs: copyMode == .pro,
                                brokenCount: brokenCount(in: focus)
                            )
                            activityPanels(width: contentWidth, activityNow: activityNow)
                            WorkbenchStatusCard(
                                runningProjects: runningProjects,
                                cloudProjects: focus.focused.map(\.project).filter { $0.behind > 0 && !store.isAttentionSuppressed(for: $0, kind: .behind) },
                                healthAlerts: healthAlerts, width: contentWidth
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
        Text(FizzCopy.dashboardStatusLine(
            activeCount: focus.focused.count, brokenCount: brokenCount(in: focus),
            attentionCount: attentionCount, mode: copyMode
        ))
        .font(FizzTypography.pageTitle)
        .accessibilityAddTraits(.isHeader)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func activityPanels(width: CGFloat, activityNow: Date) -> some View {
        let columnWidth = OverviewLayoutPolicy.activityPairColumnWidth(contentWidth: width)
        let layout = columnWidth != nil ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))
        return layout {
            WeeklyProjectActivityCard(rows: DashboardMetrics.weeklyProjectActivity(
                projects: store.projects, commitActivity: store.commitActivity,
                localSessionsLinked: store.localSessionsLinked, now: activityNow
            ), copyMode: copyMode) { path in
                if let project = store.projects.first(where: { $0.path == path }) {
                    store.openProject(project, tab: .progress)
                }
            }
            .frame(width: columnWidth ?? width)
            CommitHeatmapCard(snapshot: store.commitActivity, projects: store.projects) { dayKey in
                store.openLibrary(LibraryQuery(commitDayKey: dayKey))
            }
            .frame(width: columnWidth ?? width)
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

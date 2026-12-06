import SwiftUI

struct WorkbenchSnapshot {
    let focus: FocusPartition
    let attentionItems: [ProjectAttentionItem]
    let attentionCount: Int
    let brokenCount: Int
    let weeklyRows: [WeeklyProjectActivity]
    let runningProjects: [RepoProject]
    let healthAlerts: [HealthAlert]
    let markCheck: SessionMarkAvailabilityCheck
}

struct WorkbenchMemoKey: Equatable {
    let projectsFingerprint: Int
    let scannedAt: Date?
    let sessionIndexRevision: UInt
    let commitActivity: CommitActivitySnapshot
    let markObservationDate: Date
    let marksFingerprint: Int
    let copyMode: CopyMode
    let testRunsFingerprint: Int
    let doctorReports: [String: DoctorProjectReport]
    let freeDiskBytes: Int64?
    let minuteBucket: Int
    let localSessionsLinked: Bool
    let activeAIFingerprint: Int
    let attentionFingerprint: Int
    let markAvailabilityFingerprint: Int
}

/// Keeps Workbench aggregation results stable across scroll and hover redraws.
@MainActor
final class WorkbenchSnapshotMemo {
    private var key: WorkbenchMemoKey?
    private var cached: WorkbenchSnapshot?
    private(set) var buildCount = 0

    func snapshot(for key: WorkbenchMemoKey, build: () -> WorkbenchSnapshot) -> WorkbenchSnapshot {
        if key == self.key, let cached { return cached }
        let built = build()
        self.key = key
        cached = built
        buildCount += 1
        return built
    }

    static func projectsFingerprint(_ projects: [RepoProject]) -> Int {
        var hasher = Hasher()
        for project in projects {
            hasher.combine(project.path)
            hasher.combine(project.displayName)
            hasher.combine(project.iconPath)
            hasher.combine(project.recent)
            hasher.combine(project.branch)
            hasher.combine(project.dirtyCount)
            hasher.combine(project.changes)
            hasher.combine(project.ahead)
            hasher.combine(project.behind)
            hasher.combine(project.port.rawValue)
            hasher.combine(project.starred)
            hasher.combine(project.cleanup.reusableBytes)
            hasher.combine(project.sessions)
            hasher.combine(project.weekly)
            hasher.combine(project.stacks)
            hasher.combine(project.run)
            hasher.combine(project.test)
            hasher.combine(project.gitLoadState.rawValue)
            hasher.combine(project.sessionLoadState.rawValue)
        }
        return hasher.finalize()
    }

    static func testRunsFingerprint(_ testRuns: [String: TestRunState]) -> Int {
        var hasher = Hasher()
        for path in testRuns.keys.sorted() {
            guard let run = testRuns[path] else { continue }
            hasher.combine(path)
            hasher.combine(run.status.rawValue)
            hasher.combine(run.exitCode)
            hasher.combine(run.command)
        }
        return hasher.finalize()
    }

    static func marksFingerprint(_ marks: [SessionMark]) -> Int {
        var hasher = Hasher()
        for mark in marks.sorted(by: { $0.id < $1.id }) {
            hasher.combine(mark)
        }
        return hasher.finalize()
    }

    static func activeAIFingerprint(_ paths: Set<String>) -> Int {
        var hasher = Hasher()
        for path in paths.sorted() {
            hasher.combine(path)
        }
        return hasher.finalize()
    }

    static func markAvailabilityFingerprint(_ results: SessionMarkAvailabilityCheck.Results) -> Int {
        var hasher = Hasher()
        hasher.combine(results.scannedAt)
        for id in results.byID.keys.sorted() {
            hasher.combine(id)
            hasher.combine(results.byID[id])
        }
        return hasher.finalize()
    }
}

struct WorkbenchDashboardView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain

    @State private var freeDiskBytes: Int64?
    @State private var now = Date()
    @State private var markAvailability = SessionMarkAvailabilityCheck.Results()
    @State private var memo = WorkbenchSnapshotMemo()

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

    var body: some View {
        let key = WorkbenchMemoKey(
            projectsFingerprint: WorkbenchSnapshotMemo.projectsFingerprint(store.projects),
            scannedAt: store.scannedAt,
            sessionIndexRevision: store.sessionIndexRevision,
            commitActivity: store.commitActivity,
            markObservationDate: store.markObservationDate,
            marksFingerprint: WorkbenchSnapshotMemo.marksFingerprint(store.marks),
            copyMode: copyMode,
            testRunsFingerprint: WorkbenchSnapshotMemo.testRunsFingerprint(actions.testRuns),
            doctorReports: store.doctorReports,
            freeDiskBytes: freeDiskBytes,
            minuteBucket: Int(now.timeIntervalSince1970 / 60),
            localSessionsLinked: store.localSessionsLinked,
            activeAIFingerprint: WorkbenchSnapshotMemo.activeAIFingerprint(store.activeAIProjectPaths),
            attentionFingerprint: attentionFingerprint,
            markAvailabilityFingerprint: WorkbenchSnapshotMemo.markAvailabilityFingerprint(markAvailability)
        )
        let snapshot = memo.snapshot(for: key) {
            buildSnapshot(now: now, markAvailability: markAvailability)
        }
        return Group {
            if store.projects.isEmpty {
                emptyState
            } else {
                GeometryReader { proxy in
                    let outerWidth = max(320, proxy.size.width)
                    let contentWidth = max(260, outerWidth - FizzSpacing.page * 2)
                    WorkbenchScrollSurface(
                        outerWidth: outerWidth,
                        viewportHeight: proxy.size.height
                    ) {
                        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                            header(
                                focus: snapshot.focus,
                                attentionCount: snapshot.attentionCount,
                                brokenCount: snapshot.brokenCount
                            )
                            WorkbenchActionMap(
                                width: contentWidth, viewportHeight: proxy.size.height,
                                attentionItems: snapshot.attentionItems, now: now, showsTabs: copyMode == .pro,
                                brokenCount: snapshot.brokenCount
                            )
                            WorkbenchHandoffSection(width: contentWidth)
                            activityPanels(width: contentWidth, weeklyRows: snapshot.weeklyRows)
                            WorkbenchStatusCard(
                                runningProjects: snapshot.runningProjects,
                                cloudProjects: snapshot.focus.focused.map(\.project).filter {
                                    $0.behind > 0 && !store.isAttentionSuppressed(for: $0, kind: .behind)
                                },
                                healthAlerts: snapshot.healthAlerts, width: contentWidth
                            )
                        }
                        .frame(width: contentWidth, alignment: .leading)
                        .padding(FizzSpacing.page)
                    }
                }
            }
        }
        .task(id: snapshot.markCheck) {
            let verified = await snapshot.markCheck.run(reusing: markAvailability)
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
    }

    private var attentionFingerprint: Int {
        var hasher = Hasher()
        for project in store.projects {
            hasher.combine(project.path)
            for kind in ProjectAttentionKind.allCases {
                hasher.combine(store.attentionPreference(for: project, kind: kind))
            }
            hasher.combine(store.doctorExemptions(for: project))
        }
        return hasher.finalize()
    }

    private func buildSnapshot(
        now: Date,
        markAvailability: SessionMarkAvailabilityCheck.Results
    ) -> WorkbenchSnapshot {
        let focus = ProjectFocusPolicy.partition(projects: store.projects, now: now)
        let focusedPaths = focus.focusedPaths
        let candidates = SessionMarkExpiryPolicy.attentionCandidates(
            in: store.marks,
            focusedPaths: focusedPaths,
            now: now
        )
        let check = SessionMarkAvailabilityCheck(marks: candidates.map(\.mark), scannedAt: store.scannedAt)
        let items = ProjectAttentionQueue.items(
            projects: store.projects,
            testRuns: actions.testRuns,
            focusedPaths: copyMode == .plain ? focusedPaths : nil,
            copyMode: copyMode,
            doctorReports: store.doctorReports,
            expiringMarks: markAvailability.confirmed(candidates)
        )
        return WorkbenchSnapshot(
            focus: focus,
            attentionItems: items,
            attentionCount: items.filter {
                !store.isAttentionSuppressed(for: $0.project, kind: $0.kind, at: now)
            }.count,
            brokenCount: brokenCount(in: focus),
            weeklyRows: DashboardMetrics.weeklyProjectActivity(
                projects: store.projects,
                commitActivity: store.commitActivity,
                localSessionsLinked: store.localSessionsLinked,
                now: now
            ),
            runningProjects: runningProjects,
            healthAlerts: DashboardMetrics.healthAlerts(projects: store.projects, freeDiskBytes: freeDiskBytes, now: now),
            markCheck: check
        )
    }

    private func header(focus: FocusPartition, attentionCount: Int, brokenCount: Int) -> some View {
        Text(FizzCopy.dashboardStatusLine(
            activeCount: focus.focused.count, brokenCount: brokenCount,
            attentionCount: attentionCount, mode: copyMode
        ))
        .font(FizzTypography.pageTitle)
        .accessibilityAddTraits(.isHeader)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func activityPanels(width: CGFloat, weeklyRows: [WeeklyProjectActivity]) -> some View {
        let columnWidth = OverviewLayoutPolicy.activityPairColumnWidth(contentWidth: width)
        let layout = columnWidth != nil ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))
        return layout {
            WeeklyProjectActivityCard(rows: weeklyRows, copyMode: copyMode) { path in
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
                    FizzMascotSticker(artwork: .companion, size: 96)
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

private struct WorkbenchScrollSurface<Content: View>: View {
    let outerWidth: CGFloat
    let viewportHeight: CGFloat
    let content: Content

    @State private var scrolledPastTop = false

    init(
        outerWidth: CGFloat,
        viewportHeight: CGFloat,
        @ViewBuilder content: () -> Content
    ) {
        self.outerWidth = outerWidth
        self.viewportHeight = viewportHeight
        self.content = content()
    }

    var body: some View {
        ScrollView(.vertical) {
            content
        }
        .scrollIndicators(.hidden)
        .frame(width: outerWidth, height: viewportHeight)
        .fizzTracksScrollPastTop()
        .overlay(alignment: .top) {
            FizzScrollTopHairline(visible: scrolledPastTop)
        }
        .onPreferenceChange(FizzScrollPastTopKey.self) { value in
            scrolledPastTop = value
        }
    }
}

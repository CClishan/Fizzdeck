import SwiftUI

struct FirstRunScanView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var stepNamespace

    private enum Stage: Int {
        case places, scanning, results, permissions

        var step: Int {
            switch self {
            case .places: 0
            case .scanning, .results: 1
            case .permissions: 2
            }
        }

        var title: String {
            switch self {
            case .places: FizzL10n.text("你的项目放在哪？", "Where are your projects?")
            case .scanning: FizzL10n.text("正在发现项目", "Finding your projects")
            case .results: FizzL10n.text("选择要加入的项目", "Choose projects to add")
            case .permissions: FizzL10n.text("权限与提醒", "Access & notifications")
            }
        }
    }

    @State private var stage: Stage = .places
    @State private var scopes: [DiscoveryScope] = []
    @State private var selectedScopeIDs: Set<String> = []
    @State private var loadingPlaces = true
    @State private var progress = DiscoveryProgress(discoveredCount: 0, scannedFolders: 0, currentPath: "")
    @State private var revealOrder = DiscoveryRevealOrder()
    @State private var scanRoots: [String: String] = [:]
    @State private var report: DiscoveryReport?
    @State private var selectedProjects: Set<String> = []
    @State private var addedPaths: Set<String> = []
    @State private var ingestion: FirstRunIngestion?
    @State private var celebratedAt: ContinuousClock.Instant?
    @State private var scanTask: Task<Void, Never>?
    @State private var scanID: UUID?
    @State private var saving = false
    @State private var saveError: String?

    @State private var hoveredID: String?
    @State private var scrollToFolderID: String?
    @State private var filteredProjectIDs: Set<String>?
    @State private var scanPulseID: UUID?
    @State private var isScanLaunchWindow = false
    @State private var includeAgentHistory = false
    @State private var agentOptInInitialized = false
    @State private var agentHistoryLoaded = false
    @State private var loadingAgentHistory = false
    @State private var agentHistorySummaries: [AgentHistoryProjectSummary] = []
    @State private var selectedAgentTools: Set<DetectedTool> = []

    private var targets: [DiscoveryScope] { scopes.filter { selectedScopeIDs.contains($0.id) } }
    private var isAdding: Bool { saving || ingestion != nil }
    private var managedPaths: Set<String> { Set(store.projects.map(\.path)) }
    private var detectedAgentTools: [DetectedTool] {
        DetectedTool.allCases.filter { tool in
            agentHistorySummaries.contains { $0.tools.contains(tool) }
        }
    }
    private var selectedAgentProjects: [AgentHistoryProjectSummary] {
        agentHistorySummaries.filter { !selectedAgentTools.isDisjoint(with: $0.tools) }
    }
    private var hasAgentHistorySelection: Bool {
        includeAgentHistory && !selectedAgentTools.isEmpty
    }
    private var showsWelcomeExperience: Bool {
        store.showsWelcomeExperience
    }
    private var graphProjects: [DiscoveredProject] {
        switch stage {
        case .places: []
        case .scanning: (report?.projects ?? []) + progress.projects
        case .results: report?.projects ?? []
        case .permissions: report?.projects.filter { addedPaths.contains($0.path) } ?? []
        }
    }

    private var topologySelectedIDs: Set<String> {
        switch stage {
        case .places:
            Set(targets.map(\.path))
        case .scanning:
            Set(revealOrder.arrivals.map(\.id))
        case .results:
            selectedProjects.union(managedPaths)
        case .permissions:
            addedPaths
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let split = proxy.size.width >= 820
            Group {
                if split {
                    let panelWidth = min(380, max(320, proxy.size.width * 0.34))
                    HStack(spacing: 0) {
                        map(compact: false)
                            .frame(maxWidth: .infinity)

                        flow(compact: false)
                            .frame(width: panelWidth)
                            .background(
                                FizzTheme.cardFill,
                                in: RoundedRectangle(cornerRadius: FizzRadius.panel, style: .continuous)
                            )
                            .fizzOutline(radius: FizzRadius.panel)
                            .shadow(color: FizzTheme.shadowInk.opacity(0.055), radius: 14, y: 4)
                            .padding(.top, 12)
                            .padding(.bottom, 12)
                            .padding(.trailing, 12)
                    }
                } else {
                    flow(compact: true)
                        .background(FizzTheme.cardFill)
                }
            }
        }
        .background(FizzBackground())
        .task {
            guard loadingPlaces else { return }
            let suggestions = await Task.detached(priority: .userInitiated) { ProjectDiscovery.suggestedScopes() }.value
            guard !Task.isCancelled else { return }
            let known = Set(scopes.map(\.path))
            let new = suggestions.filter { !known.contains($0.path) }
            scopes.append(contentsOf: new)
            selectedScopeIDs.formUnion(new.filter(\.selectedByDefault).map(\.id))
            loadingPlaces = false
            if !agentOptInInitialized {
                agentOptInInitialized = true
                if !store.isInitialDiscovery && store.localSessionsLinked {
                    includeAgentHistory = true
                }
            }
        }
        .task(id: includeAgentHistory) {
            guard includeAgentHistory, !agentHistoryLoaded, !loadingAgentHistory else { return }
            loadingAgentHistory = true
            let summaries = await Task.detached(priority: .userInitiated) {
                SessionIndex.discoverAgentHistoryProjects()
            }.value
            guard !Task.isCancelled else {
                loadingAgentHistory = false
                return
            }
            if !agentHistoryLoaded {
                agentHistorySummaries = summaries
                selectedAgentTools = Set(summaries.flatMap(\.tools))
                agentHistoryLoaded = true
            }
            loadingAgentHistory = false
        }
        .task(id: reduceMotion ? nil : ingestion?.startedAt) {
            guard let ingestion else { return }
            if !reduceMotion {
                do { try await Task.sleep(until: ingestion.startedAt + FirstRunIngestion.duration, clock: .continuous) }
                catch { return }
            }
            guard !Task.isCancelled else { return }
            withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.standard)) {
                stage = .permissions
                self.ingestion = nil
                celebratedAt = .now
            }
        }
        .task(id: celebratedAt) {
            guard celebratedAt != nil else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            celebratedAt = nil
        }
        .onDisappear(perform: invalidateScan)
    }

    @ViewBuilder private func map(compact: Bool) -> some View {
        if showsWelcomeExperience {
            let arrivals = switch stage {
            case .places: [] as [DiscoveryRevealOrder.Arrival]
            case .scanning, .results: revealOrder.arrivals
            case .permissions: revealOrder.arrivals.filter { addedPaths.contains($0.id) }
            }
            FirstRunTopology(
                scopes: stage == .places ? targets : [],
                arrivals: arrivals,
                selectedIDs: topologySelectedIDs,
                filteredIDs: stage == .results ? filteredProjectIDs : nil,
                hoveredID: $hoveredID,
                isPlaces: stage == .places,
                scanning: stage == .scanning,
                settled: stage == .permissions,
                hasIssues: !(report?.issues.isEmpty ?? true),
                scanPulseID: scanPulseID,
                isScanLaunchWindow: isScanLaunchWindow,
                ingestion: ingestion,
                celebratedAt: celebratedAt,
                compact: compact,
                agentHistoryCount: includeAgentHistory ? selectedAgentProjects.count : 0,
                agentHistorySelected: includeAgentHistory,
                onSelectTile: handleTopologySelect,
                onRevealInFinder: { SystemActions.reveal($0) }
            )
        } else {
            DiscoveryMapView(
                scopes: targets,
                projects: graphProjects,
                issues: report?.issues ?? [],
                activeScopeID: stage == .scanning ? progress.scopeID : nil,
                compact: compact
            )
        }
    }

    private func flow(compact: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 11) {
                steps
                Text(stage.title)
                    .font(FizzTypography.font(24, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, FizzSpacing.panel)
            .padding(.top, FizzSpacing.page)
            .padding(.bottom, FizzSpacing.panel)

            if compact {
                map(compact: true).frame(height: 144)
            }

            Group {
                switch stage {
                case .places: places
                case .scanning: scanning
                case .results:
                    if let report {
                        ScanReportView(
                            report: report,
                            scanRoots: scanRoots,
                            managedPaths: managedPaths,
                            selected: $selectedProjects,
                            onRetry: { startScan(retrying: $0) },
                            onChooseFolders: goBack,
                            hoveredID: $hoveredID,
                            scrollToProjectID: $scrollToFolderID,
                            onFilteredIDsChange: { filteredProjectIDs = $0 }
                        )
                    }
                case .permissions: permissions
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .disabled(isAdding)

            if let saveError {
                Label(saveError, fizzSymbol: "exclamationmark.circle")
                    .font(FizzTypography.caption)
                    .padding(.horizontal, FizzSpacing.panel)
                    .padding(.bottom, FizzSpacing.row)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            FizzSectionDivider()

            footer
                .padding(.horizontal, FizzSpacing.panel)
                .padding(.vertical, FizzSpacing.panel)
        }
    }

    private var steps: some View {
        let titles = [
            FizzL10n.text("位置", "Folders"),
            FizzL10n.text("发现", "Discover"),
            FizzL10n.text("权限", "Access"),
        ]
        let count = showsWelcomeExperience ? 3 : 2
        return HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                let current = index == stage.step
                let complete = index < stage.step
                let status = if current {
                    FizzL10n.text("当前步骤", "Current step")
                } else if complete {
                    FizzL10n.text("已完成", "Completed")
                } else {
                    FizzL10n.text("待办", "Upcoming")
                }

                Text(titles[index])
                    .font(FizzTypography.caption(current ? .semibold : .medium))
                    .foregroundStyle(current ? FizzTheme.controlInk : (complete ? FizzTheme.secondaryInk : FizzTheme.tertiaryInk))
                    .lineLimit(1)
                    .padding(.horizontal, 13)
                    .frame(height: 24)
                    .background {
                        if current {
                            FizzMatteControl(shape: Capsule())
                                .matchedGeometryEffect(id: "activeStep", in: stepNamespace)
                        }
                    }
                    .accessibilityLabel(titles[index])
                    .accessibilityValue(status)
                    .accessibilityAddTraits(current ? .isSelected : [])
            }
        }
        .padding(3)
        .background(FizzTheme.recessedFill, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(FizzTheme.hairline, lineWidth: FizzTheme.hairlineWidth)
                .allowsHitTesting(false)
        }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.standard), value: stage.step)
    }

    private var places: some View {
        let byPath = Dictionary(scopes.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        let rows = FirstRunStageMath.pathHierarchy(scopes.map(\.path))
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text(FizzL10n.text("只查找所选位置。先看结果，再决定加入哪些项目。", "Look in the folders you select, then choose which projects to add."))
                        .font(FizzTypography.body)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, FizzSpacing.grid)
                    if loadingPlaces { ProgressView().controlSize(.small) }
                    ForEach(rows) { row in
                        if let scope = byPath[row.id] {
                            DiscoveryFolderRow(
                                name: URL(fileURLWithPath: scope.path).lastPathComponent,
                                path: scope.path, depth: row.depth,
                                isOn: Binding(
                                    get: { selectedScopeIDs.contains(scope.id) },
                                    set: { setScope(scope.id, selected: $0) }
                                ),
                                hoveredID: $hoveredID
                            )
                            .id(row.id)
                            if row.id != rows.last?.id {
                                FizzSectionDivider().padding(.leading, CGFloat(row.depth) * 15 + 8)
                            }
                        }
                    }
                    FizzActionButton(title: FizzL10n.text("选择其他文件夹…", "Choose other folders…"), symbol: "folder.badge.plus", action: chooseFolders)
                        .padding(.leading, 8)
                        .padding(.top, FizzSpacing.grid)

                    agentHistoryOptIn
                        .padding(.top, FizzSpacing.grid)
                }
                .padding(.horizontal, FizzSpacing.panel)
                .padding(.bottom, FizzSpacing.panel)
            }
            .onChange(of: scrollToFolderID) { _, target in
                guard let target else { return }
                withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.standard)) { proxy.scrollTo(target, anchor: .center) }
                scrollToFolderID = nil
            }
        }
    }

    private var agentHistoryOptIn: some View {
        VStack(alignment: .leading, spacing: 9) {
            Toggle(isOn: $includeAgentHistory) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(FizzL10n.text("从 AI 智能体会话发现", "Discover from AI agent history"))
                        .font(FizzTypography.body(.medium))
                        .foregroundStyle(FizzTheme.controlInk)
                    Text(FizzL10n.text(
                        "只读取会话的工作目录和更新时间，不读取消息正文。",
                        "Reads only session working directories and timestamps, never message text."
                    ))
                    .font(FizzTypography.caption)
                    .foregroundStyle(FizzTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(FizzCheckboxStyle(showsFocusRing: false, leadingInset: 8))

            if includeAgentHistory {
                if loadingAgentHistory {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(FizzL10n.text("正在读取本地会话索引…", "Reading local session index…"))
                            .font(FizzTypography.caption)
                            .foregroundStyle(FizzTheme.secondaryInk)
                    }
                } else if detectedAgentTools.isEmpty {
                    Text(FizzL10n.text("没有检测到可用的 AI 会话历史。", "No AI session history was detected."))
                        .font(FizzTypography.caption)
                        .foregroundStyle(FizzTheme.secondaryInk)
                } else {
                    FlowLayout(spacing: 6) {
                        ForEach(detectedAgentTools) { tool in
                            let selected = selectedAgentTools.contains(tool)
                            Button {
                                if selected { selectedAgentTools.remove(tool) }
                                else { selectedAgentTools.insert(tool) }
                            } label: {
                                HStack(spacing: 5) {
                                    FizzStatusDot(tint: FizzTheme.violetInk)
                                    Text(verbatim: tool.shortTitle)
                                    if selected { FizzIcon(.xs, symbol: "checkmark") }
                                }
                                .font(FizzTypography.caption(selected ? .semibold : .regular))
                                .foregroundStyle(selected ? FizzTheme.controlInk : FizzTheme.secondaryInk)
                                .padding(.horizontal, 8)
                                .frame(height: 22)
                                .background(
                                    selected ? FizzTheme.selectedFill : FizzTheme.cardFill,
                                    in: Capsule()
                                )
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .fizzKeyboardAction {
                                if selected { selectedAgentTools.remove(tool) }
                                else { selectedAgentTools.insert(tool) }
                            }
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    Text(FizzL10n.text(
                        "发现 \(selectedAgentProjects.count) 个历史项目",
                        "\(SessionSummaryText.englishCount(selectedAgentProjects.count, "project")) found"
                    ))
                    .font(FizzTypography.caption(.medium))
                    .foregroundStyle(FizzTheme.secondaryInk)
                    .contentTransition(reduceMotion ? .identity : .numericText())
                }
            }
        }
        .padding(11)
        .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous)
                .strokeBorder(FizzTheme.hairline, lineWidth: FizzTheme.hairlineWidth)
                .allowsHitTesting(false)
        }
    }

    private func setScope(_ id: String, selected: Bool) {
        if selected { selectedScopeIDs.insert(id) }
        else { selectedScopeIDs.remove(id) }
    }

    private var scanning: some View {
        let count = showsWelcomeExperience ? revealOrder.arrivals.count : (report?.projects.count ?? 0) + progress.discoveredCount
        let recent = Array(revealOrder.arrivals.suffix(4).reversed())

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).accessibilityHidden(true)
                Text(FizzL10n.text("正在检索本地目录…", "Scanning selected folders…"))
                    .font(FizzTypography.caption(.medium))
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(count.formatted(.number.locale(FizzL10n.locale)))
                    .fizzHeroFigure()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                Text(FizzL10n.text(
                    "个项目已发现",
                    count == 1 ? "project found" : "projects found"
                ))
                .font(FizzTypography.body(.medium))
                .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(FizzL10n.text("已检查 \(progress.scannedFolders) 个目录", "\(SessionSummaryText.englishCount(progress.scannedFolders, "folder")) checked"))
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
                    .contentTransition(reduceMotion ? .identity : .numericText())

                Text(PathTools.displayPath(progress.currentPath.isEmpty ? targets.first?.path ?? "" : progress.currentPath))
                    .font(FizzTypography.monoSmall)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous))
            }

            if !recent.isEmpty && showsWelcomeExperience {
                VStack(alignment: .leading, spacing: 6) {
                    Text(FizzL10n.text("刚刚发现", "Just discovered"))
                        .font(FizzTypography.caption(.medium))
                        .foregroundStyle(.tertiary)
                    VStack(spacing: 4) {
                        ForEach(recent) { arrival in
                            let tint = ProjectAccentColor.color(for: arrival.id)
                            HStack(spacing: 8) {
                                FizzStatusDot(tint: tint)
                                Text(verbatim: arrival.project.name)
                                    .font(FizzTypography.body(.medium))
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                Text(verbatim: PathTools.displayPath(arrival.project.path))
                                    .font(FizzTypography.monoSmall)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .frame(maxWidth: 160, alignment: .trailing)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(FizzTheme.recessedFill.opacity(0.65), in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous))
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .animation(FizzMotion.resolved(reduceMotion, FizzMotion.standard), value: recent.map(\.id))
                }
                .padding(.top, 4)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, FizzSpacing.panel)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }

    private var permissions: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FizzSpacing.panel) {
                let count = report?.readScopeIDs.count ?? 0
                let issues = report?.issues.count ?? 0
                VStack(alignment: .leading, spacing: 5) {
                    Label {
                        Text(FizzL10n.text("已读取 \(count) 个所选位置", "Read \(SessionSummaryText.englishCount(count, "selected folder"))"))
                    } icon: {
                        FizzIcon(.md, symbol: "folder.badge.checkmark")
                    }
                    .font(FizzTypography.sectionTitle)
                    if issues > 0 {
                        Text(FizzL10n.text("有 \(issues) 个文件夹无法读取。可以重试。", "Couldn’t read \(SessionSummaryText.englishCount(issues, "folder")). You can retry."))
                            .font(FizzTypography.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(FizzSpacing.card).fizzCard(radius: FizzRadius.card)

                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    LocalSessionsPermissionRow(showsIcon: false)
                    FizzSectionDivider()
                    ProjectNotificationPermissionRow(showsIcon: false)
                }
                .padding(FizzSpacing.card).fizzCard(radius: FizzRadius.card)

                Text(FizzL10n.text("这两项都可以稍后在设置中开启。", "You can set both up later in Settings."))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, FizzSpacing.panel)
        }
    }

    private var footer: some View {
        HStack(spacing: FizzSpacing.row) {
            switch stage {
            case .places:
                FizzActionButton(title: store.isInitialDiscovery ? FizzL10n.text("稍后添加", "Add later") : FizzL10n.text("取消", "Cancel"), action: skip)
                    .keyboardShortcut(.cancelAction)
                Spacer(minLength: 0)
                if targets.isEmpty && !hasAgentHistorySelection {
                    primary(FizzL10n.text("选择文件夹…", "Choose folders…"), action: chooseFolders)
                } else if targets.isEmpty {
                    primary(FizzL10n.text("从智能体会话发现", "Discover from agent history")) { startScan() }
                } else if hasAgentHistorySelection {
                    primary(FizzL10n.text("扫描所选来源", "Scan selected sources")) { startScan() }
                } else {
                    primary(FizzL10n.text("扫描 \(targets.count) 个文件夹", "Scan \(SessionSummaryText.englishCount(targets.count, "folder"))")) { startScan() }
                }
            case .scanning:
                Spacer()
                FizzActionButton(title: FizzL10n.text("取消扫描", "Cancel scan"), action: cancelScan)
                    .keyboardShortcut(.cancelAction)
            case .results:
                FizzActionButton(title: FizzL10n.text("返回", "Back"), action: goBack)
                    .keyboardShortcut(.cancelAction)
                    .disabled(isAdding)
                Spacer(minLength: 0)
                if report?.projects.isEmpty == true {
                    FizzActionButton(title: FizzL10n.text("稍后添加", "Add later"), action: skip)
                    if store.isWelcomeTourPresented {
                        FizzActionButton(title: FizzL10n.text("选择文件夹…", "Choose folders…")) { goBack(); chooseFolders() }
                        primary(FizzL10n.text("下一步：权限", "Next: Access")) {
                            withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.standard)) {
                                hoveredID = nil
                                stage = .permissions
                                celebratedAt = .now
                            }
                        }
                    } else {
                        primary(FizzL10n.text("选择文件夹…", "Choose folders…")) { goBack(); chooseFolders() }
                    }
                } else if store.isWelcomeTourPresented && selectedProjects.isEmpty {
                    primary(FizzL10n.text("下一步：权限", "Next: Access")) {
                        withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.standard)) {
                            hoveredID = nil
                            stage = .permissions
                            celebratedAt = .now
                        }
                    }
                } else {
                    primary(isAdding ? FizzL10n.text("正在加入…", "Adding…") : FizzL10n.text("加入 \(selectedProjects.count) 个项目", "Add \(SessionSummaryText.englishCount(selectedProjects.count, "project"))")) {
                        Task { await addSelection() }
                    }
                    .disabled(selectedProjects.isEmpty || isAdding)
                }
            case .permissions:
                Spacer()
                primary(FizzL10n.text("进入工作台", "Open Workbench"), action: store.finishDiscovery)
            }
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        FizzActionButton(title: title, prominence: .primary, action: action)
            .keyboardShortcut(.defaultAction)
            .contentTransition(reduceMotion ? .identity : .numericText())
    }

    private func handleTopologySelect(_ path: String) {
        guard !isAdding else { return }
        withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) {
            switch stage {
            case .places:
                if let match = scopes.first(where: { $0.path == path }) {
                    setScope(match.id, selected: !selectedScopeIDs.contains(match.id))
                    scrollToFolderID = path
                }
            case .results:
                if !managedPaths.contains(path) {
                    if selectedProjects.contains(path) {
                        selectedProjects.remove(path)
                    } else {
                        selectedProjects = ProjectDiscovery.selecting(path, in: selectedProjects)
                    }
                }
                scrollToFolderID = path
            case .scanning, .permissions:
                SystemActions.reveal(path)
            }
        }
    }

    private func chooseFolders() {
        for url in store.chooseFoldersForScan(allowMultiple: true) {
            let path = PathTools.canonical(url.path)
            if let existing = scopes.first(where: { $0.path == path }) {
                selectedScopeIDs.insert(existing.id)
            } else {
                let id = "custom:\(path)"
                scopes.insert(DiscoveryScope(id: id, title: PathTools.displayPath(path), path: path, maxDepth: 4,
                                             category: .custom, selectedByDefault: true), at: 0)
                selectedScopeIDs.insert(id)
            }
        }
    }

    private func startScan(retrying issue: DiscoveryIssue? = nil) {
        let previous = issue == nil ? nil : report
        let limit = 300 - (previous?.projects.count ?? 0)
        let scanScopes = issue.map { [$0.retryScope] } ?? targets
        let includeHistory = includeAgentHistory && !selectedAgentTools.isEmpty
        guard limit > 0, !scanScopes.isEmpty || includeHistory else { return }
        let animateDiscovery = showsWelcomeExperience
        let evidence: ToolEvidenceIndex? = includeHistory || (!animateDiscovery && store.localSessionsLinked) ? nil : .empty
        invalidateScan()
        let id = UUID()
        scanID = id
        scanPulseID = id
        isScanLaunchWindow = true
        hoveredID = nil
        scrollToFolderID = nil
        filteredProjectIDs = nil
        report = previous
        if previous == nil {
            revealOrder = DiscoveryRevealOrder()
            scanRoots = Dictionary(uniqueKeysWithValues: scanScopes.map { ($0.id, $0.path) })
            if includeHistory {
                scanRoots["agent-history"] = AppPaths.home.path
            }
        }
        saveError = nil
        progress = DiscoveryProgress(
            discoveredCount: 0,
            scannedFolders: 0,
            currentPath: scanScopes.first?.path ?? FizzL10n.text("AI 智能体会话索引", "AI agent session index"),
            scopeID: scanScopes.first?.id
        )
        stage = .scanning

        Task {
            try? await Task.sleep(for: .milliseconds(450))
            guard scanID == id else { return }
            isScanLaunchWindow = false
        }

        scanTask = Task {
            let update = await ProjectDiscovery.discoverStreaming(
                scopes: scanScopes,
                limit: limit,
                evidenceIndex: evidence,
                agentHistoryTools: includeHistory ? selectedAgentTools : nil
            ) { update in
                await MainActor.run {
                    guard scanID == id else { return }
                    progress = update
                    if animateDiscovery { revealOrder.record(update.projects) }
                }
            }
            guard scanID == id, !Task.isCancelled, !update.cancelled else { return }
            if animateDiscovery { revealOrder.record(update.projects) }
            if let issue, let previous {
                report = previous.replacingIssue(issue, with: update)
                let existing = Set(previous.projects.map(\.path))
                let recovered = update.projects.filter { !existing.contains($0.path) }
                selectedProjects = ProjectDiscovery.addingDefaultSelection(
                    for: recovered, to: selectedProjects, excluding: managedPaths
                )
            } else {
                report = update
                selectedProjects = ProjectDiscovery.defaultSelection(projects: update.projects, excluding: managedPaths)
            }
            scanTask = nil
            isScanLaunchWindow = false
            stage = .results
        }
    }

    private func invalidateScan() {
        scanID = nil
        isScanLaunchWindow = false
        scanTask?.cancel()
        scanTask = nil
    }

    private func cancelScan() {
        invalidateScan()
        revealOrder.retain(report?.projects ?? [])
        stage = report == nil ? .places : .results
    }

    private func goBack() {
        saveError = nil
        hoveredID = nil
        scrollToFolderID = nil
        filteredProjectIDs = nil
        stage = .places
    }

    private func skip() {
        do { try store.skipDiscovery() }
        catch { saveError = error.localizedDescription }
    }

    private func addSelection() async {
        guard !isAdding, !selectedProjects.isEmpty else { return }
        saving = true
        saveError = nil
        let wasInitialDiscovery = store.isInitialDiscovery
        defer { saving = false }
        do {
            addedPaths = Set(try await store.addProjects(paths: selectedProjects.sorted()))
            let agentPaths = Set(report?.projects.filter(\.discoveredViaAgentHistory).map(\.path) ?? [])
            if includeAgentHistory, wasInitialDiscovery, !addedPaths.isDisjoint(with: agentPaths) {
                store.linkLocalSessions()
            }
            if !showsWelcomeExperience {
                store.finishDiscovery()
            } else if addedPaths.isEmpty {
                if store.isWelcomeTourPresented {
                    stage = .permissions
                    celebratedAt = .now
                } else {
                    store.finishDiscovery()
                }
            } else if let motion = FirstRunIngestion(savedPaths: addedPaths, isInitialDiscovery: true, reduceMotion: reduceMotion) {
                hoveredID = nil
                ingestion = motion
            } else {
                stage = .permissions
                celebratedAt = .now
            }
        } catch {
            saveError = FizzL10n.text("未能保存项目。\(error.localizedDescription)", "Couldn’t save projects. \(error.localizedDescription)")
        }
    }
}

struct DiscoveryFolderRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let name: String
    let path: String
    let depth: Int
    @Binding var isOn: Bool
    @Binding var hoveredID: String?
    var highlighted = false
    var managed = false
    var metadata: String? = nil

    var body: some View {
        let hovered = hoveredID == path
        let displayPath = PathTools.displayPath(path)
        let readablePath = displayPath == "~" ? FizzL10n.text("~/ · 主目录", "~/ · Home") : displayPath
        let rowShape = RoundedRectangle(cornerRadius: FizzRadius.control)
        return Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: name.isEmpty ? readablePath : name)
                    .font(FizzTypography.body(.medium))
                    .foregroundStyle(isOn ? FizzTheme.controlInk : FizzTheme.secondaryInk)
                    .lineLimit(1)
                Text(verbatim: readablePath)
                    .font(FizzTypography.monoSmall)
                    .foregroundStyle(FizzTheme.tertiaryInk)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let metadata {
                    Text(verbatim: metadata)
                        .font(FizzTypography.caption)
                        .foregroundStyle(FizzTheme.secondaryInk)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
            .padding(.trailing, 8)
        }
        .toggleStyle(FizzCheckboxStyle(showsFocusRing: false, leadingInset: 8))
        .disabled(managed)
        .accessibilityLabel(Text(verbatim: name.isEmpty ? readablePath : name))
        .accessibilityHint(managed ? FizzL10n.text("已加入", "Already added") : readablePath)
        .accessibilityIdentifier("discovery-row:" + path)
        .background(highlighted ? FizzTheme.selectedFill : hovered ? FizzTheme.mutedFill : .clear, in: rowShape)
        .contentShape(rowShape)
        .fizzQuietFocus(radius: FizzRadius.control)
        .onHover { hovering in
            if hovering { hoveredID = path }
            else if hoveredID == path { hoveredID = nil }
        }
        .padding(.leading, 8)
        .background(alignment: .leading) { treeGuides }
        .padding(.leading, CGFloat(depth) * 15)
        .help(readablePath)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: hovered || highlighted)
    }

    @ViewBuilder private var treeGuides: some View {
        if depth > 0 {
            Canvas { context, size in
                var guides = Path()
                let slot = size.width / CGFloat(depth)
                for level in 0..<depth {
                    let x = slot * (CGFloat(level) + 0.5)
                    guides.move(to: CGPoint(x: x, y: 0))
                    guides.addLine(to: CGPoint(x: x, y: size.height))
                    if level == depth - 1 {
                        guides.move(to: CGPoint(x: x, y: size.height / 2))
                        guides.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                    }
                }
                context.stroke(guides, with: .color(FizzTheme.hairline), lineWidth: FizzTheme.hairlineWidth)
            }
            .frame(width: CGFloat(depth) * 15)
            .offset(x: -CGFloat(depth) * 15)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

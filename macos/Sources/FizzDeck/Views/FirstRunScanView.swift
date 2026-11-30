import SwiftUI

struct FirstRunScanView: View {
    @Environment(RepositoryStore.self) private var store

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
    @State private var report: DiscoveryReport?
    @State private var selectedProjects: Set<String> = []
    @State private var addedPaths: Set<String> = []
    @State private var scanTask: Task<Void, Never>?
    @State private var scanID: UUID?
    @State private var saving = false
    @State private var saveError: String?

    private var targets: [DiscoveryScope] { scopes.filter { selectedScopeIDs.contains($0.id) } }
    private var managedPaths: Set<String> { Set(store.projects.map(\.path)) }
    private var graphProjects: [DiscoveredProject] {
        switch stage {
        case .places: []
        case .scanning: (report?.projects ?? []) + progress.projects
        case .results: report?.projects ?? []
        case .permissions: report?.projects.filter { addedPaths.contains($0.path) } ?? []
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let split = proxy.size.width >= 820
            Group {
                if split {
                    HStack(spacing: 0) {
                        map(compact: false)
                            .frame(width: (proxy.size.width * 0.53).rounded(.down))
                        Divider()
                        flow(compact: false)
                    }
                } else {
                    flow(compact: true)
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
        }
        .onDisappear(perform: invalidateScan)
    }

    private func map(compact: Bool) -> some View {
        DiscoveryMapView(scopes: targets, projects: graphProjects, issues: report?.issues ?? [],
                         activeScopeID: stage == .scanning ? progress.scopeID : nil, compact: compact)
    }

    private func flow(compact: Bool) -> some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 9) {
                steps
                Text(stage.title)
                    .font(FizzTypography.font(25, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, FizzSpacing.page)
            .padding(.top, FizzSpacing.page)
            .padding(.bottom, FizzSpacing.panel)

            if compact {
                map(compact: true).frame(height: 138)
            }

            Group {
                switch stage {
                case .places: places
                case .scanning: scanning
                case .results:
                    if let report {
                        ScanReportView(report: report, managedPaths: managedPaths, selected: $selectedProjects,
                                       onRetry: { startScan(retrying: $0) }, onChooseFolders: goBack)
                    }
                case .permissions: permissions
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let saveError {
                Label(saveError, systemImage: "exclamationmark.circle")
                    .font(FizzTypography.caption)
                    .padding(.horizontal, FizzSpacing.page)
                    .padding(.bottom, FizzSpacing.row)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            footer.padding(.horizontal, FizzSpacing.page).padding(.vertical, FizzSpacing.panel)
        }
    }

    private var steps: some View {
        let titles = [FizzL10n.text("位置", "Folders"), FizzL10n.text("发现", "Discover"), FizzL10n.text("权限", "Access")]
        let count = store.isInitialDiscovery ? 3 : 2
        return HStack(spacing: 0) {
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
                VStack(spacing: 4) {
                    HStack(spacing: 4) {
                        stepRail(visible: index > 0)
                        stepMark(current: current, complete: complete)
                            .frame(width: 16, height: 16)
                        stepRail(visible: index < count - 1)
                    }
                    .accessibilityHidden(true)
                    Text(titles[index])
                        .font(FizzTypography.caption(current ? .semibold : .regular))
                        .foregroundStyle(current ? .primary : .secondary)
                        .lineLimit(1)
                        .accessibilityLabel(titles[index])
                        .accessibilityValue(status)
                        .accessibilityAddTraits(current ? .isSelected : [])
                }
                .frame(maxWidth: 68)
            }
        }
    }

    private func stepRail(visible: Bool) -> some View {
        Rectangle().fill(visible ? FizzTheme.hairline : .clear).frame(height: 1)
    }

    @ViewBuilder private func stepMark(current: Bool, complete: Bool) -> some View {
        if current {
            // Scanning has no known total; the static arc marks the step without implying a percentage.
            Circle().trim(from: 0.12, to: 0.88)
                .stroke(FizzTheme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-45))
                .padding(1)
        } else if complete {
            FizzIcon(.xs, symbol: "checkmark")
                .foregroundStyle(.secondary)
        } else {
            Circle().strokeBorder(.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
        }
    }

    private var places: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FizzSpacing.panel) {
                Text(FizzL10n.text("只查找所选位置。先看结果，再决定加入哪些项目。", "Look in the folders you select, then choose which projects to add."))
                    .font(FizzTypography.body).foregroundStyle(.secondary)
                if loadingPlaces { ProgressView().controlSize(.small) }
                scopeGroup(FizzL10n.text("开发目录", "Development folders"),
                           scopes.filter { $0.category == .suggested || $0.category == .custom })
                scopeGroup(FizzL10n.text("更多位置", "Other locations"),
                           scopes.filter { $0.category != .suggested && $0.category != .custom })
                FizzActionButton(title: FizzL10n.text("选择其他文件夹…", "Choose other folders…"), symbol: "folder.badge.plus", action: chooseFolders)
            }
            .padding(.horizontal, FizzSpacing.page)
            .padding(.bottom, FizzSpacing.panel)
        }
    }

    @ViewBuilder private func scopeGroup(_ title: String, _ items: [DiscoveryScope]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(FizzTypography.sectionTitle).accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(items) { scope in
                        let path = PathTools.displayPath(scope.path)
                        Toggle(isOn: Binding(
                            get: { selectedScopeIDs.contains(scope.id) },
                            set: { if $0 { selectedScopeIDs.insert(scope.id) } else { selectedScopeIDs.remove(scope.id) } }
                        )) {
                            Label {
                                Text(path).lineLimit(1).truncationMode(.middle)
                            } icon: {
                                FizzIcon(.sm, symbol: scope.category == .volume ? "externaldrive" : "folder")
                            }
                            .font(FizzTypography.body(.medium))
                        }
                        .toggleStyle(.checkbox)
                        .padding(.horizontal, FizzSpacing.grid).padding(.vertical, 9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .help(path)
                        if scope.id != items.last?.id { Divider().padding(.leading, 32) }
                    }
                }
                .fizzCard(radius: FizzRadius.card)
            }
        }
    }

    private var scanning: some View {
        let count = (report?.projects.count ?? 0) + progress.discoveredCount
        return VStack(alignment: .leading, spacing: 10) {
            ProgressView().controlSize(.small).accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(count.formatted(.number.locale(FizzL10n.locale)))
                    .fizzHeroFigure()
                Text(FizzL10n.text(
                    count == 1 ? "个项目已发现" : "个项目已发现",
                    count == 1 ? "project found" : "projects found"
                ))
                .font(FizzTypography.body(.medium))
                .foregroundStyle(.secondary)
            }
            Text(FizzL10n.text("已检查 \(progress.scannedFolders) 个目录", "\(SessionSummaryText.englishCount(progress.scannedFolders, "folder")) checked"))
                .foregroundStyle(.secondary)
            Text(PathTools.displayPath(progress.currentPath.isEmpty ? targets.first?.path ?? "" : progress.currentPath))
                .font(FizzTypography.monoSmall).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, FizzSpacing.page)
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
                    LocalSessionsPermissionRow()
                    Divider()
                    ProjectNotificationPermissionRow()
                }
                .padding(FizzSpacing.card).fizzCard(radius: FizzRadius.card)

                Text(FizzL10n.text("这两项都可以稍后在设置中开启。", "You can set both up later in Settings."))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, FizzSpacing.page)
        }
    }

    private var footer: some View {
        HStack(spacing: FizzSpacing.grid) {
            switch stage {
            case .places:
                Button(store.isInitialDiscovery ? FizzL10n.text("稍后添加", "Add later") : FizzL10n.text("取消", "Cancel"), action: skip)
                    .buttonStyle(.plain).foregroundStyle(.secondary).keyboardShortcut(.cancelAction)
                Spacer(minLength: 0)
                if targets.isEmpty {
                    primary(FizzL10n.text("选择文件夹…", "Choose folders…"), action: chooseFolders)
                } else {
                    primary(FizzL10n.text("扫描 \(targets.count) 个文件夹", "Scan \(SessionSummaryText.englishCount(targets.count, "folder"))")) { startScan() }
                }
            case .scanning:
                Spacer()
                Button(FizzL10n.text("取消扫描", "Cancel scan"), action: cancelScan)
                    .buttonStyle(.glass).keyboardShortcut(.cancelAction)
            case .results:
                Button(FizzL10n.text("返回", "Back"), action: goBack)
                    .buttonStyle(.plain).foregroundStyle(.secondary).keyboardShortcut(.cancelAction)
                    .disabled(saving)
                Spacer(minLength: 0)
                if report?.projects.isEmpty == true {
                    Button(FizzL10n.text("稍后添加", "Add later"), action: skip).buttonStyle(.plain).foregroundStyle(.secondary)
                    primary(FizzL10n.text("换个文件夹…", "Choose another folder…")) { goBack(); chooseFolders() }
                } else {
                    primary(saving ? FizzL10n.text("正在加入…", "Adding…") : FizzL10n.text("加入 \(selectedProjects.count) 个项目", "Add \(SessionSummaryText.englishCount(selectedProjects.count, "project"))")) {
                        Task { await addSelection() }
                    }
                    .disabled(selectedProjects.isEmpty || saving)
                }
            case .permissions:
                Spacer()
                primary(FizzL10n.text("进入工作台", "Open Workbench"), action: store.finishDiscovery)
            }
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.glassProminent)
            .tint(FizzTheme.accent)
            .keyboardShortcut(.defaultAction)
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
        guard limit > 0, !scanScopes.isEmpty else { return }
        let evidence: ToolEvidenceIndex? = store.isInitialDiscovery || !store.localSessionsLinked ? .empty : nil
        invalidateScan()
        let id = UUID()
        scanID = id
        report = previous
        saveError = nil
        progress = DiscoveryProgress(discoveredCount: 0, scannedFolders: 0, currentPath: scanScopes[0].path, scopeID: scanScopes[0].id)
        stage = .scanning
        scanTask = Task {
            let update = await ProjectDiscovery.discoverStreaming(scopes: scanScopes, limit: limit, evidenceIndex: evidence) { update in
                await MainActor.run {
                    guard scanID == id else { return }
                    progress = update
                }
            }
            guard scanID == id, !Task.isCancelled, !update.cancelled else { return }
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
            stage = .results
        }
    }

    private func invalidateScan() {
        scanID = nil
        scanTask?.cancel()
        scanTask = nil
    }

    private func cancelScan() {
        invalidateScan()
        stage = report == nil ? .places : .results
    }

    private func goBack() {
        saveError = nil
        stage = .places
    }

    private func skip() {
        do { try store.skipDiscovery() }
        catch { saveError = error.localizedDescription }
    }

    private func addSelection() async {
        guard !saving, !selectedProjects.isEmpty else { return }
        saving = true
        saveError = nil
        defer { saving = false }
        do {
            addedPaths = Set(try await store.addProjects(paths: selectedProjects.sorted()))
            if store.isInitialDiscovery, !addedPaths.isEmpty { stage = .permissions }
            else { store.finishDiscovery() }
        } catch {
            saveError = FizzL10n.text("未能保存项目。\(error.localizedDescription)", "Couldn’t save projects. \(error.localizedDescription)")
        }
    }
}

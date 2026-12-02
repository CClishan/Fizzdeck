import SwiftUI

struct RunVersionTabView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain

    let project: RepoProject
    let detail: ProjectDetail
    let loading: Bool
    @Binding var inspector: ProjectInspectorSelection?
    @Bindable var model: GitWorkspaceModel
    let onGitChanged: () async -> Void

    @State private var wide = true
    @State private var contentWidth: CGFloat = 0
    @State private var scripts: [ProjectScript] = []
    @State private var pinnedScriptIDs: [String] = []
    @State private var logsAvailable = false

    private var report: DoctorProjectReport? {
        store.doctorReports[project.path]
    }

    private var logKey: RunLogActivity {
        .init(project: project, actions: actions)
    }

    var body: some View {
        Group {
            if loading {
                ProgressView(FizzL10n.text("读取项目信息…", "Reading project info…"))
                    .font(FizzTypography.body)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if detail.git == nil && GitService.hasGit(model.directory) {
                ProgressView(FizzL10n.text("读取版本记录…", "Loading version history…"))
                    .font(FizzTypography.body)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .task { await onGitChanged() }
            } else {
                workspaceScroll
            }
        }
    }

    private var workspaceScroll: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                overviewStrip
                if let issues = report?.issues, !issues.isEmpty {
                    checksStrip(issues)
                }
                balancedWorkspace
            }
            .projectBentoInsets()
            .onGeometryChange(for: CGFloat.self) { geometry in
                geometry.size.width
            } action: { width in
                contentWidth = width
                wide = width >= 740
            }
        }
        .scrollIndicators(.hidden)
        .fizzTracksScrollPastTop()
        .task(id: project.path) {
            async let workspace: Void = model.loadWorkspace()
            async let doctor: Void = store.refreshDoctor(for: project, scope: .focused, force: false)
            scripts = RunDetector.scripts(model.directory)
            pinnedScriptIDs = ProjectScriptPreferences.load().pinnedIDs(for: project.path)
            let availability = await logKey.availability(project: project, actions: actions)
            _ = await (workspace, doctor)
            if !Task.isCancelled { logsAvailable = availability.dev || availability.test }
        }
        .onChange(of: actions.scriptPinsRevision) {
            pinnedScriptIDs = ProjectScriptPreferences.load().pinnedIDs(for: project.path)
        }
        .onChange(of: project.port) { previous, current in
            if previous == .running || current == .running {
                Task { await store.refreshDoctor(for: project, scope: .focused) }
            }
        }
        .onChange(of: store.requestedSaveVersionForPath) {
            guard store.requestedSaveVersionForPath == project.path else { return }
            store.requestedSaveVersionForPath = nil
            openSaveVersion()
        }
    }

    private var overviewStrip: some View {
        Group {
            if wide {
                HStack(spacing: 0) {
                    devOverview
                    verticalDivider
                    checksOverview
                    verticalDivider
                    versionOverview
                }
            } else {
                VStack(spacing: 0) {
                    devOverview
                    horizontalDivider
                    checksOverview
                    horizontalDivider
                    versionOverview
                }
            }
        }
        .padding(FizzSpacing.panel)
        .fizzCard(radius: FizzRadius.panel)
    }

    private var devOverview: some View {
        let launch = actions.developmentLaunches[project.path]
        let live = launch?.previewURL != nil
        let busy = actions.isBusy(project.path)
        let conflict = actions.portConflict(for: project.path)
        let port = launch?.port ?? project.run?.port
        let state: String = if busy {
            FizzL10n.text("处理中", "Working")
        } else if live {
            FizzL10n.text("运行中", "Running")
        } else if conflict != nil {
            FizzL10n.text("端口占用", "Port in use")
        } else {
            FizzL10n.text("未运行", "Stopped")
        }

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                FizzStatusDot(tint: live ? FizzTheme.greenInk : conflict != nil ? FizzTheme.amberInk : FizzTheme.tertiaryInk)
                Text(FizzL10n.text("开发服务", "Development service"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(FizzTheme.secondaryInk)
                Spacer(minLength: 8)
                FizzIconButton(title: FizzL10n.text("查看开发服务", "Open development service"), symbol: "chevron.right", height: .compact) {
                    inspector = .service(.development)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(verbatim: port.map { ":\($0)" } ?? FizzL10n.text("未配置", "Not set"))
                    .font(FizzTypography.codeFont(19, weight: .semibold))
                    .lineLimit(1)
                Text(state)
                    .font(FizzTypography.caption(.medium))
                    .foregroundStyle(FizzTheme.secondaryInk)
                    .lineLimit(1)
            }
            Text(verbatim: project.run?.command ?? FizzL10n.text("未识别到开发命令", "No development command found"))
                .font(FizzTypography.monoSmall)
                .foregroundStyle(FizzTheme.tertiaryInk)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(project.run?.command ?? "")
            HStack(spacing: FizzSpacing.row) {
                if project.run != nil {
                    FizzActionButton(
                        title: live ? FizzL10n.text("停止", "Stop") : FizzL10n.text("启动", "Start"),
                        symbol: live ? "stop.fill" : "play.fill",
                        height: .compact,
                        prominence: live ? .secondary : .primary
                    ) {
                        Task {
                            if live {
                                await actions.stop(project, store: store)
                            } else {
                                await actions.launch(project, store: store)
                            }
                        }
                    }
                    .disabled(busy)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    private var checksOverview: some View {
        let issues = report?.issues ?? []
        let checked = report != nil
        let hasCritical = issues.contains { $0.severity == .critical }
        let metric: String = if !checked {
            FizzL10n.text("待体检", "Not checked")
        } else if issues.isEmpty {
            FizzL10n.text("体检通过", "All checks passed")
        } else {
            FizzL10n.text("\(issues.count) 项体检风险", "\(issues.count) \(issues.count == 1 ? "check" : "checks") need attention")
        }
        let ink = !checked ? FizzTheme.tertiaryInk : issues.isEmpty ? FizzTheme.greenInk : hasCritical ? FizzTheme.statusDanger : FizzTheme.statusWarning
        let trial = ProjectTrialService.shared.runs[project.path]

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                FizzStatusDot(tint: ink)
                Text(FizzL10n.text("体检与试跑", "Checks & trial"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(FizzTheme.secondaryInk)
                Spacer(minLength: 8)
                DoctorRecheckButton(project: project)
            }
            Text(metric)
                .font(FizzTypography.codeFont(17, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(spacing: 5) {
                if let trial {
                    FizzStatusDot(tint: trial.status == .succeeded ? FizzTheme.greenInk : trial.status == .failed ? FizzTheme.statusDanger : FizzTheme.statusWarning)
                    Text(verbatim: "\(trial.choice.kind.rawValue) · \(trial.summary)")
                } else {
                    Text(FizzL10n.text("尚无试跑", "No trial yet"))
                }
                Spacer(minLength: 0)
                FizzIconButton(title: FizzL10n.text("查看项目试跑", "Open project trial"), symbol: "chevron.right", height: .compact) {
                    inspector = .service(.trial)
                }
            }
            .font(FizzTypography.caption)
            .foregroundStyle(FizzTheme.secondaryInk)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    private var versionOverview: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                FizzIcon(.xs, symbol: "arrow.triangle.branch")
                    .foregroundStyle(FizzTheme.secondaryInk)
                Text(FizzL10n.text("版本状态", "Version status"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(FizzTheme.secondaryInk)
                Spacer(minLength: 8)
                FizzIconButton(title: FizzL10n.text("查看版本状态", "Open version status"), symbol: "chevron.right", height: .compact) {
                    inspector = .version(detail.git == nil ? .protection : .status)
                }
            }

            if let git = detail.git {
                let changedCount = model.loadingWorkspace && model.changes.isEmpty ? git.changedCount : model.changes.count
                let aheadText = copyMode == .plain
                    ? FizzL10n.text("待上传 \(git.ahead)", "To upload \(git.ahead)")
                    : FizzL10n.text("领先 \(git.ahead)", "Ahead \(git.ahead)")
                let behindText = copyMode == .plain
                    ? FizzL10n.text("待拉取 \(git.behind)", "To pull \(git.behind)")
                    : FizzL10n.text("落后 \(git.behind)", "Behind \(git.behind)")
                let saveTitle = copyMode == .plain
                    ? FizzL10n.text("存个版本", "Save version")
                    : FizzL10n.text("提交", "Commit")
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(changedCount > 0 ? FizzL10n.text("\(changedCount) 个改动", "\(changedCount) \(changedCount == 1 ? "change" : "changes")") : FizzL10n.text("工作区干净", "Working tree clean"))
                        .font(FizzTypography.codeFont(17, weight: .semibold))
                        .lineLimit(1)
                    TagChip(text: project.branch ?? "—", tint: Color.secondary, compact: true)
                }
                HStack(spacing: 8) {
                    Text(aheadText)
                    Text(behindText)
                    Spacer(minLength: 6)
                    FizzActionButton(title: saveTitle, height: .compact, prominence: .primary) {
                        openSaveVersion()
                    }
                    .disabled(model.isBusy)
                }
                .font(FizzTypography.caption)
                .foregroundStyle(FizzTheme.secondaryInk)
            } else {
                Text(FizzL10n.text("版本保护未开启", "Version protection is off"))
                    .font(FizzTypography.body(.medium))
                EnableVersionProtectionButton(project: project)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    private var verticalDivider: some View {
        Rectangle()
            .fill(FizzTheme.hairline)
            .frame(width: 1)
            .padding(.horizontal, FizzSpacing.panel)
            .accessibilityHidden(true)
    }

    private var horizontalDivider: some View {
        Rectangle()
            .fill(FizzTheme.hairline)
            .frame(height: 1)
            .padding(.vertical, FizzSpacing.row)
            .accessibilityHidden(true)
    }

    private func checksStrip(_ issues: [DoctorIssue]) -> some View {
        let exemptions = store.doctorExemptions(for: project).count
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: FizzSpacing.row) {
                FizzIcon(.sm, symbol: "exclamationmark.triangle")
                    .foregroundStyle(FizzTheme.amberInk)
                Text(FizzL10n.text("运行前体检", "Pre-run checks"))
                    .font(FizzTypography.cardTitle)
                Spacer(minLength: 8)
                Text(FizzL10n.text("体检例外 (\(exemptions))", "Exemptions (\(exemptions))"))
                    .font(FizzTypography.micro)
                    .foregroundStyle(FizzTheme.tertiaryInk)
                FizzIconButton(title: FizzL10n.text("设置体检例外", "Choose exemptions"), symbol: "slider.horizontal.3", height: .compact) {
                    inspector = .service(.checkSettings)
                }
                DoctorRecheckButton(project: project)
            }
            .padding(.bottom, 4)
            ForEach(issues) { issue in
                Button {
                    inspector = .service(.check(issue.id))
                } label: {
                    HStack(alignment: .top, spacing: FizzSpacing.row) {
                        FizzStatusDot(tint: issue.severity == .critical ? FizzTheme.statusDanger : FizzTheme.statusWarning)
                            .padding(.top, 5)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(issue.title(for: copyMode))
                                .font(FizzTypography.body(.medium))
                                .lineLimit(1)
                            Text(issue.detail.replacingOccurrences(of: "\n", with: " "))
                                .font(FizzTypography.caption)
                                .foregroundStyle(FizzTheme.secondaryInk)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        FizzIcon(.xs, symbol: "chevron.right")
                            .foregroundStyle(FizzTheme.tertiaryInk)
                            .padding(.top, 4)
                    }
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fizzQuietFocus()
                .fizzInspectorOrigin(ProjectInspectorSelection.service(.check(issue.id)).id)
                if issue.id != issues.last?.id {
                    FizzSectionDivider()
                }
            }
        }
        .padding(10)
        .fizzCard(radius: FizzRadius.inset, fill: FizzTheme.recessedFill)
    }

    private var balancedWorkspace: some View {
        Group {
            if wide {
                HStack(alignment: .top, spacing: FizzSpacing.grid) {
                    VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                        filesPanel
                        historyPanel
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)

                    VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                        runToolsPanel
                        workspacePanel
                    }
                    .frame(width: max(260, (contentWidth - FizzSpacing.grid) * 0.42), alignment: .topLeading)
                }
            } else {
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    filesPanel
                    historyPanel
                    runToolsPanel
                    workspacePanel
                }
            }
        }
    }

    private var filesPanel: some View {
        Panel(
            title: model.hasDirtyChanges
                ? FizzL10n.text("改动文件 · \(model.changes.count)", "Changed files · \(model.changes.count)")
                : FizzL10n.text("改动文件", "Changed files"),
            symbol: "square.and.pencil",
            content: {
                if model.loadingWorkspace && model.changes.isEmpty {
                    ProgressView(FizzL10n.text("读取改动…", "Loading changes…"))
                        .controlSize(.small)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if model.changes.isEmpty {
                    Text(detail.git == nil
                         ? FizzL10n.text("开启版本保护后可查看改动", "Enable version protection to inspect changes")
                         : FizzL10n.text("没有还没存的改动", "All changes are saved"))
                        .font(FizzTypography.body)
                        .foregroundStyle(FizzTheme.secondaryInk)
                } else {
                    VStack(spacing: 0) {
                        ForEach(model.changes) { change in
                            fileRow(change)
                            if change.id != model.changes.last?.id {
                                FizzSectionDivider()
                            }
                        }
                    }
                }
            },
            accessory: {
                if detail.git != nil {
                    let selection = ProjectInspectorSelection.version(.changes)
                    FizzIconButton(title: FizzL10n.text("查看改动概况", "Inspect change summary"), symbol: "chevron.right", height: .compact) {
                        inspector = selection
                    }
                    .fizzInspectorOrigin(selection.id)
                }
            }
        )
    }

    private func fileRow(_ change: GitChange) -> some View {
        let selected = inspector?.isSameSelection(as: .file(change)) == true
        return Button {
            inspector = .file(change)
        } label: {
            HStack(spacing: 9) {
                Text(change.displayCode)
                    .font(FizzTypography.monoSmall(.bold))
                    .foregroundStyle(codeColor(change))
                    .frame(width: 24)
                    .padding(.vertical, 2)
                    .background(
                        codeColor(change).opacity(0.11),
                        in: RoundedRectangle(cornerRadius: FizzRadius.micro)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(change.path)
                        .font(FizzTypography.mono)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: 5) {
                        if change.hasStagedChanges {
                            Text(FizzL10n.text("已暂存", "Staged"))
                        }
                        if change.hasUnstagedChanges {
                            Text(FizzL10n.text("未暂存", "Unstaged"))
                        }
                    }
                    .font(FizzTypography.micro)
                    .foregroundStyle(FizzTheme.tertiaryInk)
                }
                Spacer(minLength: 8)
                FizzIcon(.xs, symbol: "chevron.right")
                    .foregroundStyle(FizzTheme.tertiaryInk)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            selected ? FizzTheme.selectedFill : Color.clear,
            in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
        )
        .fizzQuietFocus()
        .accessibilityHint(FizzCopy.openInspectorHint)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .fizzInspectorOrigin(ProjectInspectorSelection.file(change).id)
    }

    private var historyPanel: some View {
        let entries = timelineEntries
        return Panel(
            title: copyMode == .plain ? FizzL10n.text("最近保存与 AI 标记", "Saved versions & AI checkpoints") : FizzL10n.text("最近提交", "Recent commits"),
            symbol: "clock.arrow.circlepath",
            content: {
                if entries.isEmpty {
                    Text(FizzL10n.text("还没有历史记录", "No history yet"))
                        .font(FizzTypography.body)
                        .foregroundStyle(FizzTheme.secondaryInk)
                } else {
                    VStack(spacing: 0) {
                        ForEach(entries) { entry in
                            switch entry {
                            case .commit(let commit):
                                historyRow(
                                    title: commit.subject,
                                    detail: "\(String(commit.hash.prefix(7))) · \(commit.author) · \(Format.relative(commit.date))",
                                    symbol: "circle.fill",
                                    selection: .commit(commit)
                                )
                            case .mark(let mark):
                                historyRow(
                                    title: mark.projectCheckpointTitle,
                                    detail: "MARK · \(Format.relative(mark.createdAt))",
                                    symbol: mark.kind == .gitSnapshot ? "diamond.fill" : "diamond",
                                    selection: .mark(mark)
                                )
                            }
                            if entry.id != entries.last?.id {
                                FizzSectionDivider()
                            }
                        }
                    }
                }
            }
        )
    }

    private func historyRow(title: String, detail: String, symbol: String, selection: ProjectInspectorSelection) -> some View {
        let selected = inspector?.isSameSelection(as: selection) == true
        return Button {
            inspector = selection
        } label: {
            HStack(alignment: .top, spacing: 9) {
                FizzIcon(.xs, symbol: symbol)
                    .foregroundStyle(FizzTheme.secondaryInk)
                    .padding(.top, 3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(FizzTypography.body)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(detail)
                        .font(FizzTypography.micro)
                        .foregroundStyle(FizzTheme.tertiaryInk)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 8)
                FizzIcon(.xs, symbol: "chevron.right")
                    .foregroundStyle(FizzTheme.tertiaryInk)
                    .padding(.top, 3)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            selected ? FizzTheme.selectedFill : Color.clear,
            in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
        )
        .fizzQuietFocus()
        .accessibilityHint(FizzCopy.openInspectorHint)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .fizzInspectorOrigin(selection.id)
    }

    private var runToolsPanel: some View {
        let pinnedScripts = pinnedScriptIDs.compactMap { id in scripts.first { $0.id == id } }
        let launch = actions.developmentLaunches[project.path]
        let live = launch?.previewURL != nil
        let testRun = actions.testRun(for: project.path)
        return Panel(title: FizzL10n.text("运行工具", "Run tools"), symbol: "play.circle") {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    FizzStatusDot(tint: live ? FizzTheme.greenInk : FizzTheme.tertiaryInk)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(FizzL10n.text("开发服务", "Development service"))
                            .font(FizzTypography.body(.medium))
                        Text(verbatim: launch.map { ":\($0.port)" } ?? project.run.map { ":\($0.port)" } ?? FizzL10n.text("未配置", "Not set"))
                            .font(FizzTypography.monoSmall)
                            .foregroundStyle(FizzTheme.tertiaryInk)
                    }
                    Spacer(minLength: 8)
                    if project.run != nil {
                        FizzActionButton(
                            title: live ? FizzL10n.text("停止", "Stop") : FizzL10n.text("启动", "Start"),
                            height: .compact,
                            prominence: live ? .secondary : .primary
                        ) {
                            Task {
                                if live {
                                    await actions.stop(project, store: store)
                                } else {
                                    await actions.launch(project, store: store)
                                }
                            }
                        }
                        .disabled(actions.isBusy(project.path))
                    }
                }
                .padding(.vertical, 6)

                FizzSectionDivider()
                serviceRow(.trial) {
                    FizzStatusDot(tint: ProjectTrialService.shared.runs[project.path]?.status == .failed ? FizzTheme.statusDanger : FizzTheme.tertiaryInk)
                    Text(FizzL10n.text("项目试跑", "Project trial run"))
                        .font(FizzTypography.body(.medium))
                    Spacer(minLength: 6)
                    Text(ProjectTrialService.shared.runs[project.path]?.summary ?? FizzL10n.text("尚无试跑", "No trial yet"))
                        .font(FizzTypography.caption)
                        .foregroundStyle(FizzTheme.secondaryInk)
                }

                if project.test != nil {
                    FizzSectionDivider()
                    serviceRow(.tests) {
                        FizzStatusDot(tint: testRun?.status == .running ? FizzTheme.amberInk : FizzTheme.tertiaryInk)
                        Text(project.test?.label ?? FizzL10n.text("测试", "Tests"))
                            .font(FizzTypography.body(.medium))
                        Spacer(minLength: 6)
                        if let testRun {
                            Text(testRun.status == .running ? FizzL10n.text("运行中", "Running") : testRun.status == .passed ? FizzL10n.text("通过", "Passed") : testRun.status == .failed ? FizzL10n.text("失败", "Failed") : FizzL10n.text("已停止", "Stopped"))
                                .font(FizzTypography.caption)
                                .foregroundStyle(FizzTheme.secondaryInk)
                        }
                    }
                }

                if !scripts.isEmpty {
                    FizzSectionDivider()
                    serviceRow(.scripts) {
                        Text(FizzL10n.text("脚本", "Scripts"))
                            .font(FizzTypography.body(.medium))
                        Text(Format.count(scripts.count))
                            .font(FizzTypography.caption)
                            .foregroundStyle(FizzTheme.tertiaryInk)
                    }
                    ForEach(pinnedScripts) { script in
                        serviceRow(.script(script)) {
                            FizzIcon(.xs, symbol: "pin")
                                .foregroundStyle(FizzTheme.tertiaryInk)
                            Text(verbatim: script.name)
                                .font(FizzTypography.body)
                            Spacer(minLength: 6)
                            if let run = actions.scriptRun(for: project, script: script) {
                                Text(run.status == .running ? FizzL10n.text("运行中", "Running") : run.status == .succeeded ? FizzL10n.text("完成", "Done") : FizzL10n.text("已停止", "Stopped"))
                                    .font(FizzTypography.caption)
                                    .foregroundStyle(FizzTheme.secondaryInk)
                            }
                        }
                    }
                }

                if logsAvailable || logKey.devActive || logKey.test != nil {
                    FizzSectionDivider()
                    serviceRow(.logs) {
                        Text(FizzL10n.text("日志", "Logs"))
                            .font(FizzTypography.body(.medium))
                        Spacer(minLength: 6)
                        Text(logKey.devActive || logKey.test == .running ? FizzL10n.text("正在记录", "Recording") : FizzL10n.text("最近输出", "Latest output"))
                            .font(FizzTypography.caption)
                            .foregroundStyle(FizzTheme.secondaryInk)
                    }
                }
            }
        }
    }

    private var workspacePanel: some View {
        Panel(title: FizzL10n.text("工作区与分支", "Workspace & branches"), symbol: "arrow.triangle.branch") {
            if let git = detail.git {
                VStack(spacing: 0) {
                    versionRow(.worktrees) {
                        Text(FizzL10n.text("并行工作区", "Parallel workspaces"))
                            .font(FizzTypography.body(.medium))
                        Spacer(minLength: 6)
                        Text(model.linkedWorktreeCount.map { FizzL10n.text("\($0) 个", "\($0)") } ?? "—")
                            .font(FizzTypography.caption)
                            .foregroundStyle(FizzTheme.secondaryInk)
                    }
                    FizzSectionDivider()
                    if copyMode == .pro {
                        branchesList(git)
                    } else {
                        DisclosureGroup(FizzL10n.text("进阶选项（分支）", "Advanced options (branches)"), isExpanded: $model.showAdvancedGit) {
                            branchesList(git)
                                .padding(.top, FizzSpacing.row)
                        }
                        .font(FizzTypography.body(.medium))
                        .foregroundStyle(FizzTheme.secondaryInk)
                        .focusEffectDisabled()
                    }
                    if let remote = git.remote {
                        FizzSectionDivider()
                        HStack(spacing: 6) {
                            FizzIcon(.xs, symbol: "network")
                                .foregroundStyle(FizzTheme.tertiaryInk)
                            Text(verbatim: remote)
                                .font(FizzTypography.monoSmall)
                                .foregroundStyle(FizzTheme.secondaryInk)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .help(remote)
                            Spacer(minLength: 6)
                            FizzIconButton(title: FizzL10n.text("复制远程地址", "Copy remote URL"), symbol: "doc.on.doc", height: .compact) {
                                SystemActions.copy(remote)
                            }
                        }
                        .padding(.vertical, 5)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    Text(FizzL10n.text("版本保护未开启。开启后可查看并行工作区、分支与远程。", "Version protection is off. Enable it to inspect worktrees, branches, and remotes."))
                        .font(FizzTypography.caption)
                        .foregroundStyle(FizzTheme.secondaryInk)
                    EnableVersionProtectionButton(project: project)
                }
            }
        }
    }

    private func branchesList(_ git: GitDetail) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(git.branches.prefix(12))) { branch in
                let selection = ProjectInspectorSelection.branch(branch)
                Button {
                    inspector = selection
                } label: {
                    HStack(spacing: 7) {
                        FizzIcon(.xs, symbol: branch.name == project.branch ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(FizzTheme.tertiaryInk)
                        Text(branch.name)
                            .font(FizzTypography.monoSmall)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        if let upstream = branch.upstream {
                            Text(upstream)
                                .font(FizzTypography.micro)
                                .foregroundStyle(FizzTheme.tertiaryInk)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        FizzIcon(.xs, symbol: "chevron.right")
                            .foregroundStyle(FizzTheme.tertiaryInk)
                    }
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fizzQuietFocus()
                .accessibilityHint(FizzCopy.openInspectorHint)
                .fizzInspectorOrigin(selection.id)
                if branch.id != git.branches.prefix(12).last?.id {
                    FizzSectionDivider()
                }
            }
        }
    }

    private func serviceRow<Content: View>(_ service: ProjectServiceSelection, @ViewBuilder content: () -> Content) -> some View {
        let selection = ProjectInspectorSelection.service(service)
        return ProjectInspectRow(
            selected: inspector?.isSameSelection(as: selection) == true,
            originID: selection.id,
            action: { inspector = selection },
            content: content
        )
    }

    private func versionRow<Content: View>(_ version: ProjectVersionSelection, @ViewBuilder content: () -> Content) -> some View {
        let selection = ProjectInspectorSelection.version(version)
        return ProjectInspectRow(
            selected: inspector?.isSameSelection(as: selection) == true,
            originID: selection.id,
            action: { inspector = selection },
            content: content
        )
    }

    private var timelineEntries: [VersionTimelineEntry] {
        var entries: [VersionTimelineEntry] = detail.commits.map { .commit($0) }
        entries.append(contentsOf: store.marks(for: project.path).map { .mark($0) })
        return entries.sorted { $0.sortDate > $1.sortDate }
    }

    private func openSaveVersion() {
        guard detail.git != nil else {
            inspector = .version(.protection)
            return
        }
        if inspector?.isSameSelection(as: .version(.save)) != true {
            inspector = .version(.save)
        }
        model.prepareSaveVersion(project: project, copyMode: copyMode)
    }

    private func codeColor(_ change: GitChange) -> Color {
        if change.untracked { return Color.secondary }
        if change.conflicted || change.isDeleted { return FizzTheme.statusDanger }
        if change.displayCode.contains("A") { return FizzTheme.statusSuccess }
        if change.displayCode.contains("M") { return FizzTheme.statusWarning }
        return .secondary
    }
}

private enum VersionTimelineEntry: Identifiable {
    case commit(Commit)
    case mark(SessionMark)

    var id: String {
        switch self {
        case .commit(let commit): "commit-\(commit.hash)"
        case .mark(let mark): "mark-\(mark.id)"
        }
    }

    var sortDate: Date {
        switch self {
        case .commit(let commit): commit.date ?? .distantPast
        case .mark(let mark): mark.createdAt
        }
    }
}

private struct RunLogActivity: Equatable {
    let path: String
    let devActive: Bool
    let test: TestStatus?
    let failed: DevServerFailure?

    @MainActor init(project: RepoProject, actions: ProjectActions) {
        path = project.path
        devActive = actions.isBusy(path) || actions.developmentLaunches[path] != nil
        test = actions.testRun(for: path)?.status
        failed = actions.devFailures[path]
    }

    @MainActor func availability(project: RepoProject, actions: ProjectActions) async -> (dev: Bool, test: Bool) {
        let dev = actions.logPath(for: project)
        let test = actions.logPath(for: project, prefix: "test-")
        return await Task.detached(priority: .utility) { (FileTools.exists(dev), FileTools.exists(test)) }.value
    }
}

struct ProjectRunLogsInspector: View {
    @Environment(ProjectActions.self) private var actions
    let project: RepoProject
    @State private var availability: (dev: Bool, test: Bool) = (false, false)

    var body: some View {
        let activity = RunLogActivity(project: project, actions: actions)
        ProjectLogsPanel(project: project, devAvailable: availability.dev, testAvailable: availability.test)
            .task(id: activity) {
                let value = await activity.availability(project: project, actions: actions)
                if !Task.isCancelled { availability = value }
            }
    }
}

struct ProjectRunCheckInspector: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    let project: RepoProject
    let issueID: String?
    @State private var pendingInstallCommand: String?
    @State private var pendingPortConflict: PortConflict?

    private var issue: DoctorIssue? {
        store.doctorReports[project.path]?.issues.first { $0.id == issueID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            if let issue {
                HStack(alignment: .top, spacing: FizzSpacing.row) {
                    Text(issue.detail).font(FizzTypography.body).textSelection(.enabled)
                    Spacer(minLength: 0)
                    DoctorRecheckButton(project: project)
                }
                doctorFixButton(issue: issue)
                DoctorAgentHandoff(project: project, issue: issue)
                if case .installDependencies(let command) = issue.fixAction,
                   let run = actions.installRun(for: project, command: command) {
                    ProjectInspectorCodeSurface(text: LogTailReader.tail(run.output), emptyText: run.script.command, height: 160)
                }
            } else if issueID != nil {
                HStack(alignment: .top, spacing: FizzSpacing.row) {
                    Text(FizzL10n.text("当前体检未再发现此问题", "The latest check no longer reports this issue"))
                        .font(FizzTypography.body).foregroundStyle(FizzTheme.secondaryInk)
                    Spacer(minLength: 0)
                    DoctorRecheckButton(project: project)
                }
            } else {
                HStack(spacing: FizzSpacing.row) {
                    DoctorExemptionMenu(project: project)
                    Spacer(minLength: 0)
                    DoctorRecheckButton(project: project)
                }
            }
        }
        .alert(
            FizzL10n.text("首次联网安装依赖确认", "Allow the first dependency download?"),
            isPresented: Binding(
                get: { pendingInstallCommand != nil },
                set: { if !$0 { pendingInstallCommand = nil } }
            )
        ) {
            Button(FizzL10n.text("取消", "Cancel"), role: .cancel) {
                pendingInstallCommand = nil
            }
            Button(FizzL10n.text("确认安装", "Install")) {
                guard let command = pendingInstallCommand else { return }
                pendingInstallCommand = nil
                DoctorPreferences.setConfirmedFirstInstall(true)
                actions.runInstallDependencies(command: command, for: project, store: store)
            }
        } message: {
            if let command = pendingInstallCommand {
                Text(FizzL10n.text("FizzDeck 会运行 `\(command)`，联网下载依赖。你可以在这里查看日志或停止安装。以后安装同类依赖时不再询问。", "FizzDeck will run \(command) to download dependencies. Use the log here to follow the install or stop it. FizzDeck won’t ask again for this type of install."))
            }
        }
        .alert(
            FizzL10n.text("确认关闭占用端口的程序？", "Stop the program using this port?"),
            isPresented: Binding(
                get: { pendingPortConflict != nil },
                set: { if !$0 { pendingPortConflict = nil } }
            )
        ) {
            Button(FizzL10n.text("取消", "Cancel"), role: .cancel) {
                pendingPortConflict = nil
            }
            Button(FizzL10n.text("关闭占用进程", "Stop process"), role: .destructive) {
                guard let conflict = pendingPortConflict else { return }
                pendingPortConflict = nil
                Task {
                    let result = await PortConflictService.terminateConfirmed(conflict.confirmedByUser())
                    ToastCenter.shared.show(
                        result.message,
                        symbol: result.succeeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                        tint: result.succeeded ? FizzTheme.statusSuccess : FizzTheme.statusWarning
                    )
                    await store.refreshDoctor(for: project, scope: .focused)
                }
            }
        } message: {
            if let conflict = pendingPortConflict {
                Text(FizzL10n.text("端口 :\(conflict.port)\n\(conflict.details)\n只向以上进程发送 SIGTERM。", "Port \(conflict.port)\n\(conflict.details)\nOnly the listed processes will receive SIGTERM."))
            }
        }
    }

    @ViewBuilder
    private func doctorFixButton(issue: DoctorIssue) -> some View {
        let dir = URL(fileURLWithPath: project.path)
        switch issue.fixAction {
        case .installDependencies(let command):
            let isRunning = actions.installRun(for: project, command: command)?.status == .running
            FizzActionButton(
                title: isRunning ? FizzL10n.text("停止", "Stop") : FizzL10n.text("安装依赖", "Install dependencies"),
                height: .compact,
                prominence: isRunning ? .secondary : .primary
            ) {
                if isRunning {
                    actions.stopInstallDependencies(command: command, for: project)
                } else if DoctorPreferences.hasConfirmedFirstInstall() {
                    actions.runInstallDependencies(command: command, for: project, store: store)
                } else {
                    pendingInstallCommand = command
                }
            }

        case .createEnvFromExample:
            FizzActionButton(title: FizzL10n.text("生成 .env", "Create .env"), height: .compact) {
                Task {
                    if let url = DoctorService.createEnvFromExample(in: dir) {
                        SystemActions.open(url.path)
                        ToastCenter.shared.show(FizzL10n.text("已生成 .env", "Created .env"), symbol: "doc.badge.plus", tint: FizzTheme.statusSuccess)
                    }
                    await store.refreshDoctor(for: project, scope: .focused)
                }
            }

        case .addEnvToGitignore:
            FizzActionButton(title: FizzL10n.text("把 .env 加入忽略", "Ignore .env"), height: .compact) {
                Task {
                    if LightweightProjectCheckService.addEnvFilesToGitignore(in: dir) {
                        ToastCenter.shared.show(FizzL10n.text("已把 .env 加入忽略列表", "Added .env to the ignore list"), symbol: "checkmark.shield.fill", tint: FizzTheme.statusSuccess)
                    }
                    await store.refreshGit(for: project.path)
                    await store.refreshDoctor(for: project, scope: .focused)
                }
            }

        case .resolvePortConflict(let conflict):
            FizzActionButton(title: FizzL10n.text("核对占用进程…", "Review process…"), height: .compact) {
                pendingPortConflict = conflict
            }
            .disabled(!conflict.canStop)

        case .initGitRepository:
            EnableVersionProtectionButton(project: project)

        case .inspectTrackedSecrets(let files):
            FizzActionButton(title: FizzL10n.text("查看文件", "View file"), height: .compact) {
                if let first = files.first {
                    SystemActions.open("\(project.path)/\(first)")
                }
            }

        case .copyShellCommand(let command):
            FizzActionButton(title: FizzL10n.text("复制切换命令", "Copy command"), height: .compact) {
                SystemActions.copy(
                    command,
                    feedback: FizzL10n.text("运行版本切换命令已复制", "Copied runtime switch command"),
                    microViz: .compact(state: .done)
                )
            }

        case nil:
            EmptyView()
        }
    }
}

struct DoctorRecheckButton: View {
    @Environment(RepositoryStore.self) private var store
    let project: RepoProject
    @State private var running = false

    var body: some View {
        FizzIconButton(
            title: FizzL10n.text("重新检查", "Check again"),
            symbol: "arrow.clockwise",
            height: .compact
        ) {
            running = true
            Task {
                await store.refreshDoctor(for: project, scope: .focused, force: true)
                running = false
            }
        }
        .disabled(running)
    }
}

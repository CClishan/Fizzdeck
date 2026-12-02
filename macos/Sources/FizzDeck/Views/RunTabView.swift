import SwiftUI

struct RunTabView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain

    let project: RepoProject
    @Binding var inspector: ProjectInspectorSelection?
    @State private var hasLogs = false

    private var logKey: RunLogActivity { .init(project: project, actions: actions) }

    private var installScriptStatus: ScriptRunStatus? {
        let install = DoctorService.detectInstallCommand(in: URL(fileURLWithPath: project.path))
        return actions.installRun(for: project, command: install)?.status
    }

    var body: some View {
        let report = store.doctorReports[project.path]
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                if let report, report.severity == .critical { checks(report) }
                ProjectBentoGrid {
                    ServicesPanel(project: project, hasTrialPanel: true, activeSelection: inspector, onInspectService: { inspector = .service($0) })
                    trialSummary
                }
                if let report, report.severity != .critical { checks(report) }
                if hasLogs || logKey.devActive || logKey.test != nil {
                    Panel(title: FizzL10n.text("日志", "Logs"), symbol: "terminal") {
                        row(.logs) {
                            Text(logKey.devActive || logKey.test == .running ? FizzL10n.text("正在记录", "Recording") : FizzL10n.text("最近输出", "Latest output"))
                                .font(FizzTypography.body(.medium))
                        }
                    }
                }
            }
            .projectBentoInsets()
        }
        .scrollIndicators(.hidden)
        .fizzTracksScrollPastTop()
        .task(id: logKey) {
            let availability = await logKey.availability(project: project, actions: actions)
            if !Task.isCancelled { hasLogs = availability.dev || availability.test }
        }
        .task(id: project.path) {
            await store.refreshDoctor(for: project, scope: .focused, force: false)
        }
        .onChange(of: project.port) { previous, current in
            if previous == .running || current == .running {
                Task { await store.refreshDoctor(for: project, scope: .focused) }
            }
        }
        .onChange(of: installScriptStatus) {
            if installScriptStatus == .succeeded || installScriptStatus == .failed || installScriptStatus == .stopped {
                Task { await store.refreshDoctor(for: project, scope: .focused) }
            }
        }
    }

    private var trialSummary: some View {
        let run = ProjectTrialService.shared.runs[project.path]
        return Panel(title: FizzL10n.text("项目试跑", "Project trial run"), symbol: "project-trial", fillHeight: true) {
            row(.trial) {
                if let run {
                    FizzStatusDot(tint: ProjectRunFeedback.Phase(run.status).ink)
                    Text(verbatim: "\(run.choice.kind.rawValue) · \(run.summary)")
                        .font(FizzTypography.body(.medium)).lineLimit(1)
                } else {
                    Text(FizzL10n.text("尚无试跑结果", "No trial result yet"))
                        .foregroundStyle(FizzTheme.secondaryInk).font(FizzTypography.body)
                }
            }
        }
    }

    @ViewBuilder private func checks(_ report: DoctorProjectReport) -> some View {
        let count = store.doctorExemptions(for: project).count
        if !report.issues.isEmpty || count > 0 {
            Panel(title: FizzL10n.text("运行前体检", "Run checks"), symbol: "stethoscope") {
                VStack(spacing: 2) {
                    ForEach(report.issues) { issue in
                        row(.check(issue.id)) {
                            FizzStatusDot(tint: issue.severity == .critical ? FizzTheme.statusDanger : FizzTheme.statusWarning)
                            Text(issue.title(for: copyMode)).font(FizzTypography.body(.medium)).lineLimit(2)
                        }
                    }
                    row(.checkSettings) {
                        Text(FizzL10n.text("体检例外", "Check exemptions")).font(FizzTypography.body)
                        if count > 0 {
                            Text(Format.count(count)).font(FizzTypography.caption).foregroundStyle(FizzTheme.secondaryInk)
                        }
                    }
                }
            }
        }
    }

    private func row<Content: View>(_ service: ProjectServiceSelection, @ViewBuilder content: () -> Content) -> some View {
        let selection = ProjectInspectorSelection.service(service)
        return ProjectInspectRow(
            selected: inspector?.isSameSelection(as: selection) == true,
            originID: selection.id,
            action: { inspector = selection },
            content: content
        )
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
                Text(issue.detail).font(FizzTypography.body).textSelection(.enabled)
                doctorFixButton(issue: issue)
                DoctorAgentHandoff(project: project, issue: issue)
                if case .installDependencies(let command) = issue.fixAction,
                   let run = actions.installRun(for: project, command: command) {
                    ProjectInspectorCodeSurface(text: LogTailReader.tail(run.output), emptyText: run.script.command, height: 160)
                }
            } else if issueID != nil {
                Text(FizzL10n.text("当前体检未再发现此问题", "The latest check no longer reports this issue"))
                    .font(FizzTypography.body).foregroundStyle(FizzTheme.secondaryInk)
            } else {
                DoctorExemptionMenu(project: project)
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

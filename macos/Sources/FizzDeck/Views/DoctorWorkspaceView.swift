import SwiftUI

struct DoctorWorkspaceView: View {
    private enum Selection: Hashable {
        case projects
        case check(DoctorCheckCategory)
        case cleanup(DoctorCleanupCategory)

        var title: String {
            switch self {
            case .projects: FizzL10n.text("关注项目", "Focused projects")
            case .check(let category): category.title
            case .cleanup(let category): category.title
            }
        }
    }

    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @State private var scrolledPastTop = false
    @State private var selection: Selection?
    @State private var pendingInstallTarget: (project: RepoProject, command: String)?

    var body: some View {
        let focus = ProjectFocusPolicy.partition(projects: store.projects)
        let reports = store.doctorReports
        let checks = DoctorCheckGroup.build(focus, reports: reports)
        let cleanups = DoctorCleanupGroup.build(store.projects)
        let pending = focus.focused.count { !store.hasCompletedFocusedDoctor($0.id) }
        HStack(spacing: 0) {
            overview(focus: focus, checks: checks, cleanups: cleanups, pending: pending)
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            if let selection {
                inspector(selection, focus: focus, reports: reports, checks: checks, cleanups: cleanups, pending: pending)
                    .frame(width: ProjectInspectorLayoutPolicy.idealColumnWidth - FizzSpacing.page)
                    .padding([.vertical, .trailing], FizzSpacing.page)
            }
        }
        .task { await refreshAll(force: false) }
        .alert(FizzL10n.text("首次联网安装依赖确认", "Allow the first dependency download?"), isPresented: Binding(
            get: { pendingInstallTarget != nil }, set: { if !$0 { pendingInstallTarget = nil } }
        )) {
            Button(FizzL10n.text("取消", "Cancel"), role: .cancel) { pendingInstallTarget = nil }
            Button(FizzL10n.text("确认安装", "Install")) {
                guard let target = pendingInstallTarget else { return }
                pendingInstallTarget = nil
                DoctorPreferences.setConfirmedFirstInstall(true)
                actions.runInstallDependencies(command: target.command, for: target.project, store: store)
                store.openProject(target.project, tab: .run)
            }
        } message: {
            if let target = pendingInstallTarget {
                Text(FizzL10n.text("FizzDeck 会在「\(target.project.displayName)」中运行 `\(target.command)`，联网下载依赖。你可以在运行页查看日志或停止安装。以后安装时不再询问。", "FizzDeck will run \(target.command) in “\(target.project.displayName)” and download dependencies. Use the Run tab to view logs or stop the install. FizzDeck won’t ask again for dependency installs."))
            }
        }
    }

    private func overview(focus: FocusPartition, checks: [DoctorCheckCategory: [DoctorCheckGroup.Entry]],
                          cleanups: [DoctorCleanupGroup], pending: Int) -> some View {
        GeometryReader { viewport in
            let wide = viewport.size.width - 2 * FizzSpacing.page >= 680
            let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
                              : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                        header
                        DeveloperPortsPanel(wide: wide)
                        DoctorLocalEnvironment(wide: wide) { proxy.scrollTo("doctor-cleanup", anchor: .top) }
                        layout {
                            projectChecks(focus: focus, checks: checks, pending: pending)
                            DoctorCleanupPanel(groups: cleanups, selected: selectedCleanup, onSelect: { selection = .cleanup($0) })
                                .id("doctor-cleanup")
                        }
                    }
                    .padding(FizzSpacing.page)
                }
                .scrollIndicators(.hidden)
                .fizzTracksScrollPastTop()
                .overlay(alignment: .top) { FizzScrollTopHairline(visible: scrolledPastTop) }
            }
        }
        .onPreferenceChange(FizzScrollPastTopKey.self) { scrolledPastTop = $0 }
    }

    private var selectedCleanup: DoctorCleanupCategory? {
        if case .cleanup(let category) = selection { return category }
        return nil
    }

    private var header: some View {
        FizzPageHeader(title: FizzL10n.text("体检", "Doctor"), subtitle: store.lastDoctorCheckAt.map {
            FizzL10n.text("上次检查 \(Format.relative($0))", "Last checked \(Format.relative($0))")
        } ?? FizzL10n.text("本机与关注项目", "Your Mac and focused projects")) {
            FizzActionButton(title: store.isRunningDoctor ? FizzL10n.text("检查中…", "Checking…") : FizzL10n.text("重新检查", "Check again"),
                             symbol: "arrow.clockwise", prominence: .primary, keyboardNavigation: true) {
                Task { await refreshAll(force: true) }
            }
            .disabled(store.isRunningDoctor)
        }
    }

    private func projectChecks(focus: FocusPartition, checks: [DoctorCheckCategory: [DoctorCheckGroup.Entry]], pending: Int) -> some View {
        Panel(title: FizzL10n.text("项目体检", "Project checks"), symbol: "stethoscope", fillHeight: true) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(DoctorCheckCategory.allCases) { category in
                    let entries = checks[category] ?? []
                    let severity = entries.map(\.severity).min()
                    let status = entries.isEmpty ? emptyCheckStatus(focus: focus, pending: pending) : projectCount(entries.count)
                    if category != .runtime { FizzSectionDivider() }
                    DoctorOverviewRow(title: category.title, symbol: category.symbol, value: status,
                                      tint: severity.map(severityColor), selected: selection == .check(category)) {
                        selection = .check(category)
                    }
                }
            }
        } accessory: {
            if !focus.focused.isEmpty || focus.overflowActiveCount > 0 {
                FizzActionButton(title: FizzL10n.text("关注项目 \(focus.focused.count)", "Focused: \(focus.focused.count)"), height: .compact) {
                    selection = .projects
                }
            }
        }
    }

    private func inspector(_ selection: Selection, focus: FocusPartition, reports: [String: DoctorProjectReport],
                           checks: [DoctorCheckCategory: [DoctorCheckGroup.Entry]], cleanups: [DoctorCleanupGroup], pending: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(selection.title).font(FizzTypography.sectionTitle).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                FizzIconButton(title: FizzL10n.text("关闭详情", "Close details"), symbol: "xmark", height: .compact) {
                    self.selection = nil
                }
                .keyboardShortcut(.cancelAction)
            }
            .padding(FizzSpacing.panel)
            FizzSectionDivider()
            ScrollView {
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    switch selection {
                    case .projects:
                        focusedProjects(focus, reports: reports)
                    case .check(let category):
                        let entries = checks[category] ?? []
                        if entries.isEmpty {
                            Text(emptyCheckStatus(focus: focus, pending: pending)).foregroundStyle(.secondary)
                        }
                        ForEach(entries) { entry in checkDetails(entry) }
                    case .cleanup(let category):
                        DoctorCleanupDetails(category: category, projects: cleanups.first { $0.id == category }?.projects ?? [])
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(FizzSpacing.panel)
            }
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.top, for: .sizeChanges)
            .id(selection)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: FizzRadius.panel))
        .overlay {
            RoundedRectangle(cornerRadius: FizzRadius.panel)
                .strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
                .allowsHitTesting(false)
        }
    }

    private func focusedProjects(_ focus: FocusPartition, reports: [String: DoctorProjectReport]) -> some View {
        Group {
            ForEach(focus.focused) { entry in
                let count = reports[entry.id]?.actionableCount ?? 0
                let issueCount = FizzL10n.text("\(count) 项待处理", "\(SessionSummaryText.englishCount(count, "finding"))")
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    projectIdentity(entry.project, subtitle: count > 0 ? issueCount : emptyCheckStatus(focus: focus, pending: store.hasCompletedFocusedDoctor(entry.id) ? 0 : 1))
                    HStack(spacing: 6) {
                        DoctorTrialMenu(project: entry.project)
                        DoctorExemptionMenu(project: entry.project)
                        Spacer(minLength: 0)
                        FizzActionButton(title: FizzL10n.text("运行页", "Run tab"), height: .compact) { store.openProject(entry.project, tab: .run) }
                    }
                }
                .fizzSubcard()
            }
            if focus.overflowActiveCount > 0 {
                Text(FizzL10n.text("另有 \(focus.overflowActiveCount) 个近期活跃项目", "\(SessionSummaryText.englishCount(focus.overflowActiveCount, "other active project"))"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
                FizzActionButton(title: FizzL10n.text("查看项目库", "Open library"), height: .compact) { store.openLibrary() }
            }
        }
    }

    private func checkDetails(_ entry: DoctorCheckGroup.Entry) -> some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            HStack {
                projectIdentity(entry.project, subtitle: entry.id)
                if entry.idle {
                    Text(FizzL10n.text("闲置", "Idle")).font(FizzTypography.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                DoctorExemptionMenu(project: entry.project)
            }
            ForEach(entry.issues) { issue in
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    FizzReceiptSlot(trigger: issue.id) {
                        DiagnosticSlip(severity: issue.severity, fileCount: issue.matchedFileCount) {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(alignment: .firstTextBaseline, spacing: 5) {
                                    FizzIcon(.sm, symbol: issue.severity == .critical ? "exclamationmark.circle.fill" : "exclamationmark.triangle",
                                             ink: severityColor(issue.severity)).accessibilityHidden(true)
                                    Text(issue.title(for: copyMode)).font(FizzTypography.body(.medium))
                                }
                                Text(issue.detail).font(FizzTypography.caption).foregroundStyle(.secondary).textSelection(.enabled)
                                if let fix = issue.fixAction {
                                    issueQuickButton(fix: fix, for: entry.project)
                                } else if issue.kind == .cloudBehind {
                                    FizzActionButton(title: FizzL10n.text("查看版本", "View versions"), height: .compact) {
                                        store.openProject(entry.project, tab: .version)
                                    }
                                }
                            }
                        }
                    }
                    DoctorAgentHandoff(project: entry.project, issue: issue)
                }
            }
        }
        .fizzSubcard()
    }

    private func projectIdentity(_ project: RepoProject, subtitle: String) -> some View {
        HStack(spacing: FizzSpacing.row) {
            ProjectBadgeIcon(project: project, size: 22, framed: false)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: project.displayName).font(FizzTypography.cardTitle).lineLimit(1)
                Text(verbatim: subtitle).font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
        }
        .help(project.path)
    }

    private func emptyCheckStatus(focus: FocusPartition, pending: Int) -> String {
        if focus.focused.isEmpty { return FizzL10n.text("暂无关注项目", "No focused projects") }
        if pending > 0 { return FizzL10n.text("待检查 \(pending)", "Pending: \(pending)") }
        return FizzL10n.text("未发现问题", "No findings")
    }

    private func projectCount(_ count: Int) -> String {
        FizzL10n.text("\(count) 个项目", SessionSummaryText.englishCount(count, "project"))
    }

    private func checkScope(for project: RepoProject) -> DoctorCheckScope {
        ProjectFocusPolicy.partition(projects: store.projects).focusedPaths.contains(project.path) ? .focused : .idle
    }

    private func refreshAll(force: Bool) async {
        await store.refreshMachineEnvironment(force: force)
        await store.refreshDoctorForFocused(includeIdle: true, force: force)
    }

    private func severityColor(_ severity: DoctorSeverity) -> Color {
        switch severity {
        case .critical: FizzTheme.statusDanger
        case .warning: FizzTheme.statusWarning
        case .healthy: FizzTheme.statusSuccess
        }
    }

    @ViewBuilder
    private func issueQuickButton(fix: DoctorFixAction, for project: RepoProject) -> some View {
        switch fix {
        case .installDependencies(let command):
            let isInstalling = actions.installRun(for: project, command: command)?.status == .running
            FizzActionButton(title: isInstalling ? FizzL10n.text("查看安装", "View install") : FizzL10n.text("安装依赖", "Install dependencies"), height: .compact) {
                if isInstalling {
                    store.openProject(project, tab: .run)
                } else if DoctorPreferences.hasConfirmedFirstInstall() {
                    actions.runInstallDependencies(command: command, for: project, store: store)
                    store.openProject(project, tab: .run)
                } else {
                    pendingInstallTarget = (project, command)
                }
            }
        case .createEnvFromExample:
            FizzActionButton(title: FizzL10n.text("生成 .env", "Create .env"), height: .compact) {
                Task {
                    if let url = DoctorService.createEnvFromExample(in: URL(fileURLWithPath: project.path)) {
                        SystemActions.open(url.path)
                        ToastCenter.shared.show(FizzL10n.text("已根据模板生成 .env", "Created .env from the template"), symbol: "doc.badge.plus", tint: FizzTheme.statusSuccess)
                    }
                    await store.refreshDoctor(for: project, scope: checkScope(for: project))
                }
            }
        case .addEnvToGitignore:
            FizzActionButton(title: FizzL10n.text("加入忽略", "Ignore .env"), height: .compact) {
                Task {
                    if LightweightProjectCheckService.addEnvFilesToGitignore(in: URL(fileURLWithPath: project.path)) {
                        ToastCenter.shared.show(FizzL10n.text("已把 .env 加入忽略列表", "Added .env to the ignore list"), symbol: "checkmark.shield.fill", tint: FizzTheme.statusSuccess)
                    }
                    await store.refreshGit(for: project.path)
                    await store.refreshDoctor(for: project, scope: checkScope(for: project))
                }
            }
        case .initGitRepository:
            EnableVersionProtectionButton(project: project)
        case .resolvePortConflict:
            FizzActionButton(title: FizzL10n.text("去处理", "Review"), height: .compact) {
                store.openProject(project, tab: .run)
            }
        case .inspectTrackedSecrets:
            FizzActionButton(title: FizzL10n.text("去处理", "Review"), height: .compact) {
                store.openProject(project, tab: .version)
            }
        case .copyShellCommand(let command):
            FizzActionButton(title: FizzL10n.text("复制切换命令", "Copy command"), height: .compact) {
                SystemActions.copy(
                    command,
                    feedback: FizzL10n.text("运行版本切换命令已复制", "Copied runtime switch command"),
                    microViz: .compact(state: .done)
                )
            }
            .accessibilityLabel(FizzL10n.text("复制运行时版本切换命令", "Copy the command to switch runtime versions"))
        }
    }

}

private struct DiagnosticSlip<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.fizzInReceiptSlot) private var inReceiptSlot
    let severity: DoctorSeverity
    let fileCount: Int
    let content: Content

    init(severity: DoctorSeverity, fileCount: Int, @ViewBuilder content: () -> Content) {
        self.severity = severity
        self.fileCount = fileCount
        self.content = content()
    }

    private var stripe: Color {
        switch severity {
        case .critical: FizzTheme.statusDanger
        case .warning: FizzTheme.statusWarning
        case .healthy: FizzTheme.statusSuccess
        }
    }

    var body: some View {
        let shape = FizzSlottedCardShape(inReceiptSlot: inReceiptSlot)
        VStack(alignment: .leading, spacing: 0) {
            stripe.frame(height: 2)
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                if fileCount > 0 {
                    Text(FizzL10n.text(
                        "命中 \(fileCount) 个文件",
                        SessionSummaryText.englishCount(fileCount, "file")
                    ))
                    .font(FizzTypography.micro)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.trailing, 28)
                }
                content
            }
            .padding(FizzSpacing.card)
        }
        .background(FizzTheme.cardFill, in: shape)
        .overlay(alignment: .topTrailing) {
            FizzLogo(size: 32)
                .offset(x: 10, y: -8)
                .opacity(colorScheme == .dark ? 0.11 : 0.08)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .clipShape(shape)
        .modifier(FizzSlottedCardOutline(shape: shape))
    }
}

struct DoctorOverviewRow: View {
    let title: String
    let symbol: String
    let value: String
    var detail: String? = nil
    var tint: Color? = nil
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: FizzSpacing.row) {
                FizzIcon(.sm, symbol: symbol, ink: tint)
                    .frame(width: 16).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(FizzTypography.body(.medium))
                    if let detail { Text(detail).font(FizzTypography.caption).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 4)
                Text(value).font(FizzTypography.caption(.medium)).foregroundStyle(.secondary)
                FizzIcon(.xs, symbol: "chevron.right").accessibilityHidden(true)
            }
            .padding(.horizontal, 7).padding(.vertical, 8)
            .frame(minHeight: 37)
            .background(selected ? FizzTheme.selectedFill : .clear, in: RoundedRectangle(cornerRadius: FizzRadius.control))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).fizzKeyboardAction(action: action).fizzQuietFocus()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct DoctorExemptionMenu: View {
    @Environment(RepositoryStore.self) private var store
    let project: RepoProject

    var body: some View {
        let kinds = store.exemptibleIssues(for: project)
        if !kinds.isEmpty {
            FizzMenuButton(title: FizzL10n.text("\(project.displayName)的体检豁免", "Ignored checks for \(project.displayName)")) {
                DoctorExemptionItems(project: project, kinds: kinds)
            }
        }
    }
}

private struct DoctorExemptionItems: View {
    @Environment(RepositoryStore.self) private var store
    let project: RepoProject
    let kinds: [DoctorIssueKind]

    var body: some View {
        let exemptions = store.doctorExemptions(for: project)
        ForEach(kinds, id: \.self) { kind in
            let exempt = exemptions.contains(kind)
            Button(FizzL10n.text("\(exempt ? "恢复" : "忽略")：\(kind.exemptionTitle)", "\(exempt ? "Reinstate" : "Ignore"): \(kind.exemptionTitle)")) {
                store.setDoctorExemption(kind, exempt: !exempt, for: project)
            }
        }
    }
}

import AppKit
import SwiftUI

struct MenuBarLabel: View {
    let store: RepositoryStore
    let actions: ProjectActions

    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    private static let initialDate = Date()
    private static let statusLogo: NSImage? = {
        guard let image = FizzAsset.logo(for: .light)?.copy() as? NSImage, image.size.height > 0 else { return nil }
        image.size = NSSize(width: 16 * image.size.width / image.size.height, height: 16)
        image.isTemplate = true
        return image
    }()
    @State private var asOf = MenuBarLabel.initialDate

    static func nextExpiry(in projects: [RepoProject], mode: CopyMode, after asOf: Date,
                           preference: (RepoProject, ProjectAttentionKind) -> AttentionPreference?) -> Date? {
        var next: Date?
        func consider(_ date: Date?) {
            guard let date, date > asOf else { return }
            next = min(next ?? date, date)
        }
        for project in projects {
            if mode == .plain, let expiry = ProjectFocusPolicy.autoFocusExpiry(for: project) {
                consider(expiry.addingTimeInterval(1)) // Focus includes the cutoff itself.
            }
            for kind in ProjectAttentionKind.allCases where mode == .pro || kind.isCritical {
                if let rule = preference(project, kind), !rule.muted {
                    consider(rule.snoozedUntil)
                }
            }
        }
        return next
    }

    var body: some View {
        let focused = copyMode == .plain ? ProjectFocusPolicy.partition(projects: store.projects, now: asOf).focusedPaths : nil
        let count = menuBarAttentionCount(store, actions: actions, mode: copyMode, focusedPaths: focused, now: asOf)
        let deadline = Self.nextExpiry(in: store.projects, mode: copyMode, after: asOf, preference: store.attentionPreference)
        let pending = FizzL10n.text("待处理 \(count) 项", "\(count) pending")
        let description = [pending, MenuBarHandoff.shared.feedbackTitle].compactMap { $0 }.joined(separator: " · ")
        let badge = count > 0 ? count.formatted(.number.locale(FizzL10n.locale)) : nil
        let title = [badge, MenuBarHandoff.shared.feedbackBadge].compactMap { $0 }.joined(separator: " ")
        HStack(spacing: 4) {
            if let mark = Self.statusLogo {
                Image(nsImage: mark).renderingMode(.template)
            } else {
                Image(systemName: "bubble.left.and.bubble.right")
            }
            if !title.isEmpty {
                Text(verbatim: title).font(FizzTypography.caption(.semibold))
            }
        }
        .fixedSize()
        .foregroundStyle(.primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(FizzL10n.text("FizzDeck，\(description)", "FizzDeck, \(description)"))
        .help(description)
        .task(id: deadline) {
            guard let deadline else { return }
            do { try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow))) }
            catch { return }
            guard !Task.isCancelled else { return }
            asOf = max(deadline, Date())
        }
    }
}

@MainActor
private func menuBarAttentionCount(_ store: RepositoryStore, actions: ProjectActions, mode: CopyMode,
                                   focusedPaths: Set<String>?, now: Date) -> Int {
    let items = ProjectAttentionQueue.items(
        projects: store.projects, testRuns: actions.testRuns, focusedPaths: focusedPaths,
        copyMode: mode, doctorReports: store.doctorReports
    ).filter {
        (mode == .pro || $0.kind.isCritical) && !store.isAttentionSuppressed(for: $0.project, kind: $0.kind, at: now)
    }
    return MenuBarAttentionSummary.count(items: items)
}

struct MenuBarMenu: View {
    let store: RepositoryStore
    let actions: ProjectActions
    let requestUpdate: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain

    private var runningProjects: [RepoProject] {
        store.projects
            .filter { $0.port == .running }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    var body: some View {
        let now = Date()
        let partition = ProjectFocusPolicy.partition(projects: store.projects, now: now)
        let focused = MenuBarRemoteProject.top(in: partition, activeAIPaths: store.activeAIProjectPaths)
        let count = menuBarAttentionCount(store, actions: actions, mode: copyMode,
                                         focusedPaths: copyMode == .plain ? partition.focusedPaths : nil, now: now)
        let running = runningProjects

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button(action: showWorkbench) {
                    HStack(spacing: 6) {
                        FizzLogo(size: 16)
                            .accessibilityHidden(true)
                        Text("FizzDeck").font(FizzTypography.sectionTitle(.bold))
                        FizzIcon(.xs, symbol: "chevron.right", ink: FizzTheme.tertiaryInk)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 26).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fizzKeyboardAction(action: showWorkbench)
                .fizzQuietFocus()
                .accessibilityLabel(FizzL10n.text("打开 FizzDeck 工作台", "Open FizzDeck Workbench"))
                Spacer(minLength: 0)
                moreMenu(focused: focused, running: running)
            }
            .padding(.leading, 7)

            if !running.isEmpty {
                VStack(spacing: 2) {
                    ForEach(Array(running.prefix(3))) { project in
                        runningService(project)
                    }
                }
            }

            VStack(spacing: 8) {
                MenuBarCard(title: FizzL10n.text("接着做", "Pick up work"),
                            detail: focused.first?.title ?? FizzL10n.text("暂无关注项目", "No followed projects"),
                            symbol: "folder", id: "resume") {
                    if let first = focused.first {
                        store.openProject(first.project, tab: .progress)
                        presentMainWindow()
                    } else {
                        showWorkbench()
                    }
                }
                MenuBarCard(title: FizzCopy.attentionTitle(copyMode),
                            detail: count > 0 ? FizzL10n.text("\(count) 项待处理", "\(count) pending") : FizzL10n.text("暂无待处理", "Nothing pending"),
                            symbol: "bell", id: "attention", action: showWorkbench)
                MenuBarCard(title: FizzL10n.text("开发服务", "Dev services"),
                            detail: FizzL10n.text("\(running.count) 个项目运行中", "\(SessionSummaryText.englishCount(running.count, "project")) running"),
                            symbol: "terminal", id: "running") {
                    store.openLibrary(LibraryQuery(runningOnly: true))
                    presentMainWindow()
                }
                MenuBarCard(title: FizzCopy.statisticsNavTitle, detail: recapSummary(at: now),
                            symbol: "chart.bar.xaxis", id: "recap") {
                    store.openRecap()
                    presentMainWindow()
                }
            }

            VStack(spacing: 2) {
                command(FizzL10n.text("设置…", "Settings…"), id: "settings", shortcut: "⌘,") { showSettings() }
                    .keyboardShortcut(",", modifiers: .command)
                command(FizzL10n.text("检查更新…", "Check for Updates…"), id: "updates") { showSettings(checking: true) }
                FizzSectionDivider().padding(.horizontal, 7).padding(.vertical, 2)
                command(FizzL10n.text("退出 FizzDeck", "Quit FizzDeck"), id: "quit", shortcut: "⌘Q") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
            }
        }
        .padding(12)
        .frame(width: 300)
        .focusEffectDisabled()
    }

    private func runningService(_ project: RepoProject) -> some View {
        let name = SecretRedactor.redact(project.displayName).text
        let port = runningPort(project)
        let preview = actions.developmentLaunches[project.path]?.previewURL
        return HStack(spacing: 6) {
            Text(verbatim: name)
                .font(FizzTypography.caption)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            if let port {
                Text(verbatim: ":\(port)")
                    .font(FizzTypography.caption(.semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            HStack(spacing: 2) {
                FizzIconButton(title: FizzL10n.text("打开 \(name) 预览", "Preview \(name)"), symbol: "safari", height: .compact) {
                    Task { await actions.openDevelopmentPreview(for: project) }
                }
                .disabled(preview == nil)
                FizzIconButton(title: FizzL10n.text("停止 \(name)", "Stop \(name)"), symbol: "stop.fill", height: .compact) {
                    Task { await actions.stop(project, store: store, presentNotice: presentMainWindow) }
                }
            }
            .fixedSize()
        }
        .padding(.horizontal, 7)
        .frame(maxWidth: .infinity, minHeight: 26)
        .accessibilityElement(children: .contain)
    }

    private func runningPort(_ project: RepoProject) -> Int? {
        if let port = actions.developmentLaunches[project.path]?.port, (1...65_535).contains(port) { return port }
        if let port = project.run?.port, (1...65_535).contains(port) { return port }
        return nil
    }

    private func recapSummary(at now: Date) -> String {
        guard store.localSessionsLinked else { return FizzL10n.text("未关联本机对话", "Local conversations not linked") }
        guard !store.isLoadingLocalSessions else { return FizzL10n.text("正在索引本机对话…", "Indexing local conversations…") }
        let count = DashboardMetrics.weeklyConversationTotals(projects: store.projects, now: now).sessions
        return FizzL10n.text("近 7 天 \(count) 次对话", "Past 7 days: \(SessionSummaryText.englishCount(count, "conversation"))")
    }

    private func moreMenu(focused: [MenuBarRemoteProject], running: [RepoProject]) -> some View {
        Menu {
            if !focused.isEmpty {
                Section(FizzL10n.text("关注项目", "Followed projects")) {
                    ForEach(focused) { item in projectMenu(item) }
                }
            }
            Button(FizzL10n.text("查看全部体检", "Open Doctor")) {
                store.openCleanup()
                presentMainWindow()
            }
            if !running.isEmpty {
                Section(FizzL10n.text("正在运行的服务", "Running services")) {
                    ForEach(running) { project in
                        let name = SecretRedactor.redact(project.displayName).text
                        if let launch = actions.developmentLaunches[project.path], launch.previewURL != nil {
                            Button(FizzL10n.text("打开 \(name) 预览 · :\(launch.port)", "Preview \(name) · :\(launch.port)")) {
                                Task { await actions.openDevelopmentPreview(for: project) }
                            }
                        }
                        Button(FizzL10n.text("停止 \(name)…", "Stop \(name)…")) {
                            Task { await actions.stop(project, store: store, presentNotice: presentMainWindow) }
                        }
                    }
                }
            }
        } label: {
            FizzIcon(.md, symbol: "ellipsis", ink: FizzTheme.secondaryInk)
                .frame(width: 29, height: 26)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .accessibilityLabel(FizzL10n.text("更多操作", "More actions"))
        .accessibilityIdentifier("menu-bar.more")
    }

    private func command(_ title: String, id: String, shortcut: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(FizzTypography.body)
                Spacer(minLength: 8)
                if let shortcut {
                    Text(verbatim: shortcut).font(FizzTypography.caption)
                        .foregroundStyle(FizzTheme.tertiaryInk).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 8).frame(minHeight: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: action)
        .fizzQuietFocus()
        .accessibilityIdentifier("menu-bar.\(id)")
    }

    private func showWorkbench() {
        store.openDashboard()
        presentMainWindow()
    }

    private func showSettings(checking: Bool = false) {
        if checking { requestUpdate() }
        dismiss()
        NSApp.activate(ignoringOtherApps: true)
        openSettings()
    }

    private func projectMenu(_ item: MenuBarRemoteProject) -> some View {
        let project = item.project
        return Menu(item.title) {
            if let session = item.resumableSession {
                Button(FizzL10n.text("继续最近会话 · \(HomeDashboardModel.toolTitle(session.tool))", "Resume latest session · \(HomeDashboardModel.toolTitle(session.tool))")) {
                    resume(session, for: project)
                }
            } else {
                Text(FizzL10n.text("暂无可恢复会话", "No session to resume"))
            }
            Button(FizzL10n.text("复制接力卡", "Copy handoff card")) {
                MenuBarHandoff.shared.copy(project, copyMode: copyMode, actions: actions)
            }
            Menu(FizzL10n.text("其他接力卡", "Other handoff cards")) {
                ForEach([HandoffCardScenario.fixError, .notes], id: \.self) { scenario in
                    Button(scenario.title) {
                        MenuBarHandoff.shared.copy(project, scenario: scenario, copyMode: copyMode, actions: actions)
                    }
                }
            }
            Divider()
            Button(FizzL10n.text("打开项目", "Open project")) {
                store.openProject(project)
                presentMainWindow()
            }
            Button(FizzL10n.text("查看体检", "View Doctor")) {
                store.openProject(project, tab: .run)
                presentMainWindow()
            }
            if let mark = MenuBarSnapshotMarkPolicy.latestCandidate(in: store.marks(for: project.path)) {
                Button(FizzL10n.text("看最近一次对话改了什么", "See what changed in the last conversation")) {
                    openRecentMark(mark, for: project)
                }
            }
        }
    }

    private func resume(_ session: SessionRecord, for project: RepoProject) {
        Task {
            let result = await SessionResumeService.resume(
                session: session,
                projectPath: project.path,
                preferredTarget: .cli
            )
            if !result.success {
                await LocalNotifications.send(
                    title: FizzL10n.text("会话恢复失败", "Couldn’t resume session"),
                    body: SecretRedactor.redact("\(project.displayName) · \(result.message)").text,
                    projectPath: project.path,
                    tab: .progress
                )
            }
        }
    }

    private func openRecentMark(_ mark: SessionMark, for project: RepoProject) {
        Task {
            let isAvailable = await SessionMarkService.isAvailable(
                mark,
                in: URL(fileURLWithPath: project.path)
            )
            guard isAvailable else {
                ToastCenter.shared.show(
                    FizzL10n.text("这次对话的改动已经找不到了", "Changes from this conversation are no longer available"),
                    symbol: "exclamationmark.triangle.fill",
                    tint: FizzTheme.statusWarning,
                    subtitle: FizzL10n.text("标记可能已被 Git 清理，可以打开进度页看当时的记录", "Git may have removed the snapshot. Open Progress to view the record.")
                )
                return
            }
            store.openProjectDiff(project: project, markID: mark.id)
            presentMainWindow()
        }
    }

    private func presentMainWindow() {
        dismiss()
        if let window = NSApp.windows.first(where: {
            $0.canBecomeMain && $0.title == "FizzDeck"
        }) {
            window.deminiaturize(nil)
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct MenuBarRemoteProject: Identifiable {
    let project: RepoProject
    let isAIActive: Bool
    private let lastConversationAt: Date?

    var id: String { project.path }
    var title: String {
        let suffix = isAIActive ? FizzL10n.text(" · AI 活跃", " · AI active") : ""
        let name = SecretRedactor.redact(project.displayName).text
        let limit = 30 - suffix.count
        return (name.count > limit ? String(name.prefix(limit - 1)) + "…" : name) + suffix
    }

    var resumableSession: SessionRecord? {
        project.sessions.recentSessions.lazy.filter {
            DetectedTool(rawValue: $0.tool)?.supportsResume == true && $0.resumeCommand != nil
        }.min {
            $0.modified == $1.modified ? $0.stableID < $1.stableID : $0.modified > $1.modified
        }
    }

    static func top(in partition: FocusPartition, activeAIPaths: Set<String>) -> [Self] {
        let ranked = partition.focused.map { entry in
            let project = entry.project
            let latest = project.sessions.recentSessions.lazy.filter { $0.kind == .conversation }.map(\.modified).max()
            return Self(project: project, isAIActive: activeAIPaths.contains(project.path), lastConversationAt: latest)
        }.sorted { lhs, rhs in
            if lhs.isAIActive != rhs.isAIActive { return lhs.isAIActive }
            if lhs.lastConversationAt != rhs.lastConversationAt {
                guard let left = lhs.lastConversationAt else { return false }
                guard let right = rhs.lastConversationAt else { return true }
                return left > right
            }
            let order = lhs.project.displayName.localizedStandardCompare(rhs.project.displayName)
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
        return Array(ranked.prefix(3))
    }
}

@MainActor
final class MenuBarHandoff {
    static let shared = MenuBarHandoff()
    let feedback = ToastCenter()
    private var lastCopySucceeded = false

    private var copyTitle: String {
        lastCopySucceeded ? FizzL10n.text("接力卡已复制", "Handoff card copied") : FizzL10n.text("复制失败", "Copy failed")
    }

    var feedbackTitle: String? { feedback.current == nil ? nil : copyTitle }
    var feedbackBadge: String? {
        guard feedback.current != nil else { return nil }
        return lastCopySucceeded ? FizzL10n.text("已复制", "Copied") : FizzL10n.text("复制失败", "Copy failed")
    }

    func copy(
        _ project: RepoProject, scenario: HandoffCardScenario = .resume, copyMode: CopyMode, actions: ProjectActions,
        write: (String) -> Bool = SystemActions.writeClipboard
    ) {
        let failure = scenario == .fixError ? HandoffCardBuilder.managedFailure(for: project, actions: actions) : nil
        let card = HandoffCardBuilder.build(project: project, scenario: scenario, copyMode: copyMode, localFailure: failure)
        let copied = write(card.markdown)
        lastCopySucceeded = copied
        feedback.dismiss()
        feedback.show(copyTitle,
                      symbol: copied ? "doc.on.clipboard.fill" : "xmark.circle", duration: 3)
    }
}

private struct MenuBarCard: View {
    @State private var hovering = false

    let title: String
    let detail: String
    let symbol: String
    let id: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                FizzIcon(.lg, symbol: symbol, ink: FizzTheme.secondaryInk)
                    .frame(width: 36, height: 36)
                    .background(FizzTheme.selectedFill, in: .rect(cornerRadius: FizzRadius.inset))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(FizzTypography.sectionTitle)
                    Text(verbatim: detail).font(FizzTypography.caption).foregroundStyle(FizzTheme.secondaryInk)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                FizzIcon(.xs, symbol: "chevron.right", ink: FizzTheme.tertiaryInk)
                    .accessibilityHidden(true)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FizzTheme.elevatedFill.opacity(hovering ? 1 : 0.94), in: .rect(cornerRadius: FizzRadius.card))
            .contentShape(.rect(cornerRadius: FizzRadius.card))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .fizzKeyboardAction(action: action)
        .fizzQuietFocus(radius: FizzRadius.card)
        .accessibilityLabel(title)
        .accessibilityValue(detail)
        .accessibilityIdentifier("menu-bar.\(id)")
    }
}

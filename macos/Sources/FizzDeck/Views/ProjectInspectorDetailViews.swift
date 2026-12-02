import SwiftUI

struct ProjectFileInspector: View {
    let project: RepoProject
    let change: GitChange
    let onGitChanged: () async -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @State private var currentChange: GitChange
    @State private var diff: GitFileDiff?
    @State private var loadingDiff = true
    @State private var working = false

    init(project: RepoProject, change: GitChange, onGitChanged: @escaping () async -> Void) {
        self.project = project
        self.change = change
        self.onGitChanged = onGitChanged
        _currentChange = State(initialValue: change)
    }

    private var directory: URL {
        URL(fileURLWithPath: project.path)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            ProjectInspectorCard(
                title: FizzL10n.text("文件", "File"),
                symbol: "doc.text"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    ProjectInspectorFileName(path: currentChange.path)
                        .font(FizzTypography.mono)
                        .textSelection(.enabled)

                    HStack(spacing: 6) {
                        TagChip(
                            text: currentChange.displayCode,
                            tint: codeColor(currentChange),
                            compact: true
                        )
                        if currentChange.hasStagedChanges {
                            TagChip(
                                text: FizzL10n.text("已暂存", copyMode == .plain ? "Selected" : "Staged"),
                                tint: .secondary,
                                compact: true
                            )
                        }
                        if currentChange.hasUnstagedChanges {
                            TagChip(
                                text: FizzL10n.text("未暂存", copyMode == .plain ? "Not selected" : "Unstaged"),
                                tint: .secondary,
                                compact: true
                            )
                        }
                    }

                    if let original = currentChange.originalPath {
                        ProjectInspectorFactRow(
                            label: FizzL10n.text("原路径", "Original path"),
                            value: original,
                            mono: true
                        )
                    }
                }
            }

            ProjectInspectorCard(
                title: FizzL10n.text("操作", "Actions"),
                symbol: "cursorarrow.click.2"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    if currentChange.hasUnstagedChanges {
                        FizzActionButton(
                            title: FizzL10n.text("暂存这个文件", copyMode == .plain ? "Select this file" : "Stage this file"),
                            symbol: "plus",
                            prominence: .primary,
                            fullWidth: true
                        ) {
                            performWrite(
                                FizzL10n.text("暂存 \(currentChange.path)", copyMode == .plain ? "Selected \(currentChange.path)" : "Staged \(currentChange.path)")
                            ) {
                                await GitService.stage([currentChange.path], in: directory)
                            }
                        }
                    }

                    if currentChange.hasStagedChanges {
                        FizzActionButton(
                            title: FizzL10n.text("取消暂存", copyMode == .plain ? "Deselect this file" : "Unstage this file"),
                            symbol: "minus",
                            fullWidth: true
                        ) {
                            performWrite(
                                FizzL10n.text("取消暂存 \(currentChange.path)", copyMode == .plain ? "Deselected \(currentChange.path)" : "Unstaged \(currentChange.path)")
                            ) {
                                await GitService.unstage([currentChange.path], in: directory)
                            }
                        }
                    }

                    HStack(spacing: FizzSpacing.row) {
                        FizzActionButton(
                            title: FizzL10n.text("复制路径", "Copy path"),
                            symbol: "doc.on.doc",
                            height: .compact,
                            fullWidth: true
                        ) {
                            SystemActions.copy("\(project.path)/\(currentChange.path)", feedback: nil)
                        }

                        RelatedSessionsButton(project: project, file: currentChange.path, compact: true)
                    }
                }
                .disabled(working)
            }

            ProjectInspectorCard(
                title: FizzL10n.text("改动", "Changes"),
                symbol: "plus.forwardslash.minus"
            ) {
                diffContent
            }
        }
        .task(id: currentChange.id) {
            await loadDiff()
        }
    }

    @ViewBuilder
    private var diffContent: some View {
        if loadingDiff {
            HStack(spacing: 7) {
                ProgressView()
                    .controlSize(.mini)
                Text(FizzL10n.text("读取 Diff…", "Loading diff…"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
            }
        } else if let diff {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                HStack(spacing: 6) {
                    TagChip(text: "+\(diff.additions)", tint: FizzTheme.statusSuccess, compact: true)
                    TagChip(text: "-\(diff.deletions)", tint: FizzTheme.statusDanger, compact: true)
                    if diff.truncated {
                        TagChip(text: FizzL10n.text("已截断", "Truncated"), tint: .secondary, compact: true)
                    }
                    Spacer(minLength: 0)
                }

                if let note = diff.note {
                    Text(note)
                        .font(FizzTypography.caption)
                        .foregroundStyle(.secondary)
                }

                if diff.isEmpty {
                    Text(FizzL10n.text("没有可显示的文本差异", "No textual diff to show"))
                        .font(FizzTypography.body)
                        .foregroundStyle(.secondary)
                } else {
                    ScrollView(.vertical) {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(diff.sections) { section in
                                Text(section.title)
                                    .font(FizzTypography.micro(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(FizzTheme.mutedFill)

                                ForEach(section.lines) { line in
                                    GitDiffLineRow(line: line)
                                }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .frame(height: 360)
                    .background(
                        FizzTheme.recessedFill,
                        in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous)
                            .strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
                    }
                }
            }
        } else {
            Text(FizzL10n.text("暂时无法读取这个文件的变化", "Couldn’t read this file’s changes"))
                .font(FizzTypography.body)
                .foregroundStyle(.secondary)
        }
    }

    private func loadDiff() async {
        loadingDiff = true
        let value = await GitService.fileDiff(for: currentChange, in: directory)
        guard !Task.isCancelled else { return }
        diff = value
        loadingDiff = false
    }

    private func performWrite(_ title: String, action: @escaping () async -> GitActionResult) {
        guard !working else { return }
        working = true
        Task {
            let result = await action()
            if result.succeeded,
               let refreshed = await GitService.changes(directory).first(where: { $0.path == currentChange.path }) {
                currentChange = refreshed
            }
            await onGitChanged()
            if result.succeeded {
                ToastCenter.shared.show(
                    title,
                    symbol: "checkmark.circle.fill",
                    tint: FizzTheme.statusSuccess,
                    microViz: .compact(state: .done)
                )
            } else {
                ToastCenter.shared.show(
                    result.message,
                    symbol: "exclamationmark.triangle.fill",
                    tint: FizzTheme.statusWarning
                )
            }
            await loadDiff()
            working = false
        }
    }

    private func codeColor(_ change: GitChange) -> Color {
        if change.untracked || change.conflicted || change.isDeleted {
            return change.untracked ? .secondary : FizzTheme.statusDanger
        }
        if change.displayCode.contains("A") { return FizzTheme.statusSuccess }
        if change.displayCode.contains("M") { return FizzTheme.statusWarning }
        return .secondary
    }
}

struct ProjectBranchInspector: View {
    let project: RepoProject
    let branch: BranchInfo
    let remote: String?
    let onGitChanged: () async -> Void

    @State private var working = false
    @State private var confirmingDirtySwitch = false

    private var directory: URL {
        URL(fileURLWithPath: project.path)
    }

    private var isCurrent: Bool {
        branch.name == project.branch
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            ProjectInspectorCard(
                title: FizzL10n.text("分支", "Branch"),
                symbol: "arrow.triangle.branch"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    HStack(spacing: 6) {
                        Text(verbatim: branch.name)
                            .font(FizzTypography.mono(.semibold))
                            .textSelection(.enabled)
                        if isCurrent {
                            TagChip(
                                text: FizzL10n.text("当前", "Current"),
                                tint: FizzTheme.statusSuccess,
                                compact: true
                            )
                        }
                    }
                    ProjectInspectorFactRow(
                        label: FizzL10n.text("上游", "Upstream"),
                        value: branch.upstream ?? "—",
                        mono: true
                    )
                    ProjectInspectorFactRow(
                        label: FizzL10n.text("最近提交时间", "Latest commit time"),
                        value: branch.date
                    )
                }
            }

            ProjectInspectorCard(
                title: FizzL10n.text("操作", "Actions"),
                symbol: "cursorarrow.click.2"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    FizzActionButton(
                        title: isCurrent
                            ? FizzL10n.text("正在使用", "Currently checked out")
                            : FizzL10n.text("切换到此分支", "Switch to this branch"),
                        symbol: "arrow.left.arrow.right",
                        prominence: isCurrent ? .secondary : .primary,
                        fullWidth: true
                    ) {
                        requestSwitch()
                    }
                    .disabled(isCurrent || working)

                    HStack(spacing: FizzSpacing.row) {
                        FizzActionButton(
                            title: FizzL10n.text("复制分支名", "Copy branch name"),
                            symbol: "doc.on.doc",
                            height: .compact,
                            fullWidth: true
                        ) {
                            SystemActions.copy(branch.name, feedback: nil)
                        }

                        if let remote {
                            FizzActionButton(
                                title: FizzL10n.text("复制远程", "Copy remote"),
                                symbol: "network",
                                height: .compact,
                                fullWidth: true
                            ) {
                                SystemActions.copy(remote, feedback: nil)
                            }
                        }
                    }
                }
            }
        }
        .alert(
            FizzL10n.text("切换分支？", "Switch branches?"),
            isPresented: $confirmingDirtySwitch
        ) {
            Button(FizzL10n.text("取消", "Cancel"), role: .cancel) {}
            Button(FizzL10n.text("继续切换", "Switch branch")) {
                switchBranch()
            }
        } message: {
            Text(FizzL10n.text(
                "当前有未提交改动。Git 会尝试保留改动；如果与目标分支冲突，切换会停止并保留现场。",
                "Git will try to keep your uncommitted changes. If they conflict with the target branch, the switch will stop and keep them in place."
            ))
        }
    }

    private func requestSwitch() {
        if project.dirtyCount > 0 {
            confirmingDirtySwitch = true
        } else {
            switchBranch()
        }
    }

    private func switchBranch() {
        guard !working, !isCurrent else { return }
        working = true
        Task {
            let result = await GitService.switchBranch(branch.name, in: directory)
            await onGitChanged()
            ToastCenter.shared.show(
                result.message,
                symbol: result.succeeded ? "arrow.triangle.branch" : "exclamationmark.triangle.fill",
                tint: result.succeeded ? FizzTheme.statusSuccess : FizzTheme.statusWarning
            )
            working = false
        }
    }
}

struct ProjectCommitInspector: View {
    let project: RepoProject
    let commit: Commit
    let remote: String?

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            ProjectInspectorCard(
                title: FizzL10n.text("提交", "Commit"),
                symbol: "clock.arrow.circlepath"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    Text(commit.subject)
                        .font(FizzTypography.body(.medium))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(verbatim: commit.hash)
                        .font(FizzTypography.mono)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)

                    FizzSectionDivider()

                    ProjectInspectorFactRow(
                        label: FizzL10n.text("作者", "Author"),
                        value: commit.author
                    )
                    ProjectInspectorFactRow(
                        label: FizzL10n.text("时间", "Time"),
                        value: commit.date.map(commitDate) ?? "—"
                    )
                }
            }

            ProjectInspectorCard(
                title: FizzL10n.text("操作", "Actions"),
                symbol: "cursorarrow.click.2"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    if let url = commitURL {
                        FizzActionButton(
                            title: FizzL10n.text("在浏览器查看", "View on remote"),
                            symbol: "arrow.up.right.square",
                            prominence: .primary,
                            fullWidth: true
                        ) {
                            SystemActions.openURL(url.absoluteString)
                        }
                    }

                    HStack(spacing: FizzSpacing.row) {
                        FizzActionButton(
                            title: FizzL10n.text("复制哈希", "Copy hash"),
                            symbol: "number",
                            height: .compact,
                            fullWidth: true
                        ) {
                            SystemActions.copy(commit.hash, feedback: nil)
                        }
                        FizzActionButton(
                            title: FizzL10n.text("复制说明", "Copy message"),
                            symbol: "doc.on.doc",
                            height: .compact,
                            fullWidth: true
                        ) {
                            SystemActions.copy(commit.subject, feedback: nil)
                        }
                    }
                }
            }
        }
    }

    private var commitURL: URL? {
        guard let remote,
              let base = GitRemote(raw: remote)?.webURL
        else { return nil }
        return base
            .appendingPathComponent("commit")
            .appendingPathComponent(commit.hash)
    }

    private func commitDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = FizzL10n.locale
        formatter.dateFormat = FizzL10n.text("M 月 d 日 HH:mm", "MMM d, HH:mm")
        return formatter.string(from: date)
    }
}

struct ProjectSessionInspector: View {
    let project: RepoProject
    let session: SessionRecord
    let onGitChanged: () async -> Void
    let onOpenProject: (() -> Void)?
    var onSelect: ((ProjectInspectorSelection) -> Void)? = nil

    @Environment(RepositoryStore.self) private var store
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @AppStorage(SummaryPreferences.enabledKey) private var aiSummaryEnabled = false
    @State private var summaryEngine = SummaryEngine.shared
    @State private var resuming = false
    @State private var markAvailable: Bool?
    @State private var restoreMark: SessionMark?
    @State private var restoreFile: String?

    private var directory: URL {
        URL(fileURLWithPath: project.path)
    }

    private var toolTitle: String {
        HomeDashboardModel.toolTitle(session.tool)
    }

    private var mark: SessionMark? {
        store.preferredMark(for: session, in: project)
    }

    private var live: Bool { store.activeAISessionIDs.contains(session.stableID) }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            sessionSummary
            ProjectInspectorCard(
                title: FizzL10n.text("会话", "Session"),
                symbol: "bubble.left.and.bubble.right"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    HStack(spacing: 6) {
                        ConversationSessionIcon(record: session)
                        Text(verbatim: toolTitle)
                            .font(FizzTypography.caption(.medium))
                            .lineLimit(1)
                        if live {
                            RunningPulseDot()
                            Text(FizzL10n.text("进行中", "Active"))
                                .font(FizzTypography.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        } else if session.endedWithError {
                            TagChip(
                                text: FizzL10n.text("报错结束", "Failed"),
                                tint: FizzTheme.statusWarning,
                                compact: true
                            )
                        }
                        Spacer(minLength: 4)
                        if onSelect != nil {
                            FizzActionButton(
                                title: FizzL10n.text("展开接力卡", "Open handoff"),
                                symbol: "arrow.up.right.square",
                                height: .compact,
                                keyboardNavigation: true
                            ) {
                                onSelect?(.handoff(SessionTicket.handoffScenario(endedWithError: session.endedWithError)))
                            }
                        }
                    }

                    if let started = session.startedAt {
                        ProjectInspectorFactRow(label: FizzL10n.text("开始时间", "Started"), value: Format.shortDate(started))
                    }
                    ProjectInspectorFactRow(
                        label: FizzL10n.text("最近活动", "Last activity"),
                        value: Format.shortDate(session.modified)
                    )
                    ProjectInspectorFactRow(label: FizzL10n.text("项目路径", "Project path"), value: PathTools.displayPath(project.path), mono: true)
                    ProjectInspectorFactRow(label: FizzL10n.text("会话 ID", "Session ID"), value: session.id, mono: true)
                    if let model = session.model {
                        ProjectInspectorFactRow(label: FizzL10n.text("模型", "Model"), value: model, mono: true)
                    }
                    if let turns = session.turnCount {
                        ProjectInspectorFactRow(label: FizzL10n.text("轮次", "Turns"), value: "\(turns)", mono: true)
                    }
                    if let minutes = session.durationMinutes, minutes > 0 {
                        ProjectInspectorFactRow(
                            label: FizzL10n.text("会话时长", "Session duration"),
                            value: FizzL10n.text("\(minutes) 分钟", "\(minutes) min"),
                            mono: true
                        )
                    }
                    if let seconds = session.agentTimeSeconds, seconds > 0 {
                        ProjectInspectorFactRow(
                            label: WeeklyRecapMetric.agentTime.title,
                            value: WeeklyRecapMetric.agentTime.label(Double(seconds)),
                            mono: true
                        )
                    }
                }
            }

            usageDetails
            sessionActions

            if let error = session.lastError, !error.isEmpty {
                ProjectInspectorCard(
                    title: FizzL10n.text("错误", "Error"),
                    symbol: "exclamationmark.triangle"
                ) {
                    Text(error)
                        .font(FizzTypography.mono)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }

            if !session.touchedFiles.isEmpty {
                ProjectInspectorCard(
                    title: FizzL10n.text("改动的文件", "Changed files"),
                    symbol: "doc.on.doc"
                ) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(session.touchedFiles.prefix(14).enumerated()), id: \.offset) { _, file in
                            Button {
                                guard let mark, markAvailable == true else { return }
                                restoreFile = file
                                restoreMark = mark
                            } label: {
                                HStack(spacing: 7) {
                                    FizzIcon(.xs, symbol: "doc.text")
                                        .foregroundStyle(.secondary)
                                    ProjectInspectorFileName(path: file)
                                    Spacer(minLength: 4)
                                    if mark != nil, markAvailable == true {
                                        FizzIcon(.xs, symbol: "chevron.right")
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                .padding(.vertical, 5)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(mark == nil || markAvailable != true)
                        }
                        if session.touchedFiles.count > 14 {
                            Text(FizzL10n.text(
                                "另有 \(session.touchedFiles.count - 14) 个文件",
                                "\(session.touchedFiles.count - 14) more \(session.touchedFiles.count - 14 == 1 ? "file" : "files")"
                            ))
                            .font(FizzTypography.micro)
                            .foregroundStyle(.tertiary)
                            .padding(.top, 6)
                        }
                    }
                }
            }

        }
        .task(id: aiSummaryEnabled) {
            guard aiSummaryEnabled, onOpenProject == nil else { return }
            _ = await summaryEngine.summarizeSessionIfNeeded(session, projectName: project.displayName, copyMode: copyMode)
        }
        .task(id: mark?.id) {
            guard let mark else {
                markAvailable = nil
                return
            }
            markAvailable = await SessionMarkService.isAvailable(mark, in: directory)
        }
        .sheet(item: $restoreMark) { mark in
            MarkDiffRestoreSheet(
                project: project,
                mark: mark,
                initialSelectedFile: restoreFile
            ) {
                markAvailable = await SessionMarkService.isAvailable(mark, in: directory)
                await onGitChanged()
            }
        }
    }

    @ViewBuilder private var sessionSummary: some View {
        let summary = aiSummaryEnabled
            ? summaryEngine.cachedOrRuleBasedSessionSummary(for: session, projectName: project.displayName, copyMode: copyMode)
            : nil
        if let summary, summary.isAIGenerated, summary.headline != session.primaryIntent {
            ProjectInspectorCard(title: FizzL10n.text("AI 总结", "AI summary"), symbol: "sparkles") {
                summaryText(summary.headline)
            }
        } else if let request = session.lastUser?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !request.isEmpty, request != session.primaryIntent {
            ProjectInspectorCard(title: FizzL10n.text("最近请求", "Latest request"), symbol: "text.bubble") {
                summaryText(request)
            }
        }
    }

    private func summaryText(_ value: String) -> some View {
        Text(verbatim: value)
            .font(FizzTypography.body)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }

    @ViewBuilder private var sessionActions: some View {
        if session.resumeCommand != nil || mark?.kind == .gitSnapshot || onOpenProject != nil {
            ProjectInspectorCard(title: FizzL10n.text("操作", "Actions"), symbol: "cursorarrow.click.2") {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    if session.resumeCommand != nil {
                        FizzActionButton(
                            title: resuming ? FizzL10n.text("正在打开…", "Opening…")
                                : live ? FizzL10n.text("回到会话", "Rejoin conversation")
                                : FizzL10n.text("继续会话", "Resume conversation"),
                            symbol: "play.fill",
                            prominence: .primary,
                            keyboardNavigation: true,
                            fullWidth: true
                        ) {
                            Task { await resumeSession() }
                        }
                        .disabled(resuming)
                    }

                    if let onOpenProject {
                        FizzActionButton(
                            title: FizzL10n.text("在项目中查看", "Open in project"),
                            symbol: "arrow.up.right",
                            keyboardNavigation: true,
                            fullWidth: true,
                            action: onOpenProject
                        )
                        HandoffCopyButton(project: project, fullWidth: true)
                    }

                    if let mark, mark.kind == .gitSnapshot {
                        FizzActionButton(
                            title: markAvailable == false
                                ? FizzL10n.text("快照已过期", "Checkpoint expired")
                                : FizzL10n.text("查看或还原改动", "View or restore changes"),
                            symbol: "doc.text.magnifyingglass",
                            fullWidth: true
                        ) {
                            restoreFile = nil
                            restoreMark = mark
                        }
                        .disabled(markAvailable != true)
                    }
                }
            }
        }
    }

    @ViewBuilder private var usageDetails: some View {
        let usage = session.usage
        let cost = session.conversationCost
        if (usage?.totalTokens ?? 0) > 0 || cost != nil {
            ProjectInspectorCard(title: FizzL10n.text("用量", "Usage"), symbol: (usage?.totalTokens ?? 0) > 0 ? "number" : "creditcard") {
                if let usage, usage.totalTokens > 0 {
                    tokenFact(FizzL10n.text("总 Tokens", "Total tokens"), usage.totalTokens)
                    if usage.inputTokens > 0 { tokenFact(FizzL10n.text("输入", "Input"), usage.inputTokens) }
                    if usage.outputTokens > 0 { tokenFact(FizzL10n.text("输出", "Output"), usage.outputTokens) }
                    if usage.cacheWriteInputTokens > 0 { tokenFact(FizzL10n.text("缓存写入", "Cache write"), usage.cacheWriteInputTokens) }
                }
                costFact(cost)
            }
        }
    }

    private func tokenFact(_ label: String, _ value: Int) -> some View {
        ProjectInspectorFactRow(label: label, value: Format.count(value), mono: true)
    }

    private func costFact(_ cost: (usd: Double, estimated: Bool)?) -> some View {
        ProjectInspectorFactRow(label: FizzL10n.text("费用", "Cost"),
                                value: Format.cost(cost?.usd, estimated: cost?.estimated == true) ?? FizzL10n.text("未计价", "Unpriced"), mono: true)
    }

    private func resumeSession() async {
        resuming = true
        defer { resuming = false }
        let result = await SessionResumeService.resume(session: session, projectPath: project.path)
        if result.success {
            ToastCenter.shared.show(
                FizzL10n.text("已打开 \(toolTitle)", "Opened \(toolTitle)"),
                symbol: "terminal.fill",
                tint: FizzTheme.statusSuccess,
                subtitle: project.displayName
            )
        } else {
            if let fallback = result.fallbackCommand {
                SystemActions.copy(fallback)
            }
            ToastCenter.shared.show(
                result.message,
                symbol: "exclamationmark.triangle.fill",
                tint: FizzTheme.statusWarning,
                subtitle: result.fallbackCommand != nil
                    ? FizzL10n.text("已复制命令到剪贴板", "Copied command to clipboard")
                    : nil
            )
        }
    }
}

struct ProjectMarkInspector: View {
    let project: RepoProject
    let mark: SessionMark
    let initialFile: String?
    let onGitChanged: () async -> Void

    @Environment(RepositoryStore.self) private var store
    @State private var available: Bool?
    @State private var togglingPin = false
    @State private var showingRestore = false

    private var directory: URL {
        URL(fileURLWithPath: project.path)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            FizzReceiptSlot(trigger: mark.id) {
                MarkCassetteCard(project: project, mark: mark, available: available, recordedAt: markDate)
            }

            if !mark.changedFilesAtMark.isEmpty {
                ProjectInspectorCard(
                    title: FizzL10n.text("当时有改动的文件", "Files changed at this point"),
                    symbol: "doc.on.doc"
                ) {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(mark.changedFilesAtMark.prefix(16), id: \.self) { file in
                            ProjectInspectorFileName(path: file)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                        if mark.changedFilesAtMark.count > 16 {
                            Text(FizzL10n.text(
                                "另有 \(mark.changedFilesAtMark.count - 16) 个文件",
                                "\(mark.changedFilesAtMark.count - 16) more \(mark.changedFilesAtMark.count - 16 == 1 ? "file" : "files")"
                            ))
                            .font(FizzTypography.micro)
                            .foregroundStyle(.tertiary)
                        }
                    }
                }
            }

            ProjectInspectorCard(
                title: FizzL10n.text("操作", "Actions"),
                symbol: "cursorarrow.click.2"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    if mark.kind == .gitSnapshot {
                        FizzActionButton(
                            title: available == false
                                ? FizzL10n.text("快照已过期", "Snapshot expired")
                                : FizzL10n.text("查看或还原改动", "View or restore changes"),
                            symbol: "doc.text.magnifyingglass",
                            prominence: .primary,
                            fullWidth: true
                        ) {
                            showingRestore = true
                        }
                        .disabled(available != true)

                        FizzActionButton(
                            title: mark.pinned
                                ? FizzL10n.text("取消永久保留", "Stop keeping this checkpoint")
                                : FizzL10n.text("永久保留", "Keep permanently"),
                            symbol: mark.pinned ? "star.fill" : "star",
                            height: .compact,
                            iconInk: mark.pinned ? FizzTheme.amberInk : nil,
                            fullWidth: true
                        ) {
                            togglePin()
                        }
                        .disabled(togglingPin || available != true)
                    }
                }
            }
        }
        .task(id: mark.id) {
            guard mark.kind == .gitSnapshot else {
                available = nil
                return
            }
            available = await SessionMarkService.isAvailable(mark, in: directory)
        }
        .sheet(isPresented: $showingRestore) {
            MarkDiffRestoreSheet(
                project: project,
                mark: mark,
                initialSelectedFile: initialFile
            ) {
                available = await SessionMarkService.isAvailable(mark, in: directory)
                await onGitChanged()
            }
        }
    }

    private var markDate: String {
        let formatter = DateFormatter()
        formatter.locale = FizzL10n.locale
        formatter.dateFormat = FizzL10n.text("M 月 d 日 HH:mm", "MMM d, HH:mm")
        return formatter.string(from: mark.createdAt)
    }

    private func togglePin() {
        guard !togglingPin else { return }
        togglingPin = true
        Task {
            let success = await store.setPinned(!mark.pinned, for: mark)
            if !success {
                ToastCenter.shared.show(
                    FizzL10n.text("暂时没能更新固定状态", "Couldn’t update the checkpoint"),
                    symbol: "exclamationmark.triangle.fill",
                    tint: FizzTheme.statusWarning
                )
            }
            togglingPin = false
        }
    }
}

private struct MarkCassetteCard: View {
    @Environment(\.fizzInReceiptSlot) private var inReceiptSlot
    let project: RepoProject
    let mark: SessionMark
    let available: Bool?
    let recordedAt: String

    private var comparison: MarkCassetteComparison {
        MarkCassetteComparison.make(markedFiles: mark.changedFilesAtMark.count, dirtyCount: project.dirtyCount)
    }

    var body: some View {
        let shape = FizzSlottedCardShape(inReceiptSlot: inReceiptSlot)
        HStack(alignment: .top, spacing: 0) {
            MarkCassetteScale()
                .padding(.vertical, 10)
                .padding(.leading, 8)

            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                HStack(alignment: .center, spacing: 6) {
                    FizzEyebrow(title: "MARK")
                    Spacer(minLength: 8)
                    TagChip(
                        text: mark.kind == .gitSnapshot
                            ? FizzL10n.text("可还原快照", "Restorable snapshot")
                            : FizzL10n.text("仅记录", "Record only"),
                        tint: .secondary,
                        compact: true
                    )
                    if mark.pinned {
                        TagChip(text: FizzL10n.text("已保留", "Pinned"), compact: true)
                    }
                    if available == false {
                        TagChip(text: FizzL10n.text("已过期", "Expired"), tint: FizzTheme.statusWarning, compact: true)
                    }
                }

                HStack(alignment: .center, spacing: 8) {
                    if let tool = mark.tool {
                        ConversationSessionIcon(tool: tool, model: nil)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        if let head = mark.headSHA, !head.isEmpty {
                            Text(verbatim: String(head.prefix(7)))
                                .font(FizzTypography.monoSmall)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Text(recordedAt)
                            .font(FizzTypography.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Text(FizzL10n.text(
                            "当时 \(comparison.markedCount) 个文件",
                            SessionSummaryText.englishCount(comparison.markedCount, "file") + " then"
                        ))
                        .font(FizzTypography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(FizzL10n.text("当时改动 ↔ 当前未提交", "Then ↔ uncommitted now"))
                        .font(FizzTypography.micro)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    MarkCassetteMeter(comparison: comparison, projectPath: project.path)
                    Text(comparison.summary)
                        .font(FizzTypography.micro)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(FizzSpacing.card)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(FizzTheme.elevatedFill, in: shape)
        .modifier(FizzSlottedCardOutline(shape: shape))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(comparison.summary)
    }
}

private struct MarkCassetteScale: View {
    var body: some View {
        Canvas { context, size in
            var strokes = Path()
            var y: CGFloat = 1
            var index = 0
            while y < size.height - 1 {
                let major = index.isMultiple(of: 5)
                strokes.addRect(CGRect(x: 0, y: y, width: major ? 10 : 6, height: 1))
                y += 4
                index += 1
            }
            context.fill(strokes, with: .color(Color.primary.opacity(0.16)))
        }
        .frame(width: 10)
        .frame(maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct MarkCassetteMeter: View {
    let comparison: MarkCassetteComparison
    let projectPath: String

    var body: some View {
        GeometryReader { proxy in
            let width = max(0, proxy.size.width)
            let gap: CGFloat = comparison.markedCount > 0 && comparison.dirtyCount > 0 ? 2 : 0
            HStack(spacing: gap) {
                if comparison.markedCount > 0 {
                    Capsule()
                        .fill(ProjectAccentColor.color(for: projectPath))
                        .frame(width: max(4, (width - gap) * comparison.markedShare))
                }
                if comparison.dirtyCount > 0 {
                    Capsule()
                        .fill(FizzTheme.statusWarning)
                        .frame(width: max(4, (width - gap) * comparison.dirtyShare))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .frame(height: 4)
        .background(Capsule().fill(FizzTheme.recessedFill))
        .accessibilityHidden(true)
    }
}

struct ProjectDocumentInspector: View {
    let project: RepoProject
    let doc: DocFile

    @State private var text = ""
    @State private var loading = true

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            ProjectInspectorCard(
                title: FizzL10n.text("文档", "Document"),
                symbol: "doc.plaintext"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    ProjectInspectorFileName(path: doc.file)
                        .font(FizzTypography.mono)
                        .textSelection(.enabled)
                    ProjectInspectorFactRow(
                        label: FizzL10n.text("行数", "Lines"),
                        value: "\(doc.lines)",
                        mono: true
                    )
                    ProjectInspectorFactRow(
                        label: FizzL10n.text("大小", "Size"),
                        value: Format.bytes(doc.bytes),
                        mono: true
                    )
                }
            }

            ProjectInspectorCard(
                title: FizzL10n.text("预览", "Preview"),
                symbol: "text.alignleft"
            ) {
                if loading {
                    HStack(spacing: 7) {
                        ProgressView()
                            .controlSize(.mini)
                        Text(FizzL10n.text("读取文档…", "Loading document…"))
                            .font(FizzTypography.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ScrollView(.vertical) {
                        Text(verbatim: text.isEmpty ? FizzL10n.text("文档为空或暂时无法读取", "The document is empty or couldn’t be read") : text)
                            .font(FizzTypography.body)
                            .foregroundStyle(text.isEmpty ? Color.secondary : Color.primary)
                            .lineSpacing(2)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
                    .scrollIndicators(.hidden)
                    .frame(height: 420)
                    .background(
                        FizzTheme.recessedFill,
                        in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous)
                            .strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
                    }
                }
            }

            HStack(spacing: FizzSpacing.row) {
                FizzActionButton(
                    title: FizzL10n.text("复制路径", "Copy path"),
                    symbol: "doc.on.doc",
                    height: .compact
                ) {
                    SystemActions.copy("\(project.path)/\(doc.file)", feedback: nil)
                }

                FizzActionButton(
                    title: FizzL10n.text("默认应用打开", "Open in default app"),
                    symbol: "arrow.up.forward.app",
                    height: .compact,
                    prominence: .primary
                ) {
                    SystemActions.open("\(project.path)/\(doc.file)")
                }
            }
        }
        .task(id: doc.file) {
            loading = true
            let directory = URL(fileURLWithPath: project.path)
            let content = await Task.detached(priority: .userInitiated) {
                DocService.read(directory, file: doc.file)
            }.value
            guard !Task.isCancelled else { return }
            text = content ?? ""
            loading = false
        }
    }
}

struct ProjectServiceInspector: View {
    let project: RepoProject
    let service: ProjectServiceSelection
    let onSelect: ((ProjectInspectorSelection) -> Void)?

    var body: some View {
        switch service {
        case .development:
            ProjectDevelopmentInspector(project: project)
        case .tests:
            ProjectTestInspector(project: project)
        case .script(let script):
            ProjectScriptInspector(project: project, script: script)
        case .scripts:
            ProjectScriptsInspector(project: project, onSelect: onSelect)
        case .trial:
            TrialControls(project: project)
        case .logs:
            ProjectRunLogsInspector(project: project)
        case .check(let id):
            ProjectRunCheckInspector(project: project, issueID: id)
        case .checkSettings:
            ProjectRunCheckInspector(project: project, issueID: nil)
        }
    }
}

private struct ProjectDevelopmentInspector: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    let project: RepoProject

    @State private var logText = ""

    private var running: Bool {
        launch?.previewURL != nil
    }

    private var launch: DevelopmentLaunch? { actions.developmentLaunches[project.path] }
    private var startup: DevelopmentStartup? { actions.developmentStartups[project.path] }
    private var starting: Bool { actions.busy[project.path] == .launching }

    private var busy: Bool {
        actions.isBusy(project.path)
    }

    private var refreshKey: String {
        "\(project.path)|\(project.port.rawValue)|\(running)|\(busy)|\(startup?.startedAt.timeIntervalSince1970 ?? 0)"
    }

    private var status: (title: String, phase: ProjectRunFeedback.Phase) {
        if running { return (FizzL10n.text("服务已就绪", "Service ready"), .succeeded) }
        if starting {
            return (startup?.duration == nil && startup?.followsFailure == true
                ? FizzL10n.text("正在重新启动", "Restarting service") : FizzL10n.text("正在启动", "Starting service"), .running)
        }
        if actions.portConflict(for: project.path) != nil {
            return (FizzL10n.text("端口不可用", "Port unavailable"), .failed)
        }
        if actions.devFailures[project.path] != nil {
            return (FizzL10n.text("服务未能运行", "Service failed"), .failed)
        }
        if launch != nil { return (FizzL10n.text("端口尚未核对", "Port not verified"), .waiting) }
        if startup != nil { return (FizzL10n.text("已停止", "Stopped"), .stopped) }
        return (FizzL10n.text("尚未启动", "Not started yet"), .idle)
    }

    private var instrumentPhase: PortInstrumentPhase {
        if running { return .running }
        if starting { return .starting }
        if actions.portConflict(for: project.path) != nil || actions.devFailures[project.path] != nil { return .failed }
        return .idle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            if let run = project.run {
                PortInstrumentCard(
                    portLabel: portLabel(for: run),
                    phase: instrumentPhase,
                    statusTitle: status.title,
                    command: launch?.command ?? run.command,
                    output: logText,
                    previewEnabled: running && !busy,
                    controlEnabled: !busy && (running || (launch == nil && run.port > 0)),
                    controlTitle: running
                        ? FizzL10n.text("停止", "Stop")
                        : FizzL10n.text("重启", "Restart"),
                    controlSymbol: running ? "stop.fill" : "arrow.clockwise",
                    onPreview: { Task { await actions.openDevelopmentPreview(for: project) } },
                    onCopy: { copyAddress(for: run) },
                    onControl: {
                        if running {
                            Task { await actions.stop(project, store: store) }
                        } else {
                            Task { await actions.launch(project, store: store) }
                        }
                    }
                )
                if let message = actions.message(for: project.path) {
                    Text(message)
                        .font(FizzTypography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(FizzL10n.text("没有识别到开发服务命令", "No development command found"))
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
            }

            if let conflict = actions.portConflict(for: project.path), !running {
                ProjectInspectorCard(title: FizzL10n.text("端口 :\(conflict.port) 不可用", "Port :\(conflict.port) unavailable"), symbol: "exclamationmark.triangle") {
                    Text(conflict.occupantSummary).font(FizzTypography.caption).textSelection(.enabled)
                    FizzActionButton(title: FizzL10n.text("核对占用进程", "Check listening processes"), height: .compact) {
                        store.openCleanup()
                    }
                }
            }

        }
        .task(id: refreshKey) {
            let path = actions.logPath(for: project)
            let shouldFollow = starting
            repeat {
                let value = await Task.detached(priority: .utility) { LogTailReader.read(path: path) }.value
                guard !Task.isCancelled else { return }
                logText = value
                guard shouldFollow else { return }
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            } while !Task.isCancelled
        }
    }

    private func portLabel(for run: RunConfig) -> String {
        let port = launch?.port ?? run.port
        guard (1...65_535).contains(port) else { return "—" }
        return ":\(port)"
    }

    private func copyAddress(for run: RunConfig) {
        let port = launch?.port ?? run.port
        let address = launch?.previewURL ?? ((1...65_535).contains(port) ? "http://127.0.0.1:\(port)" : nil)
        guard let address else { return }
        SystemActions.copy(address, feedback: FizzL10n.text("已复制预览地址", "Copied the preview address"))
    }

}

private struct ProjectScriptsInspector: View {
    @Environment(ProjectActions.self) private var actions
    let project: RepoProject
    let onSelect: ((ProjectInspectorSelection) -> Void)?
    @State private var scripts: [ProjectScript] = []
    @State private var pinned: [String] = []

    var body: some View {
        VStack(spacing: 0) {
            ForEach(scripts) { script in
                HStack(spacing: FizzSpacing.row) {
                    ProjectInspectRow(originID: ProjectInspectorSelection.service(.script(script)).id, action: { onSelect?(.service(.script(script))) }) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: script.name).font(FizzTypography.body(.medium)).lineLimit(1)
                            Text(verbatim: script.source.label).font(FizzTypography.caption).foregroundStyle(FizzTheme.secondaryInk)
                        }
                    }
                    let fixed = pinned.contains(script.id)
                    FizzIconButton(title: fixed ? FizzL10n.text("取消固定 \(script.name)", "Unpin \(script.name)") : FizzL10n.text("固定 \(script.name)", "Pin \(script.name)"),
                                   symbol: fixed ? "pin.fill" : "pin", height: .compact) {
                        pinned = actions.setPinnedScripts(fixed ? pinned.filter { $0 != script.id } : pinned + [script.id], for: project)
                    }
                }
                FizzSectionDivider()
            }
        }
        .task(id: project.path) {
            let dir = URL(fileURLWithPath: project.path)
            let available = await Task.detached(priority: .utility) { RunDetector.scripts(dir) }.value
            guard !Task.isCancelled else { return }
            scripts = available
            pinned = ProjectScriptPreferences.load().pinnedIDs(for: project.path)
        }
    }
}

private struct ProjectScriptInspector: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    let project: RepoProject
    let script: ProjectScript

    private var run: ScriptRunState? {
        actions.scriptRun(for: project, script: script)
    }

    private var running: Bool {
        run?.status == .running
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            ProjectInspectorCard(
                title: FizzL10n.text("脚本", "Script"),
                symbol: "terminal"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    ProjectRunFeedback(title: run.map(scriptStatusText) ?? FizzL10n.text("尚未运行", "Not run yet"),
                                       phase: run.map { .init($0.status) } ?? .idle, startedAt: run?.startedAt,
                                       duration: run?.duration, followsFailure: run?.followsFailure == true)
                    ProjectInspectorFactRow(
                        label: FizzL10n.text("来源", "Source"),
                        value: script.source.label,
                        mono: true
                    )
                    ProjectInspectorFactRow(
                        label: FizzL10n.text("命令", "Command"),
                        value: script.command,
                        mono: true
                    )
                }
            }

            ProjectInspectorCard(
                title: FizzL10n.text("操作", "Actions"),
                symbol: "cursorarrow.click.2"
            ) {
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    HStack(spacing: FizzSpacing.row) {
                        FizzActionButton(
                            title: running ? FizzL10n.text("停止", "Stop") : run == nil ? FizzL10n.text("运行", "Run") : FizzL10n.text("重跑", "Rerun"),
                            symbol: running ? "stop.fill" : run == nil ? "play.fill" : "arrow.clockwise",
                            height: .compact,
                            prominence: running ? .secondary : .primary,
                            fullWidth: true
                        ) {
                            if running {
                                actions.stopScript(script, project: project)
                            } else {
                                actions.runScript(script, project: project, store: store)
                            }
                        }

                        FizzActionButton(
                            title: FizzL10n.text("完整日志", "Full log"),
                            symbol: "terminal",
                            height: .compact,
                            fullWidth: true
                        ) {
                            actions.openScriptLog(script, project: project)
                        }
                    }
                }
            }

            ProjectInspectorCard(
                title: FizzL10n.text("输出", "Output"),
                symbol: "terminal"
            ) {
                ProjectInspectorCodeSurface(
                    text: run.map { LogTailReader.tail($0.output) } ?? "",
                    emptyText: running ? FizzL10n.text("等待输出…", "Waiting for output…") : FizzL10n.text("暂无输出", "No output"),
                    height: 250
                )
            }
        }
    }

    private func scriptStatusText(_ run: ScriptRunState) -> String {
        switch run.status {
        case .running:
            run.followsFailure ? FizzL10n.text("正在重跑", "Rerunning") : FizzL10n.text("正在运行", "Running")
        case .succeeded:
            FizzL10n.text("完成", "Finished")
        case .failed:
            FizzL10n.text("失败", "Failed")
        case .stopped:
            FizzL10n.text("已停止", "Stopped")
        }
    }
}

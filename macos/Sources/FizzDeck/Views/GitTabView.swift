import SwiftUI

struct GitTabView<Header: View>: View {
    let project: RepoProject
    let detail: ProjectDetail
    let loading: Bool
    @Binding var inspector: ProjectInspectorSelection?
    @Binding var displayedInspector: ProjectInspectorSelection?
    let refreshToken: Int
    let scrolledPastTop: Bool
    let onInspectorGitChanged: () async -> Void
    let onSyncCompleted: () async -> Void
    var tabDirection: Int = 0
    var animatesTabEntrance: Bool = false
    @ViewBuilder var header: Header

    @Environment(RepositoryStore.self) private var store
    @Environment(\.handoffPeekMorph) private var handoffMorph
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @State private var changes: [GitChange] = []
    @State private var worktreeRefresh = 0
    @State private var linkedWorktreeCount: Int?
    @State private var worktreeWriteInProgress = false
    @State private var showAdvancedGit = false
    @State private var loadingWorkspace = false
    @State private var commitMessage = ""
    @State private var confirmation: GitConfirmation?
    @State private var runningAction: GitSyncAction?
    @State private var busyOperation: String?
    @State private var feedback: GitSyncFeedback?
    @State private var saveVersionMessage = ""
    @State private var saveVersionIsAIGenerated = false
    @State private var saveVersionHasUserEdited = false
    @State private var saveVersionAlsoPush = false
    @State private var isGeneratingSaveMessage = false
    @State private var envGuardIssue: LightweightProjectIssue?
    @State private var trackedSecretFiles: [String] = []
    @State private var showEnvGuardPanel = false

    private var directory: URL {
        URL(fileURLWithPath: project.path)
    }

    private func handoffMorphOwnsFlight(_ selection: ProjectInspectorSelection?) -> Bool {
        guard handoffMorph?.suppressesOriginFlight(for: project.path) == true else { return false }
        if case .handoff = selection { return true }
        return false
    }

    private var isGitWriteInProgress: Bool {
        runningAction != nil || busyOperation != nil
    }

    private var isBusy: Bool {
        isGitWriteInProgress || worktreeWriteInProgress
    }

    private var stagedCount: Int {
        changes.filter(\.hasStagedChanges).count
    }

    private var unstagedCount: Int {
        changes.filter(\.hasUnstagedChanges).count
    }

    private var hasDirtyChanges: Bool {
        !changes.isEmpty || (detail.git?.changedCount ?? 0) > 0
    }

    var body: some View {
        let shown = inspector ?? displayedInspector
        let panel = shown.map { selection in
            ProjectInspectorPanel(project: project, detail: detail, selection: selection,
                                  onClose: { inspector = nil }, onGitChanged: onInspectorGitChanged,
                                  onSelect: { inspector = $0 },
                                  versionContent: AnyView(versionContent(for: selection)))
        }
        ProjectDetailColumns(
            scrolledPastTop: scrolledPastTop,
            inspector: panel,
            inspectorID: inspector?.id,
            inspectorOriginID: shown.map(ProjectInspectorOrigin.id(for:)),
            inspectorWidth: shown.map(ProjectInspectorLayoutPolicy.columnWidth(for:)) ?? ProjectInspectorLayoutPolicy.idealColumnWidth,
            onInspectorDismissed: {
                if inspector == nil { displayedInspector = nil }
            },
            originFlightSuppressed: handoffMorphOwnsFlight(shown),
            header: { header },
            main: {
                mainContent
                    .modifier(ProjectTabPageEntrance(direction: tabDirection, animatesOnAppear: animatesTabEntrance))
            }
        )
            .alert(item: $confirmation) { confirmation in
                alert(for: confirmation)
            }
    }

    @ViewBuilder private var mainContent: some View {
        if loading {
            ProgressView(FizzL10n.text("读取 Git 信息…", "Reading Git info…"))
                .font(FizzTypography.body)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let git = detail.git {
            ScrollView {
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    ProjectBentoGrid {
                        statusPanel(git)
                        versionCard(.save, fillHeight: true) {
                            Text(hasDirtyChanges
                                 ? FizzL10n.text("\(stagedCount) 个已暂存 · \(unstagedCount) 个未暂存", "\(stagedCount) staged · \(unstagedCount) unstaged")
                                 : FizzL10n.text("没有待保存的改动", "No changes to save"))
                                .font(FizzTypography.body).foregroundStyle(FizzTheme.secondaryInk)
                        }
                    }
                    filesPanel
                    versionCard(.worktrees) {
                        if let linkedWorktreeCount {
                            Text(FizzL10n.text("\(linkedWorktreeCount) 个并行目录", SessionSummaryText.englishCount(linkedWorktreeCount, "parallel folder")))
                                .font(FizzTypography.body).foregroundStyle(FizzTheme.secondaryInk)
                        }
                    }
                    if copyMode == .pro {
                        branchesPanel(git)
                    } else {
                        DisclosureGroup(FizzL10n.text("进阶选项（分支）", "Advanced options (branches)"), isExpanded: $showAdvancedGit) {
                            branchesPanel(git)
                                .padding(.top, FizzSpacing.grid)
                        }
                        .font(FizzTypography.body(.medium))
                        .foregroundStyle(.secondary)
                        .focusEffectDisabled()
                    }
                    commitsPanel
                }
                .projectBentoInsets()
            }
            .scrollIndicators(.hidden)
            .fizzTracksScrollPastTop()
            .safeAreaInset(edge: .top, spacing: 0) {
                if let feedback {
                    feedbackBanner(feedback)
                }
            }
            .task(id: project.path) {
                await loadWorkspace()
            }
            .onChange(of: refreshToken) {
                Task { await loadWorkspace() }
            }
            .onChange(of: store.requestedSaveVersionForPath) {
                if store.requestedSaveVersionForPath == project.path {
                    store.requestedSaveVersionForPath = nil
                    openSaveVersion()
                }
            }
        } else if GitService.hasGit(directory) {
            ProgressView(FizzL10n.text("读取版本记录…", "Loading version history…"))
                .font(FizzTypography.body)
                .task { await onSyncCompleted() }
        } else {
            ScrollView {
                versionCard(.protection) {
                    Text(FizzL10n.text("尚未开启", "Off"))
                        .font(FizzTypography.body)
                        .foregroundStyle(FizzTheme.secondaryInk)
                }
                .projectBentoInsets()
            }
            .scrollIndicators(.hidden)
            .fizzTracksScrollPastTop()
        }
    }

    private func versionCard<Content: View>(_ page: ProjectVersionSelection, fillHeight: Bool = false,
                                            @ViewBuilder content: () -> Content) -> some View {
        let selection = ProjectInspectorSelection.version(page)
        let selected = inspector?.isSameSelection(as: selection) == true
        let select = { if page == .save { openSaveVersion() } else { inspector = selection } }
        return Button(action: select) {
            Panel(title: selection.title(project: project), symbol: selection.symbol, fillHeight: fillHeight, content: content) {
                FizzIcon(.xs, symbol: "chevron.right").foregroundStyle(.tertiary).accessibilityHidden(true)
            }
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: FizzRadius.panel, style: .continuous)
                        .fill(FizzTheme.selectedFill.opacity(0.55))
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: FizzRadius.panel, style: .continuous)
                        .strokeBorder(FizzTheme.controlInk.opacity(0.14), lineWidth: FizzTheme.hairlineWidth)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: select)
        .fizzQuietFocus()
        .fizzInspectorOrigin(selection.id)
        .accessibilityHint(FizzCopy.openInspectorHint)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private func versionContent(for selection: ProjectInspectorSelection) -> some View {
        if case .version(let page) = selection {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                if page == .protection {
                    Text(FizzL10n.text("开启后可从第一条基线查看变化或还原文件。", "Turn it on to see changes or restore files from the first snapshot."))
                        .font(FizzTypography.body).foregroundStyle(FizzTheme.secondaryInk)
                    EnableVersionProtectionButton(project: project, prominence: .primary)
                } else if let git = detail.git {
                    switch page {
                    case .status:
                        ProjectInspectorCard(title: FizzL10n.text("远程", "Remote"), symbol: "network") {
                            if let remote = git.remote { remoteRow(remote) }
                            else { Text(FizzL10n.text("未配置远程仓库", "No remote configured")).font(FizzTypography.caption) }
                            if let runningAction {
                                ProgressView(FizzL10n.text("\(runningAction.title)进行中", "\(runningAction.title) in progress"))
                                    .controlSize(.small)
                            }
                            syncMenu
                        }
                    case .save:
                        if copyMode == .plain && hasDirtyChanges { quickSaveCard(git) }
                        commitPanel
                    case .changes:
                        ProjectInspectorCard(title: FizzL10n.text("改动文件", "Changed files"), symbol: selection.symbol) {
                            Text(FizzL10n.text("\(stagedCount) 个已暂存 · \(unstagedCount) 个未暂存", "\(stagedCount) staged · \(unstagedCount) unstaged"))
                                .font(FizzTypography.body)
                            fileActions(git)
                        }
                    case .worktrees:
                        GitWorktreePanel(directory: directory, gitRefresh: worktreeRefresh, gitIsBusy: isGitWriteInProgress,
                                         isWriting: $worktreeWriteInProgress, onGitChanged: refreshAfterWorktreeWrite)
                    case .protection: EmptyView()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func statusPanel(_ git: GitDetail) -> some View {
        let changeCount = changes.isEmpty ? git.changedCount : changes.count
        let hasUpstream = git.branches.first { $0.name == project.branch }?.upstream?.isEmpty == false
            || git.ahead > 0 || git.behind > 0
        let statusSentence = FizzCopy.projectStatusSummary(
            dirtyCount: changeCount,
            ahead: git.ahead,
            behind: git.behind,
            mode: copyMode
        )

        return versionCard(.status, fillHeight: true) {
        HStack(alignment: .top, spacing: FizzSpacing.row) {
            ProjectBentoMetric(title: copyMode == .plain ? FizzL10n.text("改动文件", "Changed files") : FizzL10n.text("未提交", "Uncommitted"), value: String(changeCount))
            ProjectBentoMetric(title: copyMode == .plain ? FizzL10n.text("待上传", "To upload") : FizzL10n.text("领先", "Ahead"), value: hasUpstream ? String(git.ahead) : "—")
            ProjectBentoMetric(title: copyMode == .plain ? FizzL10n.text("待拉取", "To pull") : FizzL10n.text("落后", "Behind"), value: hasUpstream ? String(git.behind) : "—")
        }
        if copyMode == .plain {
            Text(statusSentence)
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
        } else {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 240), spacing: FizzSpacing.section)],
                alignment: .leading,
                spacing: FizzSpacing.row
            ) {
                KeyValueRow(key: "Stash", value: "\(git.stashCount)")
                KeyValueRow(key: FizzL10n.text("已暂存 / 未暂存", "Staged / unstaged"), value: "\(stagedCount) / \(unstagedCount)", mono: true)
                KeyValueRow(key: FizzL10n.text("最近标签", "Latest tag"), value: git.lastTag ?? "—", mono: true)
            }
        }
        if let remote = git.remote {
            FizzSectionDivider()
            Text(verbatim: remote).font(FizzTypography.monoSmall).foregroundStyle(FizzTheme.secondaryInk)
                .lineLimit(1).truncationMode(.middle).help(remote)
        }
        }
    }

    private var syncMenu: some View {
        FizzMenuButton(title: FizzL10n.text("同步远程仓库", copyMode == .plain ? "Sync saved versions" : "Sync with remote")) {
            ForEach(GitSyncAction.allCases) { action in
                Button(syncMenuTitle(for: action), systemImage: symbol(for: action)) {
                    confirmation = .sync(action)
                }
            }
        }
        .disabled(isBusy || loading)
    }

    private func feedbackLine(_ feedback: GitSyncFeedback) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            FizzIcon(.sm, symbol: feedback.failed ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
            .foregroundStyle(.secondary)
            Text(feedback.message)
                .font(FizzTypography.caption)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(Format.relative(feedback.date))
                .font(FizzTypography.micro)
                .foregroundStyle(.tertiary)
        }
    }

    private func feedbackBanner(_ feedback: GitSyncFeedback) -> some View {
        feedbackLine(feedback)
            .padding(.horizontal, FizzSpacing.page)
            .padding(.vertical, FizzSpacing.row)
            .background(FizzTheme.elevatedFill)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(FizzTheme.hairline)
                    .frame(height: 1)
            }
    }

    private func remoteRow(_ remote: String) -> some View {
        HStack(spacing: FizzSpacing.row) {
            VStack(alignment: .leading, spacing: 4) {
                Text(FizzL10n.text("远程", "Remote"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                Text(verbatim: remote)
                    .font(FizzTypography.mono)
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(remote)
            }

            Spacer(minLength: 8)

            FizzIconButton(title: FizzL10n.text("复制远程地址", "Copy remote URL"), symbol: "doc.on.doc", height: .compact) {
                SystemActions.copy(remote)
            }
            if let parsed = GitRemote(raw: remote), let url = parsed.webURL {
                FizzIconButton(title: FizzL10n.text("在浏览器中打开远程仓库", "Open remote repository in browser"), symbol: "arrow.up.right.square", height: .compact) {
                    SystemActions.openURL(url.absoluteString)
                }
            }
        }
    }

    private var commitPanel: some View {
        let commitCopy = FizzCopy.commitAction(copyMode)
        let commitPushCopy = FizzCopy.commitAndPushAction(copyMode)

        return ProjectInspectorCard(title: copyMode == .plain ? FizzL10n.text("只保存已暂存的文件", "Save staged files only") : commitCopy.text, symbol: "arrow.up.circle") {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                TextField(copyMode == .plain ? FizzL10n.text("写一句这次改了什么", "Describe what changed in one line") : FizzL10n.text("一行提交信息", "Commit message (one line)"), text: $commitMessage)
                    .textFieldStyle(.plain)
                    .font(FizzTypography.body)
                    .padding(.horizontal, 10)
                    .frame(height: FizzControlHeight.standard.rawValue)
                    .background(
                        FizzTheme.recessedFill,
                        in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                    )
                    .fizzOutline(radius: FizzRadius.control)
                    .onSubmit {
                        performCommit(push: false)
                    }
                    .disabled(isBusy)

                HStack(spacing: 6) {
                    Text(stagedCount > 0
                        ? (copyMode == .plain ? FizzL10n.text("已选中 \(stagedCount) 个要存的文件", "\(stagedCount) \(stagedCount == 1 ? "file" : "files") selected to save") : FizzL10n.text("已暂存 \(stagedCount) 个文件", "\(stagedCount) \(stagedCount == 1 ? "file" : "files") staged"))
                        : (copyMode == .plain ? FizzL10n.text("点左侧文件，在详情中暂存要保存的改动", "Select a file on the left and stage it in its details.") : FizzL10n.text("先暂存文件再提交", "Stage files before committing.")))
                        .font(FizzTypography.caption)
                        .foregroundStyle(stagedCount > 0 ? .secondary : .tertiary)
                    Spacer(minLength: 8)
                    if let busyOperation {
                        ProgressView()
                            .controlSize(.mini)
                        Text(busyOperation)
                            .font(FizzTypography.micro)
                            .foregroundStyle(.secondary)
                    }
                }
                FlowLayout(spacing: FizzSpacing.row) {
                    FizzActionButton(title: commitCopy.text, height: .compact) { performCommit(push: false) }
                        .help(commitCopy.proHint ?? FizzL10n.text("提交已暂存改动", "Commit staged changes"))
                    FizzActionButton(title: commitPushCopy.text, height: .compact, prominence: .primary) { performCommit(push: true) }
                        .help(commitPushCopy.proHint ?? FizzL10n.text("提交已暂存改动并推送当前分支", "Commit staged changes and push the current branch"))
                }
                .disabled(!canCommit)
            }
        }
    }

    private var canCommit: Bool {
        !commitMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && stagedCount > 0
            && !isBusy
    }

    private func syncMenuTitle(for action: GitSyncAction) -> String {
        guard copyMode == .plain else { return action.title }
        switch action {
        case .fetch: return FizzL10n.text("检查云端有没有更新", "Check for updates")
        case .pull: return FizzCopy.pullAction(.plain).text
        case .push: return FizzL10n.text("上传已存版本到云端", "Upload saved versions")
        }
    }

    private var filesPanel: some View {
        let dirtyCopy = FizzCopy.uncommittedChanges(mode: copyMode)
        return Panel(
            title: dirtyCopy.text,
            symbol: "square.and.pencil",
            content: {
                if loadingWorkspace && changes.isEmpty {
                    ProgressView(FizzL10n.text("读取改动…", "Loading changes…"))
                        .controlSize(.small)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if changes.isEmpty {
                    Text(copyMode == .plain ? FizzL10n.text("没有还没存的改动", "All changes are saved") : FizzL10n.text("工作区干净", "Working tree clean"))
                        .foregroundStyle(.secondary)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(changes) { change in
                            fileRow(change)
                            if change.id != changes.last?.id {
                                FizzSectionDivider()
                            }
                        }
                    }
                }
            },
            accessory: {
                let selection = ProjectInspectorSelection.version(.changes)
                let open: () -> Void = { inspector = selection }
                FizzIconButton(title: FizzL10n.text("查看改动概况", "Inspect change summary"),
                               symbol: "chevron.right", height: .compact, action: open)
                    .fizzKeyboardAction(action: open).fizzQuietFocus()
                    .accessibilityHint(FizzCopy.openInspectorHint)
                    .accessibilityAddTraits(inspector?.isSameSelection(as: selection) == true ? .isSelected : [])
            }
        )
    }

    private func fileActions(_ git: GitDetail) -> some View {
        HStack(spacing: FizzSpacing.row) {
            FizzIconButton(title: FizzL10n.text("全部暂存", copyMode == .plain ? "Select all" : "Stage all"), symbol: "plus", height: .compact) {
                performFileWrite(FizzL10n.text("暂存全部改动", "Stage all changes")) {
                    await GitService.stageAll(in: directory)
                }
            }
            .disabled(isBusy || changes.allSatisfy { !$0.hasUnstagedChanges })

            FizzMenuButton(title: FizzL10n.text("更多文件操作", "More file actions")) {
                Button(FizzL10n.text("全部取消暂存", copyMode == .plain ? "Deselect all" : "Unstage all"), systemImage: "minus") {
                    performFileWrite(FizzL10n.text("取消全部暂存", "Unstage all changes")) {
                        await GitService.unstageAll(in: directory)
                    }
                }
                .disabled(stagedCount == 0)

                Divider()

                Button(
                    copyMode == .plain ? FizzCopy.stashAction(.plain).text : FizzL10n.text("暂存当前改动", "Stash current changes"),
                    systemImage: "archivebox"
                ) {
                    performFileWrite(FizzL10n.text("暂存当前改动", "Stash current changes")) {
                        await GitService.stashPush(in: directory)
                    }
                }
                .disabled(!hasDirtyChanges)
                .help(FizzCopy.stashAction(copyMode).proHint ?? "")

                Button(
                    copyMode == .plain ? FizzL10n.text("取回之前收起的改动", "Bring back saved changes") : FizzL10n.text("恢复最近一次 Stash", "Apply latest stash"),
                    systemImage: "arrow.uturn.backward"
                ) {
                    confirmation = .stashRestore
                }
                .disabled(git.stashCount == 0)
            }
            .disabled(isBusy)
        }
    }

    private func fileRow(_ change: GitChange) -> some View {
        let selected = inspector?.isSameSelection(as: .file(change)) == true
        return Button {
            inspector = .file(change)
        } label: {
            HStack(spacing: 8) {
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
                                Text(FizzL10n.text("已暂存", copyMode == .plain ? "Selected" : "Staged"))
                                    .foregroundStyle(.secondary)
                            }
                            if change.hasUnstagedChanges {
                                Text(FizzL10n.text("未暂存", copyMode == .plain ? "Not selected" : "Unstaged"))
                                    .foregroundStyle(.secondary)
                            }
                            if let original = change.originalPath {
                                Text("← \(original)")
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .font(FizzTypography.micro)
                    }

                    Spacer(minLength: 0)

                    FizzIcon(.xs, symbol: "chevron.right")
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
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
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(FizzL10n.text(
            "查看 \(change.path) 的详细改动",
            "Inspect changes to \(change.path)"
        ))
        .accessibilityHint(FizzCopy.openInspectorHint)
        .fizzInspectorOrigin(ProjectInspectorSelection.file(change).id)
    }

    private func branchesPanel(_ git: GitDetail) -> some View {
        Panel(title: FizzL10n.text("分支", "Branches"), symbol: "arrow.triangle.branch") {
            VStack(spacing: 0) {
                ForEach(Array(git.branches.prefix(30))) { branch in
                    let selected = inspector?.isSameSelection(as: .branch(branch)) == true
                    Button {
                        inspector = .branch(branch)
                    } label: {
                        HStack(spacing: 8) {
                            FizzIcon(.xs, symbol: branch.name == project.branch ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(.secondary)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(branch.name)
                                    .font(FizzTypography.mono)
                                    .lineLimit(1)
                                if let upstream = branch.upstream {
                                    Text(upstream)
                                        .font(FizzTypography.micro)
                                        .foregroundStyle(.tertiary)
                                        .lineLimit(1)
                                }
                            }

                            Spacer(minLength: 8)

                            FizzIcon(.xs, symbol: "chevron.right")
                                .foregroundStyle(.tertiary)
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
                    .fizzInspectorOrigin(ProjectInspectorSelection.branch(branch).id)

                    if branch.id != git.branches.prefix(30).last?.id {
                        FizzSectionDivider()
                    }
                }
            }
        }
    }

    private var mixedTimelineEntries: [VersionTimelineEntry] {
        var entries: [VersionTimelineEntry] = detail.commits.map { .commit($0) }
        entries.append(contentsOf: store.marks(for: project.path).map { .mark($0) })
        return entries.sorted { $0.sortDate > $1.sortDate }
    }

    private var commitsPanel: some View {
        Panel(
            title: copyMode == .plain ? FizzL10n.text("历史记录（真实版本与 AI 标记）", "Saved versions and AI checkpoints") : FizzL10n.text("最近提交", "Recent commits"),
            symbol: "clock.arrow.circlepath"
        ) {
            let entries = mixedTimelineEntries
            if entries.isEmpty {
                Text(FizzL10n.text("还没有历史记录", "No history yet"))
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(entries) { entry in
                        switch entry {
                        case .commit(let commit):
                            let selected = inspector?.isSameSelection(as: .commit(commit)) == true
                            Button {
                                inspector = .commit(commit)
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    FizzIcon(.xs, symbol: "circle.fill")
                                        .padding(.top, 4)
                                    Text(verbatim: String(commit.hash.prefix(7)))
                                        .font(FizzTypography.monoSmall)
                                        .foregroundStyle(.secondary)
                                        .frame(width: 54, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(commit.subject)
                                            .font(FizzTypography.body)
                                            .lineLimit(2)
                                        HStack(spacing: 6) {
                                            if copyMode == .plain {
                                                TagChip(text: FizzL10n.text("真实版本", "Saved version"), tint: .secondary, compact: true)
                                            }
                                            Text(commit.author)
                                            Text("·")
                                            Text(Format.relative(commit.date))
                                        }
                                        .font(FizzTypography.micro)
                                        .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 8)
                                    FizzIcon(.xs, symbol: "chevron.right")
                                        .foregroundStyle(.tertiary)
                                        .padding(.top, 4)
                                }
                                .padding(.vertical, 7)
                                .padding(.horizontal, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .background(
                                selected ? FizzTheme.selectedFill : Color.clear,
                                in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                            )
                            .accessibilityHint(FizzCopy.openInspectorHint)
                            .fizzInspectorOrigin(ProjectInspectorSelection.commit(commit).id)

                        case .mark(let mark):
                            let selected = inspector?.isSameSelection(as: .mark(mark)) == true
                            Button {
                                inspector = .mark(mark)
                            } label: {
                                HStack(spacing: FizzSpacing.row) {
                                    ProjectAccentColor.color(for: project.path)
                                        .frame(width: 2)
                                        .clipShape(Capsule())

                                    FizzIcon(.xs, symbol: mark.kind == .gitSnapshot ? "diamond.fill" : "diamond")
                                        .foregroundStyle(.secondary)

                                    FizzEyebrow(title: "MARK")
                                        .frame(width: 54, alignment: .leading)

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(mark.projectCheckpointTitle)
                                            .font(FizzTypography.body)
                                        HStack(spacing: 6) {
                                            TagChip(
                                                text: mark.kind == .gitSnapshot ? FizzL10n.text("可还原标记", "Restorable checkpoint") : FizzL10n.text("纯记录", "Record only"),
                                                tint: Color.secondary,
                                                compact: true
                                            )
                                            if mark.pinned {
                                                TagChip(text: FizzL10n.text("⭐ 已保留", "⭐ Pinned"), compact: true)
                                            }
                                            Text(Format.relative(mark.createdAt))
                                                .foregroundStyle(.secondary)
                                        }
                                        .font(FizzTypography.micro)
                                    }

                                    Spacer(minLength: 8)

                                    FizzIcon(.xs, symbol: "chevron.right")
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 7)
                                .padding(.horizontal, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .background(
                                selected ? FizzTheme.selectedFill : Color.clear,
                                in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                            )
                            .accessibilityHint(FizzCopy.openInspectorHint)
                            .fizzInspectorOrigin(ProjectInspectorSelection.mark(mark).id)
                        }

                        if entry.id != entries.last?.id {
                            FizzSectionDivider()
                        }
                    }
                }
            }
        }
    }

    private func quickSaveCard(_ git: GitDetail) -> some View {
        let hasSecretRisk = envGuardIssue != nil || !trackedSecretFiles.isEmpty
        let shouldBlockPush = saveVersionAlsoPush && hasSecretRisk

        return ProjectInspectorCard(title: FizzL10n.text("保存所有改动", "Save all changes"), symbol: "bookmark.circle.fill") {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                HStack(spacing: FizzSpacing.row) {
                    TextField(FizzL10n.text("写一句这次改了什么", "Describe what changed in one line"), text: Binding(
                        get: { saveVersionMessage },
                        set: { newValue in
                            if newValue != saveVersionMessage {
                                saveVersionHasUserEdited = true
                                saveVersionIsAIGenerated = false
                            }
                            saveVersionMessage = newValue
                        }
                    ))
                    .textFieldStyle(.plain)
                    .font(FizzTypography.body)
                    .padding(.horizontal, 10)
                    .frame(height: FizzControlHeight.standard.rawValue)
                    .background(
                        FizzTheme.recessedFill,
                        in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                    )
                    .fizzOutline(radius: FizzRadius.control)
                    .disabled(isBusy)

                    if isGeneratingSaveMessage {
                        ProgressView()
                            .controlSize(.mini)
                    } else if saveVersionIsAIGenerated {
                        TagChip(text: FizzL10n.text("✦ AI 拟定", "✦ AI draft"), tint: Color.secondary, compact: true)
                    }
                }

                if git.remote != nil {
                    Toggle(FizzL10n.text("同时上传到云端", "Also upload this version"), isOn: $saveVersionAlsoPush)
                        .toggleStyle(FizzCheckboxStyle())
                        .font(FizzTypography.body)
                }

                if showEnvGuardPanel && hasSecretRisk {
                    VStack(alignment: .leading, spacing: FizzSpacing.row) {
                        if let envGuardIssue {
                            HStack(spacing: FizzSpacing.row) {
                                FizzIcon(.md, symbol: "exclamationmark.shield.fill")
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(envGuardIssue.title(for: copyMode))
                                        .font(FizzTypography.cardTitle)
                                    Text(envGuardIssue.detail)
                                        .font(FizzTypography.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                FizzActionButton(title: FizzL10n.text("把 .env 加入忽略列表", "Ignore .env"), height: .compact) {
                                    Task { await fixEnvGitignore() }
                                }
                            }
                        }
                        if !trackedSecretFiles.isEmpty {
                            HStack(spacing: 6) {
                                FizzIcon(.sm, symbol: "key.fill")
                                    .foregroundStyle(.secondary)
                                Text(FizzL10n.text("已跟踪文件疑似含密钥：\(trackedSecretFiles.prefix(3).joined(separator: "、"))", "Possible secrets in tracked files: \(trackedSecretFiles.prefix(3).joined(separator: ", "))"))
                                    .font(FizzTypography.cardTitle)
                            }
                            Text(FizzL10n.text("建议先把真实密钥移到 .env 再上传到云端，避免泄露。", "Move real secrets into .env before uploading so they aren’t exposed."))
                                .font(FizzTypography.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        FizzTheme.mutedFill,
                        in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                    )
                }
            }
            FlowLayout(spacing: FizzSpacing.row) {
                FizzActionButton(title: FizzL10n.text("取消", "Cancel"), height: .compact) {
                    inspector = nil
                    showEnvGuardPanel = false
                }
                .disabled(isBusy)

                if shouldBlockPush {
                    FizzActionButton(title: FizzL10n.text("先处理密钥风险", "Review secrets first"), symbol: "exclamationmark.shield", height: .compact) {
                        showEnvGuardPanel.toggle()
                    }
                    .foregroundStyle(.secondary)
                } else {
                    FizzActionButton(
                        title: saveVersionAlsoPush ? FizzL10n.text("保存并上传", "Save and upload") : FizzL10n.text("确认保存", "Save version"),
                        height: .compact,
                        prominence: .primary
                    ) {
                        performSaveVersion(push: saveVersionAlsoPush)
                    }
                    .disabled(saveVersionMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isBusy)
                }
            }
        }
    }

    private func openSaveVersion() {
        let selection = ProjectInspectorSelection.version(.save)
        guard inspector?.isSameSelection(as: selection) != true else { return }
        inspector = selection
        guard copyMode == .plain, hasDirtyChanges else { return }
        showEnvGuardPanel = false
        saveVersionHasUserEdited = false
        saveVersionIsAIGenerated = false
        saveVersionMessage = CommitMessageGenerator.ruleBased(
            project: project,
            changedFiles: changes.map(\.path),
            copyMode: copyMode
        )

        guard SummaryPreferences.isEnabled() else { return }
        let filePaths = changes.map(\.path)
        Task {
            isGeneratingSaveMessage = true
            defer { isGeneratingSaveMessage = false }
            if let aiMessage = await SummaryEngine.shared.generateCommitMessage(
                for: project,
                changedFiles: filePaths,
                copyMode: copyMode
            ), !saveVersionHasUserEdited {
                saveVersionMessage = aiMessage
                saveVersionIsAIGenerated = true
            }
        }
    }

    private func performSaveVersion(push: Bool) {
        let message = saveVersionMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty, !isBusy else { return }
        performFileWrite(
            push ? FizzL10n.text("保存并上传版本", "Save and upload version") : FizzL10n.text("存个版本", "Save a version"),
            onSuccess: {
                if inspector?.isSameSelection(as: .version(.save)) == true { inspector = nil }
                saveVersionMessage = ""
                showEnvGuardPanel = false
            }
        ) {
            let stageResult = await GitService.stageAll(in: directory)
            guard stageResult.succeeded else { return stageResult }
            if push {
                return await GitService.commitAndPush(message, in: directory)
            }
            return await GitService.commit(message, in: directory)
        }
    }

    private func fixEnvGitignore() async {
        guard LightweightProjectCheckService.addEnvFilesToGitignore(in: directory) else { return }
        let issues = await LightweightProjectCheckService.check(directory: directory, copyMode: copyMode)
        envGuardIssue = issues.first { $0.kind == .unignoredEnvFile }
        showEnvGuardPanel = envGuardIssue != nil
        await refreshAfterWrite()
        ToastCenter.shared.show(
            FizzL10n.text("已把 .env 加入忽略列表", "Added .env to the ignore list"),
            symbol: "checkmark.shield.fill",
            tint: FizzTheme.statusSuccess,
            subtitle: FizzL10n.text("之后上传代码不会泄露这些密钥文件", "Future uploads will skip these secret files.")
        )
    }

    private func perform(_ action: GitSyncAction) async {
        guard !isBusy else { return }
        runningAction = action
        feedback = nil

        let result = await GitSyncService.run(action, in: directory)
        feedback = GitSyncFeedback(
            message: result.message,
            failed: !result.succeeded,
            date: Date()
        )
        if result.succeeded {
            ToastCenter.shared.show(
                result.message,
                symbol: "arrow.triangle.branch",
                tint: Color.secondary,
                subtitle: project.displayName,
                microViz: .gitMerge
            )
        }
        await refreshAfterWrite()
        runningAction = nil
    }

    private func performFileWrite(
        _ operation: String,
        onSuccess: @escaping () -> Void = {},
        action: @escaping () async -> GitActionResult
    ) {
        guard !isBusy else { return }
        busyOperation = operation
        feedback = nil
        Task {
            let result = await action()
            feedback = GitSyncFeedback(
                message: result.message,
                failed: !result.succeeded,
                date: Date()
            )
            if result.succeeded {
                ToastCenter.shared.show(
                    result.message,
                    symbol: "checkmark.circle.fill",
                    tint: FizzTheme.statusSuccess,
                    subtitle: project.displayName,
                    microViz: .compact(state: .done)
                )
            }
            if result.didMutate {
                onSuccess()
            }
            await refreshAfterWrite()
            busyOperation = nil
        }
    }

    private func performCommit(push: Bool) {
        guard canCommit else { return }
        let message = commitMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        performFileWrite(
            push ? FizzL10n.text("提交并推送", "Commit and push") : FizzL10n.text("提交", "Commit"),
            onSuccess: { commitMessage = "" }
        ) {
            if push {
                return await GitService.commitAndPush(message, in: directory)
            }
            return await GitService.commit(message, in: directory)
        }
    }

    private func performStashRestore() {
        performFileWrite(FizzL10n.text("恢复 Stash", "Apply stash")) {
            await GitService.stashPop(in: directory)
        }
    }

    private func refreshAfterWrite() async {
        await loadWorkspace()
        await onSyncCompleted()
        worktreeRefresh &+= 1
    }

    private func refreshAfterWorktreeWrite(mainPath: String) async {
        if PathTools.canonical(project.path) != mainPath {
            await store.refreshGit(for: mainPath)
        }
        await refreshAfterWrite()
    }

    private func loadWorkspace() async {
        loadingWorkspace = true
        async let changesTask = GitService.changes(directory)
        async let checkTask = LightweightProjectCheckService.check(directory: directory, copyMode: copyMode)
        async let secretsTask = DoctorService.findTrackedSecretFiles(in: directory)
        async let worktreesTask = GitWorktreeService.list(in: directory)
        let (freshChanges, issues, secretFiles, worktrees) = await (changesTask, checkTask, secretsTask, worktreesTask)
        guard !Task.isCancelled else { return }
        changes = freshChanges
        linkedWorktreeCount = worktrees.filter { !$0.isMain }.count
        envGuardIssue = issues.first { $0.kind == .unignoredEnvFile }
        trackedSecretFiles = secretFiles
        loadingWorkspace = false
        if store.requestedSaveVersionForPath == project.path {
            store.requestedSaveVersionForPath = nil
            openSaveVersion()
        }
    }

    private func alert(for confirmation: GitConfirmation) -> Alert {
        switch confirmation {
        case .sync(let action):
            Alert(
                title: Text(FizzL10n.text("\(action.title) \(project.displayName)？", "\(syncMenuTitle(for: action)) · \(project.displayName)?")),
                message: Text(action.confirmation(for: copyMode)),
                primaryButton: .cancel(Text(FizzL10n.text("取消", "Cancel"))),
                secondaryButton: .default(Text(FizzL10n.text(action.title, syncMenuTitle(for: action)))) {
                    Task { await perform(action) }
                }
            )
        case .stashRestore:
            Alert(
                title: Text(FizzL10n.text("恢复最近一次 Stash？", "Apply the latest stash?")),
                message: Text(FizzL10n.text("当前工作区改动可能与 Stash 冲突。冲突时会保留 Stash，不会静默丢弃。", "Your working tree may conflict with the stash. If it does, Git will keep the stash.")),
                primaryButton: .cancel(Text(FizzL10n.text("取消", "Cancel"))),
                secondaryButton: .default(Text(FizzL10n.text("恢复", "Restore"))) {
                    performStashRestore()
                }
            )
        }
    }

    private func symbol(for action: GitSyncAction) -> String {
        switch action {
        case .fetch: "arrow.triangle.2.circlepath"
        case .pull: "arrow.down"
        case .push: "arrow.up"
        }
    }

    private func codeColor(_ change: GitChange) -> Color {
        if change.untracked { return Color.secondary }
        if change.conflicted { return FizzTheme.statusDanger }
        if change.isDeleted { return FizzTheme.statusDanger }
        if change.displayCode.contains("A") { return FizzTheme.statusSuccess }
        if change.displayCode.contains("M") { return FizzTheme.statusWarning }
        return .secondary
    }

}

private enum GitConfirmation: Identifiable {
    case sync(GitSyncAction)
    case stashRestore

    var id: String {
        switch self {
        case .sync(let action): "sync-\(action.rawValue)"
        case .stashRestore: "stash-restore"
        }
    }
}

private struct GitSyncFeedback {
    let message: String
    let failed: Bool
    let date: Date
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

import SwiftUI

@MainActor @Observable
final class GitWorkspaceModel {
    private(set) var projectPath: String
    var changes: [GitChange] = []
    var worktreeRefresh = 0
    var linkedWorktreeCount: Int?
    var worktreeWriteInProgress = false
    var showAdvancedGit = false
    var loadingWorkspace = false
    var commitMessage = ""
    var confirmation: GitConfirmation?
    var runningAction: GitSyncAction?
    var busyOperation: String?
    var feedback: GitSyncFeedback?
    var saveVersionMessage = ""
    var saveVersionIsAIGenerated = false
    var saveVersionHasUserEdited = false
    var saveVersionAlsoPush = false
    var isGeneratingSaveMessage = false
    var envGuardIssue: LightweightProjectIssue?
    var trackedSecretFiles: [String] = []
    var showEnvGuardPanel = false

    init(projectPath: String) {
        self.projectPath = projectPath
    }

    func attach(to path: String) {
        guard path != projectPath else { return }
        projectPath = path
        changes = []
        worktreeRefresh = 0
        linkedWorktreeCount = nil
        worktreeWriteInProgress = false
        showAdvancedGit = false
        loadingWorkspace = false
        commitMessage = ""
        confirmation = nil
        runningAction = nil
        busyOperation = nil
        feedback = nil
        saveVersionMessage = ""
        saveVersionIsAIGenerated = false
        saveVersionHasUserEdited = false
        saveVersionAlsoPush = false
        isGeneratingSaveMessage = false
        envGuardIssue = nil
        trackedSecretFiles = []
        showEnvGuardPanel = false
    }

    var directory: URL { URL(fileURLWithPath: projectPath) }

    var isGitWriteInProgress: Bool {
        runningAction != nil || busyOperation != nil
    }

    var isBusy: Bool {
        isGitWriteInProgress || worktreeWriteInProgress
    }

    var stagedCount: Int {
        changes.filter(\.hasStagedChanges).count
    }

    var unstagedCount: Int {
        changes.filter(\.hasUnstagedChanges).count
    }

    var hasDirtyChanges: Bool {
        !changes.isEmpty
    }

    var canCommit: Bool {
        !commitMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && stagedCount > 0
            && !isBusy
    }

    func loadWorkspace() async {
        loadingWorkspace = true
        let mode = CopyModePreferences.mode()
        async let changesTask = GitService.changes(directory)
        async let checkTask = LightweightProjectCheckService.check(directory: directory, copyMode: mode)
        async let secretsTask = DoctorService.findTrackedSecretFiles(in: directory)
        async let worktreesTask = GitWorktreeService.list(in: directory)
        let (freshChanges, issues, secretFiles, worktrees) = await (changesTask, checkTask, secretsTask, worktreesTask)
        guard !Task.isCancelled else { return }
        changes = freshChanges
        linkedWorktreeCount = worktrees.filter { !$0.isMain }.count
        envGuardIssue = issues.first { $0.kind == .unignoredEnvFile }
        trackedSecretFiles = secretFiles
        loadingWorkspace = false
    }

    func prepareSaveVersion(project: RepoProject, copyMode: CopyMode) {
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

    func performSaveVersion(
        push: Bool,
        onSuccess: @escaping () -> Void,
        afterWrite: @escaping () async -> Void
    ) {
        let message = saveVersionMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty, !isBusy else { return }
        performFileWrite(
            push ? FizzL10n.text("保存并上传版本", "Save and upload version") : FizzL10n.text("存个版本", "Save a version"),
            onSuccess: onSuccess,
            afterWrite: afterWrite
        ) {
            let stageResult = await GitService.stageAll(in: self.directory)
            guard stageResult.succeeded else { return stageResult }
            if push {
                return await GitService.commitAndPush(message, in: self.directory)
            }
            return await GitService.commit(message, in: self.directory)
        }
    }

    func fixEnvGitignore(copyMode: CopyMode, afterWrite: @escaping () async -> Void) async {
        guard LightweightProjectCheckService.addEnvFilesToGitignore(in: directory) else { return }
        let issues = await LightweightProjectCheckService.check(directory: directory, copyMode: copyMode)
        envGuardIssue = issues.first { $0.kind == .unignoredEnvFile }
        showEnvGuardPanel = envGuardIssue != nil
        await loadWorkspace()
        await afterWrite()
        ToastCenter.shared.show(
            FizzL10n.text("已把 .env 加入忽略列表", "Added .env to the ignore list"),
            symbol: "checkmark.shield.fill",
            tint: FizzTheme.statusSuccess,
            subtitle: FizzL10n.text("之后上传代码不会泄露这些密钥文件", "Future uploads will skip these secret files.")
        )
    }

    func perform(_ action: GitSyncAction, afterWrite: @escaping () async -> Void) async {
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
                subtitle: URL(fileURLWithPath: projectPath).lastPathComponent,
                microViz: .gitMerge
            )
        }
        await loadWorkspace()
        await afterWrite()
        worktreeRefresh &+= 1
        runningAction = nil
    }

    func performFileWrite(
        _ operation: String,
        onSuccess: @escaping () -> Void = {},
        afterWrite: @escaping () async -> Void,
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
                    subtitle: URL(fileURLWithPath: self.projectPath).lastPathComponent,
                    microViz: .compact(state: .done)
                )
            }
            if result.didMutate {
                onSuccess()
            }
            await loadWorkspace()
            await afterWrite()
            worktreeRefresh &+= 1
            busyOperation = nil
        }
    }

    func performCommit(push: Bool, afterWrite: @escaping () async -> Void) {
        guard canCommit else { return }
        let message = commitMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        performFileWrite(
            push ? FizzL10n.text("提交并推送", "Commit and push") : FizzL10n.text("提交", "Commit"),
            onSuccess: { self.commitMessage = "" },
            afterWrite: afterWrite
        ) {
            if push {
                return await GitService.commitAndPush(message, in: self.directory)
            }
            return await GitService.commit(message, in: self.directory)
        }
    }

    func performStashRestore(afterWrite: @escaping () async -> Void) {
        performFileWrite(
            FizzL10n.text("恢复 Stash", "Apply stash"),
            afterWrite: afterWrite
        ) {
            await GitService.stashPop(in: self.directory)
        }
    }

    func alert(for confirmation: GitConfirmation, afterWrite: @escaping () async -> Void) -> Alert {
        switch confirmation {
        case .sync(let action):
            Alert(
                title: Text(FizzL10n.text("\(action.title) \(URL(fileURLWithPath: projectPath).lastPathComponent)？", "\(action.title) · \(URL(fileURLWithPath: projectPath).lastPathComponent)?")),
                message: Text(action.confirmation(for: CopyModePreferences.mode())),
                primaryButton: .cancel(Text(FizzL10n.text("取消", "Cancel"))),
                secondaryButton: .default(Text(action.title)) {
                    Task { await self.perform(action, afterWrite: afterWrite) }
                }
            )
        case .stashRestore:
            Alert(
                title: Text(FizzL10n.text("恢复最近一次 Stash？", "Apply the latest stash?")),
                message: Text(FizzL10n.text("当前工作区改动可能与 Stash 冲突。冲突时会保留 Stash，不会静默丢弃。", "Your working tree may conflict with the stash. If it does, Git will keep the stash.")),
                primaryButton: .cancel(Text(FizzL10n.text("取消", "Cancel"))),
                secondaryButton: .default(Text(FizzL10n.text("恢复", "Restore"))) {
                    Task { self.performStashRestore(afterWrite: afterWrite) }
                }
            )
        }
    }
}

enum GitConfirmation: Identifiable {
    case sync(GitSyncAction)
    case stashRestore

    var id: String {
        switch self {
        case .sync(let action): "sync-\(action.rawValue)"
        case .stashRestore: "stash-restore"
        }
    }
}

struct GitSyncFeedback {
    let message: String
    let failed: Bool
    let date: Date
}

struct VersionInspectorContent: View {
    @Environment(RepositoryStore.self) private var store
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain

    let project: RepoProject
    let detail: ProjectDetail
    let selection: ProjectInspectorSelection
    @Bindable var model: GitWorkspaceModel
    let onClose: () -> Void
    let onGitChanged: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            if case .version(let page) = selection {
                if page == .protection {
                    FizzMascotSticker(artwork: .rewind, size: 108)
                    Text(FizzL10n.text("开启后可从第一条基线查看变化或还原文件。", "Turn it on to see changes or restore files from the first snapshot."))
                        .font(FizzTypography.body).foregroundStyle(FizzTheme.secondaryInk)
                    EnableVersionProtectionButton(project: project, prominence: .primary)
                } else if let git = detail.git {
                    switch page {
                    case .status:
                        ProjectInspectorCard(title: FizzL10n.text("远程", "Remote"), symbol: "network") {
                            if let remote = git.remote {
                                remoteRow(remote)
                            } else {
                                Text(FizzL10n.text("未配置远程仓库", "No remote configured"))
                                    .font(FizzTypography.caption)
                            }
                            if let runningAction = model.runningAction {
                                ProgressView(FizzL10n.text("\(runningAction.title)进行中", "\(runningAction.title) in progress"))
                                    .controlSize(.small)
                            }
                            syncMenu
                        }
                    case .save:
                        if copyMode == .plain && model.hasDirtyChanges {
                            quickSaveCard(git)
                        }
                        commitPanel
                    case .changes:
                        ProjectInspectorCard(title: FizzL10n.text("改动文件", "Changed files"), symbol: selection.symbol) {
                            Text(FizzL10n.text("\(model.stagedCount) 个已暂存 · \(model.unstagedCount) 个未暂存", "\(model.stagedCount) staged · \(model.unstagedCount) unstaged"))
                                .font(FizzTypography.body)
                            fileActions(git)
                        }
                    case .worktrees:
                        GitWorktreePanel(
                            directory: model.directory,
                            gitRefresh: model.worktreeRefresh,
                            gitIsBusy: model.isGitWriteInProgress,
                            isWriting: $model.worktreeWriteInProgress,
                            onGitChanged: { mainPath in
                                if PathTools.canonical(project.path) != mainPath {
                                    await store.refreshGit(for: mainPath)
                                }
                                await model.loadWorkspace()
                                await onGitChanged()
                                model.worktreeRefresh &+= 1
                            }
                        )
                    case .protection:
                        EmptyView()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var syncMenu: some View {
        FizzMenuButton(title: FizzL10n.text("同步远程仓库", copyMode == .plain ? "Sync saved versions" : "Sync with remote")) {
            ForEach(GitSyncAction.allCases) { action in
                Button(syncMenuTitle(for: action), systemImage: symbol(for: action)) {
                    model.confirmation = .sync(action)
                }
            }
        }
        .disabled(model.isBusy || model.loadingWorkspace)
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
                TextField(copyMode == .plain ? FizzL10n.text("写一句这次改了什么", "Describe what changed in one line") : FizzL10n.text("一行提交信息", "Commit message (one line)"), text: $model.commitMessage)
                    .textFieldStyle(.plain)
                    .font(FizzTypography.body)
                    .padding(.horizontal, 10)
                    .frame(height: FizzControlHeight.standard.rawValue)
                    .background(
                        FizzTheme.recessedFill,
                        in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                    )
                    .fizzOutline(radius: FizzRadius.control)
                    .onSubmit { model.performCommit(push: false, afterWrite: onGitChanged) }
                    .disabled(model.isBusy)

                HStack(spacing: 6) {
                    Text(model.stagedCount > 0
                        ? (copyMode == .plain ? FizzL10n.text("已选中 \(model.stagedCount) 个要存的文件", "\(model.stagedCount) \(model.stagedCount == 1 ? "file" : "files") selected to save") : FizzL10n.text("已暂存 \(model.stagedCount) 个文件", "\(model.stagedCount) \(model.stagedCount == 1 ? "file" : "files") staged"))
                        : (copyMode == .plain ? FizzL10n.text("点左侧文件，在详情中暂存要保存的改动", "Select a file on the left and stage it in its details.") : FizzL10n.text("先暂存文件再提交", "Stage files before committing.")))
                        .font(FizzTypography.caption)
                        .foregroundStyle(model.stagedCount > 0 ? .secondary : .tertiary)
                    Spacer(minLength: 8)
                    if let busyOperation = model.busyOperation {
                        ProgressView()
                            .controlSize(.mini)
                        Text(busyOperation)
                            .font(FizzTypography.micro)
                            .foregroundStyle(.secondary)
                    }
                }
                FlowLayout(spacing: FizzSpacing.row) {
                    FizzActionButton(title: commitCopy.text, height: .compact) {
                        model.performCommit(push: false, afterWrite: onGitChanged)
                    }
                    .help(commitCopy.proHint ?? FizzL10n.text("提交已暂存改动", "Commit staged changes"))
                    FizzActionButton(title: commitPushCopy.text, height: .compact, prominence: .primary) {
                        model.performCommit(push: true, afterWrite: onGitChanged)
                    }
                    .help(commitPushCopy.proHint ?? FizzL10n.text("提交已暂存改动并推送当前分支", "Commit staged changes and push the current branch"))
                }
                .disabled(!model.canCommit)
            }
        }
    }

    private func quickSaveCard(_ git: GitDetail) -> some View {
        let hasSecretRisk = model.envGuardIssue != nil || !model.trackedSecretFiles.isEmpty
        let shouldBlockPush = model.saveVersionAlsoPush && hasSecretRisk

        return ProjectInspectorCard(title: FizzL10n.text("保存所有改动", "Save all changes"), symbol: "bookmark.circle.fill") {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                HStack(spacing: FizzSpacing.row) {
                    TextField(FizzL10n.text("写一句这次改了什么", "Describe what changed in one line"), text: Binding(
                        get: { model.saveVersionMessage },
                        set: { newValue in
                            if newValue != model.saveVersionMessage {
                                model.saveVersionHasUserEdited = true
                                model.saveVersionIsAIGenerated = false
                            }
                            model.saveVersionMessage = newValue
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
                    .disabled(model.isBusy)

                    if model.isGeneratingSaveMessage {
                        ProgressView()
                            .controlSize(.mini)
                    } else if model.saveVersionIsAIGenerated {
                        TagChip(text: FizzL10n.text("✦ AI 拟定", "✦ AI draft"), tint: Color.secondary, compact: true)
                    }
                }

                if git.remote != nil {
                    Toggle(FizzL10n.text("同时上传到云端", "Also upload this version"), isOn: $model.saveVersionAlsoPush)
                        .toggleStyle(FizzCheckboxStyle())
                        .font(FizzTypography.body)
                }

                if model.showEnvGuardPanel && hasSecretRisk {
                    VStack(alignment: .leading, spacing: FizzSpacing.row) {
                        if let envGuardIssue = model.envGuardIssue {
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
                                    Task { await model.fixEnvGitignore(copyMode: copyMode, afterWrite: onGitChanged) }
                                }
                            }
                        }
                        if !model.trackedSecretFiles.isEmpty {
                            HStack(spacing: 6) {
                                FizzIcon(.sm, symbol: "key.fill")
                                    .foregroundStyle(.secondary)
                                Text(FizzL10n.text("已跟踪文件疑似含密钥：\(model.trackedSecretFiles.prefix(3).joined(separator: "、"))", "Possible secrets in tracked files: \(model.trackedSecretFiles.prefix(3).joined(separator: ", "))"))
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
                    onClose()
                    model.showEnvGuardPanel = false
                }
                .disabled(model.isBusy)

                if shouldBlockPush {
                    FizzActionButton(title: FizzL10n.text("先处理密钥风险", "Review secrets first"), symbol: "exclamationmark.shield", height: .compact) {
                        model.showEnvGuardPanel.toggle()
                    }
                    .foregroundStyle(.secondary)
                } else {
                    FizzActionButton(
                        title: model.saveVersionAlsoPush ? FizzL10n.text("保存并上传", "Save and upload") : FizzL10n.text("确认保存", "Save version"),
                        height: .compact,
                        prominence: .primary
                    ) {
                        model.performSaveVersion(
                            push: model.saveVersionAlsoPush,
                            onSuccess: {
                                onClose()
                                model.saveVersionMessage = ""
                                model.showEnvGuardPanel = false
                            },
                            afterWrite: onGitChanged
                        )
                    }
                    .disabled(model.saveVersionMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isBusy)
                }
            }
        }
    }

    private func fileActions(_ git: GitDetail) -> some View {
        HStack(spacing: FizzSpacing.row) {
            FizzIconButton(title: FizzL10n.text("全部暂存", copyMode == .plain ? "Select all" : "Stage all"), symbol: "plus", height: .compact) {
                model.performFileWrite(
                    FizzL10n.text("暂存全部改动", "Stage all changes"),
                    afterWrite: onGitChanged
                ) {
                    await GitService.stageAll(in: model.directory)
                }
            }
            .disabled(model.isBusy || model.changes.allSatisfy { !$0.hasUnstagedChanges })

            FizzMenuButton(title: FizzL10n.text("更多文件操作", "More file actions")) {
                Button(FizzL10n.text("全部取消暂存", copyMode == .plain ? "Deselect all" : "Unstage all"), systemImage: "minus") {
                    model.performFileWrite(
                        FizzL10n.text("取消全部暂存", "Unstage all changes"),
                        afterWrite: onGitChanged
                    ) {
                        await GitService.unstageAll(in: model.directory)
                    }
                }
                .disabled(model.stagedCount == 0)

                Divider()

                Button(
                    copyMode == .plain ? FizzCopy.stashAction(.plain).text : FizzL10n.text("暂存当前改动", "Stash current changes"),
                    systemImage: "archivebox"
                ) {
                    model.performFileWrite(
                        FizzL10n.text("暂存当前改动", "Stash current changes"),
                        afterWrite: onGitChanged
                    ) {
                        await GitService.stashPush(in: model.directory)
                    }
                }
                .disabled(!model.hasDirtyChanges)
                .help(FizzCopy.stashAction(copyMode).proHint ?? "")

                Button(
                    copyMode == .plain ? FizzL10n.text("取回之前收起的改动", "Bring back saved changes") : FizzL10n.text("恢复最近一次 Stash", "Apply latest stash"),
                    systemImage: "arrow.uturn.backward"
                ) {
                    model.confirmation = .stashRestore
                }
                .disabled(git.stashCount == 0)
            }
            .disabled(model.isBusy)
        }
    }

    private func syncMenuTitle(for action: GitSyncAction) -> String {
        guard copyMode == .plain else { return action.title }
        switch action {
        case .fetch: return FizzL10n.text("检查云端有没有更新", "Check for updates")
        case .pull: return FizzCopy.pullAction(.plain).text
        case .push: return FizzL10n.text("上传已存版本到云端", "Upload saved versions")
        }
    }

    private func symbol(for action: GitSyncAction) -> String {
        switch action {
        case .fetch: "arrow.triangle.2.circlepath"
        case .pull: "arrow.down"
        case .push: "arrow.up"
        }
    }
}

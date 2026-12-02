import SwiftUI

struct ProjectInspectorPanel: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let project: RepoProject
    let detail: ProjectDetail
    let selection: ProjectInspectorSelection
    let onClose: () -> Void
    let onGitChanged: () async -> Void
    var onOpenProject: (() -> Void)? = nil
    var onSelect: ((ProjectInspectorSelection) -> Void)? = nil
    var versionContent: AnyView? = nil
    @State private var showsHandoffHelp = false

    var body: some View {
        content
            .accessibilityElement(children: .contain)
            .accessibilityLabel(FizzL10n.text("右侧详情", "Details"))
    }

    private var content: some View {
        VStack(spacing: 0) {
            header
                .padding(FizzSpacing.panel)

            FizzSectionDivider().padding(.horizontal, FizzSpacing.panel)

            Group {
                if case .handoff(let scenario) = resolvedSelection {
                    HandoffInspectorView(project: project, scenario: scenario) { onSelect?(.handoff($0)) }
                } else {
                    ScrollView(.vertical) {
                        detailContent
                            .padding(FizzSpacing.panel)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .id(resolvedSelection.id)
            .transition(.opacity)
            .animation(FizzMotion.fade(reduceMotion, FizzMotion.quick), value: resolvedSelection.id)
        }
    }

    private var header: some View {
        let selection = resolvedSelection
        let title: String = if case .service(.check(let id)) = selection {
            store.doctorReports[project.path]?.issues.first { $0.id == id }?.title(for: CopyModePreferences.mode())
                ?? FizzL10n.text("运行前体检", "Run checks")
        } else {
            selection.title(project: project)
        }
        let subtitle = selection.subtitle(project: project)
        let titleLineLimit = if case .file = selection { 1 } else { 2 }
        return HStack(alignment: .top, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                    .fill(ProjectAccentColor.color(for: project.path).opacity(0.11))
                FizzIcon(.md, symbol: selection.symbol, ink: ProjectAccentColor.color(for: project.path))
            }
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(FizzTypography.sectionTitle)
                    .lineLimit(titleLineLimit)
                    .truncationMode(titleLineLimit == 1 ? .middle : .tail)
                    .help(title)
                    .accessibilityAddTraits(.isHeader)
                Text(onOpenProject == nil ? subtitle : "\(project.displayName) · \(subtitle)")
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .id(selection.id)
            .transition(RightDrawerMotion.headerSwapTransition(reduceMotion: reduceMotion))
            .animation(FizzMotion.fade(reduceMotion, FizzMotion.quick), value: selection.id)

            if case .handoff = selection {
                FizzIconButton(
                    title: FizzL10n.text("什么是接力卡", "What is a handoff card?"),
                    symbol: "questionmark.circle",
                    height: .compact
                ) {
                    showsHandoffHelp.toggle()
                }
                .popover(isPresented: $showsHandoffHelp, arrowEdge: .bottom) {
                    handoffHelp
                }
            }

            FizzIconButton(
                title: FizzL10n.text("关闭详情", "Close details"),
                symbol: "xmark",
                height: .compact,
                action: onClose
            )
            .keyboardShortcut(.cancelAction)
        }
    }

    private var handoffHelp: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            Text(FizzL10n.text("什么是接力卡", "What is a handoff card?"))
                .font(FizzTypography.sectionTitle)
            Text(FizzL10n.text(
                "它把项目进度、最近 AI 对话目标和脱敏上下文整理成一张卡，换个工具或交给队友时复制即可接着做。",
                "It packages project progress, the latest AI goal, and redacted context into one card so you can copy it into another tool or hand it to a teammate."
            ))
            .font(FizzTypography.caption)
            .foregroundStyle(FizzTheme.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
            Text(FizzL10n.text(
                "换工具接着做、丢给 AI 修报错、写交接说明三种场景可选；支持复制 Markdown 或导出 PNG 图片。",
                "Choose resume, troubleshooting, or handoff notes. Copy Markdown or export a PNG image."
            ))
            .font(FizzTypography.caption)
            .foregroundStyle(FizzTheme.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(FizzSpacing.panel)
        .frame(width: 300, alignment: .leading)
    }

    @ViewBuilder
    private var detailContent: some View {
        switch resolvedSelection {
        case .file(let change):
            ProjectFileInspector(
                project: project,
                change: change,
                onGitChanged: onGitChanged
            )
            .id(change.id)

        case .branch(let branch):
            ProjectBranchInspector(
                project: project,
                branch: branch,
                remote: detail.git?.remote,
                onGitChanged: onGitChanged
            )
            .id(branch.id)

        case .commit(let commit):
            ProjectCommitInspector(
                project: project,
                commit: commit,
                remote: detail.git?.remote
            )
            .id(commit.id)

        case .session(let session):
            ProjectSessionInspector(
                project: project,
                session: session,
                onGitChanged: onGitChanged,
                onOpenProject: onOpenProject,
                onSelect: onSelect
            )
            .id(session.stableID)

        case .mark(let mark, let file):
            ProjectMarkInspector(
                project: project,
                mark: mark,
                initialFile: file,
                onGitChanged: onGitChanged
            )
            .id(selection.id)

        case .document(let doc):
            ProjectDocumentInspector(project: project, doc: doc)
                .id(doc.id)

        case .service(let service):
            ProjectServiceInspector(project: project, service: service, onSelect: onSelect)
                .id(service.id)

        case .version:
            versionContent.id(selection.id)

        case .handoff:
            EmptyView()
        }
    }

    private var resolvedSelection: ProjectInspectorSelection {
        guard case .mark(let mark, let file) = selection,
              let current = store.marks(for: project.path).first(where: { $0.id == mark.id })
        else {
            return selection
        }
        return .mark(current, file: file)
    }
}

struct ProjectInspectRow<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var selected = false
    var originID: String? = nil
    let action: () -> Void
    @ViewBuilder var content: Content
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                content
                Spacer(minLength: 0)
                FizzIcon(.xs, symbol: "chevron.right")
                    .foregroundStyle(.tertiary)
                    .offset(x: hovering ? 2 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 5)
            .frame(minHeight: FizzControlHeight.standard.rawValue)
            .contentShape(Rectangle())
            .background(
                selected ? FizzTheme.selectedFill : (hovering ? FizzTheme.selectedFill.opacity(0.55) : .clear),
                in: RoundedRectangle(cornerRadius: FizzRadius.control)
            )
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: action)
        .fizzQuietFocus()
        .onHover { hovering = $0 }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: hovering)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(FizzCopy.openInspectorHint)
        .fizzInspectorOrigin(originID)
    }
}

struct ProjectInspectorCard<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder let content: Content

    init(
        title: String,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            HStack(spacing: 7) {
                FizzIcon(.sm, symbol: symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: 14)
                    .accessibilityHidden(true)
                Text(title)
                    .font(FizzTypography.caption(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
            }

            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(FizzSpacing.card)
        .fizzCard(radius: FizzRadius.card, fill: FizzTheme.elevatedFill)
    }
}

struct ProjectInspectorFactRow: View {
    let label: String
    let value: String
    var mono = false
    var tint: Color = .primary

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label)
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: 84, alignment: .leading)

            Text(verbatim: value)
                .font(mono ? FizzTypography.mono : FizzTypography.body(.medium))
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ProjectInspectorFileName: View {
    let path: String

    var body: some View {
        Text(verbatim: URL(fileURLWithPath: path).lastPathComponent)
            .font(FizzTypography.monoSmall)
            .lineLimit(1)
            .truncationMode(.middle)
            .help(path)
            .accessibilityLabel(Text(verbatim: path))
    }
}

struct ProjectInspectorCodeSurface: View {
    let text: String
    var emptyText: String
    var height: CGFloat = 220

    var body: some View {
        ScrollView(.vertical) {
            Text(verbatim: text.isEmpty ? emptyText : text)
                .font(FizzTypography.monoSmall)
                .foregroundStyle(text.isEmpty ? Color.secondary : Color.primary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(9)
        }
        .scrollIndicators(.hidden)
        .frame(height: height)
        .fizzCard(radius: FizzRadius.inset, fill: FizzTheme.recessedFill)
    }
}

extension ProjectInspectorSelection {
    var symbol: String {
        switch self {
        case .file:
            "doc.text.magnifyingglass"
        case .branch:
            "arrow.triangle.branch"
        case .commit:
            "clock.arrow.circlepath"
        case .session:
            "bubble.left.and.bubble.right"
        case .mark:
            "diamond"
        case .document:
            "doc.plaintext"
        case .service(.development):
            "play.circle"
        case .service(.tests):
            "checkmark.seal"
        case .service(.script):
            "terminal"
        case .service(.scripts), .service(.logs):
            "terminal"
        case .service(.trial):
            "project-trial"
        case .service(.check), .service(.checkSettings):
            "stethoscope"
        case .version(.status), .version(.protection):
            "arrow.triangle.branch"
        case .version(.save):
            "bookmark"
        case .version(.changes):
            "square.and.pencil"
        case .version(.worktrees):
            "rectangle.stack"
        case .handoff:
            "doc.on.clipboard"
        }
    }

    func title(project: RepoProject) -> String {
        switch self {
        case .file(let change):
            URL(fileURLWithPath: change.path).lastPathComponent
        case .branch(let branch):
            branch.name
        case .commit(let commit):
            commit.subject
        case .session(let session):
            session.primaryIntent ?? FizzL10n.text(
                "\(HomeDashboardModel.toolTitle(session.tool)) 会话",
                "\(HomeDashboardModel.toolTitle(session.tool)) session"
            )
        case .mark(let mark, _):
            mark.projectCheckpointTitle
        case .document(let doc):
            doc.title
        case .service(.development):
            FizzL10n.text("开发服务", "Development service")
        case .service(.tests):
            project.test?.label ?? FizzL10n.text("测试", "Tests")
        case .service(.script(let script)):
            script.name
        case .service(.scripts):
            FizzL10n.text("脚本", "Scripts")
        case .service(.trial):
            FizzL10n.text("项目试跑", "Project trial run")
        case .service(.logs):
            FizzL10n.text("日志", "Logs")
        case .service(.check):
            FizzL10n.text("运行前体检", "Run checks")
        case .service(.checkSettings):
            FizzL10n.text("体检例外", "Check exemptions")
        case .version(.status):
            FizzL10n.text("当前版本状态", "Version status")
        case .version(.save):
            FizzL10n.text("存个版本", "Save a version")
        case .version(.changes):
            FizzCopy.uncommittedChanges(mode: CopyModePreferences.mode()).text
        case .version(.worktrees):
            FizzL10n.text("并行工作区", "Git worktrees")
        case .version(.protection):
            FizzL10n.text("版本保护", "Version protection")
        case .handoff:
            FizzL10n.text("接力卡", "Handoff card")
        }
    }

    func subtitle(project: RepoProject) -> String {
        switch self {
        case .file(let change):
            change.path
        case .branch(let branch):
            branch.upstream ?? FizzL10n.text("本地分支", "Local branch")
        case .commit(let commit):
            "\(commit.hash.prefix(8)) · \(commit.author)"
        case .session(let session):
            "\(HomeDashboardModel.toolTitle(session.tool)) · \(Format.relative(session.modified))"
        case .mark(let mark, let file):
            file ?? "\(Format.relative(mark.createdAt)) · \(mark.displayLabel)"
        case .document(let doc):
            "\(doc.file) · \(FizzL10n.text("\(doc.lines) 行", "\(doc.lines) \(doc.lines == 1 ? "line" : "lines")"))"
        case .service(.development):
            project.run?.command ?? project.path
        case .service(.tests):
            project.test?.command ?? project.path
        case .service(.script(let script)):
            script.command
        case .service, .version:
            project.displayName
        case .handoff(let scenario):
            scenario.title
        }
    }
}

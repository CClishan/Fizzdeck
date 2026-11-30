import SwiftUI

struct ProjectInspectorPanel: View {
    @Environment(RepositoryStore.self) private var store

    let project: RepoProject
    let detail: ProjectDetail
    let selection: ProjectInspectorSelection
    let onClose: () -> Void
    let onGitChanged: () async -> Void
    var onOpenProject: (() -> Void)? = nil
    var framed = false

    var body: some View {
        Group {
            if framed {
                let outline = RoundedRectangle(cornerRadius: FizzRadius.panel)
                content
                    .clipShape(outline)
                    .fizzOutline()
            } else {
                content.background(FizzTheme.sidebar)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("右侧详情", "Details"))
    }

    private var content: some View {
        VStack(spacing: 0) {
            header
                .padding(FizzSpacing.panel)

            FizzSectionDivider()
                .padding(.horizontal, framed ? FizzSpacing.panel : 0)

            ScrollView(.vertical) {
                detailContent
                    .padding(FizzSpacing.panel)
            }
            .scrollIndicators(.automatic)
        }
    }

    private var header: some View {
        let selection = resolvedSelection
        let title = selection.title(project: project)
        let subtitle = selection.subtitle(project: project)
        let titleLineLimit = if case .file = selection { 1 } else { 2 }
        return HStack(alignment: .top, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
                    .fill(ProjectAccentColor.color(for: project.path).opacity(0.11))
                FizzIcon(.md, symbol: selection.symbol)
                    .foregroundStyle(ProjectAccentColor.color(for: project.path))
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

            FizzIconButton(
                title: FizzL10n.text("关闭详情", "Close details"),
                symbol: "xmark",
                height: .compact,
                action: onClose
            )
            .keyboardShortcut(.cancelAction)
        }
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
                onOpenProject: onOpenProject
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
            ProjectServiceInspector(project: project, service: service)
                .id(service.id)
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
        .fizzCard(radius: FizzRadius.card)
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
        ScrollView([.vertical, .horizontal]) {
            Text(verbatim: text.isEmpty ? emptyText : text)
                .font(FizzTypography.monoSmall)
                .foregroundStyle(text.isEmpty ? Color.secondary : Color.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(9)
        }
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
        }
    }
}

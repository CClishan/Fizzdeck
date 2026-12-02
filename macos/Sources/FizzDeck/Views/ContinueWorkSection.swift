import SwiftUI

struct ContinueWorkSection: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.projectNavigationFlight) private var navigationFlight
    @Environment(\.handoffPeekMorph) private var handoffMorph
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    let minimumCardHeight: CGFloat
    let onProjectHover: (String, Bool) -> Void

    var body: some View {
        let limit = copyMode == .plain ? 3 : 4
        let items = store.localSessionsLinked ? DashboardMetrics.continueWorkItems(projects: store.projects, limit: limit) : []
        return VStack(alignment: .leading, spacing: FizzSpacing.row) {
            if items.isEmpty {
                ForEach(HomeSort.recent.sort(store.projects).prefix(limit)) { project in
                    projectCard(project)
                }
            } else {
                ForEach(items, id: \.project.path) { item in
                    projectCard(item.project, item: item)
                }
            }
        }
    }

    private func projectCard(_ project: RepoProject, item: ContinueWorkItem? = nil) -> some View {
        ContinueWorkCard(project: project, item: item, minimumHeight: minimumCardHeight, onProjectHover: { onProjectHover(project.path, $0) }) {
            if handoffMorph?.isFlying == true { handoffMorph?.cancel() }
            navigationFlight?.beginEnter(
                projectPath: project.path,
                title: project.displayName,
                kind: .continueCard,
                origin: .workbench,
                reduceMotion: reduceMotion,
                handoffMorphActive: false
            )
            store.openProject(project, tab: .progress, sessionID: item?.session.id)
        }
        .anchorPreference(key: FizzTopologyAnchors.self, value: .bounds) { [.project(project.path): $0] }
        .onDisappear { onProjectHover(project.path, false) }
    }
}

private struct ContinueWorkCard: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.hoverPeek) private var hoverPeek

    let project: RepoProject
    let item: ContinueWorkItem?
    let minimumHeight: CGFloat
    let onProjectHover: (Bool) -> Void
    let onOpen: () -> Void

    @State private var hovering = false
    @State private var editors: [ProjectEditor] = []

    var body: some View {
        let availableEditors = ProjectEditor.cachedAvailable(for: project.path) ?? editors
        ZStack(alignment: .trailing) {
            HoverPeekButton(target: .project(project.path), action: onOpen) {
                HStack(spacing: FizzSpacing.row) {
                    projectSummary
                }
                .foregroundStyle(.primary)
                .padding(.leading, FizzSpacing.card)
                .padding(.trailing, FizzSpacing.card + FizzSpacing.row + FizzControlHeight.compact.rawValue)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: minimumHeight, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: FizzRadius.card))
            }
            .buttonStyle(.plain)
            .help(FizzL10n.text("查看 \(project.displayName) 的进度", "View Progress for \(project.displayName)"))

            FizzMenuButton(title: FizzL10n.text("\(project.displayName) 的项目操作", "Actions for \(project.displayName)")) {
                Button {
                    hoverPeek?.dismiss()
                    SystemActions.openTerminal(project.path)
                } label: {
                    Label(FizzL10n.text("在终端打开", "Open in Terminal"), systemImage: "terminal")
                }
                Button {
                    hoverPeek?.dismiss()
                    SystemActions.reveal(project.path)
                } label: {
                    Label(FizzL10n.text("在 Finder 中显示", "Show in Finder"), systemImage: "folder")
                }
                ForEach(availableEditors) { editor in
                    Button(editor.title) {
                        hoverPeek?.dismiss()
                        SystemActions.open(project.path, in: editor)
                    }
                }
                Divider()
                Button {
                    hoverPeek?.dismiss()
                    store.openProjectHandoff(project)
                } label: {
                    Label(FizzL10n.text("在右侧展开接力卡", "Open the handoff card on the right"), systemImage: "sidebar.right")
                }
            }
            .onHover { if $0 { hoverPeek?.dismiss() } }
            .padding(.trailing, FizzSpacing.card)
        }
        .fizzCard(radius: FizzRadius.card, fill: hovering ? FizzTheme.elevatedFill : FizzTheme.cardFill)
        .overlay {
            RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous)
                .strokeBorder(FizzTheme.controlInk.opacity(hovering ? 0.28 : 0), lineWidth: FizzTheme.hairlineWidth)
                .allowsHitTesting(false)
        }
        .background {
            ProjectNavigationAnchorProbe(kind: .continueCard, projectPath: project.path)
        }
        .onHover { inside in
            hovering = inside
            onProjectHover(inside)
        }
        .task(id: project.path) {
            let loaded = await ProjectEditor.loadAvailable(for: project.path)
            guard !Task.isCancelled, loaded != editors else { return }
            editors = loaded
        }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: hovering)
    }

    private var projectSummary: some View {
        HStack(spacing: FizzSpacing.row) {
            ProjectIdentityIcon(project: project, size: 24, fallback: .monogram)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(verbatim: project.displayName)
                        .font(FizzTypography.cardTitle)
                        .lineLimit(1)
                    if item?.endedWithError == true {
                        FizzIcon(.xs, symbol: "exclamationmark.triangle.fill")
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(FizzL10n.text("报错结束", "Failed"))
                    }
                }
                if let date = item?.modified ?? project.recent {
                    HStack(spacing: 4) {
                        if let item {
                            Text(verbatim: item.summary)
                            Text("·").accessibilityHidden(true)
                        }
                        Text(Format.relative(date)).fixedSize()
                    }
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

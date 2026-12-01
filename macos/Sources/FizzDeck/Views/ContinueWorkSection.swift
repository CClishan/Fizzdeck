import SwiftUI

struct ContinueWorkSection: View {
    @Environment(RepositoryStore.self) private var store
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
        ContinueWorkCard(project: project, item: item, minimumHeight: minimumCardHeight) {
            store.openProject(project, tab: .progress, sessionID: item?.session.id)
        }
        .anchorPreference(key: FizzTopologyAnchors.self, value: .bounds) { [.project(project.path): $0] }
        .onHover { onProjectHover(project.path, $0) }
        .onDisappear { onProjectHover(project.path, false) }
    }
}

private struct ContinueWorkCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let project: RepoProject
    let item: ContinueWorkItem?
    let minimumHeight: CGFloat
    let onOpen: () -> Void

    @State private var showsActions = false
    @State private var hovering = false

    var body: some View {
        let showActions = { showsActions = true }
        ZStack(alignment: .trailing) {
            Button(action: onOpen) {
                HStack(spacing: FizzSpacing.row) {
                    ProjectAccentDot(path: project.path)
                    projectSummary
                }
                .foregroundStyle(.primary)
                .padding(.leading, FizzSpacing.card)
                .padding(.trailing, FizzSpacing.card + FizzSpacing.row + FizzControlHeight.compact.rawValue)
                .padding(.vertical, FizzSpacing.row)
                .frame(maxWidth: .infinity, minHeight: minimumHeight, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: FizzRadius.card))
            }
            .buttonStyle(.plain)
            .fizzKeyboardAction(action: onOpen)
            .help(FizzL10n.text("查看 \(project.displayName) 的进度", "View Progress for \(project.displayName)"))

            FizzIconButton(title: FizzL10n.text("\(project.displayName) 的项目操作", "Actions for \(project.displayName)"),
                           symbol: "ellipsis", height: .compact, action: showActions)
                .fizzKeyboardAction(action: showActions)
                .popover(isPresented: $showsActions) {
                    HStack(spacing: FizzSpacing.row) {
                        if item != nil { SessionContinueButton(project: project) }
                        HandoffCopyButton(project: project, compact: true)
                    }
                    .fixedSize()
                    .padding(FizzSpacing.card)
                }
                .padding(.trailing, FizzSpacing.card)
        }
        .fizzCard(radius: FizzRadius.card, fill: hovering ? FizzTheme.elevatedFill : FizzTheme.cardFill)
        .overlay {
            RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous)
                .strokeBorder(FizzTheme.controlInk.opacity(hovering ? 0.28 : 0), lineWidth: FizzTheme.hairlineWidth)
                .allowsHitTesting(false)
        }
        .onHover { hovering = $0 }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: hovering)
    }

    private var projectSummary: some View {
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
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

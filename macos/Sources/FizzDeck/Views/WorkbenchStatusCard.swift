import SwiftUI

struct WorkbenchStatusCard: View {
    private enum Category: CaseIterable, Identifiable {
        case services, agents, cloud, changes, cleanup, disk

        var id: Self { self }

        var title: String {
            switch self {
            case .services: FizzL10n.text("开发服务", "Services")
            case .agents: FizzL10n.text("AI 工作中", "AI working")
            case .cloud: FizzL10n.text("云端更新", "Remote updates")
            case .changes: FizzL10n.text("长期未提交", "Old changes")
            case .cleanup: FizzL10n.text("可清理空间", "Reclaimable space")
            case .disk: FizzL10n.text("磁盘不足", "Low disk space")
            }
        }

        var symbol: String {
            switch self {
            case .services: "bolt.horizontal"
            case .agents: "sparkles"
            case .cloud: "cloud"
            case .changes: "square.and.pencil"
            case .cleanup: "archivebox"
            case .disk: "internaldrive"
            }
        }

        var tab: ProjectTab {
            switch self {
            case .services: .run
            case .agents: .progress
            case .cloud, .changes: .run
            case .cleanup, .disk: .info
            }
        }
    }

    private struct Entry: Identifiable {
        let id: String
        let title: String
        let detail: String?
        let project: RepoProject?

        init(_ project: RepoProject, detail: String? = nil) {
            id = project.path; title = project.displayName; self.detail = detail; self.project = project
        }

        init(_ alert: HealthAlert) {
            id = alert.id; title = alert.title; detail = alert.detail; project = nil
        }
    }

    private struct Group: Identifiable {
        let id: Category
        let entries: [Entry]
    }

    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @State private var selected: Category?
    @State private var expanded = false

    let runningProjects: [RepoProject]
    let cloudProjects: [RepoProject]
    let healthAlerts: [HealthAlert]
    let width: CGFloat
    private let rowLimit = 3

    private var groups: [Group] {
        let projects = store.projects
        let staleDetails = Dictionary(uniqueKeysWithValues: healthAlerts.compactMap { alert in
            alert.kind == .staleDirty ? alert.targetProjectPath.map { ($0, alert.detail) } : nil
        })
        let affected = projects.filter { store.activeAIProjectPaths.contains($0.path) || staleDetails[$0.path] != nil }
            .sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        let rows: [Category: [Entry]] = [
            .services: runningProjects.map { project in
                Entry(project, detail: project.run.flatMap { $0.port > 0 ? ":\($0.port)" : nil })
            },
            .agents: affected.filter { store.activeAIProjectPaths.contains($0.path) }.map { Entry($0) },
            .cloud: cloudProjects.map { Entry($0, detail: FizzCopy.behind(count: $0.behind, mode: copyMode).text) },
            .changes: affected.compactMap { project in staleDetails[project.path].map { Entry(project, detail: $0) } },
            .cleanup: healthAlerts.contains { $0.kind == .highCleanup }
                ? projects.filter { $0.cleanup.reusableBytes > 0 }.sorted { $0.cleanup.reusableBytes > $1.cleanup.reusableBytes }
                    .map { Entry($0, detail: Format.bytes($0.cleanup.reusableBytes)) }
                : [],
            .disk: healthAlerts.filter { $0.kind == .lowDisk }.map { Entry($0) },
        ]
        return Category.allCases.compactMap { kind in
            guard let entries = rows[kind], !entries.isEmpty else { return nil }
            return Group(id: kind, entries: entries)
        }
    }

    var body: some View {
        let groups = groups
        let visible = groups.filter { selected == nil || selected == $0.id }
        if !groups.isEmpty {
            let contentWidth = max(0, width - FizzSpacing.panel * 2)
            let paired = selected == nil && visible.count > 1 && contentWidth >= 600
            let groupWidth = paired ? (contentWidth - FizzSpacing.grid) / 2 : contentWidth
            let column = GridItem(.flexible(minimum: 0), spacing: FizzSpacing.grid, alignment: .topLeading)
            Panel(title: FizzL10n.text("运行与健康", "Services and health"), symbol: "bolt.heart", symbolInk: FizzTheme.secondaryInk) {
                if groups.count > 1 { filterBar(groups) }
                LazyVGrid(columns: Array(repeating: column, count: paired ? 2 : 1), spacing: FizzSpacing.grid) {
                    ForEach(visible) { group in
                        groupContent(group, width: groupWidth)
                    }
                }
            } accessory: {
                let count = visible.reduce(0) { $0 + $1.entries.count }
                Text(FizzL10n.text("\(count) 项", SessionSummaryText.englishCount(count, "item")))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
                if visible.contains(where: { $0.entries.count > rowLimit }) {
                    FizzIconButton(title: expanded ? FizzL10n.text("收起", "Collapse") : FizzL10n.text("展开全部", "Show all"),
                                   symbol: expanded ? "chevron.up" : "chevron.down", height: .compact) {
                        withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) { expanded.toggle() }
                    }
                }
            }
            .onChange(of: groups.map(\.id)) { _, categories in
                if let selected, !categories.contains(selected) { self.selected = nil }
            }
        }
    }

    private func groupContent(_ group: Group, width: CGFloat) -> some View {
        let entries = expanded ? group.entries[...] : group.entries.prefix(rowLimit)
        let minimumEntryWidth: CGFloat = group.id == .services ? 224 : 170
        let paired = entries.count > 1 && width >= minimumEntryWidth * 2 + FizzSpacing.row
        let column = GridItem(.flexible(minimum: 0), spacing: FizzSpacing.row, alignment: .topLeading)
        return VStack(alignment: .leading, spacing: FizzSpacing.row) {
            if selected == nil { groupHeading(group.id) }
            LazyVGrid(columns: Array(repeating: column, count: paired ? 2 : 1), spacing: FizzSpacing.row) {
                ForEach(entries) { entry in
                    projectRow(entry, category: group.id)
                }
            }
        }
    }

    private func filterBar(_ groups: [Group]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            FizzSegmentedCapsule(items: [nil] + groups.map(\.id), selection: $selected, height: .compact,
                                 horizontalPadding: 9, keyboardNavigation: true) { category, _ in
                let count = category == nil ? groups.reduce(0) { $0 + $1.entries.count }
                    : groups.first(where: { $0.id == category })?.entries.count ?? 0
                HStack(spacing: 4) {
                    Text(category?.title ?? FizzL10n.text("全部", "All"))
                    Text(String(count)).foregroundStyle(.secondary)
                }
                .font(FizzTypography.caption(.medium))
            }
        }
        .onChange(of: selected) { expanded = false }
    }

    private func groupHeading(_ category: Category) -> some View {
        Label {
            Text(category.title).font(FizzTypography.caption(.semibold))
        } icon: {
            FizzIcon(.sm, symbol: category.symbol, ink: FizzTheme.secondaryInk)
        }
        .foregroundStyle(.secondary)
        .accessibilityAddTraits(.isHeader)
    }

    private func projectRow(_ entry: Entry, category: Category) -> some View {
        let open = {
            if let project = entry.project {
                store.openProject(project, tab: category.tab)
                if category == .cleanup { store.requestedCleanupSheet = true }
            } else {
                store.openCleanup()
            }
        }
        return HStack(spacing: FizzSpacing.row) {
            Button(action: open) {
                HStack(spacing: FizzSpacing.row) {
                    if let project = entry.project {
                        ProjectIdentityIcon(project: project, size: 21, fallback: .monogram)
                            .accessibilityHidden(true)
                    } else {
                        FizzIcon(.md, symbol: category.symbol).frame(width: 21).accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: entry.title)
                            .font(FizzTypography.body(.medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if let detail = entry.detail {
                            Text(verbatim: detail).font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    FizzIcon(.xs, symbol: "chevron.right").foregroundStyle(.tertiary).accessibilityHidden(true)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fizzKeyboardAction(action: open)
            .fizzQuietFocus()
            .accessibilityElement(children: .combine)
            .help(entry.title)

            if category == .services, let project = entry.project {
                FizzActionButton(title: FizzL10n.text("停止…", "Stop…"), height: .compact, role: .destructive, keyboardNavigation: true) {
                    Task { await actions.stop(project, store: store) }
                }
                .disabled(actions.isBusy(project.path))
                .accessibilityLabel(FizzL10n.text("停止 \(entry.title)…", "Stop \(entry.title)…"))
                if actions.developmentLaunches[project.path]?.previewURL != nil {
                    let preview: () -> Void = {
                        Task { await actions.openDevelopmentPreview(for: project) }
                    }
                    FizzIconButton(title: FizzL10n.text("预览", "Preview"), symbol: "arrow.up.right", height: .compact, action: preview)
                        .fizzKeyboardAction(action: preview)
                        .accessibilityLabel(FizzL10n.text("预览 \(entry.title)", "Preview \(entry.title)"))
                }
            }
        }
        .frame(minHeight: 36)
        .padding(.horizontal, FizzSpacing.row)
        .fizzCard(radius: FizzRadius.inset, fill: FizzTheme.recessedFill)
    }

}

import SwiftUI

struct ScanReportView: View {
    let report: DiscoveryReport
    let managedPaths: Set<String>
    @Binding var selected: Set<String>
    let onRetry: (DiscoveryIssue) -> Void
    let onChooseFolders: () -> Void

    @State private var kind: ProjectKind?
    @State private var tool: DetectedTool?
    @State private var group: DiscoveredProject.Group?

    private var filtered: [DiscoveredProject] {
        report.projects.filter { project in
            (group == nil || group == project.group) && (kind == nil || kind == project.kind)
                && (tool.map { project.tools.contains($0) } ?? true)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                summary.padding(.bottom, FizzSpacing.row)
                if !report.issues.isEmpty { recovery.padding(.bottom, FizzSpacing.row) }
                if report.reachedLimit {
                    Text(FizzL10n.text("已找到 300 个候选，已停止扫描。可以缩小范围再试。", "Stopped at 300 candidates. Choose a smaller area to scan again."))
                        .font(FizzTypography.caption).foregroundStyle(.secondary).padding(.bottom, FizzSpacing.row)
                }
                if filtered.isEmpty {
                    ContentUnavailableView(
                        report.projects.isEmpty
                            ? FizzL10n.text("没有找到项目", "No projects found")
                            : FizzL10n.text("没有匹配的候选", "No matching projects"),
                        systemImage: report.projects.isEmpty ? "folder.badge.questionmark" : "line.3.horizontal.decrease.circle",
                        description: Text(report.projects.isEmpty && !report.issues.isEmpty
                            ? FizzL10n.text("有些位置未能读取。可以重试或选择其他文件夹。", "Some folders couldn’t be read. Retry or choose another folder.")
                            : report.projects.isEmpty
                                ? FizzL10n.text("已读取的位置中没有发现工程标记。", "No project markers were found in the folders that could be read.")
                                : FizzL10n.text("换个筛选条件再试。", "Try a different filter."))
                    )
                    .frame(maxWidth: .infinity, minHeight: 180)
                } else {
                    Divider()
                    ForEach(filtered) { project in
                        candidate(project)
                        Divider().padding(.leading, 28)
                    }
                }
            }
            .padding(.horizontal, FizzSpacing.page)
            .padding(.bottom, FizzSpacing.panel)
        }
    }

    private var summary: some View {
        let counts = Dictionary(grouping: report.projects, by: \.group).mapValues(\.count)
        let groups = DiscoveredProject.Group.allCases.filter { counts[$0] != nil }
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(report.projects.count.formatted(.number.locale(FizzL10n.locale))).fizzHeroFigure()
                Text(FizzL10n.text("个候选项目", "candidates")).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if !groups.isEmpty { filterMenu }
            }
            if !groups.isEmpty {
                CompositionStrip(items: groups, weight: { Double(counts[$0, default: 0]) }, tint: { $0.tint.opacity(group == nil || group == $0 ? 1 : 0.35) }, onSelect: toggleGroup)
                FlowLayout(spacing: 8) {
                    ForEach(groups) { item in
                        Button { toggleGroup(item) } label: {
                            HStack(spacing: 5) {
                                FizzStatusDot(tint: item.tint)
                                Text("\(item.title) \(counts[item, default: 0])")
                                if item == group { FizzIcon(.xs, symbol: "xmark") }
                            }
                            .font(FizzTypography.caption(item == group ? .semibold : .regular))
                            .padding(.horizontal, 4).frame(height: 22)
                            .background(item == group ? FizzTheme.selectedFill : .clear, in: Capsule())
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).fizzKeyboardAction { toggleGroup(item) }
                        .accessibilityAddTraits(item == group ? .isSelected : [])
                    }
                }
            }
            let selection = FizzL10n.text("已选 \(selected.count) 个", "\(selected.count) selected")
            Text(group == nil && kind == nil && tool == nil ? selection : FizzL10n.text("显示 \(filtered.count) 个 · 共\(selection)", "\(filtered.count) shown · \(selection) overall"))
                .font(FizzTypography.caption).foregroundStyle(.secondary)
        }
    }

    private func toggleGroup(_ item: DiscoveredProject.Group) {
        group = group == item ? nil : item
    }

    private var filterMenu: some View {
        let kinds = Set(report.projects.map(\.kind))
        let tools = Set(report.projects.flatMap(\.tools))
        let active = kind != nil || tool != nil
        return FizzMenuButton(
            title: active
                ? [kind?.title, tool?.shortTitle].compactMap { $0 }.joined(separator: " · ")
                : FizzL10n.text("筛选", "Filter"),
            symbol: "line.3.horizontal.decrease", height: .compact
        ) {
            if active || group != nil {
                Button(FizzL10n.text("清除筛选", "Clear filters")) { kind = nil; tool = nil; group = nil }
                Divider()
            }
            if kinds.count > 1 {
                Picker(FizzL10n.text("类型", "Type"), selection: $kind) {
                    Text(FizzL10n.text("全部类型", "All types")).tag(nil as ProjectKind?)
                    ForEach(ProjectKind.allCases.filter { kinds.contains($0) }) { value in
                        Text(value.title).tag(Optional(value))
                    }
                }
            }
            if !tools.isEmpty {
                Picker(FizzL10n.text("工具", "Tool"), selection: $tool) {
                    Text(FizzL10n.text("全部工具", "All tools")).tag(nil as DetectedTool?)
                    ForEach(DetectedTool.allCases.filter { tools.contains($0) }) { value in
                        Text(value.title).tag(Optional(value))
                    }
                }
            }
            Button(FizzL10n.text("选择有明确标记的项目", "Select confirmed projects")) {
                selected = ProjectDiscovery.defaultSelection(projects: report.projects, excluding: managedPaths)
            }
            Button(FizzL10n.text("清空勾选", "Clear selection")) { selected.removeAll() }.disabled(selected.isEmpty)
        }
    }

    private var recovery: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 7) {
                ForEach(report.issues) { issue in
                    HStack(spacing: 8) {
                        Text(PathTools.displayPath(issue.path)).lineLimit(1).truncationMode(.middle)
                            .help(PathTools.displayPath(issue.path))
                        Spacer(minLength: 0)
                        FizzActionButton(title: FizzL10n.text("重试", "Retry"), height: .compact) { onRetry(issue) }
                            .accessibilityLabel(FizzL10n.text("重试 \(PathTools.displayPath(issue.path))", "Retry \(PathTools.displayPath(issue.path))"))
                            .disabled(report.reachedLimit)
                    }
                    .font(FizzTypography.monoSmall)
                }
                if !report.permissionDeniedPaths.isEmpty {
                    FizzActionButton(title: FizzL10n.text("文件和文件夹设置", "Files & Folders settings"), height: .compact,
                                     action: SystemPermissionService.openFilesAndFoldersSettings)
                }
                FizzActionButton(title: FizzL10n.text("更换扫描位置…", "Change scan folders…"), height: .compact,
                                 action: onChooseFolders)
            }
            .padding(.top, 6)
        } label: {
            Label {
                Text(FizzL10n.text("\(report.issues.count) 处未能读取", "\(SessionSummaryText.englishCount(report.issues.count, "folder")) couldn’t be read"))
            } icon: {
                FizzStatusDot(tint: FizzTheme.statusWarning)
            }
            .font(FizzTypography.caption(.medium))
        }
        .padding(9)
        .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.inset))
    }

    private func candidate(_ project: DiscoveredProject) -> some View {
        let managed = managedPaths.contains(project.path)
        let path = PathTools.displayPath(project.path)
        let evidence = project.hasGit ? FizzL10n.text("Git 仓库", "Git repository")
            : project.highConfidence ? project.kind.title : FizzL10n.text("待确认", "Unconfirmed")
        return HStack(spacing: 8) {
            if !managed {
                Toggle(FizzL10n.text("选择 \(project.name)", "Select \(project.name)"), isOn: Binding(
                    get: { selected.contains(project.path) },
                    set: { checked in
                        if checked { selected = ProjectDiscovery.selecting(project.path, in: selected) }
                        else { selected.remove(project.path) }
                    }
                ))
                .toggleStyle(.checkbox).labelsHidden()
            } else {
                FizzIcon(.sm, symbol: "checkmark.circle").help(FizzL10n.text("已加入", "Already added"))
                    .accessibilityLabel(FizzL10n.text("已加入", "Already added"))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(project.name).font(FizzTypography.body(.semibold)).lineLimit(1).truncationMode(.middle)
                Text("\(evidence) · \(project.markers.first ?? path)")
                    .font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 6)
            Text(path).font(FizzTypography.monoSmall).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle).frame(maxWidth: 150, alignment: .trailing)
        }
        .padding(.vertical, 8).padding(.horizontal, 5)
        .background(selected.contains(project.path) ? FizzTheme.mutedFill : Color.clear)
        .help(path)
    }
}

extension DiscoveredProject.Group {
    var title: String {
        switch self {
        case .git: FizzL10n.text("Git 仓库", "Git repos")
        case .project: FizzL10n.text("其他工程", "Other projects")
        case .unconfirmed: FizzL10n.text("待确认", "To review")
        }
    }

    var tint: Color {
        switch self {
        case .git: ProjectAccentColor.mauve
        case .project: ProjectAccentColor.sage
        case .unconfirmed: ProjectAccentColor.ochre
        }
    }
}

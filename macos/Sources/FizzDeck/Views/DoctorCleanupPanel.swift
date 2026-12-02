import SwiftUI

struct DoctorCleanupPanel: View {
    let groups: [DoctorCleanupGroup]
    let selected: DoctorCleanupCategory?
    let onSelect: (DoctorCleanupCategory) -> Void

    var body: some View {
        let total = Format.bytes(groups.reduce(0) { $0 + $1.bytes })
        Panel(title: FizzL10n.text("可清理空间", "Project cleanup"), symbol: "archivebox", fillHeight: true) {
            if groups.isEmpty {
                Text(FizzL10n.text("暂未发现可清理的项目目录。", "No project folders found for cleanup."))
                    .font(FizzTypography.body).foregroundStyle(.secondary)
            } else {
                CompositionStrip(items: groups, weight: { Double($0.bytes) }, tint: {
                    $0.id.tint.opacity(selected == nil || selected == $0.id ? 1 : 0.45)
                }, onSelect: { onSelect($0.id) })
                VStack(spacing: 0) {
                    ForEach(groups) { group in
                        if group.id != groups.first?.id { FizzSectionDivider() }
                        DoctorOverviewRow(title: group.id.title, symbol: group.id.symbol, value: Format.bytes(group.bytes),
                                          detail: FizzL10n.text("\(group.projects.count) 个项目", SessionSummaryText.englishCount(group.projects.count, "project")),
                                          tint: group.id.tint, selected: selected == group.id) { onSelect(group.id) }
                    }
                }
            }
        } accessory: {
            if !groups.isEmpty {
                Text(total)
                    .font(FizzTypography.mono(.semibold))
                    .accessibilityLabel(FizzL10n.text("目录合计 \(total)", "Folder total: \(total)"))
            }
        }
    }
}

struct DoctorCleanupDetails: View {
    @Environment(RepositoryStore.self) private var store
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @State private var pending: DoctorCleanupGroup.Entry?
    @State private var trashing = false

    let category: DoctorCleanupCategory
    let projects: [DoctorCleanupGroup.Entry]

    var body: some View {
        Group {
            if projects.isEmpty {
                Text(FizzL10n.text("此类别没有可清理的目录。", "No folders in this category."))
                    .foregroundStyle(.secondary)
            } else {
                if category == .archives {
                    Text(FizzL10n.text("归档可能无法重新生成，移除前请先查看。", "Archives may not be reproducible. Review them before removing."))
                        .font(FizzTypography.caption).foregroundStyle(.secondary)
                }
                LazyVStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    ForEach(projects) { entry in projectCard(entry) }
                }
            }
        }
        .alert(FizzL10n.text("将所列目录移到废纸篓？", "Move the listed folders to the Trash?"), isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } }
        ), presenting: pending) { entry in
            Button(FizzL10n.text("取消", "Cancel"), role: .cancel) {}
            Button(FizzL10n.text("移到废纸篓", "Move to Trash"), role: .destructive) {
                trashing = true
                Task { await trash(entry) }
            }
        } message: { entry in
            let size = Format.bytes(entry.bytes)
            let folders = SessionSummaryText.englishCount(entry.items.count, "folder")
            Text(FizzL10n.text("「\(entry.project.displayName)」的 \(entry.items.count) 个「\(category.title)」目录（\(size)）。可从系统废纸篓放回。", "\(folders) in “\(entry.project.displayName)” under \(category.title) (\(size)). You can put them back from the Trash."))
        }
    }

    private func projectCard(_ entry: DoctorCleanupGroup.Entry) -> some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            HStack(spacing: 7) {
                ProjectIdentityIcon(project: entry.project, size: 22, fallback: .monogram)
                Text(verbatim: entry.project.displayName).font(FizzTypography.cardTitle).lineLimit(1)
                Spacer(minLength: 4)
                Text(Format.bytes(entry.bytes)).font(FizzTypography.monoSmall(.semibold))
            }
            .help(entry.project.path)
            ForEach(entry.items) { item in
                FizzSectionDivider()
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.label).font(FizzTypography.monoSmall(.medium)).lineLimit(1)
                        Text(Format.bytes(item.bytes)).font(FizzTypography.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    FizzIconButton(title: FizzL10n.text("在访达中显示 \(item.label)", "Reveal \(item.label) in Finder"), symbol: "folder", height: .compact) {
                        SystemActions.reveal(item.path)
                    }
                }
                .help(item.path)
            }
            HStack(spacing: 6) {
                Spacer(minLength: 0)
                if copyMode == .pro {
                    FizzIconButton(title: FizzL10n.text("复制清理命令", "Copy cleanup command"), symbol: "doc.on.doc", height: .compact) {
                        SystemActions.copy(entry.items.map(entry.project.cleanup.removalCommand(for:)).joined(separator: "\n"),
                                           feedback: FizzL10n.text("已复制清理命令", "Copied cleanup command"), microViz: .compact(state: .done))
                    }
                }
                FizzActionButton(title: FizzL10n.text("移到废纸篓…", "Move to Trash…"), symbol: "trash", height: .compact, role: .destructive) {
                    pending = entry
                }
            }
        }
        .fizzSubcard()
        .disabled(trashing || entry.project.sizeLoadState != .ready)
    }

    private func trash(_ entry: DoctorCleanupGroup.Entry) async {
        defer { trashing = false }
        guard let project = store.projects.first(where: { $0.path == entry.id }), project.sizeLoadState == .ready,
              Set(entry.items).isSubset(of: Set(project.cleanup.items)) else {
            ToastCenter.shared.show(FizzL10n.text("目录列表已变化，请重新确认。", "The folder list changed. Review it and confirm again."),
                                    symbol: "exclamationmark.triangle", tint: FizzTheme.statusWarning)
            return
        }
        let directory = URL(filePath: project.path, directoryHint: .isDirectory)
        let items = entry.items
        let result = await Task.detached(priority: .userInitiated) {
            DoctorService.trashCleanupItems(items, in: directory)
        }.value
        if let error = result.error {
            ToastCenter.shared.show(error, symbol: "exclamationmark.triangle.fill", tint: FizzTheme.statusWarning)
        } else {
            ToastCenter.shared.show(FizzL10n.text("已移入废纸篓：\(result.trashedCount) 项", "Moved to Trash: \(result.trashedCount)"),
                                    symbol: "trash.fill", tint: FizzTheme.statusSuccess, subtitle: project.displayName)
        }
        await store.rescanProjects([project])
        let focused = ProjectFocusPolicy.partition(projects: store.projects).focusedPaths
        await store.refreshDoctor(for: project, scope: focused.contains(project.path) ? .focused : .idle)
    }
}

import SwiftUI

struct HomeProjectBrowser: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let projects: [RepoProject]
    let mode: HomeViewMode
    let selectionMode: Bool
    @Binding var selectedPaths: Set<String>
    let showsCoverPreview: Bool
    let focusedProjectPath: String?
    let onToggleSelection: (RepoProject) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(FizzL10n.text("项目", "Projects"))
                    .font(FizzTypography.font(15, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("\(projects.count)")
                    .font(FizzTypography.micro(.regular))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
            }

            Group {
                switch mode {
                case .cards:
                    cards
                case .list:
                    LibraryTableView(projects: projects, selectedPaths: $selectedPaths)
                }
            }
            .id(mode)
            .transition(.opacity.combined(with: .scale(scale: 0.992, anchor: .top)))
        }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.spring), value: mode)
    }

    private var cards: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 260, maximum: 360), spacing: FizzSpacing.grid)],
            spacing: FizzSpacing.grid
        ) {
            ForEach(projects) { project in
                ProjectFolderCard(
                    project: project,
                    selecting: selectionMode,
                    selected: selectedPaths.contains(project.path),
                    focused: focusedProjectPath == project.path,
                    showsCoverPreview: showsCoverPreview,
                    toggleSelection: { onToggleSelection(project) }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
    }
}

struct LibrarySelectionIsland: View {
    @Namespace private var namespace

    let selecting: Bool
    let motion: FizzSelectionMotion
    let selectedCount: Int
    let hasVisibleProjects: Bool
    let allVisibleSelected: Bool
    let allSelectedStarred: Bool
    let batchRunning: Bool
    let isScanning: Bool
    let knownGroups: [String]
    let onToggleMode: () -> Void
    let onStar: (Bool) -> Void
    let onGroup: (String?) -> Void
    let onFetch: () -> Void
    let onCopyCleanup: () -> Void
    let onRescan: () -> Void
    let onToggleSelectAll: () -> Void
    let onClear: () -> Void

    private let glassID = "library-selection"
    private var canRunBatch: Bool { selectedCount > 0 && !batchRunning && !isScanning }

    var body: some View {
        GlassEffectContainer(spacing: 0) {
            ZStack(alignment: .trailing) {
                if motion == .fade {
                    batchBar
                        .opacity(selecting ? 1 : 0)
                        .frame(width: selecting ? nil : 0, alignment: .trailing)
                        .disabled(!selecting)
                        .allowsHitTesting(selecting)
                        .accessibilityHidden(!selecting)

                    modeButton(done: false)
                        .opacity(selecting ? 0 : 1)
                        .disabled(selecting)
                        .allowsHitTesting(!selecting)
                        .accessibilityHidden(selecting)
                } else if selecting {
                    batchBar.transition(.identity)
                } else {
                    modeButton(done: false).transition(.identity)
                }
            }
        }
        .fixedSize()
        .animation(motion.layoutAnimation, value: selecting)
        .animation(motion.glassAnimation, value: selecting)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("项目选择", "Project selection"))
    }

    private func modeButton(done: Bool) -> some View {
        Button(action: onToggleMode) { modeLabel(done: done) }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
            .fizzSelectionGlass(visible: motion == .morph || selecting == done, id: glassID, namespace: namespace, motion: motion)
            .fizzKeyboardAction(action: onToggleMode)
            .accessibilityLabel(done ? FizzL10n.text("完成选择", "Finish selecting projects") : FizzL10n.text("批量选择项目", "Select projects"))
            .accessibilityAddTraits(done ? .isSelected : [])
    }

    private var batchBar: some View {
        HStack(spacing: FizzSpacing.row) {
            Text(FizzL10n.text("已选 \(selectedCount) 个", "\(selectedCount) selected"))
                .font(FizzTypography.caption(.medium))
                .foregroundStyle(.primary)
            actionsMenu
                .foregroundStyle(.primary)
            Button(action: onRescan) {
                Text(batchRunning ? FizzL10n.text("扫描中…", "Scanning…") : FizzL10n.text("重新扫描", "Rescan"))
                    .font(FizzTypography.caption)
                    .frame(height: FizzControlHeight.compact.rawValue)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fizzKeyboardAction(action: onRescan)
            .disabled(!canRunBatch)
            Button(action: onToggleMode) { modeLabel(done: true) }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .fizzKeyboardAction(action: onToggleMode)
                .accessibilityLabel(FizzL10n.text("完成选择", "Finish selecting projects"))
                .accessibilityAddTraits(.isSelected)
        }
        .padding(.leading, FizzSpacing.card)
        .fixedSize()
        .fizzSelectionGlass(visible: motion == .morph || selecting, id: glassID, namespace: namespace, motion: motion)
    }

    private func modeLabel(done: Bool) -> some View {
        HStack(spacing: 4) {
            FizzIcon(.sm, symbol: done ? "checkmark" : "checklist")
                .accessibilityHidden(true)
            Text(done ? FizzL10n.text("完成", "Done") : FizzL10n.text("多选", "Select"))
        }
        .font(FizzTypography.body(.medium))
        .padding(.horizontal, FizzSpacing.card)
        .frame(height: FizzControlHeight.standard.rawValue)
        .contentShape(Capsule())
    }

    private var actionsMenu: some View {
        let title = FizzL10n.text("更多批量操作", "More actions for selected projects")
        return Menu {
            Button(allSelectedStarred ? FizzL10n.text("取消星标", "Unstar") : FizzL10n.text("设星标", "Star")) {
                onStar(!allSelectedStarred)
            }
            .disabled(selectedCount == 0)

            Menu(FizzL10n.text("改分组", "Change group")) {
                ForEach(knownGroups, id: \.self) { group in
                    Button(ProjectGrouping.title(for: group)) { onGroup(group) }
                }
                if !knownGroups.isEmpty { Divider() }
                Button(FizzL10n.text("自动分组", "Automatic group")) { onGroup(nil) }
                Button(FizzL10n.text("自定义…", "Custom…")) {
                    if let group = SystemActions.promptForGroupName() { onGroup(group) }
                }
            }
            .disabled(selectedCount == 0)

            Button(GitSyncAction.fetch.title, action: onFetch).disabled(!canRunBatch)
            Button(FizzL10n.text("复制清理命令", "Copy cleanup commands"), action: onCopyCleanup)
                .disabled(selectedCount == 0)
            Divider()
            Button(allVisibleSelected ? FizzL10n.text("取消全选", "Deselect all") : FizzL10n.text("全选", "Select all"), action: onToggleSelectAll)
                .disabled(!hasVisibleProjects)
            Button(FizzL10n.text("清除", "Clear"), action: onClear).disabled(selectedCount == 0)
        } label: {
            FizzIcon(.sm, symbol: "ellipsis")
                .frame(width: FizzControlHeight.compact.rawValue, height: FizzControlHeight.compact.rawValue)
                .contentShape(Circle())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
    }
}

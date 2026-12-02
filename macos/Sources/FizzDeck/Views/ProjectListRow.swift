import SwiftUI

struct ProjectListRow: View {
    @Environment(RepositoryStore.self) private var store
    let project: RepoProject
    var selecting = false
    var selected = false
    var toggleSelection: () -> Void = {}

    var body: some View {
        HStack(spacing: 0) {
            Button(action: activate) {
                rowLabel
                    .padding(.leading, 12)
                    .padding(.trailing, FizzSpacing.row)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fizzKeyboardAction(action: activate)
            .help(actionLabel)
            .accessibilityLabel(actionLabel)
            .accessibilityValue(secondaryText)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .contextMenu { menuItems }

            FizzMenuButton(title: FizzL10n.text("\(project.displayName) 的更多操作", "More actions for \(project.displayName)")) {
                menuItems
            }
            .fizzSecondaryAction()
            .padding(.trailing, 12)
        }
        .background {
            if selected {
                RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous)
                    .fill(FizzTheme.selectedFill)
                    .strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
            }
        }
        .fizzProgressiveRow(highlight: !selected)
    }

    private var rowLabel: some View {
        HStack(spacing: 10) {
            if selecting {
                FizzIcon(.md, symbol: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? Color.primary : Color.secondary.opacity(0.55))
                    .frame(width: 16)
            }

            ProjectIdentityIcon(project: project, size: 28, fallback: .monogram)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(project.displayName)
                        .font(FizzTypography.cardTitle)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if project.starred {
                        FizzIcon(.xs, symbol: "star.fill")
                    }
                    if project.dirtyCount > 0 {
                        TagChip(
                            text: FizzL10n.text("\(project.dirtyCount) 处改动", SessionSummaryText.englishCount(project.dirtyCount, "change")),
                            tint: FizzTheme.statusWarning,
                            compact: true
                        )
                        .help(FizzL10n.text("\(project.dirtyCount) 处未提交改动", "\(project.dirtyCount) uncommitted \(project.dirtyCount == 1 ? "change" : "changes")"))
                    }
                }
                Text(secondaryText)
                    .font(FizzTypography.micro)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if let tool = project.sessions.lastTool ?? project.detectedTools.first?.rawValue {
                HomeToolBadge(tool: tool)
            }
            if let stack = firstStack {
                TagChip(text: stack, compact: true)
            }

            Text(Format.relative(project.recent))
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: 66, alignment: .trailing)
                .foregroundStyle(.secondary)
            Group {
                if project.sizeLoadState == .ready {
                    Text(Format.bytes(project.size.totalBytes))
                        .foregroundStyle(.secondary)
                } else if project.sizeLoadState == .loading {
                    FizzShimmerPlaceholder(width: 38, height: 10)
                } else {
                    Text("—")
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(width: 62, alignment: .trailing)
            if project.port == .running {
                PortStatusBadge(state: project.port, port: store.developmentPort(for: project))
            }
        }
        .font(FizzTypography.micro)
    }

    @ViewBuilder private var menuItems: some View {
        ProjectGroupingMenu(project: project)
        ProjectQuickActions(project: project)
    }

    private var actionLabel: String {
        selecting
            ? (selected ? FizzL10n.text("取消选择 \(project.displayName)", "Deselect \(project.displayName)") : FizzL10n.text("选择 \(project.displayName)", "Select \(project.displayName)"))
            : FizzL10n.text("打开 \(project.displayName)", "Open \(project.displayName)")
    }

    private func activate() {
        if selecting {
            toggleSelection()
        } else {
            store.selectedPath = project.path
        }
    }

    private var secondaryText: String {
        if !project.note.isEmpty { return project.note }
        if let subject = project.lastCommit?.subject { return subject }
        return project.groupTitle
    }

    private var firstStack: String? {
        project.stacks.first?.displayItems.first
    }
}

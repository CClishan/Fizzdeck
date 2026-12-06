import SwiftUI

struct ProjectInfoTabView: View {
    let project: RepoProject
    let docs: [DocFile]
    let saveNote: (String) throws -> Void
    let onShowCleanup: () -> Void
    @Binding var inspector: ProjectInspectorSelection?

    private var hasGitRepository: Bool {
        GitService.hasGit(URL(fileURLWithPath: project.path))
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                if !hasGitRepository {
                    nonGitGuidePanel
                }
                ProjectBentoGrid(infoRow: true) {
                    ProjectInfoNotePanel(project: project, saveNote: saveNote)
                        .id(project.path)
                    storagePanel
                    stackPanel
                }
                AgentAccessPanel(project: project.path)
                documentsListPanel
            }
            .projectBentoInsets()
        }
        .scrollIndicators(.hidden)
        .fizzTracksScrollPastTop()
    }

    private var nonGitGuidePanel: some View {
        Panel(title: FizzL10n.text("还没有开启版本保护", "Version protection is off"), symbol: "exclamationmark.shield") {
            HStack(alignment: .center, spacing: FizzSpacing.grid) {
                FizzMascotSticker(artwork: .rewind, size: 68)
                Text(FizzL10n.text("开启时会按技术栈补全忽略规则，并记下第一份可还原的基线。", "This adds ignore rules for the project’s stack and saves the first restorable baseline."))
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } accessory: {
            EnableVersionProtectionButton(project: project, prominence: .primary)
        }
    }

    private var storagePanel: some View {
        Panel(title: FizzL10n.text("储存空间", "Storage"), symbol: "internaldrive", fillHeight: true) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                let ready = project.sizeLoadState == .ready
                HStack(alignment: .top, spacing: FizzSpacing.grid) {
                    ProjectBentoMetric(title: FizzL10n.text("占用空间", "Disk usage"), value: ready ? Format.bytes(project.size.totalBytes) : "—")
                    ProjectBentoMetric(title: FizzL10n.text("可清理", "Reclaimable"), value: ready ? Format.bytes(project.cleanup.reusableBytes) : "—")
                }
                if !ready {
                    ProgressView(FizzL10n.text("正在统计空间…", "Calculating storage…")).controlSize(.small)
                } else if project.size.totalBytes > 0 {
                    ProgressView(value: min(1, Double(project.cleanup.reusableBytes) / Double(project.size.totalBytes)))
                        .tint(.secondary).controlSize(.small)
                        .accessibilityLabel(FizzL10n.text("可清理空间占比", "Reclaimable share of disk usage"))
                }
            }
        } accessory: {
            FizzIconButton(
                title: FizzL10n.text("清理空间…", "Free up space…"),
                symbol: "trash.slash",
                height: .compact,
                action: onShowCleanup
            )
        }
    }

    private var stackPanel: some View {
        let stackGroups = StackDetector.organize(project.stacks)
        return Panel(title: FizzL10n.text("技术栈", "Stack"), symbol: "square.stack.3d.up", fillHeight: true) {
            if stackGroups.isEmpty {
                Text(FizzL10n.text("尚未识别技术栈", "No stack identified yet"))
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 11) {
                    ForEach(stackGroups) { group in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(group.displayTitle)
                                .font(FizzTypography.micro(.medium))
                                .foregroundStyle(FizzTheme.secondaryInk)
                            FlowLayout(spacing: 6) {
                                ForEach(group.displayItems, id: \.self) { item in
                                    TagChip(text: item, tint: .secondary, compact: true)
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    private var documentsListPanel: some View {
        Panel(title: FizzL10n.text("项目文档", "Project documents"), symbol: "doc.text") {
            if docs.isEmpty {
                Text(FizzL10n.text("暂未检测到 README、PRODUCT、HANDOFF、AGENTS 等说明文档。", "No README, PRODUCT, HANDOFF, AGENTS or similar documents found."))
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(docs) { doc in
                        HStack(spacing: 10) {
                            Button {
                                inspector = .document(doc)
                            } label: {
                                HStack(spacing: 10) {
                                    FizzIcon(.md, symbol: "doc.plaintext")
                                        .frame(width: 18)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(doc.title)
                                            .font(FizzTypography.body(.medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        HStack(spacing: 5) {
                                            Text(doc.file)
                                            Text("·")
                                            Text(FizzL10n.text("\(doc.lines) 行", "\(doc.lines) \(doc.lines == 1 ? "line" : "lines")"))
                                            Text("·")
                                            Text(Format.bytes(doc.bytes))
                                        }
                                        .font(FizzTypography.micro)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    }

                                    Spacer(minLength: 8)

                                    FizzIcon(.xs, symbol: "chevron.right")
                                        .foregroundStyle(.tertiary)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .fizzQuietFocus()
                            .accessibilityAddTraits(inspector?.isSameSelection(as: .document(doc)) == true ? .isSelected : [])
                            .accessibilityHint(FizzCopy.openInspectorHint)
                            .fizzInspectorOrigin(ProjectInspectorSelection.document(doc).id)

                            FizzIconButton(title: FizzL10n.text("复制 \(doc.file) 路径", "Copy path to \(doc.file)"), symbol: "doc.on.doc", height: .compact) {
                                SystemActions.copy("\(project.path)/\(doc.file)", feedback: nil)
                                ToastCenter.shared.show(FizzL10n.text("已复制文档路径", "Copied document path"), symbol: "doc.on.doc.fill", tint: Color.secondary)
                            }

                            FizzIconButton(title: FizzL10n.text("打开 \(doc.file)", "Open \(doc.file)"), symbol: "arrow.up.forward.app", height: .compact) {
                                SystemActions.open("\(project.path)/\(doc.file)")
                            }
                            .help(FizzL10n.text("用默认应用打开", "Open in default app"))
                        }
                        .padding(.horizontal, FizzSpacing.row)
                        .padding(.vertical, 8)
                        .background(inspector?.isSameSelection(as: .document(doc)) == true ? FizzTheme.selectedFill : .clear,
                                    in: RoundedRectangle(cornerRadius: FizzRadius.control))

                        if doc.id != docs.last?.id {
                            FizzSectionDivider()
                        }
                    }
                }
            }
        } accessory: {
            if !docs.isEmpty {
                Text(FizzL10n.text("\(docs.count) 份", "\(docs.count) \(docs.count == 1 ? "document" : "documents")"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ProjectInfoNotePanel: View {
    let project: RepoProject
    let saveNote: (String) throws -> Void

    @State private var isEditing = false
    @State private var noteDraft = ""
    @FocusState private var noteFocused: Bool

    private var noteFits: Bool { noteDraft.count <= RepositoryStore.noteCharacterLimit }

    var body: some View {
        Panel(title: FizzL10n.text("简介与备注", "About and notes"), symbol: "note.text", fillHeight: true) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                if !project.intro.text.isEmpty {
                    Text(project.intro.text)
                        .font(FizzTypography.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                FlowLayout(spacing: FizzSpacing.row) {
                    TagChip(text: project.kind.title, tint: .secondary, compact: true)
                }

                if isEditing {
                    noteEditor
                } else if !project.note.isEmpty {
                    Text(verbatim: project.note)
                        .font(FizzTypography.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        } accessory: {
            if isEditing {
                HStack(spacing: FizzSpacing.row) {
                    FizzIconButton(title: FizzL10n.text("取消编辑", "Cancel editing"), symbol: "xmark", height: .compact, action: closeEditor)
                    FizzActionButton(title: FizzL10n.text("保存备注", "Save note"), symbol: "checkmark", height: .compact,
                                     prominence: .primary, action: commitNote)
                        .disabled(!noteFits)
                }
            } else {
                FizzActionButton(
                    title: project.note.isEmpty ? FizzL10n.text("添加备注", "Add note") : FizzL10n.text("编辑备注", "Edit note"),
                    symbol: project.note.isEmpty ? "plus" : "pencil",
                    height: .compact
                ) {
                    noteDraft = project.note
                    isEditing = true
                }
            }
        }
    }

    private var noteEditor: some View {
        HStack(spacing: FizzSpacing.row) {
            TextField(FizzL10n.text("给这个项目留一句话", "Add a note about this project"), text: $noteDraft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(FizzTypography.body)
                .lineLimit(1...4)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(minHeight: FizzControlHeight.standard.rawValue)
                .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous))
                .focused($noteFocused)
                .onAppear { noteFocused = true }
                .onExitCommand(perform: closeEditor)
                .onSubmit(commitNote)

            Text("\(noteDraft.count)/\(RepositoryStore.noteCharacterLimit)")
                .font(FizzTypography.micro)
                .foregroundStyle(noteFits ? FizzTheme.tertiaryInk : FizzTheme.statusWarning)
        }
    }

    private func closeEditor() {
        isEditing = false
        noteDraft = ""
    }

    private func commitNote() {
        guard isEditing, noteFits else { return }
        do {
            try saveNote(noteDraft)
            closeEditor()
            ToastCenter.shared.show(FizzL10n.text("备注已保存", "Saved note"))
        } catch {
            noteFocused = true
            ToastCenter.shared.show(FizzL10n.text("未能保存备注", "Couldn’t save the note"),
                                    symbol: "exclamationmark.triangle", tint: FizzTheme.statusWarning)
        }
    }
}

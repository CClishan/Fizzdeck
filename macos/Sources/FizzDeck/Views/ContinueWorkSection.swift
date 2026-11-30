import SwiftUI

struct ContinueWorkSection: View {
    @Environment(RepositoryStore.self) private var store
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    let items: [ContinueWorkItem]

    var body: some View {
        Panel(title: FizzCopy.continueWorkTitle(copyMode), symbol: "play.circle", fillHeight: true) {
            if let first = items.first {
                VStack(spacing: FizzSpacing.row) {
                    ContinueWorkRow(item: first, featured: true, copyMode: copyMode) { open(first) }
                    ForEach(items.dropFirst()) { item in
                        ContinueWorkRow(item: item, featured: false, copyMode: copyMode) { open(item) }
                    }
                }
            } else {
                let projects = HomeSort.recent.sort(store.projects).prefix(3)
                ForEach(projects) { project in
                    HStack(spacing: FizzSpacing.row) {
                        ProjectAccentDot(path: project.path)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: project.displayName)
                                .font(FizzTypography.cardTitle)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                                .help(project.displayName)
                            if let recent = project.recent {
                                Text(Format.relative(recent))
                                    .font(FizzTypography.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        FizzActionButton(title: FizzL10n.text("打开进度", "Open Progress"), height: .compact,
                                         prominence: project.path == projects.first?.path ? .primary : .secondary,
                                         keyboardNavigation: true) {
                            store.openProject(project, tab: .progress)
                        }
                        .fixedSize()
                        .accessibilityLabel(FizzL10n.text("打开 \(project.displayName) 的进度", "Open Progress for \(project.displayName)"))
                    }
                }
            }
        }
    }

    private func open(_ item: ContinueWorkItem) {
        store.openProject(item.project, tab: .progress, sessionID: item.session.id)
    }
}

private struct ContinueWorkRow: View {
    let item: ContinueWorkItem
    let featured: Bool
    let copyMode: CopyMode
    let onOpen: () -> Void

    private var summary: String {
        if featured, copyMode == .plain, let cached = SummaryEngine.shared.sessionSummaries[item.session.stableID],
           cached.isAIGenerated, cached.fingerprint == SummaryCacheStore.sessionFingerprint(for: item.session) {
            return cached.headline
        }
        let cleaned = SessionSummaryText.clean(item.summary)
        return cleaned.isEmpty ? FizzL10n.text("\(item.toolTitle) 会话", "\(item.toolTitle) session") : cleaned
    }

    private var metadataLine: String {
        var parts = [Format.relative(item.modified)]
        if item.touchedFileCount > 0 { parts.append(FizzL10n.text("改了 \(item.touchedFileCount) 个文件", "\(SessionSummaryText.englishCount(item.touchedFileCount, "file")) changed")) }
        if let minutes = item.durationMinutes, minutes > 0 { parts.append(FizzL10n.text("\(minutes) 分钟", "\(minutes) min")) }
        if let cost = Format.cost(item.session.costUSD, estimated: item.session.costIsEstimate ?? false) {
            parts.append(cost)
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        if featured {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                projectLink
                FlowLayout(spacing: FizzSpacing.row) {
                    SessionContinueButton(project: item.project, style: .prominent)
                    HandoffCopyButton(project: item.project, compact: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .task(id: copyMode == .plain ? item.session : nil) {
                guard copyMode == .plain else { return }
                _ = SummaryEngine.shared.cachedOrRuleBasedSessionSummary(
                    for: item.session, projectName: item.project.displayName, copyMode: copyMode
                )
            }
        } else {
            HStack(spacing: FizzSpacing.row) {
                projectLink
                SessionContinueButton(project: item.project, style: .compact)
            }
            .padding(.vertical, 4)
            .fizzProgressiveRow()
        }
    }

    private var projectLink: some View {
        Button(action: onOpen) {
            HStack(alignment: .top, spacing: FizzSpacing.row) {
                ProjectAccentDot(path: item.project.path).padding(.top, 6)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(item.project.displayName)
                            .font(FizzTypography.cardTitle)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        if item.endedWithError {
                            FizzIcon(.xs, symbol: "exclamationmark.triangle.fill")
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(FizzL10n.text("报错结束", "Failed"))
                        }
                        if featured { HomeToolBadge(tool: item.session.tool, compact: true).fixedSize() }
                    }
                    Text(summary)
                        .font(featured ? FizzTypography.body : FizzTypography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(featured ? 2 : 1)
                    Text(featured ? metadataLine : Format.relative(item.modified))
                        .font(FizzTypography.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(!featured, action: onOpen)
        .help(FizzL10n.text("查看 \(item.project.displayName) 的进度", "View Progress for \(item.project.displayName)"))
    }
}

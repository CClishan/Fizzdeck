import SwiftUI

struct WeeklyProjectActivityCard: View {
    let rows: [WeeklyProjectActivity]
    let copyMode: CopyMode
    let onOpenProject: (String) -> Void

    private let commitWidth: CGFloat = 64
    private let conversationWidth: CGFloat = 54
    private let costWidth: CGFloat = 76
    private let arrowWidth: CGFloat = 12

    var body: some View {
        Panel(title: FizzCopy.timelineTitle(copyMode), symbol: "calendar", symbolInk: FizzTheme.secondaryInk) {
            if rows.isEmpty {
                Text(FizzL10n.text("暂无已记录活动", "No recorded activity"))
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
            } else {
                LazyVStack(alignment: .leading, spacing: 0) {
                    columnHeaders
                    ForEach(rows) { row in
                        FizzSectionDivider()
                        projectRow(row)
                    }
                }
            }
        } accessory: {
            Text(FizzL10n.text("近 7 天", "Last 7 days"))
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
                .fixedSize()
        }
    }

    private var columnHeaders: some View {
        HStack(spacing: FizzSpacing.row) {
            Text(FizzL10n.text("项目", "Project"))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(FizzL10n.text("Git 提交", "Git commits"))
                .frame(width: commitWidth, alignment: .trailing)
            Text(FizzL10n.text("对话", "Sessions"))
                .frame(width: conversationWidth, alignment: .trailing)
            Text(FizzL10n.text("费用", "Cost"))
                .frame(width: costWidth, alignment: .trailing)
            Color.clear.frame(width: arrowWidth, height: 1)
        }
        .font(FizzTypography.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .padding(.horizontal, 4)
        .padding(.bottom, 5)
        .accessibilityHidden(true) // Each row announces its metrics with their labels.
    }

    private func projectRow(_ row: WeeklyProjectActivity) -> some View {
        let open = { onOpenProject(row.path) }
        let commits = row.commitCount.formatted(.number.locale(FizzL10n.locale))
        let conversations = row.conversationCount?.formatted(.number.locale(FizzL10n.locale))
        let conversationLabel = conversations.map { FizzL10n.text("对话 \($0) 次", "Conversations: \($0)") }
            ?? FizzL10n.text("对话数暂不可用", "Conversation count unavailable")
        let amount = Format.cost(row.cost.amount, estimated: row.cost.includesEstimate)
        let costLabel = FizzL10n.text("费用 \(amount ?? "—")", "Cost: \(amount ?? "—")")
        let detail = row.cost.unpriced > 0
            ? FizzL10n.text("\(costLabel)，\(row.cost.unpriced) 次未计价", "\(costLabel), \(row.cost.unpriced) unpriced")
            : costLabel

        return Button(action: open) {
            HStack(spacing: FizzSpacing.row) {
                ProjectAccentDot(path: row.path)
                Text(verbatim: row.name)
                    .font(FizzTypography.body(.medium))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(commits).frame(width: commitWidth, alignment: .trailing)
                Text(conversations ?? "—").frame(width: conversationWidth, alignment: .trailing)
                Text(verbatim: amount.map { row.cost.isPartial ? "\($0)+" : $0 } ?? "—")
                    .foregroundStyle(amount == nil ? FizzTheme.secondaryInk : WeeklyRecapMetric.cost.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: costWidth, alignment: .trailing)
                FizzIcon(.xs, symbol: "chevron.right")
                    .foregroundStyle(.tertiary)
                    .frame(width: arrowWidth)
                    .accessibilityHidden(true)
            }
            .font(FizzTypography.body)
            .padding(.horizontal, 4)
            .frame(minHeight: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: open)
        .fizzQuietFocus()
        .help("\(row.path)\n\(detail)")
        .accessibilityLabel(row.name)
        .accessibilityValue(FizzL10n.text("Git 提交 \(commits) 次，\(conversationLabel)，\(detail)", "Git commits: \(commits), \(conversationLabel), \(detail)"))
    }
}

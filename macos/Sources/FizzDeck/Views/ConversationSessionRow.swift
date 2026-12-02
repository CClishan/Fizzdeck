import SwiftUI

struct ConversationSessionRow: View {
    @State private var hovering = false

    let item: ConversationItem
    let live: Bool
    let hit: WorkbenchSearchHit?
    let selected: Bool
    let select: () -> Void

    private var session: SessionRecord { item.record }
    private var tool: DetectedTool? { DetectedTool(rawValue: session.tool) }
    private var toolName: String { tool?.shortTitle ?? HomeDashboardModel.toolTitle(session.tool) }
    private var title: String { hit?.title ?? session.primaryIntent ?? FizzL10n.text("\(toolName) 会话", "\(toolName) session") }

    var body: some View {
        let activity = Format.relative(session.modified)
        let status = live ? FizzL10n.text("进行中", "Active") : session.endedWithError ? FizzL10n.text("报错结束", "Failed") : nil
        let subtitle = hit?.snippet.map { "\(item.projectName) · \($0)" } ?? item.projectName
        return HoverPeekButton(
            target: .session(projectPath: item.path, sessionID: session.stableID),
            action: select,
            hovering: { hovering = $0 }
        ) {
            HStack(spacing: FizzSpacing.grid) {
                ConversationSessionIcon(record: session)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        if let status {
                            Circle().fill(live ? FizzTheme.statusSuccess : FizzTheme.statusWarning)
                                .frame(width: 5, height: 5)
                                .help(status)
                                .accessibilityHidden(true)
                        }
                        Text(title).font(FizzTypography.body(.semibold)).lineLimit(1)
                    }
                    Text(subtitle)
                        .font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(activity)
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, FizzSpacing.card)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .background(selected ? FizzTheme.selectedFill : hovering ? FizzTheme.mutedFill : .clear,
                    in: RoundedRectangle(cornerRadius: FizzRadius.control))
        .fizzQuietFocus()
        .accessibilityLabel(title)
        .accessibilityValue([subtitle, toolName, session.model, activity, status].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint(FizzCopy.openInspectorHint)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("conversation.row.\(item.id)")
    }

}

struct ConversationSessionIcon: View {
    @Environment(\.colorScheme) private var colorScheme
    let tool: DetectedTool?
    let model: String?

    init(record: SessionRecord) {
        self.init(tool: record.tool, model: record.model)
    }

    init(tool: String, model: String? = nil) {
        self.tool = DetectedTool(rawValue: tool)
        self.model = model
    }

    var body: some View {
        Group {
            if let mark = ConversationModelMark(model: model, tool: tool), let image = mark.image {
                Image(nsImage: image)
                    .resizable()
                    .renderingMode(mark.usesTemplate(dark: colorScheme == .dark) ? .template : .original)
                    .scaledToFit()
                    .frame(width: FizzIconSize.md.rawValue, height: FizzIconSize.md.rawValue)
                    .foregroundStyle(mark.templateInk)
            } else {
                FizzIcon(.sm, symbol: tool?.symbol ?? "bubble.left", ink: WeeklyRecapMetric.sessions.ink)
            }
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}

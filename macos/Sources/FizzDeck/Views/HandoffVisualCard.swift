import AppKit
import SwiftUI

/// Density rules for the hover peek. The full pass omits architecture stacks and keeps goal, next step, relays, compact context, and the footer.
enum HandoffCompactCopy {
    static let hoverPadding: CGFloat = 14
    static let sectionSpacing: CGFloat = 12
    static let progressPadding: CGFloat = 10
    static let goalLineLimit = 2

    /// A running listener only. Stopped ports stay off the peek so the line does not repeat “端口未启动”.
    static func runningPortToken(portRunning: Bool, port: Int?) -> String? {
        guard portRunning, let port, (1...65_535).contains(port) else { return nil }
        return ":\(port)"
    }

    static func identityLine(branch: String?, dirtyCount: Int) -> String? {
        var parts: [String] = []
        if let branch, !branch.isEmpty {
            parts.append("⎇ \(branch)")
        }
        if dirtyCount > 0 {
            parts.append(FizzL10n.text("\(dirtyCount) 个改动", SessionSummaryText.englishCount(dirtyCount, "change")))
        }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " · ")
    }
}

/// Spacing and display rules for the expanded handoff card.
enum HandoffFullCardLayout {
    static let outerPadding: CGFloat = 16
    static let sectionSpacing: CGFloat = 16
    static let blockPadding: CGFloat = 12
    static let blockInnerSpacing: CGFloat = 6
    static let goalLineLimit = 4

    /// Removes Markdown destinations and inline code ticks from visual-only copy.
    static func cleanDisplayText(_ raw: String) -> String {
        var text = raw.replacingOccurrences(
            of: #"\[([^\]\n]+)\]\([^\)\n]*\)"#,
            with: "$1",
            options: .regularExpression
        )
        text = text.replacingOccurrences(of: #"file://\S+"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "`", with: "")
        return text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}

enum HandoffBadgeToken: Equatable {
    case branch(String)
    case changes(Int)
    case port(Int)

    static func make(branch: String?, dirtyCount: Int, portRunning: Bool, port: Int?) -> [HandoffBadgeToken] {
        var tokens: [HandoffBadgeToken] = []
        if let branch = branch?.trimmingCharacters(in: .whitespacesAndNewlines), !branch.isEmpty {
            tokens.append(.branch(branch))
        }
        if dirtyCount > 0 { tokens.append(.changes(dirtyCount)) }
        if let port = HandoffCompactCopy.runningPortToken(portRunning: portRunning, port: port).flatMap({
            Int($0.dropFirst())
        }) {
            tokens.append(.port(port))
        }
        return tokens
    }
}

struct HandoffBadgeFlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let available = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > available {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: proposal.width ?? max(0, x - spacing), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

struct HandoffVisualCard: View {
    enum Style {
        case compact, full
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.fizzInReceiptSlot) private var inReceiptSlot

    let snapshot: HandoffCardSnapshot
    let project: RepoProject
    var style: Style = .full
    /// The hover preview already draws the glass surface. Compact peeks turn this off so the card does not nest a second fill and stroke.
    var showsSurface: Bool = true
    /// Leaves a one-control gap so the hover close button can sit on the title row without wrapping it.
    var reservesCloseButton = false

    private var stripe: Color {
        switch snapshot.scenario {
        case .resume: ProjectAccentColor.color(for: project.path)
        case .fixError: FizzTheme.statusWarning
        case .notes: FizzTheme.secondaryInk
        }
    }

    var body: some View {
        if style == .compact {
            compactBody
        } else {
            fullBody
        }
    }

    private var fullBody: some View {
        let shape = FizzSlottedCardShape(inReceiptSlot: inReceiptSlot)
        return VStack(alignment: .leading, spacing: 0) {
            stripe.frame(height: 2)
            VStack(alignment: .leading, spacing: HandoffFullCardLayout.sectionSpacing) {
                header
                goalBlock
                if snapshot.scenario == .fixError { failureBlock }
                if !snapshot.recentRelays.isEmpty { relayTrail }
                footer
            }
            .padding(HandoffFullCardLayout.outerPadding)
        }
        .background { if showsSurface { shape.fill(FizzTheme.cardFill) } }
        .clipShape(shape)
        .modifier(FizzSlottedCardOutline(shape: shape, enabled: showsSurface))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(cardLabel)
    }

    /// Two quiet sections: who the project is, and what the last session was doing.
    private var compactBody: some View {
        let shape = RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: HandoffCompactCopy.sectionSpacing) {
            compactHeader
            compactProgress
        }
        .padding(showsSurface ? FizzSpacing.card : 0)
        .background {
            if showsSurface {
                shape.fill(FizzTheme.cardFill)
            }
        }
        .overlay(alignment: .topTrailing) {
            FizzLogo(size: 48)
                .opacity(0.06)
                .offset(x: 2, y: -4)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .modifier(CompactCardSurfaceFrame(shape: shape, enabled: showsSurface))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(cardLabel)
    }

    private var cardLabel: String {
        FizzL10n.text("\(snapshot.projectName) 的接力卡", "Handoff card for \(snapshot.projectName)")
    }

    private var compactHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 6) {
                ProjectIdentityIcon(project: project, size: 16, fallback: .monogram)
                Text(verbatim: snapshot.projectName)
                    .font(FizzTypography.sectionTitle)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                if reservesCloseButton {
                    Color.clear
                        .frame(width: FizzControlHeight.compact.rawValue, height: FizzControlHeight.compact.rawValue)
                        .accessibilityHidden(true)
                }
            }
            compactMeta
        }
    }

    @ViewBuilder
    private var compactMeta: some View {
        let line = HandoffCompactCopy.identityLine(branch: snapshot.branch, dirtyCount: snapshot.dirtyCount)
        let port = HandoffCompactCopy.runningPortToken(portRunning: snapshot.portRunning, port: project.run?.port)
        if line != nil || port != nil {
            HStack(spacing: 4) {
                if let line {
                    Text(verbatim: line)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                if let port {
                    if line != nil {
                        Text("·")
                            .accessibilityHidden(true)
                    }
                    RunningPulseDot()
                    Text(verbatim: port)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .font(FizzTypography.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }

    private var compactProgress: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let relay = snapshot.recentRelays.first {
                HStack(spacing: 6) {
                    ConversationSessionIcon(tool: relay.tool?.rawValue ?? "", model: relay.model)
                    Text(verbatim: "\(relay.toolTitle) · \(relay.relativeTime)")
                        .font(FizzTypography.micro)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    if relay.endedWithError {
                        HStack(spacing: 3) {
                            FizzIcon(.xs, symbol: "exclamationmark.triangle")
                                .accessibilityHidden(true)
                            Text(FizzL10n.text("报错", "Error"))
                                .font(FizzTypography.micro)
                                .lineLimit(1)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(FizzL10n.text("报错结束", "Ended with an error"))
                    }
                }
            }
            Text(verbatim: HandoffFullCardLayout.cleanDisplayText(compactGoal))
                .font(FizzTypography.body)
                .lineSpacing(2)
                .lineLimit(HandoffCompactCopy.goalLineLimit)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(HandoffCompactCopy.progressPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous))
    }

    private var compactGoal: String {
        if snapshot.scenario == .notes {
            return snapshot.backgroundNote ?? snapshot.goal ?? FizzL10n.text("未记录项目背景。", "No project background recorded.")
        }
        return snapshot.goal ?? FizzL10n.text("未记录，请先向交接方确认。", "Not recorded. Confirm the goal before continuing.")
    }

    private var header: some View {
        let badges = HandoffBadgeToken.make(
            branch: snapshot.branch,
            dirtyCount: snapshot.dirtyCount,
            portRunning: snapshot.portRunning,
            port: project.run?.port
        )
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 10) {
                ProjectIdentityIcon(project: project, size: 36, fallback: .miniFolder)
                Text(verbatim: snapshot.projectName)
                    .font(FizzTypography.cardTitle)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
            }
            if !badges.isEmpty {
                HandoffBadgeFlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(Array(badges.enumerated()), id: \.offset) { _, badge in
                        badgeView(badge)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func badgeView(_ badge: HandoffBadgeToken) -> some View {
        switch badge {
        case .branch(let branch):
            HandoffBadgeChip {
                Text(verbatim: "⎇ \(branch)")
                    .font(FizzTypography.monoSmall)
            }
        case .changes(let count):
            HandoffBadgeChip {
                Text(FizzL10n.text("\(count) 个改动", SessionSummaryText.englishCount(count, "change")))
                    .font(FizzTypography.micro)
            }
        case .port(let port):
            HandoffBadgeChip {
                RunningPulseDot()
                Text(verbatim: ":\(port)")
                    .font(FizzTypography.monoSmall)
            }
        }
    }

    private var goalBlock: some View {
        let notes = snapshot.scenario == .notes
        let text = notes
            ? (snapshot.backgroundNote ?? snapshot.goal ?? FizzL10n.text("未记录项目背景。", "No project background recorded."))
            : (snapshot.goal ?? FizzL10n.text("未记录，请先向交接方确认。", "Not recorded. Confirm the goal before continuing."))
        return VStack(alignment: .leading, spacing: HandoffFullCardLayout.blockInnerSpacing) {
            FizzEyebrow(title: notes ? FizzL10n.text("项目背景", "Background") : FizzL10n.text("当前目标", "Current goal"))
            Text(verbatim: HandoffFullCardLayout.cleanDisplayText(text))
                .font(FizzTypography.caption)
                .lineSpacing(2)
                .lineLimit(HandoffFullCardLayout.goalLineLimit)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(HandoffFullCardLayout.blockPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous))
    }

    private var failureBlock: some View {
        VStack(alignment: .leading, spacing: HandoffFullCardLayout.blockInnerSpacing) {
            HStack(alignment: .top, spacing: FizzSpacing.row) {
                FizzIcon(.sm, symbol: "exclamationmark.triangle")
                    .accessibilityHidden(true)
                Text(snapshot.failureHeadline ?? FizzL10n.text("报错证据", "Error evidence"))
                    .font(FizzTypography.caption(.medium))
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let excerpt = snapshot.failureExcerpt {
                Text(verbatim: excerpt)
                    .font(FizzTypography.monoSmall)
                    .lineLimit(8)
                    .textSelection(.enabled)
            } else {
                Text(FizzL10n.text("没有可核对的失败日志，先补充报错输出和复现步骤。", "No checkable failure log yet. Add the error output and steps to reproduce it."))
                    .font(FizzTypography.caption)
                    .foregroundStyle(FizzTheme.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(HandoffFullCardLayout.blockPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FizzTheme.selectedFill, in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous))
    }

    private var relayTrail: some View {
        VStack(alignment: .leading, spacing: 8) {
            FizzEyebrow(title: FizzL10n.text("AI 交接轨迹", "AI handoff trail"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(snapshot.recentRelays.prefix(3).enumerated()), id: \.offset) { index, relay in
                        if index > 0 {
                            Text("→")
                                .font(FizzTypography.caption)
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        relayMark(relay)
                    }
                }
            }
        }
    }

    private func relayMark(_ relay: HandoffCardSnapshot.RelayEntry) -> some View {
        HStack(spacing: 4) {
            ConversationSessionIcon(tool: relay.tool?.rawValue ?? "", model: relay.model)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 3) {
                    Text(verbatim: relay.toolTitle)
                        .font(FizzTypography.micro)
                        .lineLimit(1)
                    if relay.endedWithError {
                        FizzIcon(.xs, symbol: "exclamationmark.triangle")
                            .accessibilityLabel(FizzL10n.text("报错结束", "Ended with an error"))
                    }
                }
                Text(verbatim: relay.relativeTime)
                    .font(FizzTypography.micro)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .help(relay.intent)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(FizzL10n.text("\(relay.toolTitle)，\(relay.relativeTime)，\(relay.intent)", "\(relay.toolTitle), \(relay.relativeTime), \(relay.intent)"))
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            FizzSectionDivider()
            HStack(spacing: 4) {
                FizzLogo(size: 13)
                Text("FizzDeck")
                    .font(FizzTypography.micro(.medium))
                Text(verbatim: stamp)
                    .font(FizzTypography.micro)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if snapshot.redactedCount > 0 {
                    HStack(spacing: 3) {
                        FizzIcon(.xs, symbol: "lock", ink: FizzTheme.secondaryInk)
                            .accessibilityHidden(true)
                        Text(FizzL10n.text("已打码 \(snapshot.redactedCount) 处", "\(SessionSummaryText.englishCount(snapshot.redactedCount, "secret")) redacted"))
                            .font(FizzTypography.micro)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(FizzTheme.recessedFill, in: Capsule())
                } else {
                    Text(FizzL10n.text(
                        "\(snapshot.characterCount) 字 · \(snapshot.includedSessionCount) 次对话",
                        "\(SessionSummaryText.englishCount(snapshot.characterCount, "character")) · \(SessionSummaryText.englishCount(snapshot.includedSessionCount, "session"))"
                    ))
                    .font(FizzTypography.micro)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
            }
        }
    }

    private var stamp: String {
        snapshot.generatedAt.formatted(.dateTime.year().month(.twoDigits).day().hour().minute().locale(FizzL10n.locale))
    }
}

private struct HandoffBadgeChip<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 4) {
            content
        }
        .lineLimit(1)
        .foregroundStyle(FizzTheme.secondaryInk)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(FizzTheme.recessedFill, in: Capsule())
        .overlay {
            Capsule().strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
        }
    }
}

private struct CompactCardSurfaceFrame: ViewModifier {
    let shape: RoundedRectangle
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content
                .clipShape(shape)
                .overlay {
                    shape.strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
                }
        } else {
            content
        }
    }
}

enum HandoffCardImageExporter {
    static let scale: CGFloat = 2
    static let pointWidth: CGFloat = 520

    @MainActor @discardableResult
    static func copyPNG(snapshot: HandoffCardSnapshot, project: RepoProject, colorScheme: ColorScheme) -> Bool {
        let safe = snapshot.confirmedRedacted()
        guard let png = pngData(snapshot: safe, project: project, colorScheme: colorScheme) else {
            ToastCenter.shared.show(
                FizzL10n.text("无法复制接力卡图片", "Couldn’t copy the handoff card image"),
                symbol: "exclamationmark.triangle",
                tint: FizzTheme.statusWarning
            )
            return false
        }
        let pasteboard = NSPasteboard.general
        _ = pasteboard.prepareForNewContents(with: .currentHostOnly)
        guard pasteboard.setData(png, forType: .png) else {
            ToastCenter.shared.show(
                FizzL10n.text("无法复制接力卡图片", "Couldn’t copy the handoff card image"),
                symbol: "exclamationmark.triangle",
                tint: FizzTheme.statusWarning
            )
            return false
        }
        let extra = safe.redactedCount - snapshot.redactedCount
        let subtitle = extra > 0
            ? FizzL10n.text("导出前又打码 \(extra) 处", "\(SessionSummaryText.englishCount(extra, "secret")) redacted before export")
            : FizzL10n.text("\(safe.characterCount) 字", "\(SessionSummaryText.englishCount(safe.characterCount, "character"))")
        ToastCenter.shared.show(
            FizzL10n.text("接力卡图片已复制", "Handoff card image copied"),
            symbol: "photo",
            tint: FizzTheme.statusSuccess,
            subtitle: subtitle
        )
        return true
    }

    @MainActor
    static func pngData(snapshot: HandoffCardSnapshot, project: RepoProject, colorScheme: ColorScheme) -> Data? {
        if let iconPath = project.iconPath {
            _ = ProjectIconThumbnail.loadSync(at: iconPath, pixelSize: 72)
        }
        let card = renderedCard(snapshot: snapshot, project: project, colorScheme: colorScheme)
        let width = pointWidth + matte * 2
        let host = NSHostingView(rootView: card)
        host.appearance = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
        host.frame.size = CGSize(width: width, height: 1)
        host.layoutSubtreeIfNeeded()
        let height = max(host.fittingSize.height, 1)
        let renderer = ImageRenderer(content: card.frame(width: width, height: height))
        renderer.proposedSize = ProposedViewSize(width: width, height: height)
        renderer.scale = scale
        renderer.isOpaque = true
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    /// Page-colored matte so an opaque export does not paint black into the card's rounded corners.
    static let matte: CGFloat = 16

    @MainActor
    private static func renderedCard(snapshot: HandoffCardSnapshot, project: RepoProject, colorScheme: ColorScheme) -> some View {
        HandoffVisualCard(snapshot: snapshot, project: project, style: .full)
            .frame(width: pointWidth)
            .padding(matte)
            .background(FizzTheme.page)
            .environment(\.locale, FizzL10n.locale)
            .environment(\.colorScheme, colorScheme)
            .environment(\.displayScale, scale)
    }
}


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
    static let maxFileChips = 3

    static func metaLine(branch: String?, dirtyCount: Int, portRunning: Bool, port: Int?) -> String {
        var parts: [String] = []
        if let branch, !branch.isEmpty { parts.append(branch) }
        if dirtyCount > 0 {
            parts.append(FizzL10n.text("\(dirtyCount) 个改动", SessionSummaryText.englishCount(dirtyCount, "change")))
        }
        if let runningPort = HandoffCompactCopy.runningPortToken(portRunning: portRunning, port: port) {
            parts.append(runningPort)
        }
        return parts.joined(separator: " · ")
    }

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

    private var logoSize: CGFloat { style == .full ? 58 : 44 }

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
                nextStepBlock
                if !snapshot.recentRelays.isEmpty { relayTrail }
                context
                footer
            }
            .padding(HandoffFullCardLayout.outerPadding)
        }
        .background { if showsSurface { shape.fill(FizzTheme.cardFill) } }
        .overlay(alignment: .topTrailing) {
            FizzLogo(size: logoSize)
                .offset(x: 30, y: -22)
                .opacity(colorScheme == .dark ? 0.08 : 0.06)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .clipShape(shape)
        .modifier(FizzSlottedCardOutline(shape: shape, enabled: showsSurface))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(cardLabel)
    }

    /// Two quiet sections: who the project is, and what the last session was doing.
    private var compactBody: some View {
        VStack(alignment: .leading, spacing: HandoffCompactCopy.sectionSpacing) {
            compactHeader
            compactProgress
        }
        .overlay(alignment: .topTrailing) {
            FizzLogo(size: 48)
                .opacity(0.06)
                .offset(x: 2, y: -4)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(cardLabel)
    }

    private var cardLabel: String {
        FizzL10n.text("\(snapshot.projectName) 的接力卡", "Handoff card for \(snapshot.projectName)")
    }

    private var compactHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 6) {
                ProjectAccentDot(path: project.path)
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
        HStack(alignment: .top, spacing: FizzSpacing.row) {
            ProjectBadgeIcon(project: project, size: style == .full ? 36 : 28, framed: true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: snapshot.projectName)
                    .font(FizzTypography.cardTitle)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !metaLine.isEmpty {
                    Text(verbatim: metaLine)
                        .font(FizzTypography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            FizzEyebrow(title: "HANDOFF")
                .padding(.trailing, style == .full ? 42 : 30)
        }
    }

    private var metaLine: String {
        HandoffFullCardLayout.metaLine(
            branch: snapshot.branch,
            dirtyCount: snapshot.dirtyCount,
            portRunning: snapshot.portRunning,
            port: project.run?.port
        )
    }

    private var goalBlock: some View {
        let notes = snapshot.scenario == .notes
        let text = notes
            ? (snapshot.backgroundNote ?? snapshot.goal ?? FizzL10n.text("未记录项目背景。", "No project background recorded."))
            : (snapshot.goal ?? FizzL10n.text("未记录，请先向交接方确认。", "Not recorded. Confirm the goal before continuing."))
        return VStack(alignment: .leading, spacing: HandoffFullCardLayout.blockInnerSpacing) {
            FizzEyebrow(title: notes ? FizzL10n.text("项目背景", "Background") : FizzL10n.text("当前目标", "Current goal"))
            Text(verbatim: HandoffFullCardLayout.cleanDisplayText(text))
                .font(FizzTypography.body)
                .lineSpacing(2.5)
                .lineLimit(HandoffFullCardLayout.goalLineLimit)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(HandoffFullCardLayout.blockPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous))
    }

    private var nextStepBlock: some View {
        VStack(alignment: .leading, spacing: HandoffFullCardLayout.blockInnerSpacing) {
            HStack(alignment: .top, spacing: FizzSpacing.row) {
                FizzIcon(.sm, symbol: "arrow.right")
                    .accessibilityHidden(true)
                Text(verbatim: snapshot.nextStep)
                    .font(FizzTypography.body(.medium))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if snapshot.scenario == .fixError, let excerpt = snapshot.failureExcerpt {
                VStack(alignment: .leading, spacing: 2) {
                    if let headline = snapshot.failureHeadline {
                        Text(verbatim: headline)
                            .font(FizzTypography.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Text(verbatim: excerpt)
                        .font(FizzTypography.monoSmall)
                        .lineLimit(style == .compact ? 4 : 8)
                        .textSelection(.enabled)
                }
                .padding(FizzSpacing.row)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous))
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

    @ViewBuilder
    private var context: some View {
        if !snapshot.changedFiles.isEmpty || snapshot.runCommand != nil || snapshot.testCommand != nil {
            contextDetails
        }
    }

    private var contextDetails: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !snapshot.changedFiles.isEmpty {
                fileCapsules
            }
            if let run = snapshot.runCommand {
                commandLine(FizzL10n.text("启动", "Run"), run)
            }
            if let test = snapshot.testCommand {
                commandLine(FizzL10n.text("测试", "Test"), test)
            }
        }
    }

    private var fileCapsules: some View {
        let shown = Array(snapshot.changedFiles.prefix(HandoffFullCardLayout.maxFileChips))
        let extra = snapshot.changedFiles.count - shown.count
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(Array(shown.enumerated()), id: \.offset) { _, path in
                    Text(verbatim: URL(fileURLWithPath: path).lastPathComponent)
                        .font(FizzTypography.monoSmall)
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(FizzTheme.recessedFill, in: Capsule())
                        .help(path)
                }
                if extra > 0 {
                    Text("+\(extra)")
                        .font(FizzTypography.micro)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func commandLine(_ title: String, _ command: String) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(FizzTypography.micro)
                .foregroundStyle(.secondary)
            Text(verbatim: command)
                .font(FizzTypography.monoSmall)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .help(command)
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


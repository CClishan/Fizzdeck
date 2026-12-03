import SwiftUI

struct ProjectSessionsPanel: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let project: RepoProject
    @Binding var inspector: ProjectInspectorSelection?
    let markAvailability: SessionMarkAvailabilityCheck.Results

    @State private var query = ""
    @State private var highlightedSessionID: String?

    private enum Metrics {
        static let duration: CGFloat = 58
        static let cost: CGFloat = 50
        static let tokens: CGFloat = 48
        static let turns: CGFloat = 36
        static let status: CGFloat = 64
    }

    private var sessions: [SessionRecord] {
        project.sessions.recentSessions
            .filter { $0.kind == .conversation }
            .sorted { $0.modified > $1.modified }
    }

    private var filteredSessions: [SessionRecord] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return sessions }
        return sessions.filter { session in
            let tool = HomeDashboardModel.toolTitle(session.tool)
            return [session.primaryIntent, session.lastUser, tool, session.model]
                .compactMap { $0 }
                .contains { $0.localizedCaseInsensitiveContains(needle) }
                || session.touchedFiles.contains { $0.localizedCaseInsensitiveContains(needle) }
        }
    }

    private var maxProgressMetric: Double {
        filteredSessions.map(progressMetric).max() ?? 0
    }

    var body: some View {
        Panel(
            title: FizzL10n.text("会话 \(sessions.count)", "Sessions \(sessions.count)"),
            symbol: "bubble.left.and.bubble.right",
            fillHeight: true
        ) {
            VStack(spacing: 0) {
                if !store.marks(for: project.path).isEmpty {
                    marksStrip
                    FizzSectionDivider()
                }
                columnHeader
                if filteredSessions.isEmpty {
                    ContentUnavailableView {
                        Label(
                            query.isEmpty
                                ? FizzL10n.text("还没有会话", "No sessions yet")
                                : FizzL10n.text("没有匹配的会话", "No matching sessions"),
                            fizzSymbol: "bubble.left.and.bubble.right",
                            size: .md
                        )
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView(.vertical) {
                            LazyVStack(spacing: 0) {
                                ForEach(filteredSessions, id: \.stableID) { session in
                                    sessionRow(session)
                                        .id(session.id)
                                    if session.stableID != filteredSessions.last?.stableID {
                                        FizzSectionDivider()
                                            .padding(.leading, 36)
                                    }
                                }
                            }
                            .padding(.horizontal, 6)
                        }
                        .scrollIndicators(.hidden)
                        .onAppear { applyRequestedSession(proxy: proxy) }
                        .onChange(of: store.requestedSessionID) {
                            applyRequestedSession(proxy: proxy)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } accessory: {
            searchField
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("项目会话", "Project sessions"))
    }

    private var searchField: some View {
        HStack(spacing: 5) {
            FizzIcon(.xs, symbol: "magnifyingglass")
                .accessibilityHidden(true)
            TextField(FizzL10n.text("搜索会话", "Search sessions"), text: $query)
                .textFieldStyle(.plain)
                .font(FizzTypography.caption)
                .accessibilityLabel(FizzL10n.text("搜索会话", "Search sessions"))
            if !query.isEmpty {
                Button { query = "" } label: {
                    FizzIcon(.xs, symbol: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(FizzL10n.text("清除搜索", "Clear search"))
            }
        }
        .padding(.horizontal, 8)
        .frame(width: 164, height: FizzControlHeight.compact.rawValue)
        .background(FizzTheme.recessedFill, in: Capsule())
    }

    private var columnHeader: some View {
        HStack(spacing: 6) {
            Text(FizzL10n.text("会话", "Session"))
                .frame(maxWidth: .infinity, alignment: .leading)
            metricHeader(FizzL10n.text("AI 时长", "Agent time"), width: Metrics.duration)
            metricHeader(FizzL10n.text("费用", "Cost"), width: Metrics.cost)
            metricHeader(FizzL10n.text("Tokens", "Tokens"), width: Metrics.tokens)
            metricHeader(FizzL10n.text("轮次", "Turns"), width: Metrics.turns)
            metricHeader(FizzL10n.text("状态", "Tests"), width: Metrics.status)
        }
        .font(FizzTypography.micro(.medium))
        .foregroundStyle(FizzTheme.tertiaryInk)
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(FizzTheme.mutedFill)
    }

    private var marksStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(store.marks(for: project.path).prefix(8)) { mark in
                    Button {
                        inspector = .mark(mark)
                    } label: {
                        HStack(spacing: 4) {
                            FizzIcon(
                                .xs,
                                symbol: mark.kind == .gitSnapshot ? "diamond.fill" : "diamond",
                                ink: markAvailability.byID[mark.id] == true
                                    ? FizzTheme.greenInk
                                    : FizzTheme.tertiaryInk
                            )
                            Text(mark.projectCheckpointTitle)
                                .lineLimit(1)
                        }
                        .font(FizzTypography.micro(.medium))
                        .padding(.horizontal, 7)
                        .frame(height: 22)
                        .background(FizzTheme.recessedFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .fizzKeyboardAction { inspector = .mark(mark) }
                    .fizzInspectorOrigin(ProjectInspectorSelection.mark(mark).id)
                    .help(FizzL10n.text("查看或还原检查点", "Inspect or restore checkpoint"))
                }
            }
            .padding(.horizontal, 8)
        }
        .scrollIndicators(.hidden)
        .frame(height: 34)
    }

    private func metricHeader(_ title: String, width: CGFloat) -> some View {
        Text(title)
            .lineLimit(1)
            .frame(width: width, alignment: .trailing)
    }

    private func sessionRow(_ session: SessionRecord) -> some View {
        let tool = DetectedTool(rawValue: session.tool)
        let toolName = tool?.shortTitle ?? HomeDashboardModel.toolTitle(session.tool)
        let title = session.primaryIntent ?? FizzL10n.text("\(toolName) 会话", "\(toolName) session")
        let date = shortDate(session.modified)
        let tint = sessionProgressInk(session)
        let live = store.activeAISessionIDs.contains(session.stableID)
        let selected = inspector?.isSameSelection(as: .session(session)) == true
        let metric = progressMetric(session)
        let ratio = maxProgressMetric > 0 ? metric / maxProgressMetric : 0
        let action = { inspector = .session(session) }

        return Button(action: action) {
            HStack(spacing: 6) {
                HStack(spacing: 7) {
                    ConversationSessionIcon(record: session)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: title)
                            .font(FizzTypography.body(.medium))
                            .lineLimit(1)
                        Text(verbatim: "\(toolName) · \(date)")
                            .font(FizzTypography.caption)
                            .foregroundStyle(FizzTheme.secondaryInk)
                            .lineLimit(1)
                        GeometryReader { geometry in
                            Capsule()
                                .fill(tint.opacity(0.55))
                                .frame(width: max(1, geometry.size.width * ratio), height: 2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(height: 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                metricCell(durationLabel(session), width: Metrics.duration)
                metricCell(Format.cost(session.costUSD, estimated: session.costIsEstimate ?? false) ?? "—", width: Metrics.cost)
                metricCell(session.usage.flatMap { $0.totalTokens > 0 ? Format.tokens($0.totalTokens) : nil } ?? "—", width: Metrics.tokens)
                metricCell(session.turnCount.flatMap { $0 > 0 ? "\($0)" : nil } ?? "—", width: Metrics.turns)
                statusPill(for: session, live: live)
                    .frame(width: Metrics.status, alignment: .trailing)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .background(
                selected || highlightedSessionID == session.id ? FizzTheme.selectedFill : .clear,
                in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: action)
        .fizzQuietFocus()
        .accessibilityLabel(title)
        .accessibilityValue(
            [toolName, date, durationLabel(session), session.model]
                .compactMap { $0 }
                .joined(separator: " · ")
        )
        .accessibilityHint(FizzCopy.openInspectorHint)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .fizzInspectorOrigin(ProjectInspectorSelection.session(session).id)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: highlightedSessionID)
    }

    private func metricCell(_ value: String, width: CGFloat) -> some View {
        Text(verbatim: value)
            .font(FizzTypography.monoSmall)
            .foregroundStyle(FizzTheme.secondaryInk)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .frame(width: width, alignment: .trailing)
    }

    private func statusPill(for session: SessionRecord, live: Bool) -> some View {
        let result: (String, Color, Color) = if live {
            (FizzL10n.text("进行中", "Live"), FizzTheme.greenInk, FizzTheme.greenInk)
        } else if session.testResult == .passed {
            (FizzL10n.text("通过", "Passed"), FizzTheme.statusSuccess, ProjectAccentColor.green)
        } else if session.testResult == .failed {
            (FizzL10n.text("失败", "Failed"), FizzTheme.statusDanger, ProjectAccentColor.rose)
        } else if session.endedWithError {
            (FizzL10n.text("报错", "Error"), FizzTheme.statusWarning, ProjectAccentColor.amber)
        } else {
            (FizzL10n.text("未运行", "Not run"), FizzTheme.tertiaryInk, FizzTheme.recessedFill)
        }
        return HStack(spacing: 4) {
            FizzStatusDot(tint: result.1)
            Text(result.0)
                .font(FizzTypography.micro(.medium))
                .foregroundStyle(FizzTheme.secondaryInk)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .frame(height: 20)
        .background(result.2.opacity(session.testResult == nil && !live && !session.endedWithError ? 1 : 0.14), in: Capsule())
    }

    private func durationLabel(_ session: SessionRecord) -> String {
        let seconds = session.agentTimeSeconds ?? session.durationMinutes.map { $0 * 60 }
        return ProjectProgressActivityStats.durationLabel(seconds)
    }

    private func progressMetric(_ session: SessionRecord) -> Double {
        if let seconds = session.agentTimeSeconds, seconds > 0 { return Double(seconds) }
        if let minutes = session.durationMinutes, minutes > 0 { return Double(minutes * 60) }
        return Double(session.usage?.totalTokens ?? 0)
    }

    private func sessionProgressInk(_ session: SessionRecord) -> Color {
        if (session.agentTimeSeconds ?? 0) > 0 || (session.durationMinutes ?? 0) > 0 {
            return WeeklyRecapMetric.agentTime.ink
        }
        return WeeklyRecapMetric.tokens.ink
    }

    private func shortDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = FizzL10n.locale
        formatter.dateFormat = FizzL10n.text("M月d日 HH:mm", "MMM d, HH:mm")
        return formatter.string(from: date)
    }

    private func applyRequestedSession(proxy: ScrollViewProxy) {
        guard let target = store.requestedSessionID, !target.isEmpty else { return }
        highlightedSessionID = target
        withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.spring)) {
            proxy.scrollTo(target, anchor: .center)
        }
        Task { @MainActor in
            await Task.yield()
            if store.requestedSessionID == target {
                store.requestedSessionID = nil
            }
            try? await Task.sleep(for: .seconds(3))
            if highlightedSessionID == target {
                highlightedSessionID = nil
            }
        }
    }
}

struct ProjectHexActivityPanel: View {
    let project: RepoProject

    @State private var hoveredDay: ProjectProgressActivityStats.Day?

    private var stats: ProjectProgressActivityStats {
        ProjectProgressActivityStats.build(sessions: project.sessions.recentSessions)
    }

    var body: some View {
        let stats = stats
        Panel(
            title: FizzL10n.text("活动", "Activity"),
            symbol: "calendar",
            fillHeight: true
        ) {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                Text(FizzL10n.text("近 12 周每日 AI 时长", "Agent time per day, last 12 weeks"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(FizzTheme.secondaryInk)
                heatmap(stats)
                HStack {
                    if let hoveredDay {
                        Text(FizzL10n.text(
                            "\(Format.monthDay(hoveredDay.date)) · \(ProjectProgressActivityStats.durationLabel(hoveredDay.agentTimeSeconds)) · \(hoveredDay.sessionCount) 次会话",
                            "\(Format.monthDay(hoveredDay.date)) · \(ProjectProgressActivityStats.durationLabel(hoveredDay.agentTimeSeconds)) · \(hoveredDay.sessionCount) sessions"
                        ))
                        .font(FizzTypography.micro)
                        .foregroundStyle(FizzTheme.secondaryInk)
                        .lineLimit(1)
                    } else {
                        Text(FizzL10n.text("悬停查看每日明细", "Hover a day for details"))
                            .font(FizzTypography.micro)
                            .foregroundStyle(FizzTheme.tertiaryInk)
                    }
                    Spacer(minLength: 6)
                    legend
                }
                HStack(spacing: FizzSpacing.grid) {
                    activityHero(
                        title: FizzL10n.text("活跃天数", "Active days"),
                        value: "\(stats.activeDays)",
                        caption: FizzL10n.text("近 84 天占比 \(stats.activePercentage)%", "\(stats.activePercentage)% of the last 84 days"),
                        tint: WeeklyRecapMetric.sessions.ink
                    )
                    activityHero(
                        title: FizzL10n.text("连续活跃", "Streak"),
                        value: FizzL10n.text("\(stats.currentStreak) 天", "\(stats.currentStreak) \(stats.currentStreak == 1 ? "day" : "days")"),
                        caption: FizzL10n.text("最长 \(stats.longestStreak) 天", "Longest \(stats.longestStreak) \(stats.longestStreak == 1 ? "day" : "days")"),
                        tint: WeeklyRecapMetric.sessions.ink
                    )
                }
                VStack(spacing: 0) {
                    summaryRow(FizzL10n.text("最忙的一天", "Busiest day"), busiestDayLabel(stats.busiestDay))
                    FizzSectionDivider()
                    summaryRow(FizzL10n.text("最长会话", "Longest session"), ProjectProgressActivityStats.durationLabel(stats.longestSessionSeconds))
                    FizzSectionDivider()
                    summaryRow(FizzL10n.text("平均单次时长", "Average per session"), ProjectProgressActivityStats.durationLabel(stats.averageSessionSeconds.map { Int($0.rounded()) }))
                    FizzSectionDivider()
                    summaryRow(
                        FizzL10n.text("平均单次费用", "Average cost per session"),
                        Format.cost(stats.averageCostPerSession, estimated: stats.averageCostPerSession != nil) ?? "—"
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func heatmap(_ stats: ProjectProgressActivityStats) -> some View {
        let cells = ProjectHexHeatmap.cells(for: stats.days)
        return HStack(alignment: .top, spacing: 5) {
            weekdayLabels
            GeometryReader { proxy in
                let layout = HexLayout(size: proxy.size, columns: ProjectHexHeatmap.columns, rows: ProjectHexHeatmap.rows)
                ZStack {
                    Canvas { context, _ in
                        for cell in cells {
                            let frame = layout.frame(for: cell)
                            let path = hexPath(center: frame.center, radius: layout.radius)
                            let tint = heatColor(cell.day.intensity)
                            context.fill(path, with: .color(tint.fill))
                            context.stroke(
                                path,
                                with: .color(tint.stroke),
                                lineWidth: FizzTheme.hairlineWidth
                            )
                        }
                    }
                    ForEach(cells) { cell in
                        let frame = layout.frame(for: cell)
                        Color.clear
                            .frame(width: layout.radius * 1.75, height: layout.radius * 2)
                            .position(frame.center)
                            .contentShape(Rectangle())
                            .onHover { hovering in
                                if hovering { hoveredDay = cell.day }
                                else if hoveredDay?.id == cell.day.id { hoveredDay = nil }
                            }
                    }
                }
            }
            .frame(height: 102)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(FizzL10n.text(
                "近 12 周活动热力图，活跃 \(stats.activeDays) 天",
                "Last 12 weeks activity heatmap, \(stats.activeDays) active days"
            ))
        }
    }

    private var weekdayLabels: some View {
        VStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { row in
                Text(row == 0 ? FizzL10n.text("一", "Mon") : row == 2 ? FizzL10n.text("三", "Wed") : row == 4 ? FizzL10n.text("五", "Fri") : "")
                    .font(FizzTypography.micro)
                    .foregroundStyle(FizzTheme.tertiaryInk)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(width: 20, height: 102, alignment: .top)
        .padding(.top, 2)
    }

    private var legend: some View {
        HStack(spacing: 3) {
            Text(FizzL10n.text("少", "Less"))
            ForEach(0...4, id: \.self) { level in
                HexagonShape()
                    .fill(heatColor(level).fill)
                    .overlay {
                        HexagonShape()
                            .stroke(heatColor(level).stroke, lineWidth: FizzTheme.hairlineWidth)
                    }
                    .frame(width: 9, height: 10)
            }
            Text(FizzL10n.text("多", "More"))
        }
        .font(FizzTypography.micro)
        .foregroundStyle(FizzTheme.tertiaryInk)
    }

    private func activityHero(title: String, value: String, caption: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                FizzStatusDot(tint: tint)
                Text(title)
                    .font(FizzTypography.caption(.medium))
                    .foregroundStyle(FizzTheme.secondaryInk)
            }
            Text(verbatim: value)
                .font(FizzTypography.codeFont(24, weight: .semibold))
                .foregroundStyle(FizzTheme.controlInk)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(caption)
                .font(FizzTypography.micro)
                .foregroundStyle(tint)
                .lineLimit(1)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous))
    }

    private func summaryRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(FizzTypography.caption)
                .foregroundStyle(FizzTheme.secondaryInk)
            Spacer(minLength: 8)
            Text(verbatim: value)
                .font(FizzTypography.monoSmall(.medium))
                .foregroundStyle(FizzTheme.controlInk)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(height: 29)
    }

    private func busiestDayLabel(_ day: ProjectProgressActivityStats.Day?) -> String {
        guard let day else { return "—" }
        if day.agentTimeSeconds > 0 {
            return "\(Format.monthDay(day.date)) · \(ProjectProgressActivityStats.durationLabel(day.agentTimeSeconds))"
        }
        return FizzL10n.text("\(Format.monthDay(day.date)) · \(day.sessionCount) 次对话", "\(Format.monthDay(day.date)) · \(day.sessionCount) sessions")
    }

    private func heatColor(_ level: Int) -> (fill: Color, stroke: Color) {
        guard level > 0 else { return (FizzTheme.recessedFill, FizzTheme.hairline) }
        return (FizzHeatmapDot.ink(level: level, tint: WeeklyRecapMetric.sessions.ink), FizzTheme.hairline)
    }

    private func hexPath(center: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        for index in 0..<6 {
            let angle = -Double.pi / 2 + Double(index) * Double.pi / 3
            let point = CGPoint(
                x: center.x + radius * CGFloat(cos(angle)),
                y: center.y + radius * CGFloat(sin(angle))
            )
            if index == 0 { path.move(to: point) }
            else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    private struct HexLayout {
        let radius: CGFloat
        let origin: CGPoint

        init(size: CGSize, columns: Int, rows: Int) {
            let widthRadius = size.width / (CGFloat(columns) * sqrt(3) + sqrt(3) / 2)
            let heightRadius = size.height / (2 + CGFloat(max(0, rows - 1)) * 1.5)
            let radius = max(3, min(widthRadius, heightRadius))
            let gridWidth = CGFloat(columns) * sqrt(3) * radius + sqrt(3) / 2 * radius
            let gridHeight = 2 * radius + CGFloat(max(0, rows - 1)) * 1.5 * radius
            self.radius = radius
            self.origin = CGPoint(
                x: max(0, (size.width - gridWidth) / 2) + sqrt(3) * radius / 2,
                y: max(0, (size.height - gridHeight) / 2) + radius
            )
        }

        func frame(for cell: ProjectProgressHeatmapCell) -> CGRect {
            let x = origin.x + CGFloat(cell.column) * sqrt(3) * radius
                + (cell.row.isMultiple(of: 2) ? 0 : sqrt(3) * radius / 2)
            let y = origin.y + CGFloat(cell.row) * radius * 1.5
            return CGRect(center: CGPoint(x: x, y: y), width: sqrt(3) * radius, height: 2 * radius)
        }
    }
}

private struct HexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width / sqrt(3), rect.height / 2)
        for index in 0..<6 {
            let angle = -Double.pi / 2 + Double(index) * Double.pi / 3
            let point = CGPoint(
                x: center.x + radius * CGFloat(cos(angle)),
                y: center.y + radius * CGFloat(sin(angle))
            )
            if index == 0 { path.move(to: point) }
            else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

private extension CGRect {
    init(center: CGPoint, width: CGFloat, height: CGFloat) {
        self.init(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
    }

    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

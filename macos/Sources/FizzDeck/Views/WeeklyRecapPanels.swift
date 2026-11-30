import SwiftUI

struct WeeklyRecapRhythmPanel: View {
    let analysis: WeeklyRecapAnalysis

    var body: some View {
        Panel(title: FizzL10n.text("活跃节奏", "Activity"), symbol: "calendar", fillHeight: true) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: FizzSpacing.grid) {
                    calendarSummary.fixedSize(horizontal: true, vertical: false)
                    facts.frame(minWidth: 156, maxWidth: .infinity)
                }
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    calendarSummary
                    FizzSectionDivider()
                    facts
                }
            }
        }
    }

    private var calendarSummary: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            if let first = analysis.heatmap.first, let last = analysis.heatmap.last {
                Text(verbatim: "\(Format.monthDay(first.date))–\(Format.monthDay(last.date))")
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
            heatmap
            HStack(alignment: .top, spacing: FizzSpacing.card) {
                number(FizzL10n.text("活跃天数", "Active days"), value: analysis.activeDays)
                number(FizzL10n.text("连续活跃", "Current streak"), value: analysis.streak)
            }
        }
    }

    private var facts: some View {
        VStack(spacing: 7) {
            fact(FizzL10n.text("最忙的一天", "Busiest day"), analysis.busiestDay.map {
                let date = Format.monthDay($0.date)
                return FizzL10n.text("\(date) · \($0.sessions) 次", "\(date) · \(SessionSummaryText.englishCount($0.sessions, "session"))")
            } ?? "—")
            fact(FizzL10n.text("最长一次对话", "Longest session"), WeeklyRecapMetric.agentTime.label(analysis.longestSession?.record.agentTimeSeconds.map(Double.init)))
            fact(FizzL10n.text("平均单次时长", "Average session time"), WeeklyRecapMetric.agentTime.label(analysis.totals.averageSeconds))
            fact(FizzL10n.text("平均单次花费", "Average session cost"), WeeklyRecapMetric.cost.label(analysis.totals.averageCost))
        }
        .padding(.leading, FizzSpacing.row)
    }

    private var heatmap: some View {
        let cells = analysis.heatmap
        let blanks = cells.count > 7 ? analysis.heatmapLeadingBlanks : 0
        let weeks = (cells.count + blanks + 6) / 7
        let peak = max(1, cells.map(\.sessions).max() ?? 0)
        var calendar = Calendar.current
        calendar.locale = FizzL10n.locale
        let weekdays = calendar.veryShortStandaloneWeekdaySymbols
        let first = cells.first.map { (calendar.component(.weekday, from: $0.date) - 1 - blanks + 7) % 7 } ?? 0
        let cellSize: CGFloat = 14
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                ForEach(0..<7) { day in
                    Text(weekdays[(first + day) % 7])
                        .font(FizzTypography.micro(.medium)).foregroundStyle(.secondary)
                        .frame(width: cellSize, height: cellSize)
                }
            }
            .accessibilityHidden(true)
            ForEach(0..<weeks, id: \.self) { week in
                HStack(spacing: 4) {
                    ForEach(0..<7) { day in
                        let index = week * 7 + day - blanks
                        if cells.indices.contains(index) {
                            let cell = cells[index]
                            let level = FizzHeatmapDot.level(count: cell.sessions, peak: peak)
                            let date = cell.date.formatted(.dateTime.year().month().day().locale(FizzL10n.locale))
                            let text = FizzL10n.text("\(date) · \(cell.sessions) 次对话", "\(date) · \(SessionSummaryText.englishCount(cell.sessions, "session"))")
                            FizzHeatmapDot(level: level)
                                .fill(FizzHeatmapDot.ink(level: level, tint: FizzTheme.blueInk))
                                .frame(width: cellSize, height: cellSize)
                                .contentShape(Rectangle())
                                .help(text)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(text)
                                .accessibilityAddTraits(.isStaticText)
                        } else {
                            Color.clear.frame(width: cellSize, height: cellSize).accessibilityHidden(true)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(cells.count == 42 ? FizzL10n.text("最近 42 天的对话热力图", "Session activity over the last 42 days") : FizzL10n.text("本周期对话热力图", "Session activity in this period"))
    }

    private func number(_ label: String, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(FizzTypography.caption).foregroundStyle(.secondary)
            Text(value.formatted(.number.locale(FizzL10n.locale)))
                .font(FizzTypography.codeFont(14, weight: .semibold))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(FizzL10n.text("\(value) 天", "\(SessionSummaryText.englishCount(value, "day"))"))
    }

    private func fact(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: FizzSpacing.row)
            Text(value).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
        }
        .font(FizzTypography.caption)
        .accessibilityElement(children: .combine)
    }
}

struct WeeklyRecapHoursPanel: View {
    let counts: [Int]

    var body: some View {
        let peak = max(1, counts.max() ?? 0)
        let busiest = counts.firstIndex(of: peak)
        Panel(title: FizzL10n.text("按小时", "By hour"), symbol: "clock", fillHeight: true) {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                if let busiest {
                    Text(FizzL10n.text("\(hourLabel(busiest)) 最活跃", "Most active around \(hourLabel(busiest))"))
                        .font(FizzTypography.body(.medium))
                }
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(counts.indices, id: \.self) { hour in
                        let count = counts[hour]
                        let label = FizzL10n.text("\(hourLabel(hour)) · \(count) 次对话", "\(hourLabel(hour)) · \(SessionSummaryText.englishCount(count, "session"))")
                        RoundedRectangle(cornerRadius: 2)
                            .fill(count == 0 ? FizzTheme.hairline : FizzTheme.blueInk.opacity(count == peak ? 1 : 0.54))
                            .frame(height: max(2, CGFloat(count) * 112 / CGFloat(peak)))
                            .frame(maxWidth: .infinity).frame(height: 112, alignment: .bottom)
                            .contentShape(Rectangle()).help(label)
                            .accessibilityElement(children: .ignore).accessibilityLabel(label)
                            .accessibilityAddTraits(.isStaticText)
                    }
                }
                HStack(spacing: 3) {
                    ForEach([0, 6, 12, 18], id: \.self) { hour in
                        Text(hourLabel(hour)).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .font(FizzTypography.monoSmall).foregroundStyle(.secondary).accessibilityHidden(true)
                Text(FizzL10n.text("按对话最后活动时间 · 本地时间", "By session’s last activity · Local time"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func hourLabel(_ hour: Int) -> String { String(format: "%02d:00", hour) }
}

struct WeeklyRecapDetails: View {
    let analysis: WeeklyRecapAnalysis
    @Binding var selectedProject: String?

    var body: some View {
        let rows = selectedProject.map { path in analysis.sessions.filter { $0.projectPath == path } } ?? analysis.sessions
        Panel(title: FizzL10n.text("会话明细", "Session details"), symbol: "bubble.left.and.text.bubble.right") {
            Table(rows) {
                TableColumn(FizzL10n.text("对话", "Session")) { row in
                    Text(verbatim: row.record.primaryIntent ?? row.projectName)
                        .font(FizzTypography.body).lineLimit(1)
                        .help(row.record.primaryIntent ?? row.projectName)
                }
                TableColumn(FizzL10n.text("项目", "Project")) { row in
                    HStack(spacing: 6) {
                        ProjectAccentDot(path: row.projectPath)
                        Text(verbatim: row.projectName).font(FizzTypography.caption).lineLimit(1).truncationMode(.middle)
                    }
                    .help(row.projectName)
                }
                .width(min: 80, ideal: 150, max: 190)
                TableColumn(FizzL10n.text("工具", "Tool")) { row in
                    Text(HomeDashboardModel.toolTitle(row.record.tool))
                        .lineLimit(1)
                }
                .width(min: 64, ideal: 68)
                TableColumn(FizzL10n.text("AI 工作时长", "Agent time")) { row in
                    number(WeeklyRecapMetric.agentTime.label(row.record.agentTimeSeconds.map(Double.init)))
                }
                .width(94)
                TableColumn(FizzL10n.text("轮数", "Turns")) { row in
                    number(row.record.turnCount?.formatted(.number.locale(FizzL10n.locale)) ?? "—")
                }
                .width(45)
                TableColumn(FizzL10n.text("测试", "Tests")) { row in testCell(row.record.testResult) }
                    .width(62)
            }
            .accessibilityLabel(FizzL10n.text("会话明细", "Session details"))
            .frame(height: CGFloat(min(260, max(77, 28 + min(12, rows.count) * 25))))
        } accessory: {
            Text(FizzL10n.text("\(rows.count) 次", SessionSummaryText.englishCount(rows.count, "session")))
                .font(FizzTypography.caption).foregroundStyle(.secondary)
            if let project = analysis.projects.first(where: { $0.id == selectedProject }) {
                Button { selectedProject = nil } label: {
                    HStack(spacing: 5) {
                        ProjectAccentDot(path: project.id)
                        Text(verbatim: project.name).lineLimit(1).truncationMode(.middle)
                        FizzIcon(.xs, symbol: "xmark")
                    }
                    .font(FizzTypography.caption).padding(.horizontal, 7).frame(height: 23)
                    .background(FizzTheme.selectedFill, in: Capsule()).contentShape(Capsule())
                }
                .buttonStyle(.plain).fizzKeyboardAction { selectedProject = nil }
                .help(FizzL10n.text("显示所有项目的会话", "Show sessions from all projects"))
                .accessibilityLabel(FizzL10n.text("清除项目筛选：\(project.name)", "Clear project filter: \(project.name)"))
            } else {
                FizzMenuButton(title: FizzL10n.text("全部项目", "All projects"), symbol: "line.3.horizontal.decrease", height: .compact) {
                    ForEach(analysis.projects) { project in
                        Button(project.name) { selectedProject = project.id }
                    }
                }
            }
        }
    }

    private func number(_ value: String) -> some View {
        Text(value)
            .font(FizzTypography.monoSmall)
            .foregroundStyle(value == "—" ? Color.secondary : Color.primary)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    @ViewBuilder private func testCell(_ result: SessionTestResult?) -> some View {
        switch result {
        case .passed: TagChip(text: FizzL10n.text("通过", "Passed"), tint: FizzTheme.statusSuccess, compact: true)
        case .failed: TagChip(text: FizzL10n.text("失败", "Failed"), tint: FizzTheme.statusDanger, compact: true)
        case .notRun: TagChip(text: FizzL10n.text("未运行", "Not run"), compact: true)
        case nil: number("—").accessibilityLabel(FizzL10n.text("测试结果未知", "Test result unknown"))
        }
    }
}


struct WeeklyRecapToolsPanel: View {
    let analysis: WeeklyRecapAnalysis

    var body: some View {
        let peak = max(1, analysis.tools.first?.totals.sessions ?? 0)
        Panel(title: FizzL10n.text("工具对话", "Sessions by tool"), symbol: "cpu") {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                ForEach(analysis.tools) { tool in
                    let name = HomeDashboardModel.toolTitle(tool.id)
                    let count = tool.totals.sessions
                    let missing = tool.totals.cost.unpriced
                    let errorRate = tool.totals.errorRate.formatted(.percent.precision(.fractionLength(0...1)).locale(FizzL10n.locale))
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: FizzSpacing.row) {
                            Text(verbatim: name).font(FizzTypography.caption(.medium)).lineLimit(1)
                                .frame(width: 95, alignment: .leading).help(name)
                            GeometryReader { geometry in
                                Capsule().fill(FizzTheme.selectedFill).overlay(alignment: .leading) {
                                    Capsule().fill(Color.primary.opacity(0.7)).frame(width: geometry.size.width * CGFloat(count) / CGFloat(peak))
                                }
                            }
                            .frame(height: 5).accessibilityHidden(true)
                            Text(count.formatted(.number.locale(FizzL10n.locale))).font(FizzTypography.monoSmall(.semibold))
                                .frame(minWidth: 32, alignment: .trailing)
                                .accessibilityLabel(FizzL10n.text("\(count) 次对话", SessionSummaryText.englishCount(count, "session")))
                        }
                        Text(FizzL10n.text("\(missing) 未计价 · \(errorRate) 报错率", "\(missing) unpriced · \(errorRate) error rate"))
                            .font(FizzTypography.caption).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

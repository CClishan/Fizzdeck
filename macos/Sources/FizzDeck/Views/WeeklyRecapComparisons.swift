import Charts
import SwiftUI

struct RecapChartStepper: View {
    let title: String?
    let scope: String
    let previous: String
    let next: String
    let step: (Int) -> Void

    var body: some View {
        HStack(spacing: 3) {
            button(-1, FizzL10n.text("上一项：\(previous)", "Previous: \(previous)"))
            if let title {
                Text(title)
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
                    .frame(minWidth: 43).fixedSize()
            }
            button(1, FizzL10n.text("下一项：\(next)", "Next: \(next)"))
        }
        .fixedSize()
    }

    private func button(_ direction: Int, _ label: String) -> some View {
        Button { step(direction) } label: {
            FizzIcon(.xs, symbol: direction < 0 ? "chevron.left" : "chevron.right", ink: FizzTheme.secondaryInk)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction { step(direction) }
        .fizzQuietFocus()
        .help(label)
        .accessibilityLabel(label)
        .accessibilityIdentifier("recap.\(scope).\(direction < 0 ? "previous" : "next")")
    }
}

struct WeeklyRecapRankingPanel: View {
    enum Group: String {
        case agent, project, model

        var title: String {
            switch self {
            case .agent: "Agent"
            case .project: FizzL10n.text("项目", "Project")
            case .model: FizzL10n.text("模型", "Model")
            }
        }

        var symbol: String {
            switch self {
            case .agent: "terminal"
            case .project: "folder"
            case .model: "cpu"
            }
        }
    }

    let group: Group
    let entries: [WeeklyRecapAnalysis.Rank]
    @State private var metric: WeeklyRecapRankMetric = .sessions

    var body: some View {
        let rows = metric.ranked(entries).prefix(group == .agent ? 9 : 6)
        let peak = rows.first.flatMap { metric.value($0.totals) } ?? 1
        Panel(title: group.title, symbol: group.symbol, fillHeight: true) {
            if rows.isEmpty {
                Text(FizzL10n.text("没有\(metric.title)记录", "No \(metric.title.lowercased()) recorded"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 8) {
                    ForEach(rows) { item in
                        if let value = metric.value(item.totals) {
                            row(item, value: value, peak: peak)
                        }
                    }
                }
            }
        } accessory: {
            RecapChartStepper(title: metric.title, scope: "rank.\(group.rawValue)",
                              previous: adjacent(-1).title, next: adjacent(1).title) { direction in
                metric = adjacent(direction)
            }
        }
    }

    private func adjacent(_ offset: Int) -> WeeklyRecapRankMetric {
        let choices = WeeklyRecapRankMetric.allCases
        let index = choices.firstIndex(of: metric) ?? 0
        return choices[(index + offset + choices.count) % choices.count]
    }

    private func row(_ item: WeeklyRecapAnalysis.Rank, value: Double, peak: Double) -> some View {
        let name = group == .agent ? HomeDashboardModel.toolTitle(item.id) : item.name
        let amount = metric.label(value)
        let unpriced = item.totals.cost.unpriced
        let errors = item.totals.errorRate.map { $0.formatted(.percent.precision(.fractionLength(0...1)).locale(FizzL10n.locale)) }
        let errorLabel = errors.map { FizzL10n.text("\($0) 报错率", "\($0) error rate") }
        let detail = group == .agent ? ([FizzL10n.text("\(unpriced) 未计价", "\(unpriced) unpriced")] + [errorLabel].compactMap { $0 }).joined(separator: " · ") : ""
        return HStack(spacing: 8) {
            HStack(spacing: 5) {
                if group == .agent {
                    ConversationSessionIcon(tool: item.id)
                } else if group == .project {
                    FizzIcon(.sm, symbol: "folder", ink: FizzTheme.secondaryInk).accessibilityHidden(true)
                }
                Text(verbatim: name).lineLimit(1).truncationMode(group == .project ? .middle : .tail)
            }
            .frame(minWidth: 70, maxWidth: 128, alignment: .leading)
            GeometryReader { geometry in
                Capsule().fill(FizzTheme.selectedFill).overlay(alignment: .leading) {
                    Capsule().fill(ProjectAccentColor.slate)
                        .frame(width: geometry.size.width * CGFloat(value / max(1, peak)))
                }
            }
            .frame(height: 5).accessibilityHidden(true)
            Text(verbatim: amount)
                .font(FizzTypography.monoSmall)
                .foregroundStyle(.secondary)
                .frame(minWidth: metric == .tokens ? 44 : 32, alignment: .trailing)
                .fixedSize(horizontal: true, vertical: false)
        }
        .font(FizzTypography.caption)
        .frame(minHeight: 18)
        .help([name, "\(metric.title) · \(amount)", detail].filter { !$0.isEmpty }.joined(separator: " · "))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue("\(metric.title) · \(amount)")
        .accessibilityHint(detail)
    }
}

struct WeeklyRecapAgentCostCards: View {
    let recap: WeeklyRecap
    let byTool: [CostSegment]
    let byProject: [CostSegment]
    let width: CGFloat

    var body: some View {
        let wide = width >= 760
        let cardWidth = wide ? (width - FizzSpacing.grid) / 2 : width
        let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
                          : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.grid))
        layout {
            WeeklyRecapAgentTimeline(recap: recap).frame(width: cardWidth)
            AICostBreakdownCard(byTool: byTool, byProject: byProject).frame(width: cardWidth)
        }
    }
}

struct WeeklyRecapAgentTimeline: View {
    let recap: WeeklyRecap

    private struct Series: Identifiable {
        let id: String?
        let title: String
        let ink: Color
    }

    var body: some View {
        let analysis = recap.analysis
        let calendar = WeeklyRecapAnalysis.weekCalendar(recap.calendar)
        let weeks = analysis.agentPromptsByWeek
        let tools = WeeklyRecapRankMetric.prompts.ranked(analysis.tools)
        let palette = ProjectAccentColor.palette
        let leaders = Array(tools.prefix(palette.count))
        let leaderIDs = Set(leaders.map(\.id))
        let series = zip(leaders, palette).map { tool, ink in
            Series(id: tool.id, title: HomeDashboardModel.toolTitle(tool.id), ink: ink)
        } + (tools.count > leaders.count ? [Series(id: nil, title: FizzL10n.text("其他", "Other"), ink: FizzTheme.tertiaryInk)] : [])
        let title = FizzL10n.text("Agent 随时间变化", "Agents over time")
        Panel(title: title, symbol: "chart.bar.xaxis") {
            if let first = calendar.dateInterval(of: .weekOfYear, for: recap.windowStart),
               let latest = calendar.dateInterval(of: .weekOfYear, for: recap.generatedAt), !series.isEmpty {
                let weekCount = max(1, calendar.dateComponents([.weekOfYear], from: first.start, to: latest.end).weekOfYear ?? 1)
                let ticks = stride(from: 0, to: weekCount, by: max(1, (weekCount + 4) / 5)).compactMap {
                    calendar.date(byAdding: .day, value: $0 * 7 + 3, to: first.start)
                }
                let subtitle = FizzL10n.text("各 Agent 每周提问数", "Prompts per Agent by week")
                let note = FizzL10n.text("仅统计有提问记录的会话，归入对话最后活动所在周。", "Only recorded prompts are counted, in the week the session was last active.")
                VStack(alignment: .leading, spacing: FizzSpacing.row) {
                    Text(leaderCaption(weeks[latest.start], fallback: subtitle))
                        .font(FizzTypography.caption).foregroundStyle(.secondary).help(note)
                    Chart {
                        ForEach(weeks.keys.sorted(), id: \.self) { date in
                            let counts = weeks[date, default: [:]]
                            let otherCount = counts.reduce(0) { $0 + (leaderIDs.contains($1.key) ? 0 : $1.value) }
                            ForEach(series) { item in
                                let count = item.id.map { counts[$0, default: 0] } ?? otherCount
                                if count > 0 {
                                    BarMark(x: .value(FizzL10n.text("周", "Week"), date, unit: .weekOfYear, calendar: calendar),
                                            y: .value(FizzL10n.text("提问", "Prompts"), count), width: .ratio(0.72))
                                        .foregroundStyle(item.ink)
                                        .accessibilityLabel("\(item.title) · \(Format.monthDay(date))")
                                        .accessibilityValue(WeeklyRecapRankMetric.prompts.label(Double(count)))
                                }
                            }
                        }
                    }
                    .chartXScale(domain: first.start...latest.end)
                    .chartXAxis {
                        AxisMarks(values: ticks) { tick in
                            if let date = tick.as(Date.self), let week = calendar.dateInterval(of: .weekOfYear, for: date) {
                                AxisValueLabel { Text(verbatim: Format.monthDay(week.start)) }
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) {
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                            AxisValueLabel()
                        }
                    }
                    .frame(height: 140)
                    .accessibilityLabel(subtitle)
                    .accessibilityHint(note)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), alignment: .leading)], alignment: .leading, spacing: 6) {
                        ForEach(series) { item in
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 2).fill(item.ink).frame(width: 8, height: 8)
                                Text(verbatim: item.title).lineLimit(1)
                            }
                            .font(FizzTypography.caption).foregroundStyle(.secondary)
                            .help(item.title)
                        }
                    }
                }
            } else {
                Text(FizzL10n.text("本周期没有提问记录", "No prompts recorded in this period"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func leaderCaption(_ counts: [String: Int]?, fallback: String) -> String {
        guard let counts, let peak = counts.values.max(),
              case let leaders = counts.filter({ $0.value == peak }).keys, leaders.count == 1,
              let id = leaders.first else { return fallback }
        let name = HomeDashboardModel.toolTitle(id)
        return FizzL10n.text("\(fallback) · 本周 \(name) 领先", "\(fallback) · \(name) leads this week")
    }
}

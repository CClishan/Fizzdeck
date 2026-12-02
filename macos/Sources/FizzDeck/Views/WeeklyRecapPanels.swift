import SwiftUI

struct WeeklyRecapRhythmPanel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let analysis: WeeklyRecapAnalysis

    var body: some View {
        Panel(title: FizzL10n.text("活跃节奏", "Activity"), symbol: "calendar", fillHeight: true) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: FizzSpacing.section) {
                    calendarSummary.fixedSize(horizontal: true, vertical: false)
                    wideFacts.frame(maxWidth: .infinity, alignment: .topLeading)
                }
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    calendarSummary
                    FizzSectionDivider()
                    narrowFacts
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

    private struct RhythmFact: Identifiable {
        let title: String
        let value: String
        var id: String { title }
    }

    private var rhythmFacts: [RhythmFact] {
        [
            RhythmFact(
                title: FizzL10n.text("最忙的一天", "Busiest day"),
                value: analysis.busiestDay.map {
                    let date = Format.monthDay($0.date)
                    return FizzL10n.text("\(date) · \($0.sessions) 次", "\(date) · \(SessionSummaryText.englishCount($0.sessions, "session"))")
                } ?? "—"
            ),
            RhythmFact(
                title: FizzL10n.text("最长一次对话", "Longest session"),
                value: WeeklyRecapMetric.agentTime.label(analysis.longestSession?.record.agentTimeSeconds.map(Double.init))
            ),
            RhythmFact(
                title: FizzL10n.text("平均单次时长", "Average session time"),
                value: WeeklyRecapMetric.agentTime.label(analysis.totals.averageSeconds)
            ),
            RhythmFact(
                title: FizzL10n.text("平均单次花费", "Average session cost"),
                value: WeeklyRecapMetric.cost.label(analysis.totals.averageCost)
            ),
        ]
    }

    private var wideFacts: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: FizzSpacing.row, alignment: .leading),
                GridItem(.flexible(), spacing: FizzSpacing.row, alignment: .leading),
            ],
            spacing: FizzSpacing.row
        ) {
            ForEach(rhythmFacts) { fact in
                factCard(fact.title, fact.value)
            }
        }
    }

    private var narrowFacts: some View {
        VStack(spacing: 7) {
            ForEach(rhythmFacts) { fact in
                factRow(fact.title, fact.value)
            }
        }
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
        let cellSize: CGFloat = 16
        let cellSpacing: CGFloat = 5
        return VStack(alignment: .leading, spacing: cellSpacing) {
            HStack(spacing: cellSpacing) {
                ForEach(0..<7) { day in
                    Text(weekdays[(first + day) % 7])
                        .font(FizzTypography.micro(.medium)).foregroundStyle(.secondary)
                        .frame(width: cellSize, height: cellSize)
                }
            }
            .accessibilityHidden(true)
            ForEach(0..<weeks, id: \.self) { week in
                HStack(spacing: cellSpacing) {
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
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(WeeklyRecapTransition.numericAnimation(reduceMotion: reduceMotion), value: value)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(FizzL10n.text("\(value) 天", "\(SessionSummaryText.englishCount(value, "day"))"))
    }

    private func factCard(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text(value)
                .font(FizzTypography.body(.medium))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(FizzSpacing.row)
        .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func factRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: FizzSpacing.row)
            Text(value).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
        }
        .font(FizzTypography.caption)
        .accessibilityElement(children: .combine)
    }
}

struct WeeklyRecapDistributionPanel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let analysis: WeeklyRecapAnalysis
    @Binding var byWeekday: Bool

    private var weekdayLabels: (full: [String], short: [String]) {
        var calendar = Calendar.current
        calendar.locale = FizzL10n.locale
        let weekdays = calendar.standaloneWeekdaySymbols
        let abbreviated = calendar.shortStandaloneWeekdaySymbols
        let mondayFirst = [1, 2, 3, 4, 5, 6, 0]
        return (mondayFirst.map { weekdays[$0] }, mondayFirst.map { abbreviated[$0] })
    }

    var body: some View {
        let counts = byWeekday ? analysis.weekdaySessions : analysis.hourlySessions
        let weekdays = weekdayLabels
        let peak = max(1, counts.max() ?? 0)
        let busiest = counts.firstIndex(of: peak)
        let title = byWeekday ? FizzL10n.text("按星期", "By weekday") : FizzL10n.text("按小时", "By hour")
        let next = byWeekday ? FizzL10n.text("按小时", "By hour") : FizzL10n.text("按星期", "By weekday")
        Panel(title: title, symbol: byWeekday ? "calendar" : "clock", fillHeight: true) {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                if let busiest {
                    let label = byWeekday ? weekdays.full[busiest] : hourLabel(busiest)
                    Text(FizzL10n.text("\(label) 最活跃", "Most active: \(label)"))
                        .font(FizzTypography.body(.medium)).lineLimit(1)
                }
                HStack(alignment: .bottom, spacing: byWeekday ? 7 : 3) {
                    ForEach(counts.indices, id: \.self) { index in
                        let count = counts[index]
                        let name = byWeekday ? weekdays.full[index] : hourLabel(index)
                        let label = FizzL10n.text("\(name) · \(count) 次对话", "\(name) · \(SessionSummaryText.englishCount(count, "session"))")
                        RoundedRectangle(cornerRadius: 2)
                            .fill(count == 0 ? FizzTheme.hairline : ProjectAccentColor.slate.opacity(count == peak ? 1 : 0.50))
                            .frame(height: max(2, CGFloat(count) * 112 / CGFloat(peak)))
                            .frame(maxWidth: .infinity).frame(height: 112, alignment: .bottom)
                            .animation(WeeklyRecapTransition.barAnimation(reduceMotion: reduceMotion), value: count)
                            .animation(WeeklyRecapTransition.barAnimation(reduceMotion: reduceMotion), value: byWeekday)
                            .contentShape(Rectangle()).help(label)
                            .accessibilityElement(children: .ignore).accessibilityLabel(label)
                            .accessibilityAddTraits(.isStaticText)
                    }
                }
                .animation(WeeklyRecapTransition.barAnimation(reduceMotion: reduceMotion), value: counts)
                .animation(WeeklyRecapTransition.barAnimation(reduceMotion: reduceMotion), value: byWeekday)
                HStack(spacing: byWeekday ? 7 : 3) {
                    if byWeekday {
                        ForEach(weekdays.short.indices, id: \.self) { index in
                            Text(weekdays.short[index]).frame(maxWidth: .infinity)
                        }
                    } else {
                        ForEach([0, 6, 12, 18], id: \.self) { hour in
                            Text(hourLabel(hour)).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .font(FizzTypography.monoSmall).foregroundStyle(.secondary).accessibilityHidden(true)
                Text(FizzL10n.text("按对话最后活动时间 · 本地时间", "By session’s last activity · Local time"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
        } accessory: {
            RecapChartStepper(title: nil, scope: "distribution", previous: next, next: next) { _ in
                byWeekday.toggle()
            }
        }
    }

    private func hourLabel(_ hour: Int) -> String { String(format: "%02d:00", hour) }
}

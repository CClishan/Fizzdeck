import Charts
import SwiftUI

struct WeeklyRecapTrendPanel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let analysis: WeeklyRecapAnalysis
    let compact: Bool
    @Binding var metric: WeeklyRecapMetric
    @Binding var hiddenProjects: Set<String>
    @Binding var highlightedProject: String?
    private let barRatio: CGFloat = 0.78

    var body: some View {
        let items = analysis.contributions(metric, excluding: hiddenProjects)
        let values = items.compactMap(\.value)
        let total = values.reduce(0, +)
        Panel(title: FizzL10n.text("项目趋势", "Project trends"), symbol: "chart.bar.xaxis") {
            if compact {
                FlowLayout(spacing: FizzSpacing.row) { controls }
            }
            GeometryReader { geometry in
                HStack(spacing: FizzSpacing.panel) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(FizzL10n.text("\(items.count) 个项目 · \(metric.title)", "\(SessionSummaryText.englishCount(items.count, "project")) · \(metric.title)"))
                            .font(FizzTypography.caption).foregroundStyle(.secondary)
                        Text(metric.label(values.isEmpty ? nil : total))
                            .fizzHeroFigure().lineLimit(1)
                            .contentTransition(reduceMotion ? .identity : .numericText())
                            .animation(WeeklyRecapTransition.numericAnimation(reduceMotion: reduceMotion), value: total)
                        if total > 0 {
                            CompositionStrip(items: items, weight: { $0.value ?? 0 }, tint: { color($0.id) },
                                             onSelect: { select($0.id) })
                        }
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 1) {
                                ForEach(items) { item in legendRow(item, total: total) }
                            }
                        }
                        .focusSection()
                    }
                    .frame(width: min(300, max(compact ? 144 : 0, geometry.size.width * 0.34)), alignment: .topLeading)
                    FizzSectionDivider(axis: .vertical)
                    chart.frame(maxWidth: .infinity)
                }
            }
            .frame(height: 192)
        } accessory: {
            if !compact { controls }
        }
    }

    @ViewBuilder private var controls: some View {
        FizzSegmentedCapsule(items: WeeklyRecapMetric.chartMetrics, selection: $metric, height: .compact, keyboardNavigation: true) { item, _ in
            Text(item.title).font(FizzTypography.caption)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("趋势指标", "Trend metric"))
        .accessibilityValue(metric.title)
        FizzMenuButton(title: FizzL10n.text("显示项目", "Show projects"), symbol: "eye", height: .compact) {
            Button(FizzL10n.text("显示全部", "Show all")) { hiddenProjects.removeAll() }
                .disabled(hiddenProjects.isEmpty)
            Divider()
            ForEach(analysis.projects) { project in
                Toggle(project.name, isOn: Binding(
                    get: { !hiddenProjects.contains(project.id) },
                    set: { visible in
                        if visible { hiddenProjects.remove(project.id) }
                        else {
                            hiddenProjects.insert(project.id)
                            if highlightedProject == project.id { highlightedProject = nil }
                        }
                    }
                ))
            }
        }
        .help(FizzL10n.text("选择趋势图中显示的项目", "Choose projects to display in the chart"))
    }

    private func color(_ id: String) -> Color {
        ProjectAccentColor.color(for: id).opacity(highlightedProject == nil || highlightedProject == id ? 1 : 0.38)
    }

    private func select(_ id: String) { highlightedProject = highlightedProject == id ? nil : id }

    private func legendRow(_ item: WeeklyRecapAnalysis.Contribution, total: Double) -> some View {
        let share = item.value.flatMap { total > 0 ? ($0 / total).formatted(.percent.precision(.fractionLength(0)).locale(FizzL10n.locale)) : nil }
        let value = metric.label(item.value)
        return Button { select(item.id) } label: {
            HStack(spacing: 5) {
                ProjectAccentDot(path: item.id)
                Text(verbatim: item.name).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 2)
                Text(value).foregroundStyle(.secondary).fixedSize()
                if let share {
                    Text(share).frame(minWidth: 31, alignment: .trailing).fixedSize()
                }
            }
            .font(FizzTypography.caption(highlightedProject == item.id ? .semibold : .regular))
            .padding(.horizontal, 4).frame(height: 22)
            .background(highlightedProject == item.id ? FizzTheme.selectedFill : Color.clear, in: RoundedRectangle(cornerRadius: FizzRadius.micro))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).fizzKeyboardAction { select(item.id) }
        .help(FizzL10n.text("在图表中突出显示 \(item.name)", "Highlight \(item.name) in the chart"))
        .accessibilityLabel(item.name).accessibilityValue([value, share].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(highlightedProject == item.id ? .isSelected : [])
    }

    @ViewBuilder private var chart: some View {
        let stacks = analysis.stacks(metric, excluding: hiddenProjects)
        if stacks.contains(where: { !$0.isEmpty }) {
            let starts = analysis.bucketStarts
            let categories = starts.map { $0.formatted(.dateTime.year().month().day().locale(FizzL10n.locale)) }
            let ticks = stride(from: 0, to: starts.count, by: max(1, (starts.count + 4) / 5)).map { categories[$0] }
            VStack(alignment: .trailing, spacing: 2) {
                if analysis.daysPerBucket > 1 {
                    Text(FizzL10n.text("\(analysis.daysPerBucket) 天 / 柱", "\(analysis.daysPerBucket) days per bar"))
                        .font(FizzTypography.caption).foregroundStyle(.secondary)
                }
                Chart {
                    ForEach(stacks.indices, id: \.self) { index in
                        ForEach(stacks[index]) { mark in
                            BarMark(x: .value(FizzL10n.text("日期", "Date"), categories[index]),
                                    yStart: .value(metric.title, mark.lower), yEnd: .value(metric.title, mark.upper), width: .ratio(barRatio))
                                .foregroundStyle(color(mark.id))
                                .accessibilityLabel("\(mark.name) · \(categories[index])")
                                .accessibilityValue(metric.label(mark.upper - mark.lower))
                        }
                    }
                }
                .chartXScale(domain: categories)
                .chartXAxis {
                    AxisMarks(values: ticks) { tick in
                        if let key = tick.as(String.self), let i = categories.firstIndex(of: key) {
                            AxisValueLabel { Text(verbatim: Format.monthDay(starts[i], locale: FizzL10n.locale)) }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { tick in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                        if let value = tick.as(Double.self) { AxisValueLabel { Text(metric.axisLabel(value)) } }
                    }
                }
                .chartOverlay { proxy in
                    GeometryReader { geometry in
                        Rectangle().fill(.clear).contentShape(Rectangle()).onTapGesture { point in
                            guard let anchor = proxy.plotFrame else { return }
                            let area = geometry[anchor]
                            guard area.contains(point), let date: String = proxy.value(atX: point.x - area.minX),
                                  let index = categories.firstIndex(of: date), let y: Double = proxy.value(atY: point.y - area.minY),
                                  let barWidth = proxy.positionRange(forX: date),
                                  abs(point.x - area.minX - (barWidth.lowerBound + barWidth.upperBound) / 2) <= (barWidth.upperBound - barWidth.lowerBound) * barRatio / 2,
                                  let mark = stacks[index].first(where: { y >= $0.lower && y <= $0.upper }) else { return }
                            select(mark.id)
                        }
                    }
                    .accessibilityHidden(true)
                }
                .accessibilityLabel(FizzL10n.text("按项目堆叠的\(metric.title)趋势", "\(metric.title) by project"))
                .animation(WeeklyRecapTransition.barAnimation(reduceMotion: reduceMotion), value: metric)
                .animation(WeeklyRecapTransition.barAnimation(reduceMotion: reduceMotion), value: analysis.bucketStarts)
                .animation(WeeklyRecapTransition.barAnimation(reduceMotion: reduceMotion), value: hiddenProjects)
            }
        } else {
            Text(hiddenProjects.count == analysis.projects.count ? FizzL10n.text("没有选中的项目", "No projects selected") : FizzL10n.text("所选项目没有\(metric.title)记录", "No \(metric.title.lowercased()) recorded for these projects"))
                .font(FizzTypography.body).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private extension WeeklyRecapMetric {
    func axisLabel(_ value: Double) -> String {
        switch self {
        case .agentTime:
            if value < 60 { return "\(value.formatted(.number.precision(.fractionLength(0))))s" }
            if value < 3_600 { return "\((value / 60).formatted(.number.precision(.fractionLength(0...1))))m" }
            return "\((value / 3_600).formatted(.number.precision(.fractionLength(0...1))))h"
        case .cost:
            return "$\(value.formatted(.number.precision(.fractionLength(0...3))))"
        case .sessions, .tokens:
            return Format.compactCount(value, locale: FizzL10n.locale)
        }
    }
}

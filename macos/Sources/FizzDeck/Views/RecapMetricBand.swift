import SwiftUI

struct RecapMetricBand: View {
    let analysis: WeeklyRecapAnalysis
    let range: WeeklyRecapRange
    let wide: Bool

    var body: some View {
        VStack(spacing: 0) {
            if wide {
                row(WeeklyRecapMetric.allCases)
            } else {
                row([.sessions, .agentTime])
                row([.cost, .tokens])
            }
        }
        .fizzCard(radius: FizzRadius.card)
        .id(range)
        .transaction { $0.animation = nil }
    }

    private func row(_ metrics: [WeeklyRecapMetric]) -> some View {
        HStack(alignment: .top, spacing: FizzSpacing.row) {
            ForEach(metrics, id: \.self) { metric in
                RecapMetricCell(reading: RecapMetricReading(metric, analysis: analysis, range: range))
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Both the marks and their readouts use the same bucket index, including missing measurements.
struct RecapMetricReading {
    let metric: WeeklyRecapMetric
    let range: WeeklyRecapRange
    let totals: WeeklyRecapTotals
    let samples: [Double?]
    let peakIndex: Int?
    let change: Double?
    private let starts: [Date]
    private let lastDay: Date?
    private let daysPerBucket: Int
    private let low: Double
    private let high: Double

    init(_ metric: WeeklyRecapMetric, analysis: WeeklyRecapAnalysis, range: WeeklyRecapRange) {
        self.metric = metric
        self.range = range
        totals = analysis.totals
        starts = analysis.bucketStarts
        lastDay = analysis.heatmap.last?.date
        daysPerBucket = analysis.daysPerBucket
        samples = analysis.samples(metric)
        let known = samples.compactMap { $0 }
        high = known.max() ?? 0
        low = metric == .sessions || metric == .tokens ? 0 : known.min() ?? 0
        peakIndex = starts.count == samples.count && high > 0 && known.allSatisfy { $0.isFinite && $0 >= 0 }
            ? samples.lastIndex(of: high) : nil

        func covered(_ period: WeeklyRecapTotals) -> Bool {
            switch metric {
            case .sessions: true
            case .agentTime: period.timedSessions == period.sessions
            case .cost: period.cost.unpriced == 0
            case .tokens: period.tokenSessions == period.sessions
            }
        }
        if range != .all, analysis.previousStart != nil, let previous = analysis.previous,
           covered(totals), covered(previous) {
            change = analysis.trend(metric).change
        } else {
            change = nil
        }
    }

    var drawsBars: Bool { metric == .sessions || metric == .tokens }

    func level(at index: Int) -> CGFloat? {
        guard peakIndex != nil, samples.indices.contains(index), let value = samples[index] else { return nil }
        return high == low ? 0.5 : CGFloat((value - low) / (high - low))
    }

    func index(atX x: CGFloat, width: CGFloat) -> Int? {
        guard peakIndex != nil, width > 0, x.isFinite else { return nil }
        return min(samples.count - 1, Int(min(1, max(0, x / width)) * CGFloat(samples.count)))
    }

    func bucketTitle(at index: Int) -> String {
        let first = starts[index]
        let style = Date.FormatStyle().month(.abbreviated).day().locale(FizzL10n.locale)
        let label = first.formatted(range == .all ? style.year() : style)
        guard daysPerBucket > 1 else { return label }
        let last = index + 1 < starts.count ? Calendar.current.date(byAdding: .day, value: -1, to: starts[index + 1]) : lastDay
        guard let last, last > first else { return label }
        let interval = Date.IntervalFormatStyle().month(.abbreviated).day().locale(FizzL10n.locale)
        return (first..<last).formatted(range == .all ? interval.year() : interval)
    }

    var detail: String {
        if metric == .sessions {
            guard let peakIndex else { return FizzL10n.text("本周期无对话", "No sessions this period") }
            let date = bucketTitle(at: peakIndex)
            return FizzL10n.text("\(date) 对话最多", "Busiest: \(date)")
        }
        if metric == .cost, totals.sessions == 0 { return FizzL10n.text("无费用记录", "No cost recorded") }
        return totals.detail(metric)
    }

    func exactValue(_ value: Double?) -> String {
        guard let value else { return FizzL10n.text("无记录", "Not recorded") }
        let locale = FizzL10n.locale
        let number = value.formatted(.number.precision(.fractionLength(0)).locale(locale))
        switch metric {
        case .sessions: return FizzL10n.text("\(number) 次", value == 1 ? "1 session" : "\(number) sessions")
        case .agentTime: return FizzL10n.text("\(number) 秒", "\(number) sec")
        case .tokens: return "\(number) Tokens"
        case .cost: return "≈$" + value.formatted(.number.precision(.significantDigits(1...15)).locale(locale))
        }
    }

    func readout(at index: Int) -> String { "\(bucketTitle(at: index)) · \(exactValue(samples[index]))" }

    var changeLabel: String? {
        guard let change else { return nil }
        let points = (change * 100).rounded()
        let sign = points > 0 ? "+" : points < 0 ? "−" : ""
        return sign + (abs(points) / 100).formatted(.percent.precision(.fractionLength(0)).locale(FizzL10n.locale))
    }
}

private struct RecapMetricCell: View {
    let reading: RecapMetricReading
    @State private var hover: Int?
    @State private var cursor: Int?
    @FocusState private var focused: Bool
    @AccessibilityFocusState private var accessibilityFocused: Bool

    private var inspected: Int? {
        let index = hover ?? ((focused || accessibilityFocused) ? cursor ?? reading.peakIndex : nil)
        return index.flatMap { reading.samples.indices.contains($0) ? $0 : nil }
    }

    var body: some View {
        if reading.peakIndex != nil {
            content
                .focusable(true, interactions: .edit)
                .focused($focused)
                .onKeyPress(keys: [.leftArrow, .rightArrow], phases: [.down, .repeat]) { key in
                    guard key.modifiers.intersection([.command, .option, .control, .shift]).isEmpty else { return .ignored }
                    move(key.key == .leftArrow ? -1 : 1)
                    return .handled
                }
                .accessibilityFocused($accessibilityFocused)
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: move(1)
                    case .decrement: move(-1)
                    @unknown default: break
                    }
                }
                .accessibilityHint(FizzL10n.text("左右方向键逐段查看数值。", "Use the left and right arrow keys to inspect each interval."))
                .onChange(of: focused || accessibilityFocused) { if !focused && !accessibilityFocused { cursor = nil } }
        } else {
            content
        }
    }

    private var content: some View {
        let note = inspected.map(reading.readout(at:)) ?? reading.detail
        let delta = reading.changeLabel
        let comparison = delta.map { FizzL10n.text("较上期 \($0)", "\($0) vs. previous period") }
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: FizzSpacing.row) {
                FizzEyebrow(title: "\(reading.metric.title) · \(reading.range.shortTitle)")
                Spacer(minLength: 0)
                if let delta, let comparison {
                    Text(verbatim: delta).font(FizzTypography.micro).foregroundStyle(.secondary).help(comparison)
                }
            }
            if reading.peakIndex != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: FizzSpacing.row) {
                        figure.fixedSize()
                        Spacer(minLength: 0)
                        plot.frame(minWidth: 64, idealWidth: 80, maxWidth: 112)
                    }
                    VStack(alignment: .leading, spacing: 3) { figure; plot }
                }
            } else {
                figure.frame(minHeight: 40)
            }
            Text(verbatim: note)
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 26, alignment: .topLeading)
        }
        .padding(.horizontal, FizzSpacing.card)
        .padding(.vertical, FizzSpacing.row)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reading.metric.title) · \(reading.range.periodTitle)")
        .accessibilityValue([reading.exactValue(reading.totals.value(reading.metric)), reading.detail, comparison,
                             inspected.map(reading.readout(at:))].compactMap { $0 }.joined(separator: ". "))
    }

    private var figure: some View {
        let label = reading.metric.label(reading.totals.value(reading.metric))
        let split = label.firstIndex(of: " ").map { (String(label[..<$0]), String(label[label.index(after: $0)...])) }
        let number = split?.0 ?? label
        let unit = reading.metric == .sessions && split == nil
            ? FizzL10n.text("次", "") : split?.1 ?? ""
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: number)
                .font(FizzTypography.codeFont(30, weight: .semibold))
                .tracking(FizzTypography.heroTracking)
            if !unit.isEmpty {
                Text(verbatim: unit)
                    .font(FizzTypography.body(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
    }

    private var plot: some View {
        GeometryReader { geometry in
            let selected = inspected
            Canvas { context, size in draw(in: context, size: size, selected: selected) }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point):
                        let index = reading.index(atX: point.x, width: geometry.size.width)
                        if hover != index { hover = index }
                    case .ended: hover = nil
                    }
                }
        }
        .frame(height: 40)
    }

    private func move(_ step: Int) {
        guard let start = inspected ?? reading.peakIndex else { return }
        hover = nil
        cursor = min(reading.samples.count - 1, max(0, start + step))
    }

    private func draw(in context: GraphicsContext, size: CGSize, selected: Int?) {
        guard let index = selected ?? reading.peakIndex, size.width > 0, size.height > 16 else { return }
        let step = size.width / CGFloat(reading.samples.count)
        let rect = CGRect(x: step / 2, y: 13, width: size.width - step, height: size.height - 16)
        let x = (CGFloat(index) + 0.5) * step

        if reading.drawsBars {
            let baseline = Path { $0.move(to: CGPoint(x: 0, y: rect.maxY)); $0.addLine(to: CGPoint(x: size.width, y: rect.maxY)) }
            context.stroke(baseline, with: .color(FizzTheme.hairline), lineWidth: 1)
            let width = min(9, step * 0.65)
            for i in reading.samples.indices {
                guard let level = reading.level(at: i), level > 0 else { continue }
                let height = level * rect.height
                let bar = CGRect(x: (CGFloat(i) + 0.5) * step - width / 2, y: rect.maxY - height, width: width, height: height)
                context.fill(Path(bar), with: .color(i == index ? .primary : .secondary))
            }
        } else {
            context.stroke(FizzSparkline(samples: reading.samples).path(in: rect), with: .color(.secondary),
                           style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
        }
        if selected != nil {
            let rule = Path { $0.move(to: CGPoint(x: x, y: rect.minY)); $0.addLine(to: CGPoint(x: x, y: rect.maxY)) }
            context.stroke(rule, with: .color(.secondary), style: StrokeStyle(lineWidth: 0.6, dash: [2, 2]))
        }
        guard let level = reading.level(at: index), let value = reading.samples[index] else { return }
        if !reading.drawsBars {
            let y = rect.maxY - level * rect.height
            context.fill(Path(ellipseIn: CGRect(x: x - 2, y: y - 2, width: 4, height: 4)), with: .color(.primary))
        }
        var label = context.resolve(Text(verbatim: reading.metric.label(value)).font(FizzTypography.codeFont(10, weight: .medium)))
        label.shading = .color(.secondary)
        let half = label.measure(in: size).width / 2
        context.draw(label, at: CGPoint(x: max(half, min(size.width - half, x)), y: 0), anchor: .top)
    }
}

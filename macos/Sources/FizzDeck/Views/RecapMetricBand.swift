import SwiftUI

struct RecapMetricBand: View {
    let analysis: WeeklyRecapAnalysis
    let range: WeeklyRecapRange
    let wide: Bool
    var magpieBusy = false
    var magpieFeedback: String? = nil
    var refreshMagpie: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: FizzSpacing.grid) {
            if wide {
                row(WeeklyRecapMetric.allCases)
            } else {
                row([.sessions, .agentTime])
                row([.cost, .tokens])
            }
        }
    }

    private func row(_ metrics: [WeeklyRecapMetric]) -> some View {
        HStack(alignment: .top, spacing: FizzSpacing.grid) {
            ForEach(metrics, id: \.self) { metric in
                RecapMetricCell(reading: RecapMetricReading(metric, analysis: analysis, range: range),
                                magpieBusy: magpieBusy, magpieFeedback: magpieFeedback, refreshMagpie: refreshMagpie)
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
    let runs: [Range<Int>]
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
        let samples = analysis.samples(metric)
        self.samples = samples
        runs = samples.indices.reduce(into: []) { ranges, index in
            guard samples[index] != nil else { return }
            if let last = ranges.last, last.upperBound == index {
                ranges[ranges.count - 1] = last.lowerBound..<(index + 1)
            } else {
                ranges.append(index..<(index + 1))
            }
        }
        let known = samples.compactMap { $0 }
        high = known.max() ?? 0
        low = metric == .sessions || metric == .tokens ? 0 : known.min() ?? 0
        peakIndex = starts.count == samples.count && high > 0 && known.allSatisfy { $0.isFinite && $0 >= 0 }
            ? samples.lastIndex(of: high) : nil

        func covered(_ period: WeeklyRecapTotals) -> Bool {
            switch metric {
            case .sessions: true
            case .agentTime: period.timedSessions == period.sessions
            case .cost: period.cost.unpriced == 0 && period.cost.subscription == 0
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
            if totals.archivedSessions > 0 { return totals.detail(metric) }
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let reading: RecapMetricReading
    let magpieBusy: Bool
    let magpieFeedback: String?
    let refreshMagpie: (() -> Void)?
    @State private var hover: Int?
    @State private var cursor: Int?
    @State private var showingCostCoverage = false
    @FocusState private var focused: Bool
    @AccessibilityFocusState private var accessibilityFocused: Bool

    private var ink: Color { reading.metric.ink }
    private var hasCostDetails: Bool {
        let cost = reading.totals.cost
        return reading.metric == .cost && (cost.unpriced > 0 || cost.magpiePriced > 0 || cost.subscription > 0 || refreshMagpie != nil)
    }
    private var costCoverageTitle: String { FizzL10n.text("查看费用来源", "Show cost sources") }

    private var inspected: Int? {
        let index = hover ?? ((focused || accessibilityFocused) ? cursor ?? reading.peakIndex : nil)
        return index.flatMap { reading.samples.indices.contains($0) ? $0 : nil }
    }

    var body: some View {
        if reading.peakIndex != nil {
            content
                .focusable(true, interactions: .edit)
                .focused($focused)
                .focusEffectDisabled()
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
                .onChange(of: reading.range) { _, _ in
                    hover = nil
                    cursor = nil
                }
        } else {
            content
        }
    }

    private var content: some View {
        let note = inspected.map(reading.readout(at:)) ?? reading.detail
        let delta = reading.changeLabel
        let comparison = delta.map { FizzL10n.text("较上期 \($0)", "\($0) vs. previous period") }
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    FizzStatusDot(tint: ink)
                    FizzEyebrow(title: "\(reading.metric.title) · \(reading.range.shortTitle)")
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    figure
                    if let delta, let comparison {
                        Text(verbatim: delta).font(FizzTypography.micro).foregroundStyle(ink).help(comparison)
                            .fixedSize()
                    }
                }
                Group {
                    if hasCostDetails {
                        Button { showingCostCoverage.toggle() } label: {
                            Text(verbatim: note).underline(inspected == nil)
                        }
                        .buttonStyle(.plain)
                        .help(costCoverageTitle)
                    } else {
                        Text(verbatim: note)
                    }
                }
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)
            }
            .padding([.horizontal, .top], FizzSpacing.card)
            plot
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: FizzRadius.card))
        .fizzCard(radius: FizzRadius.card)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reading.metric.title) · \(reading.range.periodTitle)")
        .accessibilityValue([reading.exactValue(reading.totals.value(reading.metric)), reading.detail, comparison,
                             inspected.map(reading.readout(at:))].compactMap { $0 }.joined(separator: ". "))
        .accessibilityActions {
            if hasCostDetails {
                Button(costCoverageTitle) { showingCostCoverage = true }
            }
        }
        .popover(isPresented: $showingCostCoverage, arrowEdge: .top) { costCoverage }
    }

    private var costCoverage: some View {
        let cost = reading.totals.cost
        return VStack(alignment: .leading, spacing: FizzSpacing.row) {
            Text(verbatim: reading.detail).font(FizzTypography.cardTitle)
                .accessibilityAddTraits(.isHeader)
            if cost.magpiePriced > 0 {
                let amount = Format.cost(cost.magpieSubtotal, estimated: true) ?? "—"
                coverageRow(FizzL10n.text("Magpie 估算", "Magpie estimate"), "\(cost.magpiePriced) · \(amount)")
            }
            if cost.subscription > 0 {
                coverageRow(FizzL10n.text("订阅用量", "Subscription usage"), "\(cost.subscription)")
            }
            ForEach(PricingCatalog.UnpricedReason.allCases, id: \.self) { reason in
                if let count = cost.unpricedReasons[reason] {
                    coverageRow(reason.title, count.formatted(.number.locale(FizzL10n.locale)))
                }
            }
            if let refreshMagpie {
                FizzSectionDivider()
                FizzActionButton(title: magpieBusy ? FizzL10n.text("正在对账…", "Checking…") : FizzL10n.text("更新 Magpie 估算", "Refresh Magpie estimates"),
                                 symbol: "arrow.clockwise", height: .compact, action: refreshMagpie)
                    .disabled(magpieBusy)
                    .help(FizzL10n.text("对照当前周期内会话和本机 Magpie 请求记录", "Reconcile sessions in this period with local Magpie requests"))
                if let magpieFeedback {
                    Text(verbatim: magpieFeedback).font(FizzTypography.caption).foregroundStyle(.secondary)
                }
            }
        }
        .foregroundStyle(.primary)
        .lineLimit(nil)
        .padding(FizzSpacing.panel)
        .frame(width: 270)
    }

    private func coverageRow(_ title: String, _ value: String) -> some View {
        HStack(spacing: FizzSpacing.grid) {
            Text(verbatim: title)
            Spacer(minLength: 12)
            Text(verbatim: value).font(FizzTypography.monoSmall)
        }
        .font(FizzTypography.body)
        .accessibilityElement(children: .combine)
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
                .minimumScaleFactor(0.7)
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(WeeklyRecapTransition.numericAnimation(reduceMotion: reduceMotion), value: number)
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
        .frame(height: 53)
    }

    private func move(_ step: Int) {
        guard let start = inspected ?? reading.peakIndex else { return }
        hover = nil
        cursor = min(reading.samples.count - 1, max(0, start + step))
    }

    private func draw(in context: GraphicsContext, size: CGSize, selected: Int?) {
        guard reading.peakIndex != nil, size.width > 0, size.height > 16 else { return }
        let step = size.width / CGFloat(reading.samples.count)
        func point(at index: Int) -> CGPoint? {
            reading.level(at: index).map {
                CGPoint(x: (CGFloat(index) + 0.5) * step, y: 7 + (1 - $0) * (size.height - 15))
            }
        }

        var lines = Path(), areas = Path(), dots = Path()
        for run in reading.runs {
            let points = run.compactMap(point(at:))
            guard let first = points.first, let last = points.last else { continue }
            if points.count == 1 {
                dots.addEllipse(in: CGRect(x: first.x - 2, y: first.y - 2, width: 4, height: 4))
                continue
            }
            let startX = run.lowerBound == 0 ? 0 : first.x
            let endX = run.upperBound == reading.samples.count ? size.width : last.x
            var line = Path { path in
                path.move(to: CGPoint(x: startX, y: first.y))
                if startX != first.x { path.addLine(to: first) }
                for (a, b) in zip(points, points.dropFirst()) {
                    let middle = (a.x + b.x) / 2
                    path.addCurve(to: b, control1: CGPoint(x: middle, y: a.y), control2: CGPoint(x: middle, y: b.y))
                }
                if endX != last.x { path.addLine(to: CGPoint(x: endX, y: last.y)) }
            }
            lines.addPath(line)
            line.addLine(to: CGPoint(x: endX, y: size.height))
            line.addLine(to: CGPoint(x: startX, y: size.height))
            line.closeSubpath()
            areas.addPath(line)
        }
        context.fill(areas, with: .linearGradient(
            Gradient(colors: [ink.opacity(0.29), ink.opacity(0.035)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)
        ))
        context.stroke(lines, with: .color(ink.opacity(0.18)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
        context.stroke(lines, with: .color(ink), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        context.fill(dots, with: .color(ink))

        if let selected {
            let x = (CGFloat(selected) + 0.5) * step
            let rule = Path { $0.move(to: CGPoint(x: x, y: 3)); $0.addLine(to: CGPoint(x: x, y: size.height)) }
            context.stroke(rule, with: .color(ink.opacity(0.65)), style: StrokeStyle(lineWidth: 0.65, dash: [2, 2]))
            if let point = point(at: selected) {
                context.fill(Path(ellipseIn: CGRect(x: x - 3, y: point.y - 3, width: 6, height: 6)), with: .color(ink))
            }
        }
    }
}

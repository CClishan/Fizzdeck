import Charts
import SwiftUI

struct ConversationMetricBand: View {
    let selection: ConversationSelection

    var body: some View {
        let totals = selection.totals
        let unknownCosts = totals.sessions - totals.priced
        let sessions = metric(FizzL10n.text("对话", "Sessions"), Format.count(totals.sessions),
                              FizzL10n.text("\(selection.projectPaths.count) 个项目", SessionSummaryText.englishCount(selection.projectPaths.count, "project")), ink: WeeklyRecapMetric.sessions.ink)
        let tokens = metric("Tokens", totals.withUsage > 0 ? Format.compactCount(totals.tokens) : "—",
                            coverage(totals.withUsage, total: totals.sessions), ink: WeeklyRecapMetric.tokens.ink)
        let cache = metric(FizzL10n.text("缓存读取", "Cache read"), totals.withCacheReads > 0 ? Format.compactCount(totals.cacheRead) : "—",
                           totals.withCacheReads > 0 ? FizzL10n.text("\(totals.withCacheReads) 次有缓存读记录", "\(totals.withCacheReads) with cache reads") : nil, ink: FizzTheme.secondaryInk)
        let cost = metric(FizzL10n.text("费用 · USD", "Cost · USD"), Format.cost(totals.value(.cost), estimated: totals.estimated) ?? "—",
                          unknownCosts > 0 ? FizzL10n.text("\(unknownCosts) 次未计价", SessionSummaryText.englishCount(unknownCosts, "unpriced session")) : totals.estimated ? FizzL10n.text("含估算", "Includes estimates") : nil, ink: WeeklyRecapMetric.cost.ink)
        let time = metric(WeeklyRecapMetric.agentTime.title, WeeklyRecapMetric.agentTime.label(totals.value(.agentTime)),
                          coverage(totals.timed, total: totals.sessions), ink: WeeklyRecapMetric.agentTime.ink)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                sessions
                FizzSectionDivider(axis: .vertical)
                tokens
                FizzSectionDivider(axis: .vertical)
                cache
                FizzSectionDivider(axis: .vertical)
                cost
                FizzSectionDivider(axis: .vertical)
                time
            }
            .frame(minWidth: 560)

            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    sessions
                    FizzSectionDivider(axis: .vertical)
                    tokens
                    FizzSectionDivider(axis: .vertical)
                    cache
                }
                FizzSectionDivider()
                HStack(spacing: 0) {
                    cost
                    FizzSectionDivider(axis: .vertical)
                    time
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .fizzCard(radius: FizzRadius.card)
    }

    private func coverage(_ known: Int, total: Int) -> String? {
        guard total > 0 else { return nil }
        return FizzL10n.text("\(known)/\(total) 次有记录", "\(known)/\(total) recorded")
    }

    private func metric(_ name: String, _ value: String, _ detail: String?, ink: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).fizzStatus(ink).font(FizzTypography.caption).foregroundStyle(.secondary)
            Text(value).font(FizzTypography.codeFont(19, weight: .semibold))
            Text(detail ?? " ").font(FizzTypography.micro).foregroundStyle(.secondary).accessibilityHidden(detail == nil)
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11).padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }
}

struct ConversationStatisticsView: View {
    let selection: ConversationSelection
    let openProject: (String) -> Void
    let openModel: (String) -> Void
    let selectSession: (ConversationItem) -> Void
    @State private var statistics: ConversationStatistics?
    @State private var metric: WeeklyRecapMetric = .tokens
    @State private var selectedDay: Date?

    var body: some View {
        if selection.rows.isEmpty {
            ContentUnavailableView(FizzL10n.text("本期没有符合条件的对话", "No conversations match this period"), systemImage: "chart.bar")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.vertical) {
                if let statistics {
                    VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                        trend(statistics)
                        HStack(alignment: .top, spacing: FizzSpacing.grid) {
                            ranking(FizzL10n.text("项目排行", "Projects"), ranks: statistics.projects, byProject: true, onOpen: openProject)
                            ranking(FizzL10n.text("模型排行", "Models"), ranks: statistics.models, onOpen: openModel)
                        }
                        HStack(alignment: .top, spacing: FizzSpacing.grid) {
                            distribution(statistics)
                            highUsage(statistics.topUsage)
                        }
                    }
                    .padding(.horizontal, FizzSpacing.page).padding(.bottom, FizzSpacing.page)
                } else {
                    ProgressView(FizzL10n.text("正在汇总用量…", "Summarizing usage…"))
                        .frame(maxWidth: .infinity, minHeight: 160)
                }
            }
            .scrollIndicators(.hidden)
            .task(id: selection.id) {
                let task = Task.detached(priority: .userInitiated) { try ConversationStatistics(selection) }
                let result = try? await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
                guard !Task.isCancelled, let result else { return }
                selectedDay = nil
                if selection.totals.value(metric) == nil { metric = .sessions }
                statistics = result
            }
        }
    }

    private func metricLabel(_ item: WeeklyRecapMetric) -> String {
        switch item {
        case .agentTime: FizzL10n.text("时长", "Agent time")
        case .cost: FizzL10n.text("费用", "Cost")
        case .sessions: FizzL10n.text("对话", "Sessions")
        case .tokens: "Tokens"
        }
    }

    private func trend(_ statistics: ConversationStatistics) -> some View {
        let reading = selectedDay.flatMap { date in statistics.buckets.last(where: { $0.id <= date }) }
        let measured = statistics.buckets.contains { $0.totals.value(metric) != nil }
        return panel {
            HStack(spacing: FizzSpacing.row) {
                heading(statistics.daysPerBucket > 1
                        ? FizzL10n.text("趋势 · 每 \(statistics.daysPerBucket) 天", "Trend · every \(statistics.daysPerBucket) days")
                        : FizzL10n.text("每日趋势", "Daily trend"))
                Spacer(minLength: 0)
                FizzSegmentedCapsule(items: [.tokens, .sessions, .cost, .agentTime], selection: $metric, height: .compact) { item, _ in
                    Text(metricLabel(item)).fizzStatus(item.ink).font(FizzTypography.caption)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(FizzL10n.text("趋势指标", "Trend metric"))
            }
            if measured {
                Chart {
                    ForEach(statistics.buckets) { bucket in
                        // A missing measurement has no bar. The time domain still includes that bucket.
                        if let value = bucket.totals.value(metric) {
                            BarMark(x: .value(FizzL10n.text("日期", "Date"), bucket.id, unit: .day), y: .value(metricLabel(metric), value))
                                .foregroundStyle(metric.ink.opacity(reading?.id == bucket.id ? 1 : 0.67))
                                .cornerRadius(2)
                                .accessibilityLabel(Format.monthDay(bucket.id))
                                .accessibilityValue(label(bucket.totals))
                        }
                    }
                }
                .chartXScale(domain: (statistics.buckets.first?.id ?? selection.now)...(Calendar.current.dateInterval(of: .day, for: selection.now)?.end ?? selection.now))
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) { AxisValueLabel(format: .dateTime.month(.defaultDigits).day().locale(FizzL10n.locale)) } }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let number = value.as(Double.self) { Text(metric == .cost ? (Format.cost(number) ?? "—") : metric.label(number)) }
                        }
                    }
                }
                .chartXSelection(value: $selectedDay)
                .frame(height: 124)
                Text(reading.map { "\(Format.monthDay($0.id)) · \(label($0.totals))" } ?? FizzL10n.text("按最后活动日归期", "Grouped by last activity date"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            } else {
                Text(FizzL10n.text("没有此项记录", "No records for this metric"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary).frame(height: 60)
            }
        }
    }

    private func label(_ totals: ConversationNumbers) -> String {
        metric == .cost ? (Format.cost(totals.value(.cost), estimated: totals.estimated) ?? "—") : metric.label(totals.value(metric))
    }

    private func ranking(_ title: String, ranks: [ConversationStatistics.Rank], byProject: Bool = false, onOpen: @escaping (String) -> Void) -> some View {
        let peak = ranks.first?.totals.tokens ?? 0
        return panel {
            heading(title)
            if ranks.isEmpty {
                Text(FizzL10n.text("暂无记录", "Nothing recorded")).font(FizzTypography.caption).foregroundStyle(.secondary)
            }
            ForEach(ranks.prefix(6)) { rank in
                Button { onOpen(rank.id) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(rank.name).font(FizzTypography.caption(.semibold)).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 3)
                            Text(rank.totals.withUsage > 0 ? Format.compactCount(rank.totals.tokens) : "—").font(FizzTypography.monoSmall)
                            Text(Format.cost(rank.totals.value(.cost), estimated: rank.totals.estimated) ?? "—")
                                .font(FizzTypography.monoSmall).foregroundStyle(.secondary).frame(minWidth: 58, alignment: .trailing)
                        }
                        if rank.totals.withUsage > 0, peak > 0 {
                            GeometryReader { proxy in
                                Capsule().fill((byProject ? ProjectAccentColor.color(for: rank.id) : WeeklyRecapMetric.tokens.ink).opacity(0.76)).frame(width: proxy.size.width * (rank.totals.tokens / peak))
                            }
                            .frame(height: 3).background(FizzTheme.recessedFill, in: Capsule()).accessibilityHidden(true)
                        }
                    }
                    .padding(.vertical, 3).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fizzKeyboardAction { onOpen(rank.id) }
                .help(FizzL10n.text("查看 \(rank.name) 的对话", "View conversations for \(rank.name)"))
            }
        }
    }

    private func distribution(_ statistics: ConversationStatistics) -> some View {
        panel {
            HStack {
                heading(FizzL10n.text("对话轮次", "Turns per conversation"))
                Spacer(minLength: 0)
                Text(FizzL10n.text("\(statistics.withTurns) 次有记录", "\(statistics.withTurns) recorded"))
                    .font(FizzTypography.micro).foregroundStyle(.secondary)
            }
            if statistics.withTurns > 0 {
                let labels = ["1–5", "6–15", "16–30", "31–60", "61–120", "121+"]
                Chart(Array(labels.enumerated()), id: \.offset) { index, label in
                    BarMark(x: .value(FizzL10n.text("轮次", "Turns"), label), y: .value(FizzL10n.text("对话", "Sessions"), statistics.turnCounts[index]))
                        .foregroundStyle(WeeklyRecapMetric.sessions.ink.opacity(0.74)).cornerRadius(2)
                }
                .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) }
                .frame(height: 99)
            } else {
                Text(FizzL10n.text("没有轮次记录", "No turn counts recorded")).font(FizzTypography.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func highUsage(_ items: [ConversationItem]) -> some View {
        panel {
            heading(FizzL10n.text("用量最高的对话", "Top conversations by tokens"))
            if items.isEmpty {
                Text(FizzL10n.text("没有用量记录", "No usage recorded")).font(FizzTypography.caption).foregroundStyle(.secondary)
            }
            ForEach(items) { item in
                Button { selectSession(item) } label: {
                    HStack(spacing: FizzSpacing.row) {
                        ConversationSessionIcon(record: item.record)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.record.primaryIntent ?? HomeDashboardModel.toolTitle(item.record.tool))
                                .font(FizzTypography.caption(.semibold)).lineLimit(1)
                            Text(item.projectName).font(FizzTypography.micro).foregroundStyle(.secondary).lineLimit(1)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Text(Format.tokens(item.record.usage?.totalTokens ?? 0)).font(FizzTypography.monoSmall)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fizzKeyboardAction { selectSession(item) }
                .accessibilityHint(FizzCopy.openInspectorHint)
            }
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(FizzTypography.sectionTitle).accessibilityAddTraits(.isHeader)
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row, content: content)
            .padding(FizzSpacing.panel).frame(maxWidth: .infinity, alignment: .topLeading)
            .fizzCard(radius: FizzRadius.card)
    }
}

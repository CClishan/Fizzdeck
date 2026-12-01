import Foundation

enum WeeklyRecapRange: String, CaseIterable, Sendable {
    case week = "7d"
    case month = "30d"
    case quarter = "90d"
    case all = "All"

    var days: Int? {
        switch self {
        case .week: 7
        case .month: 30
        case .quarter: 90
        case .all: nil
        }
    }

    var periodTitle: String {
        days.map { FizzL10n.text("最近 \($0) 天", "Last \($0) days") } ?? FizzL10n.text("全部已索引历史", "All indexed history")
    }

    var shortTitle: String { FizzL10n.text(days.map { "\($0) 天" } ?? "全部", rawValue) }
}

enum WeeklyRecapMetric: CaseIterable, Sendable {
    case sessions, agentTime, cost, tokens

    var title: String {
        switch self {
        case .sessions: FizzL10n.text("对话次数", "Sessions")
        case .agentTime: FizzL10n.text("AI 工作时长", "Agent time")
        case .cost: FizzL10n.text("估算费用", "Estimated cost")
        case .tokens: "Tokens"
        }
    }

    static let chartMetrics: [Self] = allCases

    func label(_ value: Double?) -> String {
        guard let value else { return "—" }
        let whole = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0)).locale(FizzL10n.locale)
        let decimal = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1)).locale(FizzL10n.locale)
        switch self {
        case .sessions: return value.formatted(whole)
        case .agentTime:
            if value < 60 { return value.formatted(whole) + FizzL10n.text(" 秒", " sec") }
            if value < 3_600 { return (value / 60).formatted(decimal) + FizzL10n.text(" 分钟", " min") }
            return (value / 3_600).formatted(decimal) + FizzL10n.text(" 小时", " hr")
        case .cost: return Format.cost(value, estimated: true) ?? "—"
        case .tokens: return Format.compactCount(value, locale: FizzL10n.locale)
        }
    }
}

struct WeeklyRecapTotals: Equatable, Sendable {
    private(set) var sessions = 0
    private(set) var archivedSessions = 0
    private(set) var prompts: Int?
    private(set) var errors = 0
    private(set) var timedSessions = 0
    private(set) var agentSeconds = 0.0
    private(set) var tokenSessions = 0
    private(set) var tokens = 0.0
    private(set) var cost = SessionCostTotal()

    mutating func add(_ session: SessionRecord, archived: Bool = false, magpie: MagpiePricing.Amount? = nil) {
        sessions += 1
        if archived { archivedSessions += 1 }
        if let turns = session.turnCount, turns > 0 { prompts = (prompts ?? 0) + turns }
        if session.endedWithError { errors += 1 }
        if let seconds = session.agentTimeSeconds, seconds > 0 {
            timedSessions += 1
            agentSeconds += Double(seconds)
        }
        if let count = session.usage?.totalTokens, count > 0 {
            tokenSessions += 1
            tokens += Double(count)
        }
        cost.add(session, countZeroAsUnpriced: true, magpie: magpie)
    }

    mutating func add(_ row: WeeklyRecapSession) {
        add(row.record, archived: row.isArchived, magpie: row.magpie)
    }

    func value(_ metric: WeeklyRecapMetric) -> Double? {
        switch metric {
        case .sessions: Double(sessions)
        case .agentTime: timedSessions > 0 ? agentSeconds : nil
        case .cost: cost.amount
        case .tokens: tokenSessions > 0 ? tokens : nil
        }
    }

    func detail(_ metric: WeeklyRecapMetric) -> String {
        switch metric {
        case .sessions:
            archivedSessions > 0 ? FizzL10n.text("含 \(archivedSessions) 次 Codex 归档", "Includes \(SessionSummaryText.englishCount(archivedSessions, "Codex archive"))")
                : FizzL10n.text("本机记录的实际对话", "Sessions recorded on this Mac")
        case .cost:
            if cost.unpriced > 0 {
                cost.priced == 0 ? FizzL10n.text("\(cost.unpriced) 次未计价", "\(SessionSummaryText.englishCount(cost.unpriced, "unpriced session"))")
                    : FizzL10n.text("另有 \(cost.unpriced) 次未计价", "Excludes \(SessionSummaryText.englishCount(cost.unpriced, "unpriced session"))")
            } else if cost.subscription > 0 {
                FizzL10n.text("另有 \(cost.subscription) 次订阅用量", "Plus \(SessionSummaryText.englishCount(cost.subscription, "subscription session"))")
            } else {
                FizzL10n.text("按已知计价汇总", "Based on available pricing")
            }
        case .agentTime: timedSessions == 0 ? FizzL10n.text("无时长记录", "No time recorded") : FizzL10n.text("\(timedSessions) 次有时长记录", "Time recorded for \(SessionSummaryText.englishCount(timedSessions, "session"))")
        case .tokens: tokenSessions == 0 ? FizzL10n.text("无用量记录", "No usage recorded") : FizzL10n.text("\(tokenSessions) 次有用量记录", "Usage recorded for \(SessionSummaryText.englishCount(tokenSessions, "session"))")
        }
    }

    var averageSeconds: Double? { timedSessions > 0 ? agentSeconds / Double(timedSessions) : nil }
    var averageCost: Double? { cost.amount.map { $0 / Double(cost.priced) } }
    var errorRate: Double? { sessions > archivedSessions ? Double(errors) / Double(sessions - archivedSessions) : nil }
}

enum WeeklyRecapRankMetric: CaseIterable {
    case sessions, prompts, tokens

    var title: String {
        switch self {
        case .sessions: FizzL10n.text("会话", "Sessions")
        case .prompts: FizzL10n.text("提问", "Prompts")
        case .tokens: "Tokens"
        }
    }

    func value(_ totals: WeeklyRecapTotals) -> Double? {
        switch self {
        case .sessions: totals.value(.sessions)
        case .prompts: totals.prompts.map(Double.init)
        case .tokens: totals.value(.tokens)
        }
    }

    func label(_ value: Double) -> String {
        if self == .tokens { return WeeklyRecapMetric.tokens.label(value) }
        return WeeklyRecapMetric.sessions.label(value)
    }

    func ranked(_ entries: [WeeklyRecapAnalysis.Rank]) -> [WeeklyRecapAnalysis.Rank] {
        let measured: [(entry: WeeklyRecapAnalysis.Rank, value: Double)] = entries.compactMap { entry in
            value(entry.totals).map { (entry, $0) }
        }
        return measured.sorted { lhs, rhs in
            lhs.value == rhs.value ? lhs.entry.id < rhs.entry.id : lhs.value > rhs.value
        }.map { $0.entry }
    }
}

struct WeeklyRecapSession: Identifiable, Equatable, Sendable {
    let projectPath: String
    let projectName: String
    let record: SessionRecord
    var isArchived = false
    var magpie: MagpiePricing.Amount? = nil

    var id: String { "\(projectPath)::\(record.stableID)" }
}

struct WeeklyRecapAnalysis: Equatable, Sendable {
    struct Day: Identifiable, Equatable, Sendable {
        let date: Date
        let sessions: Int
        var id: Date { date }
    }

    struct Series: Identifiable, Equatable, Sendable {
        let id: String
        let name: String
        let buckets: [Int: WeeklyRecapTotals]
    }

    struct Contribution: Identifiable {
        let id: String
        let name: String
        let value: Double?
    }

    struct Stack: Identifiable {
        let id: String
        let name: String
        let lower: Double
        let upper: Double
    }

    struct Rank: Identifiable, Equatable, Sendable {
        let id: String
        let name: String
        let totals: WeeklyRecapTotals
    }

    let totals: WeeklyRecapTotals
    let previous: WeeklyRecapTotals?
    let previousStart: Date?
    let bucketStarts: [Date]
    let bucketTotals: [WeeklyRecapTotals]
    let daysPerBucket: Int
    let projects: [Series]
    let tools: [Rank]
    let projectRanks: [Rank]
    let modelRanks: [Rank]
    let agentPromptsByWeek: [Date: [String: Int]]
    let sessions: [WeeklyRecapSession]
    let heatmap: [Day]
    let heatmapLeadingBlanks: Int
    let hourlySessions: [Int]
    let weekdaySessions: [Int]
    let activeDays: Int
    let streak: Int
    let busiestDay: Day?
    let longestSession: WeeklyRecapSession?

    func trend(_ metric: WeeklyRecapMetric) -> DashboardTrend {
        let value = totals.value(metric)
        let minimum: Double = switch metric {
        case .sessions: 3
        case .cost: 0.5
        default: 0
        }
        return DashboardTrend(
            samples: value == nil ? [] : bucketTotals.map { $0.value(metric) ?? 0 },
            current: value, previous: previous?.value(metric), minimumPrevious: minimum
        )
    }

    // A missing measurement breaks the line. Empty buckets contribute zero only to conversation counts.
    func samples(_ metric: WeeklyRecapMetric) -> [Double?] {
        bucketTotals.map { $0.value(metric) }
    }

    func contributions(_ metric: WeeklyRecapMetric, excluding hidden: Set<String>) -> [Contribution] {
        projects.compactMap { project in
            guard !hidden.contains(project.id) else { return nil }
            let values = project.buckets.values.compactMap { $0.value(metric) }
            return Contribution(id: project.id, name: project.name, value: values.isEmpty ? nil : values.reduce(0, +))
        }.sorted {
            let a = $0.value ?? -1, b = $1.value ?? -1
            return a == b ? $0.id < $1.id : a > b
        }
    }

    // Use the same extents for rendering a stack and selecting a project inside it.
    func stacks(_ metric: WeeklyRecapMetric, excluding hidden: Set<String>) -> [[Stack]] {
        var result = Array(repeating: [Stack](), count: bucketStarts.count)
        for project in projects where !hidden.contains(project.id) {
            for (index, bucket) in project.buckets {
                guard let value = bucket.value(metric), value > 0 else { continue }
                let start = result[index].last?.upper ?? 0
                result[index].append(Stack(id: project.id, name: project.name, lower: start, upper: start + value))
            }
        }
        return result
    }

    static func weekCalendar(_ calendar: Calendar) -> Calendar {
        var calendar = calendar
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    static func build(
        sessions: [WeeklyRecapSession], previous: WeeklyRecapTotals?, previousStart: Date?,
        start: Date, now: Date, calendar: Calendar
    ) -> Self {
        let today = calendar.startOfDay(for: now)
        let dayCount = max(1, (calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1)
        let stride = 1 + (dayCount - 1) / 45
        let bucketCount = 1 + (dayCount - 1) / stride
        let bucketStarts = (0..<bucketCount).map { calendar.date(byAdding: .day, value: $0 * stride, to: start) ?? start }
        var bucketTotals = Array(repeating: WeeklyRecapTotals(), count: bucketCount)
        var projectNames: [String: String] = [:]
        var projectTotals: [String: WeeklyRecapTotals] = [:]
        var byProject: [String: [Int: WeeklyRecapTotals]] = [:]
        var byTool: [String: WeeklyRecapTotals] = [:]
        var byModel: [String: WeeklyRecapTotals] = [:]
        var agentPromptsByWeek: [Date: [String: Int]] = [:]
        let weeks = weekCalendar(calendar)
        var active: [Date: Int] = [:]
        var hourlySessions = Array(repeating: 0, count: 24)
        var weekdaySessions = Array(repeating: 0, count: 7)
        var totals = WeeklyRecapTotals()
        var longest: WeeklyRecapSession?

        for session in sessions {
            let record = session.record
            let date = calendar.startOfDay(for: record.modified)
            let day = calendar.dateComponents([.day], from: start, to: date).day ?? 0
            guard day >= 0, day < dayCount else { continue }
            let index = day / stride
            totals.add(session)
            bucketTotals[index].add(session)
            active[date, default: 0] += 1
            hourlySessions[calendar.component(.hour, from: record.modified)] += 1
            weekdaySessions[(calendar.component(.weekday, from: date) + 5) % 7] += 1
            byTool[record.tool, default: WeeklyRecapTotals()].add(session)
            if let model = record.model?.trimmingCharacters(in: .whitespacesAndNewlines), !model.isEmpty {
                byModel[model, default: WeeklyRecapTotals()].add(session)
            }
            if let turns = record.turnCount, turns > 0, let week = weeks.dateInterval(of: .weekOfYear, for: date)?.start {
                agentPromptsByWeek[week, default: [:]][record.tool, default: 0] += turns
            }
            byProject[session.projectPath, default: [:]][index, default: WeeklyRecapTotals()].add(session)
            projectNames[session.projectPath] = session.projectName
            projectTotals[session.projectPath, default: WeeklyRecapTotals()].add(session)
            if let seconds = record.agentTimeSeconds, seconds > (longest?.record.agentTimeSeconds ?? 0) {
                longest = session
            }
        }

        func ranks(_ groups: [String: WeeklyRecapTotals], names: [String: String] = [:]) -> [Rank] {
            WeeklyRecapRankMetric.sessions.ranked(groups.map { id, totals in
                Rank(id: id, name: names[id] ?? id, totals: totals)
            })
        }
        let projectRanks = ranks(projectTotals, names: projectNames)
        let projects = projectRanks.map { Series(id: $0.id, name: $0.name, buckets: byProject[$0.id] ?? [:]) }
        let busiest = active.max { lhs, rhs in lhs.value == rhs.value ? lhs.key < rhs.key : lhs.value < rhs.value }
            .map { Day(date: $0.key, sessions: $0.value) }
        let heatmap = (max(0, dayCount - 42)..<dayCount).compactMap { offset -> Day? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            return Day(date: date, sessions: active[date, default: 0])
        }
        let weekday = heatmap.first.map { calendar.component(.weekday, from: $0.date) } ?? calendar.firstWeekday
        let leading = (weekday - calendar.firstWeekday + 7) % 7

        var streak = 0
        var day = active[today] == nil ? calendar.date(byAdding: .day, value: -1, to: today) : today
        while let current = day, active[current] != nil {
            streak += 1
            day = calendar.date(byAdding: .day, value: -1, to: current)
        }
        return Self(
            totals: totals, previous: previous, previousStart: previousStart, bucketStarts: bucketStarts,
            bucketTotals: bucketTotals, daysPerBucket: stride, projects: projects, tools: ranks(byTool),
            projectRanks: projectRanks, modelRanks: ranks(byModel), agentPromptsByWeek: agentPromptsByWeek,
            sessions: sessions.filter { !$0.isArchived }.sorted {
                $0.record.modified == $1.record.modified ? $0.id < $1.id : $0.record.modified > $1.record.modified
            },
            heatmap: heatmap, heatmapLeadingBlanks: leading, hourlySessions: hourlySessions, weekdaySessions: weekdaySessions, activeDays: active.count,
            streak: streak, busiestDay: busiest, longestSession: longest
        )
    }
}

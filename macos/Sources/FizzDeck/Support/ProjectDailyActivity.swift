import Foundation

struct SessionCostTotal: Equatable, Sendable {
    private(set) var subtotal = 0.0
    private(set) var priced = 0
    private(set) var unpricedReasons: [PricingCatalog.UnpricedReason: Int] = [:]
    private(set) var includesEstimate = false
    private(set) var magpieSubtotal = 0.0
    private(set) var magpiePriced = 0
    private(set) var subscription = 0
    var unpriced: Int { unpricedReasons.values.reduce(0, +) }

    mutating func add(_ session: SessionRecord, countZeroAsUnpriced: Bool = false, magpie: MagpiePricing.Amount? = nil) {
        let quote = session.costUSD.map(Result.success)
            ?? PricingCatalog.quote(model: session.model, usage: session.usage, tool: session.tool)
        if case .success(let cost) = quote, cost.isFinite, cost >= 0,
           !countZeroAsUnpriced || cost > 0 || session.costIsEstimate == false {
            subtotal += cost
            priced += 1
            includesEstimate = includesEstimate || session.costUSD == nil || session.costIsEstimate == true
            return
        }
        switch magpie {
        case .api(let amount) where amount.isFinite && amount >= 0:
            subtotal += amount
            priced += 1
            includesEstimate = true
            magpieSubtotal += amount
            magpiePriced += 1
            return
        case .subscription:
            subscription += 1
            return
        default: break
        }
        switch quote {
        case .success: unpricedReasons[.unusableCost, default: 0] += 1
        case .failure(let reason): unpricedReasons[reason, default: 0] += 1
        }
    }

    mutating func add(_ other: Self) {
        subtotal += other.subtotal
        priced += other.priced
        unpricedReasons.merge(other.unpricedReasons, uniquingKeysWith: +)
        includesEstimate = includesEstimate || other.includesEstimate
        magpieSubtotal += other.magpieSubtotal
        magpiePriced += other.magpiePriced
        subscription += other.subscription
    }

    var amount: Double? { priced > 0 ? subtotal : nil }

    var amountLabel: String {
        guard let amount else {
            if unpriced > 0 { return FizzL10n.text("未计价", "Unpriced") }
            return subscription > 0 ? FizzL10n.text("订阅用量", "Subscription usage") : FizzL10n.text("无会话", "No sessions")
        }
        return Format.cost(amount, estimated: amount > 0 || includesEstimate) ?? "—"
    }

    var isPartial: Bool { priced > 0 && unpriced > 0 }

    var description: String {
        isPartial ? FizzL10n.text("\(amountLabel)（另有 \(unpriced) 次未计价）", "\(amountLabel) (\(unpriced) unpriced)") : amountLabel
    }
}

struct ProjectActivityDay: Identifiable, Equatable {
    let date: Date
    let commits: Int?
    var cost = SessionCostTotal()
    var id: Date { date }

    static func series(
        sessions: [SessionRecord], commits: [String: Int]?, days: Int,
        now: Date = Date(), calendar: Calendar = .current
    ) -> [Self] {
        let today = calendar.startOfDay(for: now)
        guard days > 0, let start = calendar.date(byAdding: .day, value: 1 - days, to: today) else { return [] }
        var costs: [Date: SessionCostTotal] = [:]
        for session in sessions where session.kind == .conversation && (start...now).contains(session.modified) {
            costs[calendar.startOfDay(for: session.modified), default: SessionCostTotal()].add(session)
        }
        return (0..<days).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let key = WorkbenchMetrics.dayKey(date, calendar: calendar)
            return Self(date: date, commits: commits.map { $0[key, default: 0] }, cost: costs[date] ?? SessionCostTotal())
        }
    }
}

struct ProjectProgressActivityStats: Equatable, Sendable {
    struct Day: Identifiable, Equatable, Sendable {
        let date: Date
        let agentTimeSeconds: Int
        let sessionCount: Int
        let intensity: Int

        var id: Date { date }
        var isActive: Bool { sessionCount > 0 }
    }

    let days: [Day]
    let activeDays: Int
    let activePercentage: Int
    let currentStreak: Int
    let longestStreak: Int
    let busiestDay: Day?
    let longestSessionSeconds: Int?
    let averageSessionSeconds: Double?
    let averageCostPerSession: Double?

    static func build(
        sessions: [SessionRecord],
        days: Int = 84,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Self {
        let dayCount = max(1, days)
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: 1 - dayCount, to: today) else {
            return empty
        }

        struct Bucket {
            var seconds = 0
            var sessionCount = 0
        }
        var buckets: [Date: Bucket] = [:]
        var cost = SessionCostTotal()
        var longestSessionSeconds = 0
        var timedSessions = 0
        var timedSeconds = 0

        for session in sessions where session.kind == .conversation {
            let day = calendar.startOfDay(for: session.modified)
            guard day >= start, day <= today else { continue }
            let seconds = effectiveSeconds(session)
            buckets[day, default: Bucket()].seconds += seconds
            buckets[day, default: Bucket()].sessionCount += 1
            cost.add(session)
            if seconds > 0 {
                timedSessions += 1
                timedSeconds += seconds
                longestSessionSeconds = max(longestSessionSeconds, seconds)
            }
        }

        let maxSeconds = buckets.values.map(\.seconds).max() ?? 0
        let maxSessions = buckets.values.map(\.sessionCount).max() ?? 0
        var output: [Day] = []
        output.reserveCapacity(dayCount)
        for offset in 0..<dayCount {
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            let bucket = buckets[date] ?? Bucket()
            output.append(Day(
                date: date,
                agentTimeSeconds: bucket.seconds,
                sessionCount: bucket.sessionCount,
                intensity: intensity(
                    agentTimeSeconds: bucket.seconds,
                    sessionCount: bucket.sessionCount,
                    maxAgentTimeSeconds: maxSeconds,
                    maxSessionCount: maxSessions
                )
            ))
        }

        let activeDays = output.filter(\.isActive).count
        return Self(
            days: output,
            activeDays: activeDays,
            activePercentage: Int((Double(activeDays) / Double(max(1, output.count)) * 100).rounded()),
            currentStreak: currentStreak(in: output, calendar: calendar),
            longestStreak: longestStreak(in: output),
            busiestDay: output
                .filter(\.isActive)
                .max {
                    if $0.agentTimeSeconds != $1.agentTimeSeconds {
                        return $0.agentTimeSeconds < $1.agentTimeSeconds
                    }
                    if $0.sessionCount != $1.sessionCount {
                        return $0.sessionCount < $1.sessionCount
                    }
                    return $0.date < $1.date
                },
            longestSessionSeconds: longestSessionSeconds > 0 ? longestSessionSeconds : nil,
            averageSessionSeconds: timedSessions > 0 ? Double(timedSeconds) / Double(timedSessions) : nil,
            averageCostPerSession: cost.priced > 0 ? cost.subtotal / Double(cost.priced) : nil
        )
    }

    static func effectiveSeconds(_ session: SessionRecord) -> Int {
        if let seconds = session.agentTimeSeconds, seconds > 0 { return seconds }
        if let minutes = session.durationMinutes, minutes > 0 { return minutes * 60 }
        return 0
    }

    static func intensity(
        agentTimeSeconds: Int,
        sessionCount: Int,
        maxAgentTimeSeconds: Int,
        maxSessionCount: Int
    ) -> Int {
        guard sessionCount > 0 else { return 0 }
        let metric = agentTimeSeconds > 0 ? Double(agentTimeSeconds) : Double(sessionCount)
        let maximum = maxAgentTimeSeconds > 0 ? Double(maxAgentTimeSeconds) : Double(maxSessionCount)
        guard maximum > 0 else { return 0 }
        let ratio = metric / maximum
        if ratio <= 0.25 { return 1 }
        if ratio <= 0.5 { return 2 }
        if ratio <= 0.75 { return 3 }
        return 4
    }

    static func durationLabel(_ seconds: Int?) -> String {
        guard let seconds, seconds > 0 else { return "—" }
        let hours = seconds / 3_600
        let minutes = (seconds % 3_600) / 60
        let remainder = seconds % 60
        if hours > 0 {
            return minutes > 0
                ? FizzL10n.text("\(hours) 小时 \(minutes) 分", "\(hours)h \(minutes)m")
                : FizzL10n.text("\(hours) 小时", "\(hours)h")
        }
        if minutes > 0 {
            return remainder > 0
                ? FizzL10n.text("\(minutes) 分 \(remainder) 秒", "\(minutes)m \(remainder)s")
                : FizzL10n.text("\(minutes) 分钟", "\(minutes)m")
        }
        return FizzL10n.text("\(remainder) 秒", "\(remainder)s")
    }

    private static let empty = ProjectProgressActivityStats(
        days: [],
        activeDays: 0,
        activePercentage: 0,
        currentStreak: 0,
        longestStreak: 0,
        busiestDay: nil,
        longestSessionSeconds: nil,
        averageSessionSeconds: nil,
        averageCostPerSession: nil
    )

    private static func currentStreak(in days: [Day], calendar: Calendar) -> Int {
        guard let today = days.last?.date else { return 0 }
        let byDay = Dictionary(uniqueKeysWithValues: days.map { ($0.date, $0) })
        var cursor = today
        if byDay[cursor]?.isActive != true,
           let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) {
            cursor = yesterday
        }
        var count = 0
        while byDay[cursor]?.isActive == true {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return count
    }

    private static func longestStreak(in days: [Day]) -> Int {
        var best = 0
        var current = 0
        for day in days {
            if day.isActive {
                current += 1
                best = max(best, current)
            } else {
                current = 0
            }
        }
        return best
    }
}

struct ProjectProgressHeatmapCell: Identifiable, Equatable {
    let day: ProjectProgressActivityStats.Day
    let column: Int
    let row: Int

    var id: Date { day.date }
}

enum ProjectHexHeatmap {
    static let columns = 12
    static let rows = 7

    static func cells(for days: [ProjectProgressActivityStats.Day]) -> [ProjectProgressHeatmapCell] {
        Array(days.suffix(columns * rows)).enumerated().map { index, day in
            ProjectProgressHeatmapCell(day: day, column: index / rows, row: index % rows)
        }
    }
}

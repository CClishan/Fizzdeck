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

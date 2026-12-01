import Foundation

struct ConversationScope: Hashable, Sendable {
    enum Status: CaseIterable, Hashable, Sendable {
        case all, active, error
        var title: String {
            switch self {
            case .all: FizzL10n.text("全部状态", "All statuses")
            case .active: FizzL10n.text("进行中", "Active")
            case .error: FizzL10n.text("报错结束", "Failed")
            }
        }
    }
    var range: WeeklyRecapRange = .month
    var project: String?
    var model: String?
    var tool: String?
    var status: Status = .all
}

struct ConversationItem: Identifiable, Sendable {
    let id: String
    let path: String
    let projectName: String
    let record: SessionRecord
    let cost: Double?
    let estimated: Bool

    init(path: String, normalizedPath: String, name: String, record: SessionRecord) {
        id = "\(normalizedPath)::\(record.stableID)"
        self.path = path
        projectName = name
        self.record = record
        let price = record.conversationCost
        cost = price?.usd
        estimated = price?.estimated == true
    }
}

extension SessionRecord {
    var conversationCost: (usd: Double, estimated: Bool)? {
        if let costUSD, costUSD.isFinite, costUSD >= 0, costUSD > 0 || costIsEstimate != true {
            return (costUSD, costIsEstimate == true)
        }
        if let calculated = PricingCatalog.estimate(model: model, usage: usage, tool: tool), calculated.isFinite, calculated > 0 {
            return (calculated, true)
        }
        return nil
    }
}

struct ConversationNumbers: Sendable {
    var sessions = 0, withUsage = 0, withCacheReads = 0
    var tokens = 0.0, cacheRead = 0.0
    var priced = 0, cost = 0.0, estimated = false
    var timed = 0, seconds = 0.0

    mutating func add(_ item: ConversationItem) {
        sessions += 1
        if let u = item.record.usage, u.totalTokens > 0 {
            withUsage += 1
            tokens += Double(u.totalTokens) // Provider totals already account for included cache tokens.
            if u.cachedInputTokens > 0 { withCacheReads += 1; cacheRead += Double(u.cachedInputTokens) }
        }
        if let usd = item.cost { priced += 1; cost += usd; estimated = estimated || item.estimated }
        if let s = item.record.agentTimeSeconds, s > 0 { timed += 1; seconds += Double(s) }
    }

    func value(_ metric: WeeklyRecapMetric) -> Double? {
        switch metric {
        case .sessions: Double(sessions)
        case .tokens: withUsage > 0 ? tokens : nil
        case .cost: priced > 0 ? cost : nil
        case .agentTime: timed > 0 ? seconds : nil
        }
    }
}

/// Sorted once per index revision; typing or scrolling never scans projects or reorders records.
struct ConversationCatalog: Sendable {
    struct Project: Identifiable, Sendable { let id: String; let name: String }
    let entries: [ConversationItem]
    let projects: [Project]
    let tools: [String]
    let models: [String]

    init(projects: [RepoProject]) throws {
        var entries: [ConversationItem] = [], names: [Project] = [], tools = Set<String>(), models = Set<String>()
        for project in projects {
            try Task.checkCancellation()
            let path = PathTools.normalize(project.path), start = entries.count
            for record in project.sessions.recentSessions where record.kind == .conversation {
                if entries.count.isMultiple(of: 256) { try Task.checkCancellation() }
                entries.append(ConversationItem(path: project.path, normalizedPath: path, name: project.displayName, record: record))
                tools.insert(record.tool)
                if let model = record.model, !model.isEmpty { models.insert(model) }
            }
            if start != entries.count { names.append(Project(id: project.path, name: project.displayName)) }
        }
        self.entries = entries.sorted { a, b in a.record.modified == b.record.modified ? a.id < b.id : a.record.modified > b.record.modified }
        self.projects = names.sorted { $0.name == $1.name ? $0.id < $1.id : $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        self.tools = tools.sorted()
        self.models = models.sorted()
    }

    func select(_ scope: ConversationScope, active: Set<String>, now: Date = .now, calendar: Calendar = .current) throws -> ConversationSelection {
        let today = calendar.startOfDay(for: now)
        let start = scope.range.days.flatMap { calendar.date(byAdding: .day, value: 1 - $0, to: today) }
        var selection = ConversationSelection(start: start, now: now)
        for (index, item) in entries.enumerated() {
            if index.isMultiple(of: 256) { try Task.checkCancellation() }
            let record = item.record
            if let start, record.modified < start { break }
            guard record.modified <= now, scope.project == nil || scope.project == item.path,
                  scope.model == nil || scope.model == record.model, scope.tool == nil || scope.tool == record.tool,
                  scope.status != .error || record.endedWithError,
                  scope.status != .active || active.contains(record.stableID) else { continue }
            // Search uses the same normalized project + tool + session identity as the FTS index.
            guard selection.positions[item.id] == nil else { continue }
            selection.positions[item.id] = selection.rows.count
            selection.rows.append(item)
            selection.totals.add(item)
            selection.projectPaths.insert(item.path)
        }
        selection.allowedIDs = Set(selection.positions.keys)
        return selection
    }
}

struct ConversationSelection: Sendable, Identifiable {
    let id = UUID()
    let start: Date?
    let now: Date
    fileprivate(set) var rows: [ConversationItem] = []
    fileprivate(set) var positions: [String: Int] = [:]
    fileprivate(set) var allowedIDs = Set<String>()
    fileprivate(set) var projectPaths = Set<String>()
    fileprivate(set) var totals = ConversationNumbers()
}

struct ConversationStatistics: Sendable {
    struct Bucket: Identifiable, Sendable { let id: Date; var totals = ConversationNumbers() }
    struct Rank: Identifiable, Sendable { let id: String; let name: String; var totals = ConversationNumbers() }
    let buckets: [Bucket]
    let daysPerBucket: Int
    let projects, models: [Rank]
    let turnCounts: [Int]
    let withTurns: Int
    let topUsage: [ConversationItem]

    init(_ selection: ConversationSelection, calendar: Calendar = .current) throws {
        let today = calendar.startOfDay(for: selection.now)
        let start = selection.start ?? calendar.startOfDay(for: selection.rows.last?.record.modified ?? today)
        let days = max(1, (calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1)
        let stride = (days - 1) / 60 + 1
        daysPerBucket = stride
        var buckets = (0...((days - 1) / stride)).map { Bucket(id: calendar.date(byAdding: .day, value: $0 * stride, to: start) ?? start) }
        var projects: [String: Rank] = [:], models: [String: Rank] = [:], turns = Array(repeating: 0, count: 6), top: [ConversationItem] = []
        var bucket = buckets.count - 1
        for (i, item) in selection.rows.enumerated() {
            if i.isMultiple(of: 256) { try Task.checkCancellation() }
            while bucket > 0 && item.record.modified < buckets[bucket].id { bucket -= 1 }
            buckets[bucket].totals.add(item)
            projects[item.path, default: Rank(id: item.path, name: item.projectName)].totals.add(item)
            if let model = item.record.model, !model.isEmpty { models[model, default: Rank(id: model, name: model)].totals.add(item) }
            if let count = item.record.turnCount, count > 0 { turns[[5, 15, 30, 60, 120].firstIndex(where: { count <= $0 }) ?? 5] += 1 }
            if let tokens = item.record.usage?.totalTokens, tokens > 0 {
                let at = top.firstIndex { ($0.record.usage?.totalTokens ?? 0) < tokens } ?? top.count
                if at < 5 { top.insert(item, at: at); if top.count > 5 { top.removeLast() } }
            }
        }
        func ranked(_ values: [String: Rank]) -> [Rank] {
            values.values.sorted { a, b in
                if a.totals.tokens != b.totals.tokens { return a.totals.tokens > b.totals.tokens }
                return a.totals.sessions == b.totals.sessions ? a.id < b.id : a.totals.sessions > b.totals.sessions
            }
        }
        self.buckets = buckets; self.projects = ranked(projects); self.models = ranked(models)
        turnCounts = turns; withTurns = turns.reduce(0, +); topUsage = top
    }
}

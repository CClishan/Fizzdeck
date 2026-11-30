import Foundation
import XCTest
@testable import FizzDeck

final class ConversationCatalogTests: XCTestCase {
    private let path = "/tmp/studio"
    private let now = Date(timeIntervalSince1970: 1_780_000_000)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3_600)!
        return calendar
    }

    func testScopeFiltersTheSameIDsUsedBySearchAcrossLocalMidnight() throws {
        let start = try XCTUnwrap(calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)))
        let atBoundary = SessionRecord(tool: "codex", id: "today", cwd: path, startedAt: start.addingTimeInterval(-200), modified: start,
                                       model: "routed/model", endedWithError: true)
        let before = SessionRecord(tool: "codex", id: "before", cwd: path, startedAt: nil, modified: start.addingTimeInterval(-1), model: "routed/model", endedWithError: true)
        let foreignModel = SessionRecord(tool: "codex", id: "another", cwd: path, startedAt: nil, modified: now, model: "other")
        let summary = SessionRecord(tool: "codex", id: "summary", cwd: path, startedAt: nil, modified: now, kind: .workspaceSummary)
        let catalog = try ConversationCatalog(projects: [project([atBoundary, before, foreignModel, summary])])
        let scope = ConversationScope(range: .week, project: path, model: "routed/model", tool: "codex", status: .error)
        let recent = try catalog.select(scope, active: [], now: now, calendar: calendar)
        XCTAssertEqual(recent.rows.map(\.record.id), ["today"])
        XCTAssertEqual(recent.allowedIDs, ["/tmp/studio::codex:today"])
        XCTAssertEqual(recent.positions["/tmp/studio::codex:today"], 0)
        XCTAssertEqual(recent.start, start)
        let active = try catalog.select(ConversationScope(range: .all, status: .active), active: ["codex:before"], now: now, calendar: calendar)
        XCTAssertEqual(active.rows.map(\.record.id), ["before"])
    }

    func testUsageDoesNotAddCacheTwiceOrBorrowPricesAndRetainsExplicitZero() throws {
        let usage = TokenUsage(inputTokens: 800, cachedInputTokens: 700, outputTokens: 100, totalTokens: 900)
        let records = [
            SessionRecord(tool: "codex", id: "measured", cwd: path, startedAt: nil, modified: now, model: "router/model",
                          usage: usage, costUSD: 0.125, agentTimeSeconds: 61),
            SessionRecord(tool: "codex", id: "uncosted", cwd: path, startedAt: nil, modified: now,
                          model: "unpriced/alias", usage: TokenUsage(totalTokens: 500)),
            SessionRecord(tool: "claude", id: "free", cwd: path, startedAt: nil, modified: now, costUSD: 0),
            SessionRecord(tool: "cursor", id: "missing", cwd: path, startedAt: nil, modified: now),
        ]
        let selection = try ConversationCatalog(projects: [project(records)]).select(ConversationScope(), active: [], now: now, calendar: calendar)
        let totals = selection.totals
        XCTAssertEqual(totals.sessions, 4)
        XCTAssertEqual(totals.value(.tokens), 1_400)
        XCTAssertEqual(totals.cacheRead, 700)
        XCTAssertEqual(totals.withCacheReads, 1)
        XCTAssertEqual(totals.withUsage, 2)
        XCTAssertEqual(totals.priced, 2)
        XCTAssertEqual(totals.value(.cost), 0.125)
        XCTAssertEqual(totals.value(.agentTime), 61)
        XCTAssertFalse(totals.estimated)
        XCTAssertNil(selection.rows.first { $0.record.id == "uncosted" }?.cost)
    }

    func testStatisticsDistinguishEmptyDaysAndCountOnlyReportedTurnsAndModels() throws {
        let recent = SessionRecord(tool: "codex", id: "one", cwd: path, startedAt: nil, modified: now, model: "unpriced/model",
                                   usage: TokenUsage(totalTokens: 1_500), turnCount: 15)
        let twoDaysAgo = try XCTUnwrap(calendar.date(byAdding: .day, value: -2, to: now))
        let unknown = SessionRecord(tool: "claude", id: "two", cwd: path, startedAt: nil, modified: twoDaysAgo, turnCount: 121)
        let selection = try ConversationCatalog(projects: [project([recent, unknown])]).select(ConversationScope(range: .week), active: [], now: now, calendar: calendar)
        let stats = try ConversationStatistics(selection, calendar: calendar)
        XCTAssertEqual(stats.buckets.count, 7)
        XCTAssertEqual(stats.buckets.map { $0.totals.sessions }, [0, 0, 0, 0, 1, 0, 1])
        XCTAssertEqual(stats.buckets.map { $0.totals.value(.tokens) }, [nil, nil, nil, nil, nil, nil, 1_500])
        XCTAssertEqual(stats.turnCounts, [0, 1, 0, 0, 0, 1])
        XCTAssertEqual(stats.models.map(\.id), ["unpriced/model"])
        XCTAssertEqual(stats.topUsage.map(\.record.id), ["one"])
    }

    private func project(_ records: [SessionRecord]) -> RepoProject {
        var sessions = SessionSummary.empty
        sessions.recentSessions = records
        return RepoProject(path: path, name: "Studio", displayName: "Studio", group: "dev", kind: .web,
                           detectedTools: [], recent: nil, branch: nil, lastCommit: nil, dirtyCount: 0, changes: .zero,
                           ahead: 0, behind: 0, weekly: [:], stacks: [], size: .empty, cleanup: .empty,
                           run: nil, sessions: sessions, intro: .empty, artwork: nil, test: nil, starred: false,
                           color: nil, note: "", port: .stopped)
    }
}

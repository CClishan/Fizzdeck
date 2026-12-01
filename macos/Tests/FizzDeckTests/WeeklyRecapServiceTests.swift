import AppKit
import SwiftUI
import XCTest
@testable import FizzDeck

final class WeeklyRecapServiceTests: ChineseInterfaceTestCase {
    private func makeProject(
        path: String,
        name: String,
        sessions: [SessionRecord],
        weekly: [String: Int] = [:]
    ) -> RepoProject {
        RepoProject(
            path: path,
            name: name,
            displayName: name,
            group: "dev",
            kind: .web,
            detectedTools: Array(Set(sessions.compactMap {
                DetectedTool(rawValue: $0.tool)
            })),
            recent: sessions.map(\.modified).max(),
            branch: "main",
            lastCommit: nil,
            dirtyCount: 0,
            changes: .zero,
            ahead: 0,
            behind: 0,
            weekly: weekly,
            stacks: [],
            size: .empty,
            cleanup: .empty,
            run: nil,
            sessions: SessionSummary(
                detected: Array(Set(sessions.map(\.tool))),
                lastSessionAt: sessions.map(\.modified).max(),
                lastUserMessage: sessions.first?.lastUser,
                lastSessionID: sessions.first?.id,
                lastTool: sessions.first?.tool,
                sessionCount: sessions.count,
                byTool: [],
                recentSessions: sessions
            ),
            intro: .empty,
            artwork: nil,
            test: nil,
            starred: false,
            color: nil,
            note: "",
            port: .noPreview
        )
    }

    private func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    func testArchivedStatisticsAppearOnlyInRecapTotalsAndUseLastActivityForPeriod() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 28_800))
        let now = try XCTUnwrap(Format.isoDate("2026-12-01T04:00:00Z"))
        let boundary = try XCTUnwrap(Format.isoDate("2026-11-24T16:00:00Z")) // Wednesday in local time.
        let livePath = "/tmp/live", archivePath = "/tmp/archived-only"
        let live = SessionRecord(tool: "codex", id: "restored", cwd: livePath, startedAt: nil, modified: now,
                                 lastUser: "Live title", usage: .init(totalTokens: 60), endedWithError: true)
        let otherTool = SessionRecord(tool: "claude", id: "old", cwd: livePath, startedAt: nil, modified: now,
                                      usage: .init(totalTokens: 40))
        let a = makeProject(path: livePath, name: "Live", sessions: [live, otherTool])
        let b = makeProject(path: archivePath, name: "Archive", sessions: [])
        func archived(_ id: String, _ activity: Date, input: Int) -> ArchivedCodexStatistics {
            .init(id: id, lastActivity: activity, model: "gpt-5.4",
                  usage: .init(inputTokens: input, outputTokens: 100, totalTokens: input + 100), prompts: 2, agentSeconds: 120)
        }
        let archive = [archivePath: [archived("restored", boundary.addingTimeInterval(-1), input: 60_000),
                                    archived("recent", boundary, input: 2_000),
                                    archived("old", boundary.addingTimeInterval(-1), input: 3_000),
                                    archived("future", now.addingTimeInterval(1), input: 5_000)]]
        let week = WeeklyRecapService.build(projects: [a, b], archivedCodex: archive, now: now, calendar: calendar)
        XCTAssertEqual(week.windowStart, boundary)
        XCTAssertEqual(week.sessionCount, 3)
        XCTAssertEqual(week.analysis.totals.archivedSessions, 1)
        XCTAssertEqual(RecapMetricReading(.sessions, analysis: week.analysis, range: .week).detail, "含 1 次 Codex 归档")
        XCTAssertEqual(week.analysis.totals.tokens, 2_200)
        XCTAssertEqual(week.analysis.totals.errorRate, 0.5)
        XCTAssertEqual(week.analysis.previous?.sessions, 1)
        XCTAssertEqual(week.analysis.previous?.tokens, 3_100)
        XCTAssertEqual(week.analysis.weekdaySessions[2], 1)
        XCTAssertEqual(week.analysis.hourlySessions[0], 1)
        XCTAssertEqual(week.analysis.projectRanks.first { $0.id == archivePath }?.totals.prompts, 2)
        XCTAssertEqual(week.analysis.modelRanks.first { $0.id == "gpt-5.4" }?.totals.agentSeconds, 120)
        XCTAssertEqual(week.analysis.tools.first { $0.id == "codex" }?.totals.tokens, 2_160)
        XCTAssertEqual(DashboardMetrics.costBreakdown(ranks: week.analysis.projectRanks, mode: .byProject).first?.id, archivePath)
        XCTAssertEqual(Set(week.analysis.sessions.map(\.record.stableID)), ["codex:restored", "claude:old"])
        XCTAssertTrue(b.sessions.recentSessions.isEmpty)
        XCTAssertFalse(week.markdown.contains("recent"))

        let history = WeeklyRecapService.build(projects: [a, b], archivedCodex: archive, range: .all, now: now, calendar: calendar)
        XCTAssertEqual(history.sessionCount, 4)
        XCTAssertEqual(history.analysis.totals.archivedSessions, 2)
        XCTAssertEqual(history.windowStart, calendar.startOfDay(for: boundary.addingTimeInterval(-1)))
        let archiveOnly = WeeklyRecapService.build(projects: [b], archivedCodex: [archivePath: [archived("recent", boundary, input: 2_000)]],
                                                  now: now, calendar: calendar)
        XCTAssertEqual(archiveOnly.sessionCount, 1)
        XCTAssertTrue(archiveOnly.analysis.sessions.isEmpty)
        XCTAssertNil(archiveOnly.analysis.totals.errorRate)
    }

    func testProjectDetailsOnlySummarizeBrowsableSessionsInTheSelectedPeriod() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let old = now.addingTimeInterval(-10 * 86_400)
        let a = "/tmp/alpha", b = "/tmp/beta", archiveOnly = "/tmp/archive-only"
        let recent = SessionRecord(tool: "codex", id: "new", cwd: a, startedAt: nil, modified: now,
                                   turnCount: 3, agentTimeSeconds: 60)
        let older = SessionRecord(tool: "codex", id: "old", cwd: a, startedAt: nil, modified: old, turnCount: 2)
        let other = SessionRecord(tool: "claude", id: "other", cwd: b, startedAt: nil, modified: old)
        let projects = [makeProject(path: a, name: "Same name", sessions: [older, recent]),
                        makeProject(path: b, name: "Same name", sessions: [other]),
                        makeProject(path: archiveOnly, name: "Archive", sessions: [])]
        let archive = ArchivedCodexStatistics(id: "archived", lastActivity: now, model: nil,
                                             usage: nil, prompts: 88, agentSeconds: 1_000)
        let archive2 = ArchivedCodexStatistics(id: "another-archive", lastActivity: now, model: nil,
                                              usage: nil, prompts: 99, agentSeconds: 1_000)
        let archives = [a: [archive], archiveOnly: [archive2]]
        let week = WeeklyRecapService.build(projects: projects, archivedCodex: archives, now: now)
        XCTAssertEqual(week.sessionCount, 3)
        let weekRows = WeeklyRecapSessionProject.group(week.analysis.sessions)
        XCTAssertEqual(weekRows.map(\.id), [a])
        let first = try XCTUnwrap(weekRows.first)
        XCTAssertEqual(first.sessions.map(\.record.id), ["new"])
        XCTAssertEqual(first.totals.value(.agentTime), 60)
        XCTAssertEqual(first.totals.prompts, 3)

        let month = WeeklyRecapService.build(projects: projects, archivedCodex: archives, range: .month, now: now)
        XCTAssertEqual(month.sessionCount, 5)
        let monthRows = WeeklyRecapSessionProject.group(month.analysis.sessions)
        XCTAssertEqual(monthRows.map(\.id), [a, b])
        XCTAssertEqual(monthRows.first?.sessions.map(\.record.id), ["new", "old"])
        XCTAssertEqual(monthRows.first?.totals.prompts, 5)
        XCTAssertNil(monthRows.last?.totals.value(.agentTime))
    }

    @MainActor
    func testAgentAndCostCardsStackOnNarrowContentAndRetainEmptyStates() {
        let recap = WeeklyRecapService.build(projects: [])
        func size(_ content: some View) -> CGSize {
            NSHostingView(rootView: content).fittingSize
        }
        func cards(_ width: CGFloat) -> CGSize {
            size(WeeklyRecapAgentCostCards(recap: recap, byTool: [], byProject: [], width: width))
        }
        let wide = cards(800), narrow = cards(690)
        let timeline = size(WeeklyRecapAgentTimeline(recap: recap).frame(width: 690))
        let cost = size(AICostBreakdownCard(byTool: [], byProject: []).frame(width: 690))
        let headerHeight = FizzControlHeight.compact.rawValue + 2 * FizzSpacing.panel
        XCTAssertGreaterThan(timeline.height, headerHeight)
        XCTAssertGreaterThan(cost.height, headerHeight)
        XCTAssertEqual(wide.width, 800, accuracy: 1)
        XCTAssertEqual(narrow.width, 690, accuracy: 1)
        XCTAssertGreaterThan(narrow.height, wide.height + 30)
        XCTAssertEqual(narrow.height, timeline.height + cost.height + FizzSpacing.grid, accuracy: 1)
    }

    func testLastSevenDaysAggregationSortingAndTopFiles() {
        let now = Date()
        let calendar = Calendar.current
        let endDay = calendar.startOfDay(for: now)
        let startDay = calendar.date(byAdding: .day, value: -6, to: endDay)!
        let todayKey = dayKey(now)
        let boundaryKey = dayKey(startDay)
        let oldKey = dayKey(calendar.date(byAdding: .day, value: -1, to: startDay)!)

        let projectA = makeProject(
            path: "/tmp/weekly-a",
            name: "Alpha",
            sessions: [
                SessionRecord(
                    tool: "codex",
                    id: "a1",
                    cwd: "/tmp/weekly-a",
                    startedAt: now.addingTimeInterval(-3_600),
                    modified: now.addingTimeInterval(-1_800),
                    costUSD: 0.10,
                    touchedFiles: ["src/App.swift"]
                ),
                SessionRecord(
                    tool: "claude",
                    id: "a2",
                    cwd: "/tmp/weekly-a",
                    startedAt: now.addingTimeInterval(-7_200),
                    modified: now.addingTimeInterval(-5_400),
                    costUSD: 0.20,
                    touchedFiles: [
                        "src/App.swift",
                        "/tmp/weekly-a/src/App.swift",
                        "./src/App.swift",
                        "SRC/APP.SWIFT",
                        "src/Model.swift",
                    ]
                ),
                SessionRecord(
                    tool: "codex",
                    id: "a-old",
                    cwd: "/tmp/weekly-a",
                    startedAt: now.addingTimeInterval(-9 * 24 * 60 * 60),
                    modified: now.addingTimeInterval(-8 * 24 * 60 * 60),
                    costUSD: 9,
                    touchedFiles: ["src/Old.swift"]
                ),
            ],
            weekly: [todayKey: 1, boundaryKey: 2, oldKey: 5]
        )
        let projectB = makeProject(
            path: "/tmp/weekly-b",
            name: "Beta",
            sessions: [
                SessionRecord(
                    tool: "codex",
                    id: "b1",
                    cwd: "/tmp/weekly-b",
                    startedAt: now.addingTimeInterval(-2_000),
                    modified: now.addingTimeInterval(-1_000),
                    costUSD: 0.05,
                    touchedFiles: ["lib/B.swift"]
                ),
            ],
            weekly: [todayKey: 2]
        )

        let recap = WeeklyRecapService.build(projects: [projectB, projectA], now: now)

        XCTAssertEqual(recap.activeProjects.map(\.name), ["Alpha", "Beta"])
        XCTAssertEqual(recap.sessionCount, 3)
        XCTAssertEqual(recap.changedFileCount, 3)
        XCTAssertEqual(recap.savedVersionCount, 5)
        XCTAssertEqual(recap.cost.amount ?? -1, 0.35, accuracy: 0.0001)
        XCTAssertEqual(recap.activeProjects.first?.sessionCount, 2)
        XCTAssertEqual(recap.activeProjects.first?.changedFileCount, 2)
        XCTAssertEqual(recap.topFiles.first?.path, "src/App.swift")
        XCTAssertEqual(recap.topFiles.first?.sessionCount, 2)
        XCTAssertTrue(recap.markdown.contains("Alpha"))
        XCTAssertTrue(recap.markdown.contains("存下 5 个版本"))
    }

    func testRecapShareUsesOnlyTheActivePeriodWithActivity() throws {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        let earlier = now.addingTimeInterval(-12 * 86400)
        let path = "/fixture/recap"
        let project = makeProject(path: path, name: "Studio", sessions: [
            SessionRecord(tool: "codex", id: "older", cwd: path, startedAt: earlier, modified: earlier)
        ])
        XCTAssertNil(WeeklyRecapShareData(sharing: nil))
        XCTAssertNil(WeeklyRecapShareData(sharing: WeeklyRecapService.build(projects: [project], range: .week, now: now)))
        let month = WeeklyRecapService.build(projects: [project], range: .month, now: now)
        let share = try XCTUnwrap(WeeklyRecapShareData(sharing: month))
        XCTAssertEqual(share.projects.map(\.name), ["Studio"])
        XCTAssertTrue(share.period.contains(WeeklyRecapRange.month.periodTitle))
        XCTAssertFalse(share.isProjectReport)
        XCTAssertNil(WeeklyRecapShareContent(data: share, hideProjectNames: true).series.first?.name)
    }

    func testEmptyRecapIsExplicitAndRedactsSecretsInMarkdown() {
        let empty = WeeklyRecapService.build(projects: [])
        XCTAssertFalse(empty.hasActivity)
        XCTAssertTrue(empty.markdown.contains("还没有新的 AI 对话"))

        let syntheticToken = "ghp_abcdefghijklmnopqrstuvwx"
        let caught = makeProject(
            path: "/tmp/weekly-secret",
            name: "Secret",
            sessions: [
                SessionRecord(
                    tool: "codex",
                    id: "secret-1",
                    cwd: "/tmp/weekly-secret",
                    startedAt: Date(),
                    modified: Date(),
                    touchedFiles: ["src/\(syntheticToken).swift"]
                ),
            ]
        )
        let recap = WeeklyRecapService.build(projects: [caught])
        XCTAssertFalse(recap.markdown.contains(syntheticToken))
        XCTAssertTrue(recap.markdown.contains("[已脱敏]"))
    }

    func testAlreadyBuiltRecapCopiesEnglishMarkdownButSendsOnlyFiguresToAI() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        let secret = "ghp_" + String(repeating: "x", count: 28)
        let path = "/fixture/客户资料"
        let record = SessionRecord(tool: "codex", id: "private-session", cwd: path, startedAt: nil, modified: now,
                                   lastUser: "保留我的输入", touchedFiles: ["Sources/中文-\(secret).swift"], agentTimeSeconds: 90)
        let project = makeProject(path: path, name: "客户项目", sessions: [record])
        let recap = FizzL10n.$languageOverride.withValue(.chinese) { WeeklyRecapService.build(projects: [project], now: now) }
        FizzL10n.$languageOverride.withValue(.english) {
            let text = recap.markdown(polishedSummary: "My note")
            XCTAssertTrue(text.contains("# FizzDeck weekly recap"))
            XCTAssertTrue(text.contains("1 AI session across 1 project"))
            XCTAssertTrue(text.contains("客户项目"))
            XCTAssertTrue(text.contains("Sources/中文-[redacted].swift"))
            XCTAssertTrue(text.contains("1.5 min"))
            XCTAssertTrue(text.hasSuffix("## AI summary\n\nMy note"))
            XCTAssertFalse(text.contains(secret))
            let request = WeeklyRecapFigures(recap).request
            XCTAssertTrue(request.systemPrompt.contains("English"))
            XCTAssertTrue(request.userPrompt.contains("sessions: 1"))
            for privateText in ["Sources/", "客户", "我的输入", secret, path, "private-session"] {
                XCTAssertFalse(request.userPrompt.contains(privateText))
            }
        }
    }

    func testRangesCompareDisjointNaturalDaysAcrossDaylightSaving() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12)))
        let today = calendar.startOfDay(for: now)
        let path = "/tmp/recap-ranges"
        func session(_ offset: Int, secondsAtStart: Double = 0, kind: SessionRecordKind = .conversation) -> SessionRecord {
            let date = calendar.date(byAdding: .day, value: offset, to: today)!.addingTimeInterval(secondsAtStart)
            return SessionRecord(tool: "codex", id: "\(offset):\(secondsAtStart)", cwd: path, startedAt: nil, modified: date, kind: kind)
        }
        let project = makeProject(path: path, name: "Ranges", sessions: [
            session(0), session(-6), session(-6, secondsAtStart: -1), session(-13),
            session(-13, secondsAtStart: -1), session(-29), session(-89), session(-99),
            session(0, secondsAtStart: 80_000), session(-1, kind: .workspaceSummary),
        ])

        let seven = WeeklyRecapService.build(projects: [project], now: now, calendar: calendar)
        XCTAssertEqual(seven.sessionCount, 2)
        XCTAssertEqual(seven.analysis.previous?.sessions, 2)
        XCTAssertNil(seven.analysis.trend(.sessions).change)
        XCTAssertEqual(DashboardMetrics.weeklyConversationTotals(projects: [project], now: now, calendar: calendar), seven.analysis.totals)
        XCTAssertEqual(seven.analysis.bucketStarts.count, 7)
        XCTAssertTrue(seven.analysis.bucketStarts.allSatisfy { calendar.component(.hour, from: $0) == 0 })
        XCTAssertEqual(WeeklyRecapService.build(projects: [project], range: .month, now: now, calendar: calendar).sessionCount, 6)
        XCTAssertEqual(WeeklyRecapService.build(projects: [project], range: .quarter, now: now, calendar: calendar).sessionCount, 7)
        let all = WeeklyRecapService.build(projects: [project], range: .all, now: now, calendar: calendar)
        XCTAssertEqual(all.sessionCount, 8)
        XCTAssertNil(all.analysis.previous)
        XCTAssertNil(all.analysis.trend(.sessions).change)
        XCTAssertLessThanOrEqual(all.analysis.bucketStarts.count, 45)
    }

    func testRecapHoursUseLastLocalActivityIncludingRepeatedDSTHour() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let path = "/tmp/recap-local-hours"
        let now = try XCTUnwrap(Format.isoDate("2026-11-01T20:00:00Z"))
        let start = try XCTUnwrap(Format.isoDate("2026-11-01T06:00:00Z"))
        let dates = ["2026-11-01T08:40:00Z", "2026-11-01T09:25:00Z", "2026-11-01T18:00:00Z", "2026-11-01T20:01:00Z"]
        let records = try dates.map { date in
            SessionRecord(tool: "codex", id: date, cwd: path, startedAt: start,
                          modified: try XCTUnwrap(Format.isoDate(date)))
        }
        let recap = WeeklyRecapService.build(projects: [makeProject(path: path, name: "Hours", sessions: records)], now: now, calendar: calendar)
        let hours = recap.analysis.hourlySessions
        XCTAssertEqual(hours.count, 24)
        XCTAssertEqual(hours[1], 2)
        XCTAssertEqual(hours[10], 1)
        XCTAssertEqual(hours[12], 0)
        XCTAssertEqual(hours[23], 0)
        XCTAssertEqual(hours.reduce(0, +), 3)
    }

    func testRecapWeekdayWeeklyPromptsAndRankingsUseOnlyRecordedMetrics() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        calendar.firstWeekday = 1
        let now = try XCTUnwrap(Format.isoDate("2026-12-01T02:00:00Z"))
        func session(_ id: String, _ tool: String, _ time: String, turns: Int?, model: String?, tokens: Int? = nil) throws -> SessionRecord {
            SessionRecord(tool: tool, id: id, cwd: nil, startedAt: nil, modified: try XCTUnwrap(Format.isoDate(time)),
                          model: model, usage: tokens.map { TokenUsage(totalTokens: $0) }, turnCount: turns)
        }
        let alpha = makeProject(path: "/fixture/alpha", name: "Alpha", sessions: [
            try session("1", "codex", "2026-11-29T15:59:00Z", turns: 2, model: "gpt-5.1", tokens: 100),
            try session("2", "codex", "2026-11-29T16:01:00Z", turns: nil, model: "gpt-5.1"),
        ])
        let beta = makeProject(path: "/fixture/beta", name: "Beta", sessions: [
            try session("3", "claude", "2026-11-29T16:05:00Z", turns: 5, model: nil, tokens: 10),
            try session("4", "deepseek", "2026-11-30T16:05:00Z", turns: nil, model: "deepseek-chat", tokens: 900),
        ])
        let analysis = WeeklyRecapService.build(projects: [alpha, beta], now: now, calendar: calendar).analysis
        XCTAssertEqual(analysis.weekdaySessions, [2, 1, 0, 0, 0, 0, 1])
        let sundayWeek = try XCTUnwrap(Format.isoDate("2026-11-22T16:00:00Z"))
        let mondayWeek = try XCTUnwrap(Format.isoDate("2026-11-29T16:00:00Z"))
        XCTAssertEqual(analysis.agentPromptsByWeek, [sundayWeek: ["codex": 2], mondayWeek: ["claude": 5]])
        XCTAssertEqual(WeeklyRecapRankMetric.sessions.ranked(analysis.tools).map(\.id), ["codex", "claude", "deepseek"])
        XCTAssertEqual(WeeklyRecapRankMetric.prompts.ranked(analysis.tools).map(\.id), ["claude", "codex"])
        XCTAssertEqual(WeeklyRecapRankMetric.prompts.ranked(analysis.projectRanks).map(\.name), ["Beta", "Alpha"])
        XCTAssertEqual(WeeklyRecapRankMetric.tokens.ranked(analysis.modelRanks).map(\.id), ["deepseek-chat", "gpt-5.1"])
        XCTAssertEqual(analysis.totals.prompts, 7)
    }

    func testRecapKeepsMissingMeasurementsAndCountsOnlyEvidenceInAverages() {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today)! }
        let alpha = "/tmp/recap-alpha"
        let beta = "/tmp/recap-beta"
        let logged = SessionRecord(tool: "codex", id: "a", cwd: alpha, startedAt: day(-4), modified: day(-1),
                                   usage: TokenUsage(inputTokens: 150, outputTokens: 50, totalTokens: 200), costUSD: 0.12,
                                   endedWithError: true, turnCount: 2, agentTimeSeconds: 80, testResult: .failed)
        let missing = SessionRecord(tool: "codex", id: "b", cwd: alpha, startedAt: day(-6), modified: today,
                                    costUSD: 0, durationMinutes: 1_000)
        let other = SessionRecord(tool: "opencode", id: "c", cwd: beta, startedAt: nil, modified: day(-1),
                                  agentTimeSeconds: 40, testResult: .notRun)
        let recap = WeeklyRecapService.build(projects: [
            makeProject(path: alpha, name: "Alpha", sessions: [logged, missing]),
            makeProject(path: beta, name: "Beta", sessions: [other]),
        ], now: now, calendar: calendar)
        let analysis = recap.analysis

        XCTAssertEqual(analysis.projects.map(\.id), [alpha, beta])
        XCTAssertEqual(analysis.projects[0].buckets[5]?.value(.agentTime), 80)
        XCTAssertNil(analysis.projects[0].buckets[6]?.value(.agentTime))
        XCTAssertEqual(analysis.samples(.agentTime), [nil, nil, nil, nil, nil, 120, nil])
        XCTAssertEqual(analysis.samples(.cost), [nil, nil, nil, nil, nil, 0.12, nil])
        XCTAssertEqual(RecapMetricReading(.agentTime, analysis: analysis, range: recap.range).runs, [5..<6])
        XCTAssertEqual(RecapMetricReading(.sessions, analysis: analysis, range: recap.range).runs, [0..<7])
        XCTAssertEqual(analysis.totals.value(.tokens), 200)
        XCTAssertEqual(analysis.totals.cost.unpriced, 2)
        XCTAssertEqual(analysis.totals.averageSeconds, 60)
        XCTAssertEqual(analysis.totals.averageCost, 0.12)
        XCTAssertNil(analysis.trend(.cost).change)
        XCTAssertEqual(analysis.tools.map { $0.totals.errorRate }, [0.5, 0])
        XCTAssertEqual(
            analysis.contributions(.agentTime, excluding: []).map { $0.value },
            [80, 40]
        )
        XCTAssertEqual(
            analysis.contributions(.agentTime, excluding: [alpha]).map { $0.id },
            [beta]
        )
        XCTAssertEqual(analysis.stacks(.agentTime, excluding: [alpha])[5].map(\.id), [beta])
        XCTAssertEqual(analysis.activeDays, 2)
        XCTAssertEqual(analysis.streak, 2)
        XCTAssertEqual(analysis.busiestDay?.date, day(-1))
        XCTAssertEqual(analysis.longestSession?.record.id, "a")
        XCTAssertEqual(analysis.sessions.first?.record.id, "b")
    }

    func testCurrentStreakCanEndYesterdayButStopsAtAFullInactiveDay() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let path = "/tmp/recap-streak"
        let sessions = [-1, -2, -4].map { offset in
            SessionRecord(tool: "codex", id: "\(offset)", cwd: path, startedAt: nil,
                          modified: calendar.date(byAdding: .day, value: offset, to: today)!)
        }
        func build(_ offset: Int) -> WeeklyRecapAnalysis {
            WeeklyRecapService.build(projects: [makeProject(path: path, name: "Streak", sessions: sessions)],
                                     now: calendar.date(byAdding: .day, value: offset, to: today)!, calendar: calendar).analysis
        }
        XCTAssertEqual(build(0).activeDays, 3)
        XCTAssertEqual(build(0).streak, 2)
        XCTAssertEqual(build(1).streak, 0)
        XCTAssertEqual(build(1).heatmap.last?.sessions, 0)
    }

    @MainActor
    func testPolishRequiresBothConsentsAndSendsOnlyTotalsToSelectedProvider() async throws {
        let suite = "fixture.recap.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let ledger = dir.appendingPathComponent("usage.json")
        defer { defaults.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: dir) }
        let path = "/fixture/private-folder"
        let token = "ghp_" + String(repeating: "a", count: 25)
        let session = SessionRecord(tool: "private-tool", id: "private-session", cwd: path, startedAt: nil, modified: Date(),
                                    lastUser: "private-chat", model: "private-model", touchedFiles: ["src/private-file"], lastError: token)
        let recap = WeeklyRecapService.build(projects: [makeProject(path: path, name: "private-name", sessions: [session])])
        let figures = WeeklyRecapFigures(recap)
        XCTAssertTrue(recap.markdown.contains("private-file"))
        let provider = RecapTestProvider(text: "workdir: /private/fixture\n{\"summary\":\"汇总 \(token)\"}")
        SummaryPreferences.setProviderKind(.localModel, in: defaults)
        func polish(_ consent: SummaryProviderKind?) async -> String? {
            await WeeklyRecapService.polish(figures, consentFor: consent, defaults: defaults, usageFile: ledger) { kind in
                XCTAssertEqual(kind, .localModel)
                return provider
            }
        }
        let disabled = await polish(.localModel)
        SummaryPreferences.setEnabled(true, in: defaults)
        let noGlobalConsent = await polish(.localModel)
        SummaryPreferences.setConsentAccepted(true, in: defaults)
        let noSheetConsent = await polish(nil)
        let changedProvider = await polish(.agentCLI)
        XCTAssertTrue([disabled, noGlobalConsent, noSheetConsent, changedProvider].allSatisfy { $0 == nil })
        let untouched = await provider.requests
        XCTAssertTrue(untouched.isEmpty)

        let text = await polish(.localModel)
        let requests = await provider.requests
        XCTAssertEqual(requests.count, 1)
        let request = try XCTUnwrap(requests.first)
        XCTAssertTrue(request.jsonMode)
        XCTAssertTrue(request.userPrompt.contains("未计价"))
        for forbidden in ["private-", "/fixture", "src/", token, "# FizzDeck"] {
            XCTAssertFalse((request.systemPrompt + request.userPrompt).contains(forbidden))
        }
        XCTAssertEqual(text, "汇总 [已脱敏]")
        XCTAssertTrue(recap.markdown(polishedSummary: text).contains("## AI 润色"))
        XCTAssertEqual(SelfUsageLedger.load(from: ledger).map(\.providerKind), [.localModel])

        await provider.fail()
        let fallback = await polish(.localModel)
        XCTAssertNil(fallback)
        XCTAssertEqual(recap.markdown(polishedSummary: fallback), recap.markdown)
        XCTAssertEqual(SelfUsageLedger.load(from: ledger).count, 1)
    }
}

private actor RecapTestProvider: SummaryProvider {
    var requests: [SummaryRequest] = []
    private var shouldFail = false
    let text: String
    init(text: String) { self.text = text }
    func fail() { shouldFail = true }
    func generate(_ request: SummaryRequest, config: SummaryProviderConfiguration) async throws -> SummaryResponse {
        requests.append(request)
        if shouldFail { throw SummaryProviderError.timedOut }
        return SummaryResponse(text: text, model: config.model, inputTokens: 10, outputTokens: 8, estimatedCostUSD: 0, providerLabel: "fixture")
    }
}

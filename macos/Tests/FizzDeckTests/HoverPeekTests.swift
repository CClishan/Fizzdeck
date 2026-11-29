import Foundation
import XCTest
@testable import FizzDeck

final class HoverPeekTests: XCTestCase {
    private let path = "/private/tmp/peek:project"
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    private func record(_ tool: String, _ id: String, offset: Double = 0) -> SessionRecord {
        SessionRecord(tool: tool, id: id, cwd: path, startedAt: nil, modified: date.addingTimeInterval(offset), firstUser: "Indexed request")
    }

    private func project(_ sessions: [SessionRecord] = []) -> RepoProject {
        var index = SessionSummary.empty
        index.recentSessions = sessions; index.sessionCount = sessions.count; index.lastSessionAt = sessions.map(\.modified).max()
        return RepoProject(path: path, name: "app", displayName: "App", group: "dev", recent: nil, branch: "main", lastCommit: nil,
                           dirtyCount: 2, changes: ChangeStats(tracked: 1, untracked: 1, total: 2), ahead: 0, behind: 0, weekly: [:], stacks: [], size: .empty, cleanup: .empty,
                           run: nil, sessions: index, intro: .empty, artwork: nil, test: nil, starred: false, color: nil, note: "", port: .stopped)
    }

    private func block(_ id: String, _ kind: TimelineBlock.Kind = .session) -> TimelineBlock {
        TimelineBlock(id: id, startHour: 10, durationHours: 1, projectName: "App", projectPath: path, kind: kind,
                      detail: kind == .session ? "Codex conversation" : "2 commits")
    }

    func testProjectAndBothActivityKindsShowLatestConversationGitPortAndResume() throws {
        try FizzL10n.$languageOverride.withValue(.english) {
            let older = record("codex", "same:id"), latest = record("claude", "same:id", offset: 70)
            var workspace = record("cursor", "workspace", offset: 180); workspace.kind = .workspaceSummary
            var p = project([older, workspace, latest]); p.port = .running
            p.run = RunConfig(command: "run", port: 5173, previewURL: nil)
            p.lastCommit = Commit(hash: "cafe", date: date, subject: "Commit subject, not a conversation", author: "fixture")
            let cached = SessionAISummary(sessionStableID: latest.stableID, headline: "Latest cached conversation", blockerOrNext: nil,
                                         isAIGenerated: true, generatedAt: date, fingerprint: SummaryCacheStore.sessionFingerprint(for: latest))
            let previousDay = date.addingTimeInterval(-86_400)
            let targets: [HoverPeekTarget] = [.project(path), .activity(block("s:\(path):\(older.stableID)"), day: previousDay),
                                             .activity(block("c:\(path):day", .commit), day: previousDay)]
            for target in targets {
                let peek = try XCTUnwrap(HoverPeekModel.make(target, project: p, copyMode: .pro, summaries: [latest.stableID: cached]))
                XCTAssertEqual(peek.conversationSummary, cached.headline)
                XCTAssertEqual(peek.resumeSession, latest)
                XCTAssertEqual(peek.gitStatus, "Uncommitted: 2 files")
                XCTAssertTrue(peek.portStatus.contains(":5173")); XCTAssertTrue(peek.portStatus.contains("active"))
                if case .activity(let event, _) = target { XCTAssertTrue(peek.metadata.contains(event.detail)) }
            }
            XCTAssertNil(HoverPeekModel.make(.project("/another/app"), project: p, copyMode: .pro, summaries: [:]))
        }
    }

    func testReadsOnlyMatchingLanguageIdentityAndFingerprintOtherwiseUsesIndexedText() throws {
        var r = record("codex", "id"); r.firstUser = "<environment_context>discard me</environment_context>"; r.lastUser = "Indexed request"
        let p = project([r])
        let cached = FizzL10n.$languageOverride.withValue(.english) {
            SessionAISummary(sessionStableID: r.stableID, headline: "English cache", blockerOrNext: nil, isAIGenerated: true,
                             generatedAt: date, fingerprint: SummaryCacheStore.sessionFingerprint(for: r))
        }
        func summary(_ cached: SessionAISummary) -> String? {
            HoverPeekModel.make(.project(path), project: p, copyMode: .plain, summaries: [r.stableID: cached])?.conversationSummary
        }
        FizzL10n.$languageOverride.withValue(.english) {
            XCTAssertEqual(summary(cached), "English cache")
            let stale = SessionAISummary(sessionStableID: r.stableID, headline: "Old cache", blockerOrNext: nil, isAIGenerated: true, generatedAt: date, fingerprint: "old")
            XCTAssertEqual(summary(stale), r.lastUser)
            let other = SessionAISummary(sessionStableID: "claude:id", headline: "Other chat", blockerOrNext: nil, isAIGenerated: true, generatedAt: date, fingerprint: cached.fingerprint)
            XCTAssertEqual(summary(other), r.lastUser)
        }
        FizzL10n.$languageOverride.withValue(.chinese) { XCTAssertEqual(summary(cached), r.lastUser) }
    }

    func testFallsBackToNewestResumableWithoutReplacingLatestSummary() throws {
        let older = record("codex", "earliest"), resumable = record("claude", "valid", offset: 50)
        var latest = record("cursor", "editor-id", offset: 120); latest.firstUser = "Most recent AI request"
        let badID = record("codex", "bad id", offset: 90)
        let target = HoverPeekTarget.activity(block("commit", .commit), day: date)
        func peek(_ sessions: [SessionRecord]) throws -> HoverPeekModel {
            try XCTUnwrap(HoverPeekModel.make(target, project: project(sessions), copyMode: .pro, summaries: [:]))
        }
        for sessions in [[older, latest, badID, resumable], [resumable, badID, latest, older]] {
            let model = try peek(sessions)
            XCTAssertEqual(model.conversationSummary, latest.firstUser); XCTAssertEqual(model.resumeSession, resumable)
        }
        XCTAssertNil(try peek([latest, badID]).resumeSession)
    }

    func testMissingDataIsNotACleanTreeAnActiveListenerOrAConversation() throws {
        try FizzL10n.$languageOverride.withValue(.chinese) {
            var workspace = record("codex", "workspace"); workspace.kind = .workspaceSummary
            var p = project([workspace]); p.gitLoadState = .loading
            p.lastCommit = Commit(hash: "cafecafe", date: date, subject: "只有提交", author: "fixture")
            p.run = RunConfig(command: "run", port: 4001, previewURL: nil)
            func make() throws -> HoverPeekModel { try XCTUnwrap(HoverPeekModel.make(.project(path), project: p, copyMode: .plain, summaries: [:])) }
            var peek = try make()
            XCTAssertNil(peek.conversationSummary); XCTAssertNil(peek.resumeSession)
            XCTAssertEqual(peek.gitStatus, "改动状态未知"); XCTAssertEqual(peek.portStatus, "端口未启动 · :4001")
            p.port = .noPreview
            XCTAssertEqual(try make().portStatus, "预览端口 :4001（状态未知）")
            p.run = nil; p.port = .running; p.gitLoadState = .ready
            peek = try make()
            XCTAssertEqual(peek.portStatus, "端口运行中"); XCTAssertEqual(peek.gitStatus, "有 2 个改动还没存成版本")
            p.run = RunConfig(command: "run", port: 0, previewURL: nil)
            XCTAssertEqual(try make().portStatus, "端口运行中")
        }
    }

    @MainActor func testBothCopyActionsWriteOnlyTheStandardRedactedHandoffOnActivation() throws {
        let secret = "sk-proj-" + String(repeating: "x", count: 40)
        var r = record("cursor", "not-resumable"); r.firstUser = "Review \(secret)"; r.touchedFiles = ["Example.swift"]
        var p = project([r]); p.branch = "API_TOKEN=\(secret)"
        try FizzL10n.$languageOverride.withValue(.english) {
            let expected = HandoffCardBuilder.build(project: p, copyMode: .pro).markdown
            let controller = HoverPeekController()
            let targets: [HoverPeekTarget] = [.project(path), .activity(block("commit", .commit), day: date)]
            for target in targets {
                let model = try XCTUnwrap(HoverPeekModel.make(target, project: p, copyMode: .pro, summaries: [:]))
                XCTAssertNil(model.resumeSession)
                XCTAssertEqual(model.conversationSummary, "Review [redacted]"); XCTAssertFalse(model.metadata.contains(secret))
                var writes: [String] = []
                let card = HoverPeekCard(model: model, project: p, copyMode: .pro,
                                         item: .init(source: UUID(), target: target, keyboard: false), peek: controller,
                                         writeHandoff: { writes.append($0) })
                XCTAssertTrue(writes.isEmpty)
                card.copyHandoff()
                XCTAssertEqual(writes, [expected]); XCTAssertTrue(expected.hasPrefix("# Project handoff:"))
                XCTAssertTrue(expected.contains("## Recent sessions")); XCTAssertTrue(expected.contains("Example.swift"))
                XCTAssertTrue(expected.contains("[redacted]")); XCTAssertFalse(expected.contains(secret))
            }
        }
    }

    func testCardFlipsAtViewportEdgesWithoutTakingTheSourceHitArea() {
        let window = CGRect(x: 0, y: 0, width: 920, height: 540), size = CGSize(width: 284, height: 170)
        for source in [CGRect(x: 12, y: 440, width: 215, height: 27), CGRect(x: 742, y: 8, width: 140, height: 24),
                       CGRect(x: 290, y: 240, width: 100, height: 24)] {
            for sidebar in [true, false] {
                let card = CGRect(origin: HoverPeekPlacement.origin(source: source, card: size, bounds: window, sidebar: sidebar), size: size)
                XCTAssertTrue(window.insetBy(dx: 8, dy: 8).contains(card)); XCTAssertFalse(card.intersects(source))
            }
        }
    }

    @MainActor func testDwellWaitsAndDirectActivationOrSupersedingRowCancelsOldDeadline() async throws {
        let (stream, enqueue) = AsyncStream<Wake>.makeStream(); var ticks = stream.makeAsyncIterator()
        let controller = HoverPeekController { duration in
            await withCheckedContinuation { c in enqueue.yield(Wake(duration: duration, release: { c.resume() })) }
        }
        let a = UUID(), b = UUID(), target = HoverPeekTarget.project(path)
        controller.enter(a, target: target); let first = controller.timer; let dwell = await ticks.next()
        XCTAssertEqual(dwell?.duration, .milliseconds(320)); XCTAssertNil(controller.visible)
        controller.dismiss(); dwell?.release(); await first?.value; XCTAssertNil(controller.visible)
        controller.enter(a, target: target); let stale = controller.timer; let oldWake = await ticks.next()
        controller.enter(b, target: target); let current = controller.timer; let newWake = await ticks.next()
        controller.leave(a); newWake?.release(); await current?.value; oldWake?.release(); await stale?.value
        XCTAssertEqual(controller.visible?.source, b); XCTAssertEqual(controller.visible?.keyboard, false)
    }

    @MainActor func testLeavingBeforeDwellAndCrossingGapIntoCard() async {
        let (stream, enqueue) = AsyncStream<Wake>.makeStream(); var ticks = stream.makeAsyncIterator()
        let controller = HoverPeekController { duration in
            await withCheckedContinuation { c in enqueue.yield(Wake(duration: duration, release: { c.resume() })) }
        }
        let a = UUID(), target = HoverPeekTarget.project(path)
        controller.enter(a, target: target); let aborted = controller.timer; let early = await ticks.next()
        controller.leave(a); early?.release(); await aborted?.value; XCTAssertNil(controller.visible)
        controller.enter(a, target: target); let open = controller.timer; let reveal = await ticks.next(); reveal?.release(); await open?.value
        controller.leave(a); let close = controller.timer; let gap = await ticks.next()
        controller.cardHover(a, inside: true); gap?.release(); await close?.value; XCTAssertEqual(controller.visible?.source, a)
        controller.cardFocus(a, focused: true); controller.cardHover(a, inside: false); XCTAssertEqual(controller.visible?.source, a)
        controller.cardFocus(a, focused: false); let final = controller.timer; let leave = await ticks.next(); leave?.release(); await final?.value
        XCTAssertNil(controller.visible)
    }

    @MainActor func testExplicitKeyboardPreviewSurvivesHoverAndReturnsFocusOnlyOnRequest() {
        let c = HoverPeekController(), a = UUID(), b = UUID(); var restored = 0
        c.showFromKeyboard(a, target: .project(path)) { restored += 1 }
        c.enter(b, target: .project("/b")); c.leave(b)
        XCTAssertEqual(c.visible?.source, a); XCTAssertEqual(c.visible?.keyboard, true); XCTAssertEqual(restored, 0)
        c.dismiss(returnFocus: true); c.dismiss(returnFocus: true); XCTAssertEqual(restored, 1)
        c.showFromKeyboard(a, target: .project(path)) { restored += 1 }; c.remove(a)
        XCTAssertEqual(restored, 1); XCTAssertNil(c.visible)
    }

    private struct Wake: Sendable { let duration: Duration; let release: @Sendable () -> Void }
}

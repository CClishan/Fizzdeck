import XCTest
@testable import FizzDeck

final class PricingCatalogTests: XCTestCase {
    private let usage = TokenUsage(inputTokens: 100_000, cachedInputTokens: 40_000, outputTokens: 10_000,
                                   reasoningOutputTokens: 2_000, totalTokens: 110_000)

    func testExactModelsUseTheirOwnRates() throws {
        for (model, usd) in [
            ("gpt-5.2-codex", 0.252), ("openai/gpt-5.4-2026-03-05", 0.31),
            (" OPENAI/GPT-5.4-MINI-2026-03-17 ", 0.093), ("gpt-4.1-mini", 0.044),
            ("gpt-4o-mini", 0.018), ("gpt-6-astra", 1.14), ("gpt-6.1-sol", 0.224),
            ("anthropic/claude-opus-5-5", 0.448), ("claude-opus-4-5-20251101", 0.57),
            ("gemini-4-neon-high", 0.336), ("gemini-4-hydrogen-high", 0.168),
            ("our-free-model/gemini/gemini-3.8-flash", 0.0855), ("xai/grok-4.7-latest", 0.2),
        ] {
            XCTAssertEqual(try XCTUnwrap(PricingCatalog.estimate(model: model, usage: usage), model),
                           usd, accuracy: 1e-9, model)
        }
    }

    func testVerifiedDeepSeekRoutesUseTheOfficialPeakReference() throws {
        for model in ["deepseek-flash", "deepseek/deepseek-v4-flash", "deepseek-v4.1-flash-1017",
                      "opencode-go/deepseek-v4.1-flash", "tokeplus-ds/deepseek/deepseek-v4.1-flash-1017"] {
            XCTAssertEqual(try XCTUnwrap(PricingCatalog.estimate(model: model, usage: usage), model),
                           0.03024, accuracy: 1e-9)
        }
        XCTAssertEqual(try XCTUnwrap(PricingCatalog.estimate(model: "deepseek-v4-pro", usage: usage)),
                       0.12056, accuracy: 1e-9)
    }

    func testOpaqueRoutesAndUnverifiedVariantsStayUnpriced() {
        for model in ["auto/gpt-6.1-sol", "agentrouter/gpt-6.1-sol", "65535-space/gpt-6.1-sol",
                      "auto/deepseek-v4.1-flash", "workbuddy-ai/hy4flash-free", "custom/gpt-5.4",
                      "openai/deepseek-flash", "gemini-4-hydrogen-tiered-high", "gpt-5.4-future",
                      "claude-opus-5-6", "grok-4.7-fast", "gemini-3.8-flash-tts"] {
            XCTAssertNil(PricingCatalog.estimate(model: model, usage: usage), model)
        }
    }

    func testPartialUsageAndUnknownTiersStayUnpriced() throws {
        XCTAssertNil(PricingCatalog.estimate(model: "grok-4.7", usage: .init(totalTokens: 250_000)))
        let shortGrok = TokenUsage(inputTokens: 199_999, outputTokens: 1, totalTokens: 200_000)
        let ambiguousGrok = TokenUsage(inputTokens: 200_000, outputTokens: 1, totalTokens: 200_001)
        XCTAssertNotNil(PricingCatalog.estimate(model: "grok-4.7", usage: shortGrok))
        XCTAssertNil(PricingCatalog.estimate(model: "grok-4.7", usage: ambiguousGrok))
        let standardGPT = TokenUsage(inputTokens: 272_000, totalTokens: 272_000)
        let ambiguousGPT = TokenUsage(inputTokens: 272_001, totalTokens: 272_001)
        XCTAssertNotNil(PricingCatalog.estimate(model: "gpt-6-astra", usage: standardGPT))
        XCTAssertNil(PricingCatalog.estimate(model: "gpt-6-astra", usage: ambiguousGPT))

        var cacheWrite = usage
        cacheWrite.cacheWriteInputTokens = 1_000
        cacheWrite.totalTokens += 1_000
        XCTAssertNil(PricingCatalog.estimate(model: "claude-opus-5-5", usage: cacheWrite))
        XCTAssertNil(PricingCatalog.estimate(model: "gpt-5.4-pro", usage: usage))
    }

    func testCoverageExplainsUnpricedRowsAndRetainsSourceAmounts() throws {
        let now = Date()
        let unresolved = SessionRecord(tool: "codex", id: "route", cwd: nil, startedAt: nil, modified: now,
                                       model: "auto/gpt-6.1-sol", usage: usage)
        var total = SessionCostTotal()
        total.add(unresolved, countZeroAsUnpriced: true)
        var empty = unresolved
        empty.usage = nil
        total.add(empty, countZeroAsUnpriced: true)
        var noModel = unresolved
        noModel.model = nil
        var archived = SessionCostTotal()
        archived.add(noModel, countZeroAsUnpriced: true)
        total.add(archived)

        var source = unresolved
        source.costUSD = 0
        source.costIsEstimate = false
        total.add(source, countZeroAsUnpriced: true)
        source.costUSD = 1.25
        total.add(source, countZeroAsUnpriced: true)

        XCTAssertEqual(total.unpriced, 3)
        XCTAssertEqual(total.unpricedReasons, [.unresolvedRoute: 1, .missingUsage: 1, .missingModel: 1])
        XCTAssertEqual(total.priced, 2)
        XCTAssertEqual(try XCTUnwrap(total.amount), 1.25, accuracy: 1e-9)
    }

    func testClaudeAndGeminiLogCountersDoNotUnderbillOrDoubleCount() throws {
        var claude = usage
        claude.inputTokens -= claude.cachedInputTokens
        XCTAssertEqual(try XCTUnwrap(PricingCatalog.estimate(model: "claude-opus-5-5", usage: claude, tool: "claude")),
                       0.448, accuracy: 1e-9)
        var gemini = usage
        gemini.outputTokens -= gemini.reasoningOutputTokens
        XCTAssertEqual(try XCTUnwrap(PricingCatalog.estimate(model: "gemini-3.8-flash", usage: gemini, tool: "gemini")),
                       0.0855, accuracy: 1e-9)
    }

    func testClaudeSourceZeroWinsOverAnEstimate() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("FizzDeckPricing-\(UUID())")
        defer { try? FileManager.default.removeItem(at: home) }
        let project = home.appendingPathComponent(".claude/projects/-tmp-demo")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        for (id, amount) in [("zero", "0"), ("boolean", "false")] {
            try """
            {"type":"user","cwd":"/tmp/demo","message":{"role":"user","content":"hello"}}
            {"type":"assistant","message":{"model":"claude-opus-5-5","usage":{"input_tokens":1000,"output_tokens":100}}}
            {"type":"cost-state","totalCostUSD":\(amount),"hasUnknownModelCost":false}
            """.write(to: project.appendingPathComponent("\(id).jsonl"), atomically: true, encoding: .utf8)
        }
        let records = SessionIndex.build(homeDirectory: home, cacheFile: nil, excludedCwd: nil)
        let zero = try XCTUnwrap(records.first { $0.id == "zero" })
        let boolean = try XCTUnwrap(records.first { $0.id == "boolean" })
        XCTAssertEqual(zero.costUSD, 0)
        XCTAssertEqual(zero.costIsEstimate, false)
        XCTAssertEqual(zero.usage?.totalTokens, 1100)
        var recap = WeeklyRecapTotals()
        recap.add(zero)
        XCTAssertEqual(recap.cost.amount, 0)
        XCTAssertEqual(recap.cost.unpriced, 0)
        XCTAssertEqual(boolean.costIsEstimate, true)
        XCTAssertEqual(try XCTUnwrap(boolean.costUSD), 0.006, accuracy: 1e-9)
    }

    func testWarmIndexRepricesLegacyEstimatesWithoutRewritingCache() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("FizzDeckPricing-\(UUID())")
        defer { try? FileManager.default.removeItem(at: home) }
        let sessions = home.appendingPathComponent(".codex/sessions")
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        for (id, model) in [("reprice", "gpt-5.4"), ("opaque", "auto/gpt-6.1-sol"), ("recorded", "gpt-5.4")] {
            try """
            {"timestamp":"2026-12-01T00:00:00Z","type":"session_meta","payload":{"id":"\(id)","cwd":"/tmp/demo"}}
            {"timestamp":"2026-12-01T00:00:01Z","type":"turn_context","payload":{"model":"\(model)"}}
            {"timestamp":"2026-12-01T00:00:02Z","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":10000,"cached_input_tokens":5000,"output_tokens":10000,"total_tokens":20000}}}}
            """.write(to: sessions.appendingPathComponent("rollout-\(id).jsonl"), atomically: true, encoding: .utf8)
        }

        let cache = home.appendingPathComponent("session-cache.json")
        XCTAssertEqual(SessionIndex.build(homeDirectory: home, cacheFile: cache, excludedCwd: nil).count, 3)
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: cache)) as? [String: Any])
        let entries = try XCTUnwrap(payload["entries"] as? [String: [String: Any]])
        payload["entries"] = try entries.mapValues { entry in
            var entry = entry
            var record = try XCTUnwrap(entry["record"] as? [String: Any])
            let recorded = record["id"] as? String == "recorded"
            record["costUSD"] = recorded ? 0.0 : 9.0
            record["costIsEstimate"] = !recorded
            entry["record"] = record
            return entry
        }
        let legacy = try JSONSerialization.data(withJSONObject: payload)
        try legacy.write(to: cache)

        let records = SessionIndex.build(homeDirectory: home, cacheFile: cache, excludedCwd: nil)
        let repriced = try XCTUnwrap(records.first { $0.id == "reprice" })
        let opaque = try XCTUnwrap(records.first { $0.id == "opaque" })
        let recorded = try XCTUnwrap(records.first { $0.id == "recorded" })
        XCTAssertEqual(try XCTUnwrap(repriced.costUSD), 0.16375, accuracy: 1e-9)
        XCTAssertEqual(repriced.costIsEstimate, true)
        XCTAssertNil(opaque.costUSD)
        XCTAssertNil(opaque.costIsEstimate)
        XCTAssertEqual(recorded.costUSD, 0)
        XCTAssertEqual(recorded.costIsEstimate, false)
        XCTAssertEqual(try Data(contentsOf: cache), legacy)
    }
}

import Foundation
import XCTest
@testable import FizzDeck

final class MagpiePricingTests: XCTestCase {
    private let parent = "024dfdc8-fef6-4173-b992-dda08a507aba"
    private let child = "89e29452-31de-4446-8d7f-a8a6de430117"
    private let usage = TokenUsage(inputTokens: 1_400, cachedInputTokens: 700, outputTokens: 27, totalTokens: 1_427)

    private func record(_ id: String, usage: TokenUsage) -> SessionRecord {
        SessionRecord(tool: "codex", id: id, cwd: nil, startedAt: nil, modified: Date(), model: "auto/gpt-6.1-sol", usage: usage)
    }

    private func rows(access: String = "api", priced: Bool = true) throws -> [MagpiePricing.Request] {
        try JSONDecoder().decode([MagpiePricing.Request].self, from: Data("""
        [
          {"agent":"codex","native_session":"\(parent)","subagent":"\(child)","response_id":"resp-a","served":"gpt-6.2-sol",
           "access":"\(access)","priced":\(priced),"status":200,"in":400,"out":17,"cache_read":500,"cache_write":100,"cost":0.04},
          {"agent":"codex","native_session":"\(parent)","subagent":"\(child)","response_id":"resp-b","served":"gpt-6.2-astra",
           "access":"\(access)","priced":\(priced),"status":200,"in":200,"out":10,"cache_read":200,"cost":0.06}
        ]
        """.utf8))
    }

    func testNormalizesCacheWriteAndNeverChargesParentForAChild() async throws {
        let childTarget = try XCTUnwrap(MagpiePricing.Target(record: record(child, usage: usage)))
        let parentTarget = try XCTUnwrap(MagpiePricing.Target(record: record(parent, usage: usage)))
        let requests = try rows()
        let replay = MagpiePricing.Page(offset: 0, total: 3, rows: requests + [requests[0]])
        let childMatch = try await MagpiePricing.reconcile(childTarget) { _ in replay }
        let parentMatch = try await MagpiePricing.reconcile(parentTarget) { _ in replay }
        let match = try XCTUnwrap(childMatch)
        XCTAssertEqual(match.receipt.amount, .api(0.1))
        XCTAssertEqual(match.requestIDs, ["resp-a", "resp-b"])
        XCTAssertNil(parentMatch)
    }

    func testRequiresCompletePagesAndRecordedUsage() async throws {
        let target = try XCTUnwrap(MagpiePricing.Target(record: record(child, usage: usage)))
        let requests = try rows()
        let truncated = try await MagpiePricing.reconcile(target) { _ in .init(offset: 0, total: 3, rows: requests) }
        let usageMismatch = try await MagpiePricing.reconcile(target) { _ in .init(offset: 0, total: 1, rows: [requests[0]]) }
        let unpriced = try rows(priced: false)
        let partialBilling = try await MagpiePricing.reconcile(target) { _ in .init(offset: 0, total: 2, rows: unpriced) }
        XCTAssertNil(truncated)
        XCTAssertNil(usageMismatch)
        XCTAssertNil(partialBilling)
    }

    func testSubscriptionIsNotAPISpendAndStaleCacheDoesNotApply() async throws {
        let session = record(child, usage: usage)
        let target = try XCTUnwrap(MagpiePricing.Target(record: session))
        let requests = try rows(access: "subscription")
        let matched = try await MagpiePricing.reconcile(target) { _ in .init(offset: 0, total: 2, rows: requests) }
        let match = try XCTUnwrap(matched)
        XCTAssertEqual(match.receipt.amount, .subscription)
        let cache = MagpiePricing.Cache(version: 1, receipts: [child: match.receipt])
        var totals = WeeklyRecapTotals()
        totals.add(session, magpie: cache.amount(for: session))
        XCTAssertNil(totals.cost.amount)
        XCTAssertEqual(totals.cost.subscription, 1)
        XCTAssertEqual(totals.cost.unpriced, 0)

        var changed = session
        changed.usage?.outputTokens += 1
        XCTAssertNil(cache.amount(for: changed))
        changed = session
        changed.costUSD = 0
        changed.costIsEstimate = false
        totals.add(changed, magpie: .api(12))
        XCTAssertEqual(totals.cost.amount, 0)
        XCTAssertEqual(totals.cost.magpiePriced, 0)
    }
}

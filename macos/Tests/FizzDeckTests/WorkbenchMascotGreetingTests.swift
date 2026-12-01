import XCTest
@testable import FizzDeck

final class WorkbenchMascotGreetingTests: XCTestCase {
    func testExpressionFollowsAIThenAttentionThenReady() {
        XCTAssertEqual(WorkbenchMascotGreeting.expression(activeAICount: 2, needsAttention: true), .looking)
        XCTAssertEqual(WorkbenchMascotGreeting.expression(activeAICount: 0, needsAttention: true), .needsAttention)
        XCTAssertEqual(WorkbenchMascotGreeting.expression(activeAICount: 0, needsAttention: false), .ready)
    }

    func testGazeLooksTowardTheHoveredSideAndRestsAtCenter() {
        let left = WorkbenchMascotGaze.trackingCard(machineMidY: 200, cardMidY: 140, span: 160, leading: true)
        let right = WorkbenchMascotGaze.trackingCard(machineMidY: 200, cardMidY: 260, span: 160, leading: false)
        XCTAssertEqual(left.x, -0.65, accuracy: 0.001)
        XCTAssertEqual(right.x, 0.65, accuracy: 0.001)
        XCTAssertGreaterThan(left.y, 0)
        XCTAssertLessThan(right.y, 0)
        XCTAssertEqual(WorkbenchMascotGaze.rest, WorkbenchMascotGaze(x: 0, y: 0))
        let extreme = WorkbenchMascotGaze.tracking(leading: false, relativeY: 4)
        XCTAssertEqual(extreme.y, 0.55, accuracy: 0.001)
    }

    func testScriptLeadsWithTheLiveStatus() {
        FizzL10n.$languageOverride.withValue(.chinese) {
            let running = WorkbenchMascotGreeting.script(activeAICount: 2, attentionCount: 4, hour: 15)
            XCTAssertEqual(running.first, "有 2 个项目正在跑 AI 对话")
            XCTAssertGreaterThan(running.count, 1)

            let waiting = WorkbenchMascotGreeting.script(activeAICount: 0, attentionCount: 3, hour: 9)
            XCTAssertEqual(waiting.first, "有 3 项待处理，右边可以直接看")
            XCTAssertTrue(waiting.contains { $0.contains("早") })

            let calm = WorkbenchMascotGreeting.script(activeAICount: 0, attentionCount: 0, hour: 19)
            XCTAssertEqual(calm.first, "全部状态良好，今天先推哪个项目？")
            XCTAssertTrue(calm.contains { $0.contains("晚上") })
        }
    }
}

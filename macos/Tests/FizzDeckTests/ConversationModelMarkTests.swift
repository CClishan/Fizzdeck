import AppKit
import SwiftUI
import XCTest
@testable import FizzDeck

final class ConversationModelMarkTests: XCTestCase {
    func testRoutingPrefixesDoNotDetermineTheMark() {
        let cases: [(String?, ConversationModelMark?)] = [
            ("auto/gpt-6.1-sol", .openAI),
            ("openai/o3-mini", .openAI),
            (" US.ANTHROPIC.CLAUDE-SONNET-4-5:0 ", .claude),
            ("google/gemini-2.5-pro", .gemini),
            ("tokeplus-ds/deepseek/deepseek-v4.1-flash-1017", .deepSeek),
            ("deepseek/qwen/Qwen4-Max", .qwen),
            ("tokeplus-ds/moonshot-ai/kimi-k3.1-pro", .kimi),
            ("tokeplus-ds/z-ai/glm-5.3-flashx", .glm),
            ("openrouter/x-ai/grok-4", .grok),
            ("minimax/minimax-m2.5", .minimax),
            ("mistralai/codestral-2508", .mistral),
            ("meta-llama/Llama-4-Scout:free", .llama),
            ("doubao-pro-32k", .doubao),
            ("openai/private-alias", nil),
            ("codex/claudette", nil),
            ("auto", nil),
            (nil, nil),
        ]
        for (model, expected) in cases {
            XCTAssertEqual(ConversationModelMark(model: model), expected, model ?? "Unrecorded model")
        }
    }

    func testConversationMarkUsesTheRecordedModelBeforeTheAgent() {
        XCTAssertEqual(ConversationModelMark(model: "gateway/deepseek-v4", tool: .codex), .deepSeek)
        XCTAssertEqual(ConversationModelMark(model: nil, tool: .claude), .claude)
        XCTAssertEqual(ConversationModelMark(model: "private-alias", tool: .codex), .codex)
        XCTAssertEqual(ConversationModelMark(model: "gemini-3", tool: .opencode), .gemini)
        XCTAssertEqual(ConversationModelMark(model: "openai/private-alias", tool: .opencode), .opencode)
        XCTAssertNil(ConversationModelMark(model: nil, tool: nil))
        for agent in DetectedTool.allCases { XCTAssertNotNil(ConversationModelMark(model: nil, tool: agent), agent.title) }
    }

    @MainActor func testAllBundledMarksRenderAsVisibleShapes() throws {
        for mark in ConversationModelMark.allCases {
            let image = try XCTUnwrap(mark.image, mark.rawValue)
            let renderer = ImageRenderer(content: Image(nsImage: image).resizable().scaledToFit().frame(width: 24, height: 24))
            renderer.scale = 2
            let pixels = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage, mark.rawValue))
            var visible = 0
            for y in 0..<pixels.pixelsHigh {
                for x in 0..<pixels.pixelsWide where (pixels.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.4 {
                    visible += 1
                }
            }
            // Decoding an image is not enough: some vector variants draw only a point in AppKit.
            XCTAssertGreaterThan(visible, pixels.pixelsWide * pixels.pixelsHigh / 20, mark.rawValue)
            XCTAssertLessThan(visible, pixels.pixelsWide * pixels.pixelsHigh * 9 / 10, mark.rawValue)
        }
    }
}

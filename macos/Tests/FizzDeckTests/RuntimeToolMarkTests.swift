import AppKit
import SwiftUI
import XCTest
@testable import FizzDeck

final class RuntimeToolMarkTests: XCTestCase {
    @MainActor func testEnvironmentMarksRenderAtBadgeSize() throws {
        let ids = ["git", "node", "python", "npm", "pnpm", "yarn", "bun", "deno", "uv", "pipx",
                   "go", "rustc", "cargo", "ruby", "swift", "java", "docker", "brew", "xcode"]
        for id in ids {
            let image = try XCTUnwrap(RuntimeToolMark.image(for: id), id)
            let renderer = ImageRenderer(content: Image(nsImage: image).resizable().renderingMode(.template)
                .scaledToFit().frame(width: 13, height: 13).foregroundStyle(.black))
            renderer.scale = 2
            let pixels = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage, id))
            var visible = 0
            for y in 0..<pixels.pixelsHigh {
                for x in 0..<pixels.pixelsWide where (pixels.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.4 {
                    visible += 1
                }
            }
            // Catch blank renders and fully opaque tiles; uv legitimately fills most of the canvas.
            let area = pixels.pixelsWide * pixels.pixelsHigh
            XCTAssertGreaterThan(visible, area / 20, id)
            XCTAssertLessThan(visible, area, id)
        }
        XCTAssertNil(RuntimeToolMark.image(for: "unknown-tool"))
    }
}

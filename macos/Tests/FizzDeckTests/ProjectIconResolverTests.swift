import Foundation
import XCTest
@testable import FizzDeck

final class ProjectIconResolverTests: XCTestCase {
    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("fizzdeck-icon-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func writeSVG(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let svg = ##"<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><rect width="32" height="32" fill="#222"/></svg>"##
        try svg.write(to: url, atomically: true, encoding: .utf8)
    }

    func testReadsLocalLinkIconFromIndexHTML() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try writeSVG(to: root.appendingPathComponent("brand.svg"))
        try #"<html><head><link rel="shortcut icon" href="/brand.svg?rev=2"></head></html>"#
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        XCTAssertEqual(ProjectIconResolver.find(in: root), root.appendingPathComponent("brand.svg").path)
    }

    func testResolvesRelativeLinkInsidePublicDirectory() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try writeSVG(to: root.appendingPathComponent("public/icons/app.svg"))
        try #"<link rel="icon" href="icons/app.svg">"#
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        XCTAssertEqual(ProjectIconResolver.find(in: root), root.appendingPathComponent("public/icons/app.svg").path)
    }

    func testResolvesRootRelativeLinkInsidePublicDirectory() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try writeSVG(to: root.appendingPathComponent("public/brand.svg"))
        try #"<link rel="icon" href="/brand.svg">"#
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)

        XCTAssertEqual(ProjectIconResolver.find(in: root), root.appendingPathComponent("public/brand.svg").path)
    }

    func testFixedFaviconCandidatesKeepTheirPriority() throws {
        let root = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try writeSVG(to: root.appendingPathComponent("favicon.svg"))
        try writeSVG(to: root.appendingPathComponent("public/favicon.svg"))
        try writeSVG(to: root.appendingPathComponent("public/icon.svg"))

        XCTAssertEqual(ProjectIconResolver.find(in: root), root.appendingPathComponent("public/favicon.svg").path)
    }

    func testRejectsTraversalAndMissingLocalPaths() throws {
        let root = try makeDirectory()
        let outside = root.deletingLastPathComponent().appendingPathComponent("outside-\(UUID().uuidString).svg")
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: outside)
        }
        try writeSVG(to: outside)
        try "<link rel=\"icon\" href=\"../\(outside.lastPathComponent)\">"
            .write(to: root.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("public"),
            withIntermediateDirectories: true
        )
        try "<link rel=\"icon\" href=\"https://example.com/favicon.ico\">"
            .write(to: root.appendingPathComponent("public/index.html"), atomically: true, encoding: .utf8)

        XCTAssertNil(ProjectIconResolver.find(in: root))
    }

    func testMonogramHandlesChineseEnglishAndSeparators() {
        XCTAssertEqual(ProjectIdentityIcon.monogram(for: "repo-dashboard"), "RD")
        XCTAssertEqual(ProjectIdentityIcon.monogram(for: "TapinChina"), "TA")
        XCTAssertEqual(ProjectIdentityIcon.monogram(for: "pixloading"), "PI")
        XCTAssertEqual(ProjectIdentityIcon.monogram(for: "放映室"), "放")
        XCTAssertEqual(ProjectIdentityIcon.monogram(for: "  "), "?")
    }
}

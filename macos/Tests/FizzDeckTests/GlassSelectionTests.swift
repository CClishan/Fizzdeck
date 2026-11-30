import AppKit
import SwiftUI
import XCTest
@testable import FizzDeck

final class GlassSelectionTests: XCTestCase {
    func testDetailArrowsFollowMenuOrderAndModifiedKeysPassThrough() {
        for tab in ProjectTab.allCases {
            func target(_ key: KeyEquivalent, _ modifiers: EventModifiers = []) -> ProjectTab? {
                FizzSegmentKeyboard.target(for: key, modifiers: modifiers, focused: tab,
                                           items: ProjectTab.allCases, direction: .leftToRight)
            }
            XCTAssertEqual(target(.leftArrow), tab.adjacent(forward: false))
            XCTAssertEqual(target(.rightArrow), tab.adjacent(forward: true))
            XCTAssertEqual(target(.space), tab)
            XCTAssertEqual(target(.return), tab)
            XCTAssertNil(target(.tab))
            for modifiers: EventModifiers in [[.option, .command], .command, .control, .option, .shift] {
                for key: KeyEquivalent in [.leftArrow, .rightArrow, .space, .return] {
                    XCTAssertNil(target(key, modifiers))
                }
            }
        }
    }

    func testRangeMetricAndOptionalAllUseOnlyAvailableSegments() {
        XCTAssertEqual(FizzSegmentKeyboard.target(for: .rightArrow, modifiers: [], focused: .all,
            items: WeeklyRecapRange.allCases, direction: .leftToRight), .week)
        XCTAssertEqual(FizzSegmentKeyboard.target(for: .rightArrow, modifiers: [], focused: .agentTime,
            items: WeeklyRecapMetric.chartMetrics, direction: .rightToLeft), .sessions)
        XCTAssertEqual(FizzSegmentKeyboard.target(for: .space, modifiers: [], focused: .sessions,
            items: WeeklyRecapMetric.chartMetrics, direction: .leftToRight), .sessions)
        XCTAssertNil(FizzSegmentKeyboard.target(for: .space, modifiers: [], focused: WeeklyRecapMetric.sessions,
            items: [.cost, .tokens], direction: .leftToRight))
        XCTAssertNil(FizzSegmentKeyboard.target(for: .rightArrow, modifiers: [], focused: 0, items: [], direction: .leftToRight))
        XCTAssertEqual(FizzSegmentKeyboard.target(for: .leftArrow, modifiers: [], focused: 0, items: [0], direction: .leftToRight), 0)
        let all: String?? = FizzSegmentKeyboard.target(for: .leftArrow, modifiers: [], focused: "changes",
            items: [nil, "changes"], direction: .leftToRight)
        XCTAssertEqual(all, .some(nil), "The optional All segment is a target, distinct from an unhandled key")
    }

    func testReducedMotionDropsBothGeometryMatchingAndLayoutAnimation() {
        let regular = FizzSelectionMotion(reduceMotion: false), reduced = FizzSelectionMotion(reduceMotion: true)
        XCTAssertEqual(regular.matchedID("island"), "island")
        XCTAssertEqual(regular.layoutAnimation, FizzMotion.morph)
        XCTAssertNil(reduced.matchedID("island"))
        XCTAssertNil(reduced.layoutAnimation)
        XCTAssertEqual(reduced.glassAnimation, FizzMotion.panel)
    }

    @MainActor func testSegmentAXPressUpdatesBindingAndOnlyOneButtonIsSelected() throws {
        let state = FixtureState()
        let host = host(FizzSegmentedCapsule(items: ProjectTab.allCases, selection: Binding(
            get: { state.tab }, set: { state.tab = $0 }
        ), height: .compact) { item, _ in Text(verbatim: item.rawValue) })
        func buttons() -> [AXNode] { tree(host).filter { $0.role == .button } }
        XCTAssertEqual(buttons().count, 4)
        XCTAssertEqual(buttons().filter(\.selected).map(\.name), ["progress"])
        XCTAssertTrue(try XCTUnwrap(buttons().first { $0.name == "version" }).press())
        XCTAssertEqual(state.tab, .version)
        XCTAssertEqual(buttons().filter(\.selected).map(\.name), ["version"])
        state.tab = .info
        XCTAssertEqual(buttons().filter(\.selected).map(\.name), ["info"])
    }

    @MainActor func testIslandAXEnterRescanAndExitInBothLanguagesAndMotionModes() throws {
        for language: FizzLanguage in [.chinese, .english] {
            try FizzL10n.$languageOverride.withValue(language) {
                for motion: FizzSelectionMotion in [.morph, .fade] {
                    let state = FixtureState(), host = host(IslandFixture(state: state, motion: motion))
                    let select = FizzL10n.text("批量选择项目", "Select projects")
                    let done = FizzL10n.text("完成选择", "Finish selecting projects")
                    let rescan = FizzL10n.text("重新扫描", "Rescan")
                    let more = FizzL10n.text("更多批量操作", "More actions for selected projects")
                    @MainActor func nodes(_ name: String) -> [AXNode] { tree(host).filter { $0.name == name } }
                    let collapsed = host.fittingSize
                    XCTAssertTrue(nodes(rescan).isEmpty)
                    XCTAssertTrue(nodes(more).isEmpty)
                    XCTAssertTrue(try XCTUnwrap(nodes(select).first).press())
                    XCTAssertTrue(state.selecting)
                    XCTAssertEqual(nodes(done).count, 1)
                    XCTAssertTrue(try XCTUnwrap(nodes(more).first).enabled)
                    XCTAssertFalse(try XCTUnwrap(nodes(rescan).first).enabled)
                    state.count = 3
                    let button = try XCTUnwrap(nodes(rescan).first)
                    XCTAssertTrue(button.enabled)
                    XCTAssertTrue(button.press())
                    XCTAssertEqual(state.rescans, 1)
                    state.scanning = true
                    XCTAssertFalse(try XCTUnwrap(nodes(rescan).first).enabled)
                    state.scanning = false
                    state.running = true
                    XCTAssertFalse(try XCTUnwrap(nodes(FizzL10n.text("扫描中…", "Scanning…")).first).enabled)
                    let expanded = host.fittingSize
                    XCTAssertGreaterThan(expanded.width, collapsed.width)
                    XCTAssertEqual(expanded.height, collapsed.height, accuracy: 1)
                    XCTAssertTrue(try XCTUnwrap(nodes(done).first).press())
                    XCTAssertFalse(state.selecting)
                    XCTAssertTrue(nodes(rescan).isEmpty)
                    XCTAssertTrue(nodes(more).isEmpty)
                    XCTAssertEqual(nodes(select).count, 1)
                    XCTAssertEqual(host.fittingSize.width, collapsed.width, accuracy: 1)
                }
            }
        }
    }
}

@MainActor @Observable private final class FixtureState {
    var tab = ProjectTab.progress
    var selecting = false
    var scanning = false
    var running = false
    var count = 0
    var rescans = 0
}

private struct IslandFixture: View {
    let state: FixtureState
    let motion: FizzSelectionMotion

    var body: some View {
        LibrarySelectionIsland(
            selecting: state.selecting, motion: motion, selectedCount: state.count,
            hasVisibleProjects: state.count > 0, allVisibleSelected: false, allSelectedStarred: false,
            batchRunning: state.running, isScanning: state.scanning, knownGroups: [],
            onToggleMode: { state.selecting.toggle() }, onStar: { _ in }, onGroup: { _ in }, onFetch: {},
            onCopyCleanup: {}, onRescan: { state.rescans += 1 }, onToggleSelectAll: {}, onClear: {}
        )
    }
}

// Enable the AX provider only on this view. No NSWindow, active app, or system accessibility setting is needed.
@MainActor private func host(_ content: some View) -> NSView {
    let host = NSHostingView(rootView: content.environment(\.accessibilityEnabled, true))
    host.setFrameSize(host.fittingSize)
    XCTAssertNil(host.window)
    return host
}

@MainActor private func tree(_ host: NSView) -> [AXNode] {
    host.setFrameSize(host.fittingSize)
    host.layoutSubtreeIfNeeded()
    host.displayIfNeeded()
    func children(_ object: AnyObject) -> [AXNode] {
        [AXNode(object)] + (object.accessibilityChildren?() ?? []).flatMap { children($0 as AnyObject) }
    }
    return children(host)
}

@MainActor private struct AXNode {
    let object: AnyObject
    init(_ object: AnyObject) { self.object = object }
    var role: NSAccessibility.Role? { object.accessibilityRole?() }
    var selected: Bool { object.isAccessibilitySelected?() == true }
    var enabled: Bool { object.isAccessibilityEnabled?() == true }
    func press() -> Bool { object.accessibilityPerformPress?() == true }
    var name: String {
        // SwiftUI may return an attributed title from AppKit's NSString selector.
        guard let node = object as? NSObject else { return "" }
        for selector in [#selector(NSAccessibilityProtocol.accessibilityLabel), #selector(NSAccessibilityProtocol.accessibilityTitle)] {
            guard node.responds(to: selector), let raw = node.perform(selector)?.takeUnretainedValue() else { continue }
            if let text = (raw as? NSAttributedString)?.string ?? (raw as? String), !text.isEmpty { return text }
        }
        return ""
    }
}

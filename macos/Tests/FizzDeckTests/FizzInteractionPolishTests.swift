import AppKit
import Observation
import SwiftUI
import XCTest
@testable import FizzDeck

final class FizzInteractionPolishTests: ChineseInterfaceTestCase {
    func testPlainModeExplainsToolsAndProModeStaysQuiet() {
        XCTAssertTrue(DoctorToolChipInteraction.explains(.plain))
        XCTAssertFalse(DoctorToolChipInteraction.explains(.pro))
        XCTAssertEqual(
            DoctorToolChipInteraction.help(mode: .plain, title: "Git", path: "/usr/bin/git", status: "2.39"),
            "了解 Git"
        )
        XCTAssertEqual(
            DoctorToolChipInteraction.help(mode: .pro, title: "Git", path: "/usr/bin/git", status: "2.39"),
            "/usr/bin/git"
        )
        XCTAssertEqual(
            DoctorToolChipInteraction.help(mode: .pro, title: "Git", path: nil, status: "未检测到"),
            "未检测到"
        )
        XCTAssertFalse(DoctorToolChipInteraction.keepsDetailsOpen(true, after: .pro))
        XCTAssertTrue(DoctorToolChipInteraction.keepsDetailsOpen(true, after: .plain))
        XCTAssertFalse(DoctorToolChipInteraction.keepsDetailsOpen(false, after: .plain))
    }

    @MainActor func testKeyboardNavigationShowsTheRingUntilTheMouseGoesDown() throws {
        let focus = FizzFocusVisibility(monitorsEvents: false)
        XCTAssertFalse(focus.showsKeyboardRing)
        focus.apply(.otherKey)
        XCTAssertFalse(focus.showsKeyboardRing)
        focus.apply(.keyboardNavigation)
        XCTAssertTrue(focus.showsKeyboardRing)
        focus.apply(.mouseDown)
        XCTAssertFalse(focus.showsKeyboardRing)

        let tab = try XCTUnwrap(Self.keyEvent(keyCode: 48, characters: "\t"))
        XCTAssertEqual(FizzFocusVisibility.input(for: tab), .keyboardNavigation)
        for code: UInt16 in [123, 124, 125, 126] {
            let arrow = try XCTUnwrap(Self.keyEvent(keyCode: code, characters: ""))
            XCTAssertEqual(FizzFocusVisibility.input(for: arrow), .keyboardNavigation)
        }
        let letter = try XCTUnwrap(Self.keyEvent(keyCode: 0, characters: "a"))
        XCTAssertEqual(FizzFocusVisibility.input(for: letter), .otherKey)

        let click = try XCTUnwrap(Self.mouseEvent(.leftMouseDown))
        let rightClick = try XCTUnwrap(Self.mouseEvent(.rightMouseDown))
        XCTAssertEqual(FizzFocusVisibility.input(for: click), .mouseDown)
        XCTAssertEqual(FizzFocusVisibility.input(for: rightClick), .mouseDown)
        XCTAssertTrue(FizzFocusVisibility.isNavigationKey(48))
        XCTAssertFalse(FizzFocusVisibility.isNavigationKey(0))
    }

    @MainActor func testKeyboardRingAssignsOnlyWhenTheValueChanges() {
        let focus = FizzFocusVisibility(monitorsEvents: false)
        let notifications = FocusNotificationCount()
        func arm() {
            withObservationTracking {
                _ = focus.showsKeyboardRing
            } onChange: {
                notifications.increment()
            }
        }

        arm()
        focus.apply(.mouseDown)
        focus.apply(.otherKey)
        XCTAssertEqual(notifications.value, 0)
        XCTAssertFalse(focus.showsKeyboardRing)

        focus.apply(.keyboardNavigation)
        XCTAssertEqual(notifications.value, 1)
        XCTAssertTrue(focus.showsKeyboardRing)

        arm()
        focus.apply(.keyboardNavigation)
        XCTAssertEqual(notifications.value, 1)

        focus.apply(.mouseDown)
        XCTAssertEqual(notifications.value, 2)
        XCTAssertFalse(focus.showsKeyboardRing)

        arm()
        focus.apply(.mouseDown)
        focus.apply(.otherKey)
        XCTAssertEqual(notifications.value, 2)
    }

    func testSidebarStatusMarkKeepsIdentityOnTheLeftAndDropsTheStatusDot() {
        XCTAssertEqual(SidebarProjectStatusMark.resolve(.aiWorking, dirtyCount: 4), .equalizer)
        XCTAssertEqual(SidebarProjectStatusMark.resolve(.broken, dirtyCount: 2), .broken)
        XCTAssertEqual(SidebarProjectStatusMark.resolve(.unsaved, dirtyCount: 3), .dirtyCount(3))
        XCTAssertEqual(SidebarProjectStatusMark.resolve(.unsaved, dirtyCount: 0), .none)
        XCTAssertEqual(SidebarProjectStatusMark.resolve(.none, dirtyCount: 6), .none)
    }

    @MainActor func testLibraryCoverThumbnailDownsamplesAndReusesTheCache() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("fizz-cover-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("cover.png")
        let canvas = NSImage(size: NSSize(width: 960, height: 640), flipped: false) { rect in
            NSColor(calibratedRed: 0.2, green: 0.45, blue: 0.8, alpha: 1).setFill()
            rect.fill()
            return true
        }
        let tiff = try XCTUnwrap(canvas.tiffRepresentation)
        let rep = try XCTUnwrap(NSBitmapImageRep(data: tiff))
        let png = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        try png.write(to: url)

        let path = url.path
        XCTAssertNil(LibraryCoverThumbnail.cachedImage(at: path))
        let loadedImage = await LibraryCoverThumbnail.load(at: path)
        let loaded = try XCTUnwrap(loadedImage)
        XCTAssertLessThanOrEqual(max(loaded.size.width, loaded.size.height), CGFloat(LibraryCoverThumbnail.maxPixelSize))
        XCTAssertGreaterThanOrEqual(max(loaded.size.width, loaded.size.height), 200)
        XCTAssertLessThan(max(loaded.size.width, loaded.size.height), 960)
        let cached = try XCTUnwrap(LibraryCoverThumbnail.cachedImage(at: path))
        XCTAssertTrue(cached === loaded)
        let loadedAgain = await LibraryCoverThumbnail.load(at: path)
        let again = try XCTUnwrap(loadedAgain)
        XCTAssertTrue(again === loaded)

        let values = try url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        let key = LibraryCoverThumbnail.cacheKey(
            path: path,
            modified: values.contentModificationDate,
            bytes: values.fileSize
        )
        let moved = LibraryCoverThumbnail.cacheKey(
            path: path,
            modified: values.contentModificationDate?.addingTimeInterval(5),
            bytes: values.fileSize
        )
        let resized = LibraryCoverThumbnail.cacheKey(
            path: path,
            modified: values.contentModificationDate,
            bytes: (values.fileSize ?? 0) + 1
        )
        XCTAssertNotEqual(key, moved)
        XCTAssertNotEqual(key, resized)
        XCTAssertTrue(LibraryCoverThumbnail.cachedImage(at: path) === LibraryCoverThumbnail.cache.object(forKey: key))
    }

    @MainActor func testFullWidthActionButtonFillsTheLabelAndTheDefaultHugsText() {
        let hugging = FizzActionButton(title: "复制哈希", height: .compact) {}
        let filling = FizzActionButton(title: "复制哈希", height: .compact, fullWidth: true) {}
        XCTAssertFalse(hugging.fullWidth)
        XCTAssertTrue(filling.fullWidth)
        XCTAssertNil(FizzActionButtonLayout.maxLabelWidth(fullWidth: false))
        XCTAssertEqual(FizzActionButtonLayout.maxLabelWidth(fullWidth: true), .infinity)

        let hugHost = NSHostingView(rootView: hugging.fixedSize())
        let fillHost = NSHostingView(rootView: filling.fixedSize())
        XCTAssertEqual(hugHost.fittingSize.height, FizzControlHeight.compact.rawValue, accuracy: 0.5)
        XCTAssertEqual(fillHost.fittingSize.height, hugHost.fittingSize.height, accuracy: 0.5)
        XCTAssertEqual(fillHost.fittingSize.width, hugHost.fittingSize.width, accuracy: 1)
        XCTAssertLessThan(hugHost.fittingSize.width, 160)

        let measured = WidthBox()
        let host = NSHostingView(rootView: ProposedWidthProbe(fullWidth: true, box: measured).frame(width: 240, height: 24))
        host.frame = CGRect(x: 0, y: 0, width: 240, height: 24)
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(measured.value, 240, accuracy: 1)
    }

    private final class FocusNotificationCount: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0

        func increment() {
            lock.lock()
            count += 1
            lock.unlock()
        }

        var value: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }
    }

    private final class WidthBox { var value: CGFloat = 0 }

    private struct ProposedWidthProbe: View {
        let fullWidth: Bool
        let box: WidthBox

        var body: some View {
            WidthReader(box: box) {
                FizzActionButton(title: "复制哈希", height: .compact, fullWidth: fullWidth) {}
            }
        }
    }

    private struct WidthReader: Layout {
        let box: WidthBox

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            let size = subviews[0].sizeThatFits(proposal)
            box.value = size.width
            return size
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            subviews[0].place(at: bounds.origin, proposal: proposal)
        }
    }

    private static func keyEvent(keyCode: UInt16, characters: String) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: keyCode
        )
    }

    private static func mouseEvent(_ type: NSEvent.EventType) -> NSEvent? {
        NSEvent.mouseEvent(
            with: type,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            eventNumber: 1,
            clickCount: 1,
            pressure: 1
        )
    }
}

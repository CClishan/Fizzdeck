import XCTest
@testable import FizzDeck

final class LibraryQuickLookTests: XCTestCase {
    func testSpaceIsIgnoredWhileTypingOrWithoutAFocusedProject() {
        XCTAssertEqual(
            LibraryQuickLook.spaceAction(selecting: false, textInputFocused: true, hasFocusedProject: true),
            .ignore
        )
        XCTAssertEqual(
            LibraryQuickLook.spaceAction(selecting: true, textInputFocused: true, hasFocusedProject: true),
            .ignore
        )
        XCTAssertEqual(
            LibraryQuickLook.spaceAction(selecting: false, textInputFocused: false, hasFocusedProject: false),
            .ignore
        )
        XCTAssertEqual(
            LibraryQuickLook.spaceAction(selecting: true, textInputFocused: false, hasFocusedProject: false),
            .ignore
        )
    }

    func testSpaceTogglesSelectionWhileMultiSelectHasAFocusedProject() {
        XCTAssertEqual(
            LibraryQuickLook.spaceAction(selecting: true, textInputFocused: false, hasFocusedProject: true),
            .toggleSelection
        )
    }

    func testSpaceTogglesPreviewForAFocusedProjectOutsideMultiSelect() {
        XCTAssertEqual(
            LibraryQuickLook.spaceAction(selecting: false, textInputFocused: false, hasFocusedProject: true),
            .togglePreview
        )
    }

    @MainActor func testQuickLookToggleClosesOnTheSecondPressAndRestoresFocus() {
        let peek = HoverPeekController()
        var restored = 0
        peek.toggleQuickLook(target: .project("/tmp/app")) { restored += 1 }

        XCTAssertEqual(peek.visible?.source, HoverPeekController.quickLookSource)
        XCTAssertEqual(peek.visible?.target, .project("/tmp/app"))
        XCTAssertEqual(peek.visible?.keyboard, true)

        peek.toggleQuickLook(target: .project("/tmp/other")) { restored += 1 }
        XCTAssertEqual(peek.visible?.target, .project("/tmp/other"))
        XCTAssertEqual(restored, 0)

        peek.toggleQuickLook(target: .project("/tmp/other"))
        XCTAssertNil(peek.visible)
        XCTAssertEqual(restored, 1)
    }
}

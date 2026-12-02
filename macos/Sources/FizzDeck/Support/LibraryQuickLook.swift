import Foundation

enum LibraryQuickLook {
    enum SpaceAction: Equatable {
        case ignore
        case toggleSelection
        case togglePreview
    }

    /// Space types into a field, toggles a checkbox while multi-selecting, and otherwise opens quick look.
    static func spaceAction(selecting: Bool, textInputFocused: Bool, hasFocusedProject: Bool) -> SpaceAction {
        if textInputFocused || !hasFocusedProject { return .ignore }
        return selecting ? .toggleSelection : .togglePreview
    }
}

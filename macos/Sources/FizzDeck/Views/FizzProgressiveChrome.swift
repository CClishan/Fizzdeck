import SwiftUI

private enum RowChrome {
    case idle, hovered, focused
}

private extension EnvironmentValues {
    @Entry var fizzRowChrome: RowChrome? = nil
}

private extension FocusedValues {
    @Entry var fizzChromeRow: Namespace.ID?
}

extension View {
    func fizzProgressiveRow(highlight: Bool = false) -> some View {
        modifier(ProgressiveRow(highlight: highlight))
    }

    @ViewBuilder func fizzSecondaryAction(_ secondary: Bool = true) -> some View {
        if secondary { modifier(SecondaryAction()) } else { self }
    }
}

private struct ProgressiveRow: ViewModifier {
    let highlight: Bool
    @Namespace private var row
    @FocusedValue(\.fizzChromeRow) private var focusedRow
    @State private var hovering = false

    func body(content: Content) -> some View {
        let chrome: RowChrome = focusedRow == row ? .focused : (hovering ? .hovered : .idle)
        content
            .environment(\.fizzRowChrome, chrome)
            // Any actual child control can publish its row; the row itself is not a Tab stop.
            .focusedValue(\.fizzChromeRow, row)
            .background {
                if highlight && chrome != .idle {
                    RoundedRectangle(cornerRadius: FizzRadius.inset).fill(FizzTheme.mutedFill)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

private struct SecondaryAction: ViewModifier {
    @Environment(\.fizzRowChrome) private var chrome
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var keyboardFocused: Bool
    @AccessibilityFocusState private var accessibilityFocused: Bool

    func body(content: Content) -> some View {
        if let chrome {
            let focused = keyboardFocused || accessibilityFocused || chrome == .focused
            let hovered = chrome == .hovered
            content
                .focused($keyboardFocused)
                .accessibilityFocused($accessibilityFocused)
                .modifier(ChromeDrawing(hoverAmount: hovered ? 1 : 0, focused: focused, reduceMotion: reduceMotion))
                .animation(focused ? nil : FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: hovered)
                .contentShape(.interaction, Rectangle())
        } else {
            content
        }
    }
}

private struct ChromeDrawing: ViewModifier, Animatable {
    var hoverAmount: CGFloat
    let focused: Bool
    let reduceMotion: Bool

    nonisolated var animatableData: CGFloat {
        get { hoverAmount }
        set { hoverAmount = newValue }
    }

    func body(content: Content) -> some View {
        // Focus overrides even an in-flight hover animation. Only the pixels move.
        let amount = focused ? 1 : min(1, max(0, hoverAmount))
        let shift = reduceMotion ? 0 : 4 * (1 - amount)
        content
            .visualEffect { pixels, _ in pixels.offset(x: shift) }
            .mask { Rectangle().padding(-FizzSpacing.row).opacity(amount) }
    }
}

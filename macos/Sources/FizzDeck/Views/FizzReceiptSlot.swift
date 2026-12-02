import SwiftUI

enum FizzReceiptMotion {
    static let peekHeight: CGFloat = 22
    static let tuck: CGFloat = 4
    static let slotHeight: CGFloat = 8
    static let cardSideInset: CGFloat = 8
    static let mouthShadow: CGFloat = 10
    static let fallbackCardHeight: CGFloat = 240

    static func initialOffset(cardHeight: CGFloat, peekHeight: CGFloat = 22, reduceMotion: Bool) -> CGFloat {
        if reduceMotion || cardHeight <= peekHeight { return 0 }
        return -(cardHeight - peekHeight)
    }
}

/// A machine slot that lets one generated card slide out. Hover previews and fast lists stay immediate.
struct FizzReceiptSlot<Trigger: Equatable, Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    let trigger: Trigger
    let content: Content

    @State private var cardHeight = FizzReceiptMotion.fallbackCardHeight
    @State private var ejected = false
    @State private var hasEjectedOnce = false

    init(trigger: Trigger, @ViewBuilder content: () -> Content) {
        self.trigger = trigger
        self.content = content()
    }

    private var settled: Bool { reduceMotion || ejected }

    private var travel: CGFloat {
        settled ? 0 : FizzReceiptMotion.initialOffset(cardHeight: cardHeight, reduceMotion: false)
    }

    var body: some View {
        VStack(spacing: -FizzReceiptMotion.tuck) {
            slot
                .zIndex(2)

            content
                .environment(\.fizzInReceiptSlot, true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                    guard newHeight > 1, abs(newHeight - cardHeight) > 0.5 else { return }
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { cardHeight = newHeight }
                }
                .shadow(color: Color.black.opacity(shadowOpacity), radius: colorScheme == .dark ? 10 : 8, y: colorScheme == .dark ? 5 : 4)
                .overlay(alignment: .top) {
                    LinearGradient(
                        colors: [Color.black.opacity(colorScheme == .dark ? 0.24 : 0.08), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: FizzReceiptMotion.mouthShadow)
                    .allowsHitTesting(false)
                }
                .offset(y: travel)
                .padding(.horizontal, FizzReceiptMotion.cardSideInset)
                .padding(.bottom, 10)
                .clipped()
        }
        .task(id: trigger) {
            if reduceMotion {
                ejected = true
                hasEjectedOnce = true
                return
            }
            let firstAppearance = !hasEjectedOnce
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { ejected = false }
            await Task.yield()
            guard !Task.isCancelled else { return }
            hasEjectedOnce = true
            withAnimation(firstAppearance ? FizzMotion.receiptInitial : FizzMotion.receiptSwitch) {
                ejected = true
            }
        }
    }

    private var shadowOpacity: Double {
        if colorScheme == .dark { return settled ? 0.28 : 0.06 }
        return settled ? 0.08 : 0.02
    }

    private var slot: some View {
        ZStack {
            Capsule()
                .fill(colorScheme == .dark ? FizzTheme.page : FizzTheme.recessedFill)
            LinearGradient(
                colors: [Color.black.opacity(colorScheme == .dark ? 0.45 : 0.14), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(Capsule())
            if colorScheme == .dark {
                VStack {
                    Spacer(minLength: 0)
                    Capsule()
                        .fill(FizzTheme.controlInk.opacity(0.10))
                        .frame(height: 1)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 1)
                }
            } else {
                Capsule()
                    .strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
            }
            Capsule()
                .fill(Color.black.opacity(colorScheme == .dark ? 0.55 : 0.24))
                .frame(height: 2)
                .padding(.horizontal, 6)
        }
        .frame(height: FizzReceiptMotion.slotHeight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension EnvironmentValues {
    @Entry var fizzInReceiptSlot = false
}

/// Square top edge while the card is still inside the receipt mouth; rounded card everywhere else.
struct FizzSlottedCardShape: InsettableShape {
    var inReceiptSlot: Bool
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let draw = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard draw.width > 0, draw.height > 0 else { return Path() }
        if inReceiptSlot {
            return UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: FizzRadius.card,
                bottomTrailingRadius: FizzRadius.card,
                topTrailingRadius: 0,
                style: .continuous
            ).path(in: draw)
        }
        return RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous).path(in: draw)
    }

    func inset(by amount: CGFloat) -> FizzSlottedCardShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}

struct FizzSlottedCardOutline: ViewModifier {
    @Environment(\.displayScale) private var scale
    let shape: FizzSlottedCardShape
    var enabled = true

    func body(content: Content) -> some View {
        content.overlay {
            if enabled {
                shape.strokeBorder(FizzTheme.stroke, lineWidth: 1 / max(scale, 1))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

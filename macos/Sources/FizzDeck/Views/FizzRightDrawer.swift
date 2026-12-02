import SwiftUI

struct FizzRightDrawerHost<Item: Equatable, Main: View, DrawerContent: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    let item: Item?
    let width: CGFloat
    var trailingInset: CGFloat = FizzSpacing.page
    var originFlightSuppressed = false
    var onDismissRequest: () -> Void = {}
    var onDismissed: () -> Void = {}
    @ViewBuilder var main: Main
    @ViewBuilder var drawer: (Item) -> DrawerContent

    @State private var displayedItem: Item?
    @State private var presentedWidth: CGFloat = 0
    @State private var offsetX: CGFloat = 0
    @State private var contentOpacity: Double = 1
    @State private var dragging = false
    @State private var dismissedByFling = false
    @State private var transitionToken = 0

    private var offscreen: CGFloat {
        RightDrawerMotion.offscreenOffset(drawerWidth: presentedWidth, trailingInset: trailingInset)
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            main
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let displayedItem {
                drawer(displayedItem)
                    .frame(width: max(0, presentedWidth - trailingInset))
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                    .background(FizzTheme.cardFill)
                    .clipShape(RoundedRectangle(cornerRadius: FizzRadius.panel, style: .continuous))
                    .fizzOutline(radius: FizzRadius.panel)
                    .shadow(
                        color: FizzTheme.shadowInk.opacity(
                            (colorScheme == .dark ? 0.34 : 0.11)
                                * RightDrawerMotion.shadowOpacity(offset: offsetX, offscreen: offscreen)
                        ),
                        radius: 20,
                        x: -4
                    )
                    .padding(.vertical, trailingInset)
                    .padding(.trailing, trailingInset)
                    .offset(x: offsetX)
                    .opacity(contentOpacity)
                    .simultaneousGesture(drawerDrag)
                    .accessibilityElement(children: .contain)
            }
        }
        .clipped()
        .onAppear { synchronize(item) }
        .onChange(of: item) { _, next in synchronize(next) }
        .onChange(of: width) { _, next in
            guard displayedItem != nil else { return }
            withAnimation(RightDrawerMotion.enterAnimation(reduceMotion: reduceMotion)) {
                presentedWidth = next
            }
        }
    }

    private var drawerDrag: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                guard !reduceMotion, item != nil, value.startLocation.y <= 64 else { return }
                let horizontal = value.translation.width
                if !dragging {
                    guard abs(horizontal) > abs(value.translation.height) * 1.15 else { return }
                    dragging = true
                }
                transitionToken += 1
                offsetX = RightDrawerMotion.dragOffset(horizontal)
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false
                let width = max(1, presentedWidth - trailingInset)
                if RightDrawerMotion.shouldDismiss(
                    translation: value.translation.width,
                    predictedEndTranslation: value.predictedEndTranslation.width,
                    drawerWidth: width
                ) {
                    dismissedByFling = true
                    onDismissRequest()
                } else {
                    withAnimation(RightDrawerMotion.springBackAnimation()) {
                        offsetX = 0
                    }
                }
            }
    }

    private func synchronize(_ requested: Item?) {
        transitionToken += 1
        let token = transitionToken

        if let requested {
            let wasClosed = displayedItem == nil
            if wasClosed {
                let initialOffscreen = RightDrawerMotion.offscreenOffset(drawerWidth: width, trailingInset: trailingInset)
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    presentedWidth = width
                    displayedItem = requested
                    dragging = false
                    dismissedByFling = false
                    if reduceMotion {
                        offsetX = 0
                        contentOpacity = 0
                    } else if originFlightSuppressed {
                        offsetX = 0
                        contentOpacity = 1
                    } else {
                        offsetX = initialOffscreen
                        contentOpacity = 1
                    }
                }
                if originFlightSuppressed {
                    return
                }
                DispatchQueue.main.async {
                    guard token == transitionToken else { return }
                    withAnimation(RightDrawerMotion.enterAnimation(reduceMotion: reduceMotion)) {
                        if reduceMotion {
                            contentOpacity = 1
                        } else {
                            offsetX = 0
                        }
                    }
                }
            } else {
                let shouldRetarget = offsetX > 0 || contentOpacity < 1
                dismissedByFling = false
                withAnimation(
                    shouldRetarget
                        ? RightDrawerMotion.retargetAnimation(reduceMotion: reduceMotion)
                        : RightDrawerMotion.enterAnimation(reduceMotion: reduceMotion)
                ) {
                    displayedItem = requested
                    presentedWidth = width
                    offsetX = 0
                    contentOpacity = 1
                }
            }
            return
        }

        guard displayedItem != nil else { return }
        let flung = dismissedByFling
        dismissedByFling = false
        if reduceMotion {
            withAnimation(RightDrawerMotion.exitAnimation(reduceMotion: true)) {
                contentOpacity = 0
            } completion: {
                guard token == transitionToken else { return }
                clear()
            }
        } else {
            withAnimation(RightDrawerMotion.exitAnimation(reduceMotion: false, flung: flung)) {
                offsetX = offscreen
            } completion: {
                guard token == transitionToken else { return }
                clear()
            }
        }
    }

    private func clear() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            displayedItem = nil
            offsetX = 0
            contentOpacity = 1
            presentedWidth = 0
            dragging = false
            dismissedByFling = false
        }
        onDismissed()
    }
}

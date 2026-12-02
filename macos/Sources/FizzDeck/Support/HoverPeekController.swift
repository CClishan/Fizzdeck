import Foundation
import Observation

@Observable @MainActor final class HoverPeekController {
    struct Item: Equatable {
        let source: UUID
        let target: HoverPeekTarget
        let keyboard: Bool
    }

    static let dwell: Duration = .milliseconds(320)
    /// Stable source for library Space quick look, distinct from any row button.
    static let quickLookSource = UUID()
    private(set) var visible: Item?
    @ObservationIgnored private var pointer: UUID?
    @ObservationIgnored private var insideCard = false
    @ObservationIgnored private var cardFocused = false
    @ObservationIgnored private(set) var timer: Task<Void, Never>?
    @ObservationIgnored private var restoreFocus: (() -> Void)?
    private let wait: @Sendable (Duration) async throws -> Void

    init(wait: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) { self.wait = wait }

    func enter(_ source: UUID, target: HoverPeekTarget) {
        pointer = source
        timer?.cancel()
        guard visible?.source != source, !cardFocused, visible?.keyboard != true else { return }
        timer = Task { [weak self, wait] in
            do { try await wait(Self.dwell) } catch { return }
            guard !Task.isCancelled, let self, self.pointer == source else { return }
            self.present(source, target: target, keyboard: false)
        }
    }

    func leave(_ source: UUID) {
        guard pointer == source else { return }
        pointer = nil
        timer?.cancel()
        closeAfterCrossingGap()
    }

    func showFromKeyboard(_ source: UUID, target: HoverPeekTarget, restore: @escaping () -> Void) {
        timer?.cancel()
        present(source, target: target, keyboard: true)
        restoreFocus = restore
    }

    func toggleQuickLook(target: HoverPeekTarget, restore: @escaping () -> Void = {}) {
        if visible?.source == Self.quickLookSource, visible?.target == target {
            dismiss(returnFocus: true)
        } else {
            showFromKeyboard(Self.quickLookSource, target: target, restore: restore)
        }
    }

    func cardHover(_ source: UUID, inside: Bool) {
        guard visible?.source == source else { return }
        insideCard = inside
        if inside { timer?.cancel() } else { closeAfterCrossingGap() }
    }

    func cardFocus(_ source: UUID, focused: Bool) {
        guard visible?.source == source else { return }
        let hadFocus = cardFocused
        cardFocused = focused
        if focused { timer?.cancel() }
        else if hadFocus && visible?.keyboard == true { dismiss() }
        else { closeAfterCrossingGap() }
    }

    func remove(_ source: UUID) {
        if visible?.source == source, let pointer, pointer != source {
            // A different row may already be counting down while the old row disappears.
            visible = nil; insideCard = false; cardFocused = false; restoreFocus = nil
        } else if visible?.source == source { dismiss() }
        else { leave(source) }
    }

    func dismiss(returnFocus: Bool = false) {
        timer?.cancel(); timer = nil
        let restore = returnFocus ? restoreFocus : nil
        visible = nil; pointer = nil; insideCard = false; cardFocused = false; restoreFocus = nil
        restore?()
    }

    private func present(_ source: UUID, target: HoverPeekTarget, keyboard: Bool) {
        insideCard = false; cardFocused = false; restoreFocus = nil
        visible = Item(source: source, target: target, keyboard: keyboard)
    }

    private func closeAfterCrossingGap() {
        guard let item = visible, !item.keyboard, !insideCard, !cardFocused, pointer == nil else { return }
        timer?.cancel()
        timer = Task { [weak self, wait] in
            do { try await wait(.milliseconds(200)) } catch { return }
            guard !Task.isCancelled, let self, self.visible == item, self.pointer == nil, !self.insideCard, !self.cardFocused else { return }
            self.dismiss()
        }
    }
}

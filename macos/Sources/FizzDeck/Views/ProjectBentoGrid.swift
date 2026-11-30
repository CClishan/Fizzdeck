import SwiftUI

// Pair two compact cards without changing their view identity when the pane resizes.
struct ProjectBentoGrid: Layout {
    var allowsTwoColumns = true
    private let minimumColumnWidth: CGFloat = 370
    private let spacing = FizzSpacing.section

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? minimumColumnWidth
        let availableWidth = width.isFinite ? width : 2 * minimumColumnWidth + spacing
        let height = frames(for: subviews, width: availableWidth)
            .filter { $0.height > 0 }
            .map(\.maxY)
            .max() ?? 0
        return CGSize(width: availableWidth, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(for: subviews, width: bounds.width)) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: frame.width, height: nil)
            )
        }
    }

    private func frames(for subviews: Subviews, width: CGFloat) -> [CGRect] {
        let columnWidth = (width - spacing) / 2
        if allowsTwoColumns, columnWidth >= minimumColumnWidth {
            let proposal = ProposedViewSize(width: columnWidth, height: nil)
            let sizes = subviews.map { $0.sizeThatFits(proposal) }
            let visible = sizes.filter { $0.height > 0 }
            if visible.count == 2, visible.allSatisfy({ $0.width <= columnWidth }) {
                var x: CGFloat = 0
                return sizes.map { size in
                    let frame = CGRect(x: x, y: 0, width: columnWidth, height: size.height)
                    if size.height > 0 { x += columnWidth + spacing }
                    return frame
                }
            }
        }

        let proposal = ProposedViewSize(width: width, height: nil)
        var y: CGFloat = 0
        return subviews.map { subview in
            let height = subview.sizeThatFits(proposal).height
            let frame = CGRect(x: 0, y: y, width: width, height: height)
            if height > 0 { y += height + spacing }
            return frame
        }
    }
}

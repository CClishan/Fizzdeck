import SwiftUI

/// Column counts for the project-info row: three across a wide pane, two from 520pt, otherwise one.
enum ProjectInfoBentoColumns {
    static let wide: CGFloat = 780
    static let medium: CGFloat = 520

    static func count(width: CGFloat, items: Int) -> Int {
        guard items > 1 else { return 1 }
        if items >= 3, width >= wide { return 3 }
        if width >= medium { return 2 }
        return 1
    }
}

// Pair two compact cards without changing their view identity when the pane resizes.
struct ProjectBentoGrid: Layout {
    var allowsTwoColumns = true
    /// The project-info row uses three equal columns when the content is wide enough.
    var infoRow = false
    private let minimumColumnWidth: CGFloat = 334
    private let spacing = FizzSpacing.grid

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
                proposal: ProposedViewSize(width: frame.width, height: frame.height)
            )
        }
    }

    private func frames(for subviews: Subviews, width: CGFloat) -> [CGRect] {
        if infoRow {
            return infoFrames(for: subviews, width: width)
        }
        let columnWidth = (width - spacing) / 2
        if allowsTwoColumns, columnWidth >= minimumColumnWidth {
            let proposal = ProposedViewSize(width: columnWidth, height: nil)
            let sizes = subviews.map { $0.sizeThatFits(proposal) }
            let visible = sizes.filter { $0.height > 0 }
            if visible.count == 2 {
                let height = visible.map(\.height).max() ?? 0
                var x: CGFloat = 0
                return sizes.map { size in
                    let frame = CGRect(x: x, y: 0, width: columnWidth, height: size.height > 0 ? height : 0)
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

    private func infoFrames(for subviews: Subviews, width: CGFloat) -> [CGRect] {
        let columns = ProjectInfoBentoColumns.count(width: width, items: subviews.count)
        guard columns > 1 else {
            let proposal = ProposedViewSize(width: width, height: nil)
            var y: CGFloat = 0
            return subviews.map { subview in
                let height = subview.sizeThatFits(proposal).height
                let frame = CGRect(x: 0, y: y, width: width, height: height)
                if height > 0 { y += height + spacing }
                return frame
            }
        }

        let columnWidth = (width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
        let proposal = ProposedViewSize(width: columnWidth, height: nil)
        let sizes = subviews.map { $0.sizeThatFits(proposal) }
        var frames: [CGRect] = []
        var y: CGFloat = 0
        var index = 0
        while index < subviews.count {
            let end = min(index + columns, subviews.count)
            let rowHeight = sizes[index..<end].map(\.height).max() ?? 0
            for column in 0..<(end - index) {
                frames.append(CGRect(
                    x: CGFloat(column) * (columnWidth + spacing),
                    y: y,
                    width: columnWidth,
                    height: rowHeight
                ))
            }
            if rowHeight > 0 { y += rowHeight + spacing }
            index = end
        }
        return frames
    }
}

struct ProjectBentoMetric: View {
    let title: String
    let value: String
    var ink: Color? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                if let ink { FizzStatusDot(tint: ink) }
                Text(title).font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Text(verbatim: value).font(FizzTypography.codeFont(21, weight: .semibold))
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    func projectBentoInsets() -> some View {
        padding([.horizontal, .bottom], FizzSpacing.page).padding(.top, FizzSpacing.grid)
    }
}

import SwiftUI

/// The named legend beside the strip provides the same actions for keyboard and VoiceOver.
struct CompositionStrip<Item: Identifiable>: View {
    let items: [Item]
    let weight: (Item) -> Double
    let tint: (Item) -> Color
    let onSelect: (Item) -> Void

    var body: some View {
        let total = items.reduce(0) { $0 + weight($1) }
        GeometryReader { proxy in
            if total > 0 {
                HStack(spacing: 0) {
                    ForEach(items) { item in
                        let width = proxy.size.width * CGFloat(weight(item) / total)
                        if width > 0 {
                            Rectangle().fill(tint(item))
                                .overlay(alignment: .trailing) {
                                    if width >= 4 && item.id != items.last?.id {
                                        Rectangle().fill(FizzTheme.cardFill).frame(width: 1)
                                    }
                                }
                                .frame(width: width, height: 8)
                                .frame(height: proxy.size.height)
                                .contentShape(Rectangle())
                                .onTapGesture { onSelect(item) }
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 2))
            }
        }
        .frame(height: 18)
        .accessibilityHidden(true)
    }
}

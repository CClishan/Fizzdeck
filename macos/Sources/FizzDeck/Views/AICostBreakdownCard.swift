import SwiftUI

struct AICostBreakdownCard: View {
    let byTool: [CostSegment]
    let byProject: [CostSegment]
    @State private var mode: CostBreakdownMode = .byTool

    var body: some View {
        let segments = mode == .byTool ? byTool : byProject
        let showsCost = segments.isEmpty || segments.contains { $0.costUSD > 0 }
        let ink = showsCost ? WeeklyRecapMetric.cost.ink : WeeklyRecapMetric.tokens.ink
        Panel(title: showsCost ? FizzL10n.text("估算费用构成", "Estimated cost breakdown") : FizzL10n.text("用量构成", "Usage breakdown"),
              symbol: showsCost ? "creditcard" : "number") {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                if segments.isEmpty {
                    Text(FizzL10n.text("该分类暂无计价或用量记录", "No cost or usage data for this group."))
                        .font(FizzTypography.caption)
                        .foregroundStyle(.secondary)
                }
                ForEach(segments) { segment in
                    HStack(spacing: FizzSpacing.row) {
                        Text(verbatim: segment.label).font(FizzTypography.caption).lineLimit(2).truncationMode(.middle)
                        Spacer(minLength: 0)
                        Text(valueLabel(for: segment)).font(FizzTypography.mono).fixedSize()
                        if segments.count > 1 {
                            FizzRasterMeter(fraction: segment.fraction, ticks: 20, tint: ink)
                                .frame(width: 80, height: 8)
                                .accessibilityHidden(true)
                        }
                        Text(segment.fraction.formatted(.percent.precision(.fractionLength(0...1)).locale(FizzL10n.locale)))
                            .font(FizzTypography.monoSmall).fixedSize()
                            .frame(minWidth: 44, alignment: .trailing)
                    }
                    .help(segment.label)
                    .accessibilityElement(children: .combine)
                }
            }
        } accessory: {
            FizzSegmentedCapsule(items: CostBreakdownMode.allCases, selection: $mode, height: .compact, keyboardNavigation: true) { item, _ in
                Text(item.title).font(FizzTypography.caption(.medium))
            }
        }
    }

    private func valueLabel(for segment: CostSegment) -> String {
        if segment.costUSD > 0 { return WeeklyRecapMetric.cost.label(segment.costUSD) }
        return "\(WeeklyRecapMetric.tokens.label(segment.tokens)) tokens"
    }
}

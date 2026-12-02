import SwiftUI

enum CommitHeatmapLayout {
    static func metrics(
        availableWidth: CGFloat,
        columnCount: Int,
        range: HeatmapRange
    ) -> (dotSize: CGFloat, spacing: CGFloat) {
        let cols = max(1, columnCount)
        let gaps = CGFloat(max(0, cols - 1))
        let minimumDot: CGFloat = 3
        let minimumSpacing: CGFloat = 1
        let maximumDot: CGFloat = range == .weeks26 ? 10.5 : 8.5
        let spacingRatio: CGFloat = range == .weeks26 ? 3.5 / 12 : 2.4 / 8.5
        let fallbackDot: CGFloat = range == .weeks26 ? 10 : 8.5
        let fallbackSpacing: CGFloat = range == .weeks26 ? 3.5 : 2.4
        guard availableWidth > 20, gaps > 0 else {
            return (fallbackDot, fallbackSpacing)
        }

        let proportional = availableWidth / (CGFloat(cols) + gaps * spacingRatio)
        var dot = min(maximumDot, max(minimumDot, proportional))
        var spacing = (availableWidth - CGFloat(cols) * dot) / gaps
        if spacing < minimumSpacing {
            spacing = minimumSpacing
            let fitted = (availableWidth - spacing * gaps) / CGFloat(cols)
            dot = min(maximumDot, max(minimumDot, fitted))
            if CGFloat(cols) * dot + spacing * gaps > availableWidth {
                spacing = max(minimumSpacing, (availableWidth - CGFloat(cols) * minimumDot) / gaps)
                dot = max(minimumDot, (availableWidth - spacing * gaps) / CGFloat(cols))
            }
        }
        return (dot, spacing)
    }

    /// Vertical spacing stays independent from the horizontally stretched column pitch.
    static func rowSpacing(dotSize: CGFloat, columnSpacing: CGFloat, range: HeatmapRange) -> CGFloat {
        max(1.0, min(columnSpacing, range == .weeks26 ? 3.5 : 2.5))
    }

    static func hitCell(
        at point: CGPoint,
        columnCount: Int,
        rowCount: Int,
        dotSize: CGFloat,
        spacing: CGFloat,
        rowSpacing: CGFloat? = nil,
        originX: CGFloat = 0
    ) -> (column: Int, row: Int)? {
        let verticalSpacing = rowSpacing ?? spacing
        guard columnCount > 0, rowCount > 0, dotSize > 0, spacing >= 0, verticalSpacing >= 0 else { return nil }
        let stride = dotSize + spacing
        let rowStride = dotSize + verticalSpacing
        let localX = point.x - originX
        guard stride > 0, localX >= 0, point.y >= 0 else { return nil }
        let maxX = CGFloat(columnCount) * dotSize + CGFloat(columnCount - 1) * spacing
        let maxY = CGFloat(rowCount) * dotSize + CGFloat(rowCount - 1) * verticalSpacing
        guard localX <= maxX + 0.5, point.y <= maxY + 0.5 else { return nil }
        return (
            min(columnCount - 1, Int(localX / stride)),
            min(rowCount - 1, Int(point.y / rowStride))
        )
    }

    /// Left edge of column 0 inside the matrix. Paint, hit testing, and the bubble all start here.
    static func columnLeadingX(
        matrixWidth: CGFloat,
        columnCount: Int,
        dotSize: CGFloat,
        spacing: CGFloat
    ) -> CGFloat {
        let count = max(1, columnCount)
        guard matrixWidth > 20, dotSize > 0 else { return 0 }
        let contentWidth = CGFloat(count) * dotSize + CGFloat(max(0, count - 1)) * spacing
        let slack = matrixWidth - contentWidth
        return slack > 1 ? 0 : max(0, slack / 2)
    }

    static func hoverBubbleOriginX(
        column: Int,
        columnCount: Int,
        matrixWidth: CGFloat,
        dotSize: CGFloat,
        spacing: CGFloat,
        bubbleWidth: CGFloat,
        containerWidth: CGFloat,
        contentInset: CGFloat = 16,
        edgeInset: CGFloat = 8
    ) -> CGFloat {
        let count = max(1, columnCount)
        let index = min(count - 1, max(0, column))
        let usableMatrixWidth = matrixWidth > 20
            ? matrixWidth
            : max(20, containerWidth - contentInset * 2)
        let matrixLeading = contentInset + columnLeadingX(
            matrixWidth: usableMatrixWidth,
            columnCount: count,
            dotSize: dotSize,
            spacing: spacing
        )
        let columnCenter = matrixLeading
            + CGFloat(index) * (dotSize + spacing)
            + dotSize / 2
        let maximumOrigin = max(edgeInset, containerWidth - edgeInset - bubbleWidth)
        return min(max(columnCenter - bubbleWidth / 2, edgeInset), maximumOrigin)
    }
}
/// Dot positions for a 26-week ↔ 12-month switch. Resize never goes through `samples`.
enum CommitHeatmapTransition {
    struct Dot: Equatable {
        var id: String
        var x: CGFloat
        var y: CGFloat
        var dotSize: CGFloat
        var level: Int
    }

    enum Role: Equatable {
        case shared, arriving, departing
    }

    struct Sample: Equatable {
        var id: String
        var x: CGFloat
        var y: CGFloat
        var dotSize: CGFloat
        var opacity: CGFloat
        var level: Int
        var role: Role

        init(id: String, x: CGFloat, y: CGFloat, dotSize: CGFloat, opacity: CGFloat, level: Int, role: Role) {
            self.id = id
            self.x = x
            self.y = y
            self.dotSize = dotSize
            self.opacity = opacity
            self.level = level
            self.role = role
        }

        init(dot: Dot, opacity: CGFloat, role: Role) {
            self.init(id: dot.id, x: dot.x, y: dot.y, dotSize: dot.dotSize, opacity: opacity, level: dot.level, role: role)
        }
    }

    /// Range changes morph. Width changes paint the new geometry on the same frame.
    static func shouldMorph(rangeChanged: Bool, widthChanged: Bool) -> Bool {
        rangeChanged && !widthChanged
    }

    static func dots(columns: [[HeatmapDayCell]], range: HeatmapRange, matrixWidth: CGFloat) -> [Dot] {
        let columnCount = columns.count
        guard columnCount > 0 else { return [] }
        let paint = CommitHeatmapLayout.metrics(
            availableWidth: matrixWidth,
            columnCount: columnCount,
            range: range
        )
        let leading = CommitHeatmapLayout.columnLeadingX(
            matrixWidth: matrixWidth,
            columnCount: columnCount,
            dotSize: paint.dotSize,
            spacing: paint.spacing
        )
        let columnStride = paint.dotSize + paint.spacing
        let rowStride = paint.dotSize + CommitHeatmapLayout.rowSpacing(
            dotSize: paint.dotSize,
            columnSpacing: paint.spacing,
            range: range
        )
        var dots: [Dot] = []
        dots.reserveCapacity(columnCount * 7)
        for (column, cells) in columns.enumerated() {
            for (row, cell) in cells.enumerated() where !cell.isFuture {
                dots.append(Dot(
                    id: cell.id,
                    x: leading + CGFloat(column) * columnStride,
                    y: CGFloat(row) * rowStride,
                    dotSize: paint.dotSize,
                    level: cell.level
                ))
            }
        }
        return dots
    }

    static func contentHeight(columns: [[HeatmapDayCell]], range: HeatmapRange, matrixWidth: CGFloat) -> CGFloat {
        let rowCount = columns.map(\.count).max() ?? 0
        guard rowCount > 0 else { return 0 }
        let layout = CommitHeatmapLayout.metrics(
            availableWidth: matrixWidth,
            columnCount: max(columns.count, 1),
            range: range
        )
        let spacing = CommitHeatmapLayout.rowSpacing(
            dotSize: layout.dotSize,
            columnSpacing: layout.spacing,
            range: range
        )
        return CGFloat(rowCount) * layout.dotSize + CGFloat(max(0, rowCount - 1)) * spacing
    }

    static func canvasHeight(
        fromColumns: [[HeatmapDayCell]],
        toColumns: [[HeatmapDayCell]],
        fromRange: HeatmapRange,
        toRange: HeatmapRange,
        matrixWidth: CGFloat,
        progress: CGFloat,
        morphing: Bool,
        reduceMotion: Bool
    ) -> CGFloat {
        let toHeight = contentHeight(columns: toColumns, range: toRange, matrixWidth: matrixWidth)
        guard morphing, !reduceMotion else { return toHeight }
        let fromHeight = contentHeight(columns: fromColumns, range: fromRange, matrixWidth: matrixWidth)
        let t = min(1, max(0, progress))
        return fromHeight + (toHeight - fromHeight) * t
    }

    static func arrivingOpacity(_ progress: CGFloat) -> CGFloat {
        let t = min(1, max(0, progress))
        guard t > 0.5 else { return 0 }
        return (t - 0.5) / 0.5
    }

    static func departingOpacity(_ progress: CGFloat) -> CGFloat {
        let t = min(1, max(0, progress))
        guard t < 0.5 else { return 0 }
        return 1 - (t / 0.5)
    }

    /// Shared dates move by `cell.id`. New columns wait until halfway; old columns leave in the first half.
    /// Reduce Motion keeps every dot put and crossfades the two layouts.
    static func samples(from: [Dot], to: [Dot], progress: CGFloat, reduceMotion: Bool) -> [Sample] {
        let t = min(1, max(0, progress))
        if reduceMotion {
            var frames: [Sample] = []
            let fromOpacity = 1 - t
            let toOpacity = t
            if fromOpacity > 0.001 {
                frames.append(contentsOf: from.map { Sample(dot: $0, opacity: fromOpacity, role: .departing) })
            }
            if toOpacity > 0.001 {
                frames.append(contentsOf: to.map { Sample(dot: $0, opacity: toOpacity, role: .arriving) })
            }
            return frames
        }

        let fromByID = Dictionary(from.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        let toIDs = Set(to.map(\.id))
        var frames: [Sample] = []
        for dot in to {
            if let source = fromByID[dot.id] {
                frames.append(Sample(
                    id: dot.id,
                    x: source.x + (dot.x - source.x) * t,
                    y: source.y + (dot.y - source.y) * t,
                    dotSize: source.dotSize + (dot.dotSize - source.dotSize) * t,
                    opacity: 1,
                    level: dot.level,
                    role: .shared
                ))
            } else {
                let opacity = arrivingOpacity(t)
                if opacity > 0.001 {
                    frames.append(Sample(dot: dot, opacity: opacity, role: .arriving))
                }
            }
        }
        for dot in from where !toIDs.contains(dot.id) {
            let opacity = departingOpacity(t)
            if opacity > 0.001 {
                frames.append(Sample(dot: dot, opacity: opacity, role: .departing))
            }
        }
        return frames
    }

    static func render(
        fromColumns: [[HeatmapDayCell]],
        toColumns: [[HeatmapDayCell]],
        fromRange: HeatmapRange,
        toRange: HeatmapRange,
        matrixWidth: CGFloat,
        progress: CGFloat,
        reduceMotion: Bool,
        morphing: Bool
    ) -> [Sample] {
        let toDots = dots(columns: toColumns, range: toRange, matrixWidth: matrixWidth)
        guard morphing else {
            return toDots.map { Sample(dot: $0, opacity: 1, role: .shared) }
        }
        let fromDots = dots(columns: fromColumns, range: fromRange, matrixWidth: matrixWidth)
        return samples(from: fromDots, to: toDots, progress: progress, reduceMotion: reduceMotion)
    }
}
/// Reuses the expensive 26/52-week aggregation across unrelated parent redraws.
@MainActor
final class HeatmapSummaryMemo {
    struct Key: Equatable {
        let snapshot: CommitActivitySnapshot
        let projectsFingerprint: Int
        let range: HeatmapRange
    }

    private var key: Key?
    private var cached: HeatmapSummary?
    private(set) var buildCount = 0

    func summary(
        snapshot: CommitActivitySnapshot,
        projects: [RepoProject],
        range: HeatmapRange
    ) -> HeatmapSummary {
        let next = Key(
            snapshot: snapshot,
            projectsFingerprint: Self.projectsFingerprint(projects),
            range: range
        )
        if next == key, let cached { return cached }
        let built = DashboardMetrics.buildHeatmap(snapshot: snapshot, projects: projects, range: range)
        key = next
        cached = built
        buildCount += 1
        return built
    }

    static func projectsFingerprint(_ projects: [RepoProject]) -> Int {
        var hasher = Hasher()
        for project in projects {
            hasher.combine(project.path)
            hasher.combine(project.displayName)
            hasher.combine(project.recent)
            hasher.combine(project.dirtyCount)
            hasher.combine(project.changes.total)
            hasher.combine(project.port.rawValue)
            hasher.combine(project.starred)
            hasher.combine(project.sessions.sessionCount)
        }
        return hasher.finalize()
    }
}

struct CommitHeatmapCard: View {
    @AppStorage("fizzdeck.heatmap.range") private var rangeRaw = HeatmapRange.weeks26.rawValue
    @State private var showingFullHeatmap = false
    @State private var memo = HeatmapSummaryMemo()

    let snapshot: CommitActivitySnapshot
    let projects: [RepoProject]
    let onSelectDay: (String) -> Void

    private var range: HeatmapRange {
        HeatmapRange(rawValue: rangeRaw) ?? .weeks26
    }

    var body: some View {
        let data = memo.summary(snapshot: snapshot, projects: projects, range: range)
        let selection = Binding(get: { range }, set: { rangeRaw = $0.rawValue })
        CommitHeatmapContent(
            data: data, range: selection, onSelectDay: onSelectDay, onExpand: { showingFullHeatmap = true }
        )
        .sheet(isPresented: $showingFullHeatmap) {
            CommitHeatmapContent(data: data, range: selection, onSelectDay: { dayKey in
                showingFullHeatmap = false
                onSelectDay(dayKey)
            })
            .padding(FizzSpacing.panel)
            .frame(width: 600)
            .background(FizzTheme.page)
            .focusEffectDisabled()
        }
    }
}

// Pointer and layout changes must not aggregate another 26/52 weeks of project history.
private struct CommitHeatmapContent: View {
    let data: HeatmapSummary
    @Binding var range: HeatmapRange
    let onSelectDay: (String) -> Void
    var onExpand: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredCell: HeatmapDayCell?
    @State private var hoveredColumn: Int?
    @State private var matrixWidth: CGFloat = 0
    @State private var morphFromColumns: [[HeatmapDayCell]]?
    @State private var morphFromRange: HeatmapRange?
    @State private var morphProgress: CGFloat = 1
    @State private var morphToken = 0

    var body: some View {
        Panel(title: FizzL10n.text("提交热力图", "Commit heatmap"), symbol: "square.grid.3x3", symbolInk: FizzTheme.secondaryInk) {
            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(data.totalCommits)")
                            .fizzHeroFigure()
                            .contentTransition(.numericText())
                            .foregroundStyle(.primary)
                            .fixedSize()

                        Text(FizzL10n.text("次 · 连续 \(data.currentStreak) 天", "\(data.totalCommits == 1 ? "commit" : "commits") · \(data.currentStreak)-day streak"))
                            .font(FizzTypography.caption)
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .animation(FizzMotion.resolved(reduceMotion, FizzMotion.spring), value: range)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibilitySummary)

                    Spacer(minLength: 0)
                    rangePicker
                }

                dotMatrix(columns: data.columns)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.size.width
                    } action: { newWidth in
                        if abs(matrixWidth - newWidth) > 0.5 { matrixWidth = newWidth }
                    }

                footer(summary: data)
            }
        } accessory: {
            if let onExpand {
                FizzIconButton(title: FizzL10n.text("打开完整热力图", "Open full heatmap"),
                               symbol: "arrow.up.left.and.arrow.down.right", height: .compact, action: onExpand)
            } else {
                FizzIconButton(title: FizzL10n.text("关闭热力图", "Close heatmap"), symbol: "xmark", height: .compact) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .overlay(alignment: .topLeading) {
            if onExpand == nil, let hoveredCell, let hoveredColumn {
                GeometryReader { proxy in
                    let layout = CommitHeatmapLayout.metrics(
                        availableWidth: matrixWidth,
                        columnCount: data.columns.count,
                        range: range
                    )
                    let bubbleWidth = min(238, max(140, proxy.size.width - 32))
                    let originX = CommitHeatmapLayout.hoverBubbleOriginX(
                        column: hoveredColumn,
                        columnCount: data.columns.count,
                        matrixWidth: matrixWidth,
                        dotSize: layout.dotSize,
                        spacing: layout.spacing,
                        bubbleWidth: bubbleWidth,
                        containerWidth: proxy.size.width,
                        contentInset: FizzSpacing.panel
                    )

                    Text(hoveredCell.rasterLabel())
                        .font(FizzTypography.caption(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .frame(width: bubbleWidth, alignment: .leading)
                        .glassEffect(.regular, in: Capsule())
                        .offset(x: originX, y: 46)
                        .transition(.opacity.combined(with: .scale(scale: 0.94)))
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: hoveredCell?.id)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.spring), value: hoveredColumn)
        .onChange(of: range) { hoveredCell = nil; hoveredColumn = nil }
        .onChange(of: morphToken) { _, token in
            guard morphFromRange != nil else { return }
            withAnimation(FizzMotion.fade(reduceMotion, FizzMotion.standard), completionCriteria: .logicallyComplete) {
                morphProgress = 1
            } completion: {
                if morphToken == token {
                    morphFromColumns = nil
                    morphFromRange = nil
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var accessibilitySummary: String {
        FizzL10n.text(
            "\(range.title)共 \(data.totalCommits) 次本人提交，当前连续 \(data.currentStreak) 天，最长连续 \(data.longestStreak) 天",
            "\(range.title). Your commits: \(data.totalCommits). Current streak: \(data.currentStreak) \(data.currentStreak == 1 ? "day" : "days"); longest: \(data.longestStreak) \(data.longestStreak == 1 ? "day" : "days")."
        )
    }

    private var rangePicker: some View {
        FizzSegmentedCapsule(
            items: HeatmapRange.allCases,
            selection: rangeControl,
            keyboardNavigation: true
        ) { item, selected in
            Text(item.title)
                .font(FizzTypography.caption(selected ? .semibold : .medium))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("热力图周期", "Heatmap range"))
    }

    private var rangeControl: Binding<HeatmapRange> {
        Binding(get: { range }, set: { selectRange($0) })
    }

    /// Captures the outgoing matrix before `range` publishes, so the morph starts on the same frame.
    private func selectRange(_ newRange: HeatmapRange) {
        guard newRange != range else { return }
        hoveredCell = nil
        hoveredColumn = nil
        let sourceColumns = data.columns
        let sourceRange = range
        guard CommitHeatmapTransition.shouldMorph(rangeChanged: true, widthChanged: false) else {
            range = newRange
            return
        }
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) {
            morphFromColumns = sourceColumns
            morphFromRange = sourceRange
            morphProgress = 0
            morphToken &+= 1
        }
        range = newRange
    }

    private func dotMatrix(columns: [[HeatmapDayCell]]) -> some View {
        let morphing = morphFromColumns != nil && morphFromRange != range
        let fromColumns = morphFromColumns ?? columns
        let fromRange = morphFromRange ?? range

        return CommitHeatmapDots(
            progress: morphing ? morphProgress : 1,
            morphing: morphing,
            reduceMotion: reduceMotion && morphing,
            fromColumns: fromColumns,
            toColumns: columns,
            fromRange: fromRange,
            toRange: range,
            matrixWidth: matrixWidth,
            hoveredID: hoveredCell?.id
        )
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let location):
                updateHover(at: location, columns: columns)
            case .ended:
                hoveredCell = nil
                hoveredColumn = nil
            }
        }
        .onTapGesture(coordinateSpace: .local) { location in
            selectDay(at: location, columns: columns)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hoveredCell?.rasterLabel(full: true) ?? accessibilitySummary)
        .accessibilityHint(FizzL10n.text("点击有提交的日期筛选项目", "Select a commit date to filter projects"))
        .padding(.vertical, 4)
    }

    private func updateHover(at point: CGPoint, columns: [[HeatmapDayCell]]) {
        guard let hit = hit(at: point, columns: columns) else {
            hoveredCell = nil
            hoveredColumn = nil
            return
        }
        let cell = columns[hit.column][hit.row]
        guard !cell.isFuture else {
            hoveredCell = nil
            hoveredColumn = nil
            return
        }
        if hoveredCell?.id != cell.id {
            hoveredCell = cell
            hoveredColumn = hit.column
        }
    }

    private func selectDay(at point: CGPoint, columns: [[HeatmapDayCell]]) {
        guard let hit = hit(at: point, columns: columns) else { return }
        let cell = columns[hit.column][hit.row]
        guard !cell.isFuture, cell.count > 0 else { return }
        onSelectDay(cell.id)
    }

    private func hit(at point: CGPoint, columns: [[HeatmapDayCell]]) -> (column: Int, row: Int)? {
        let rowCount = columns.map(\.count).max() ?? 0
        let layout = CommitHeatmapLayout.metrics(
            availableWidth: matrixWidth,
            columnCount: columns.count,
            range: range
        )
        let leading = CommitHeatmapLayout.columnLeadingX(
            matrixWidth: matrixWidth,
            columnCount: columns.count,
            dotSize: layout.dotSize,
            spacing: layout.spacing
        )
        let rowSpacing = CommitHeatmapLayout.rowSpacing(
            dotSize: layout.dotSize,
            columnSpacing: layout.spacing,
            range: range
        )
        guard let hit = CommitHeatmapLayout.hitCell(
            at: point,
            columnCount: columns.count,
            rowCount: rowCount,
            dotSize: layout.dotSize,
            spacing: layout.spacing,
            rowSpacing: rowSpacing,
            originX: leading
        ), columns.indices.contains(hit.column), columns[hit.column].indices.contains(hit.row) else {
            return nil
        }
        return hit
    }

    private func footer(summary: HeatmapSummary) -> some View {
        HStack(spacing: 8) {
            if let hoveredCell {
                Text(hoveredCell.rasterLabel())
                    .font(FizzTypography.caption)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityHidden(true)
            } else {
                Text(FizzL10n.text("最长连续 \(summary.longestStreak) 天 · 点击有提交的日期筛选项目", "Longest streak: \(summary.longestStreak) d · Select a commit date to filter projects"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(FizzL10n.isEnglish ? 2 : 1)
            }

            Spacer(minLength: 8)

            HStack(spacing: 3) {
                ForEach(0...4, id: \.self) { level in
                    FizzHeatmapDot(level: level)
                        .fill(FizzHeatmapDot.ink(level: level, tint: FizzTheme.violetInk))
                        .frame(width: 9, height: 9)
                }
            }
            .accessibilityHidden(true)
        }
    }
}

private struct CommitHeatmapDots: View, Animatable {
    var progress: CGFloat
    let morphing: Bool
    let reduceMotion: Bool
    let fromColumns: [[HeatmapDayCell]]
    let toColumns: [[HeatmapDayCell]]
    let fromRange: HeatmapRange
    let toRange: HeatmapRange
    let matrixWidth: CGFloat
    let hoveredID: String?

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let width = matrixWidth > 20 ? matrixWidth : 0
        let height = CommitHeatmapTransition.canvasHeight(
            fromColumns: fromColumns,
            toColumns: toColumns,
            fromRange: fromRange,
            toRange: toRange,
            matrixWidth: width > 20 ? width : matrixWidth,
            progress: morphing ? progress : 1,
            morphing: morphing,
            reduceMotion: reduceMotion
        )
        Canvas { context, size in
            let width = matrixWidth > 20 ? matrixWidth : size.width
            let frames = CommitHeatmapTransition.render(
                fromColumns: fromColumns,
                toColumns: toColumns,
                fromRange: fromRange,
                toRange: toRange,
                matrixWidth: width,
                progress: morphing ? progress : 1,
                reduceMotion: reduceMotion,
                morphing: morphing
            )
            for frame in frames {
                var dotContext = context
                dotContext.opacity = frame.opacity
                let rect = CGRect(x: frame.x, y: frame.y, width: frame.dotSize, height: frame.dotSize)
                let dot = FizzHeatmapDot(level: frame.level).path(in: rect)
                dotContext.fill(dot, with: .color(FizzHeatmapDot.ink(level: frame.level, tint: FizzTheme.violetInk)))
                if hoveredID == frame.id {
                    dotContext.stroke(dot, with: .color(FizzTheme.controlInk), lineWidth: 0.75)
                }
            }
        }
        .frame(height: height)
    }
}

extension HeatmapDayCell {
    func rasterLabel(full: Bool = false) -> String {
        let dateText = full ? date.formatted(.dateTime.year().month().day().locale(FizzL10n.locale)) : Format.monthDay(date)
        if count == 0 {
            return FizzL10n.text("\(dateText) · 无提交", "\(dateText) · No commits")
        }
        let entries = full ? projects[...] : projects.prefix(3)
        let breakdown = entries.map { "\($0.name) \($0.count)" }.joined(separator: FizzL10n.text("、", ", "))
        let total = FizzL10n.text("\(dateText) · \(count) 次提交", "\(dateText) · Commits: \(count)")
        return breakdown.isEmpty ? total : "\(total) · \(breakdown)"
    }
}

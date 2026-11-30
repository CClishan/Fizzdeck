import SwiftUI

struct FizzRasterMeter: View {
    let fraction: Double
    let ticks: Int
    let tint: Color
    var trackTint = FizzTheme.hairline

    var body: some View {
        Canvas { context, size in
            let paths = Self.paths(fraction: fraction, ticks: ticks, in: size)
            context.fill(paths.unlit, with: .color(trackTint))
            context.fill(paths.lit, with: .color(tint))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func paths(fraction: Double, ticks: Int, in size: CGSize) -> (lit: Path, unlit: Path) {
        var lit = Path(), unlit = Path()
        guard ticks > 0, size.width.isFinite, size.width >= 1.5, size.height.isFinite, size.height > 0 else {
            return (lit, unlit)
        }
        // Drop ticks on narrow surfaces rather than drawing overlapping or hairline strokes.
        let count = Int(min(CGFloat(min(ticks, 256)), max(1, (size.width / 3).rounded(.down))))
        let pitch = size.width / CGFloat(count)
        let width = min(2, max(1.5, pitch / 2))
        let value = fraction.isFinite ? min(1, max(0, fraction)) : 0
        let filled: Int
        if value == 0 { filled = 0 }
        else if value == 1 { filled = count }
        else { filled = max(1, min(count - 1, Int((value * Double(count)).rounded()))) }
        for index in 0..<count {
            let x = (CGFloat(index) + 0.5) * pitch - width / 2
            let tick = CGRect(x: x, y: 0, width: width, height: size.height)
            if index < filled { lit.addRect(tick) } else { unlit.addRect(tick) }
        }
        return (lit, unlit)
    }
}

struct AIWorkingEqualizer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Self.waveform(reduceMotion: reduceMotion)
            .foregroundStyle(FizzTheme.violetInk)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder static func waveform(reduceMotion: Bool) -> some View {
        if reduceMotion {
            bars(false)
        } else {
            PhaseAnimator([false, true]) { phase in bars(phase) } animation: { _ in .easeInOut(duration: 1.6) }
        }
    }

    private static func bars(_ phase: Bool) -> some View {
        let heights: [CGFloat] = phase ? [6, 4.5, 8, 5.5] : [3.5, 7, 5, 8]
        return HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(heights.indices, id: \.self) { index in
                Rectangle().frame(width: 1.5, height: heights[index])
            }
        }
        .frame(height: 8, alignment: .bottom)
    }
}

struct FizzHeatmapDot: Shape {
    let level: Int

    static func ink(level: Int, tint: Color) -> Color {
        level == 0 ? FizzTheme.controlInk.opacity(0.15) : tint.opacity(0.32 + Double(level) * 0.17)
    }

    static func level(count: Int, peak: Int) -> Int {
        guard count > 0, peak > 0 else { return 0 }
        return Int((4 * Double(min(count, peak)) / Double(peak)).rounded(.up))
    }

    func path(in rect: CGRect) -> Path {
        guard rect.width.isFinite, rect.height.isFinite, !rect.isEmpty else { return Path() }
        let size = min(rect.width, rect.height) * (level == 0 ? 0.46 : 0.72 + 0.07 * CGFloat(min(4, max(1, level))))
        return Path(ellipseIn: CGRect(x: rect.midX - size / 2, y: rect.midY - size / 2, width: size, height: size))
    }
}

struct ProjectRasterStrip: View {
    @Environment(\.calendar) private var calendar
    let project: RepoProject
    var ticks = 42

    var body: some View {
        let pattern = ProjectRasterPattern(weekly: project.weekly, sessions: project.sessions.recentSessions,
                                           now: .now, calendar: calendar)
        let ink = ProjectAccentColor.color(for: project.path)
        Canvas { context, size in
            var path = Path()
            path.addRects(pattern.bars(in: size, ticks: ticks))
            context.fill(path, with: .color(ink))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

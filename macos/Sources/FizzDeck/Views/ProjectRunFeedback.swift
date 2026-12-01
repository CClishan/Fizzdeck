import SwiftUI

struct ProjectRunFeedback: View {
    enum Phase: Equatable {
        case idle, running, succeeded, failed, stopped, waiting

        init(_ status: ScriptRunStatus) {
            self = switch status {
            case .running: .running
            case .succeeded: .succeeded
            case .failed: .failed
            case .stopped: .stopped
            }
        }

        var symbol: String {
            switch self {
            case .idle: "play.circle"
            case .running: "ellipsis.circle"
            case .succeeded: "checkmark.circle.fill"
            case .failed: "xmark.circle.fill"
            case .stopped: "stop.circle"
            case .waiting: "clock"
            }
        }

        var ink: Color {
            switch self {
            case .running: FizzTheme.blueInk
            case .succeeded: FizzTheme.statusSuccess
            case .failed: FizzTheme.statusDanger
            case .idle, .stopped, .waiting: FizzTheme.secondaryInk
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let phase: Phase
    var startedAt: Date?
    var duration: TimeInterval?
    var followsFailure = false

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            HStack(spacing: FizzSpacing.row) {
                FizzIcon(.md, symbol: phase.symbol, ink: phase.ink)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 28, height: 28)
                    .background(phase.ink.opacity(0.12), in: RoundedRectangle(cornerRadius: FizzRadius.control))
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .font(FizzTypography.body(.semibold))
                    .contentTransition(.opacity)
                Spacer(minLength: 4)
                if phase == .running, let startedAt {
                    TimelineView(.periodic(from: startedAt, by: 1)) { clock in
                        elapsed(clock.date.timeIntervalSince(startedAt), decimals: 0)
                    }
                } else if let duration {
                    elapsed(duration, decimals: 1)
                }
            }
            if phase != .idle { trace }
        }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.standard), value: phase)
    }

    private func elapsed(_ seconds: TimeInterval, decimals: Int) -> some View {
        let value = max(0, seconds).formatted(.number.precision(.fractionLength(decimals)).locale(FizzL10n.locale))
        return Text(verbatim: FizzL10n.text("\(value) 秒", "\(value)s"))
            .font(FizzTypography.monoSmall)
            .contentTransition(.numericText())
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: value)
    }

    private var trace: some View {
        HStack(spacing: 3) {
            if followsFailure { Capsule().fill(FizzTheme.statusDanger).frame(width: 16) }
            switch phase {
            case .running where !reduceMotion: RunTraceSweep()
            case .running: Capsule().fill(phase.ink.opacity(0.5))
            case .succeeded, .failed: Capsule().fill(phase.ink)
            case .stopped, .waiting, .idle: Capsule().fill(phase.ink.opacity(0.24))
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

private struct RunTraceSweep: View {
    @State private var sweeping = false

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let ink = FizzTheme.blueInk
            Capsule().fill(ink.opacity(0.17))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(.linearGradient(colors: [ink.opacity(0), ink], startPoint: .leading, endPoint: .trailing))
                        .frame(width: width * 0.34)
                        .offset(x: sweeping ? width : -width * 0.34)
                }
                .clipShape(Capsule())
        }
        .onAppear { sweeping = true }
        .animation(.linear(duration: 1.1).repeatForever(autoreverses: false), value: sweeping)
    }
}

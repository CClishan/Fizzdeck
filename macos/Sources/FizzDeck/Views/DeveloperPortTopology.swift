import SwiftUI

struct DeveloperPortTopology<Actions: View>: View {
    let rows: [DeveloperListener]
    let wide: Bool
    let actions: (DeveloperListener) -> Actions

    @State private var hoveredPort: Int?

    private let cardMinimum: CGFloat = 296
    private let wireMinimum: CGFloat = 70

    var body: some View {
        let byPort = Dictionary(grouping: rows, by: \.conflict.port)
        let ports = byPort.keys.sorted()
        let verifiedPorts = Set(rows.lazy.filter { $0.displayProject != nil }.map(\.conflict.port))

        ViewThatFits(in: .horizontal) {
            topology(ports: ports, verifiedPorts: verifiedPorts, cards: portCards(ports, byPort: byPort, wired: true))
            portCards(ports, byPort: byPort, wired: false)
        }
        .frame(maxWidth: .infinity)
    }

    private func topology(ports: [Int], verifiedPorts: Set<Int>, cards: some View) -> some View {
        let macWidth: CGFloat = wide ? 192 : 160
        let minimumWidth = macWidth + wireMinimum + cardMinimum
        let detail = FizzL10n.text("\(ports.count) 个监听端口", SessionSummaryText.englishCount(ports.count, "listening port"))
        let activePort = hoveredPort

        return HStack(spacing: 0) {
            FizzMacNode(detail: detail)
                .frame(width: macWidth)
            Spacer(minLength: wireMinimum)
            cards
                .frame(minWidth: cardMinimum, maxWidth: 416)
                .layoutPriority(1)
                .alignmentGuide(VerticalAlignment.center) { min($0.height / 2, 156) }
        }
        .frame(minWidth: minimumWidth, idealWidth: minimumWidth, maxWidth: 880)
        .backgroundPreferenceValue(FizzTopologyAnchors.self) { anchors in
            GeometryReader { geometry in
                Canvas { context, _ in
                    guard let machineAnchor = anchors[.machine] else { return }
                    let machine = geometry[machineAnchor]
                    let steps = CGFloat(max(0, ports.count - 1))
                    let step = min(6, machine.height * 0.5 / max(1, steps))
                    var activeWire: (path: Path, dash: [CGFloat])?
                    for (index, port) in ports.enumerated() {
                        guard let anchor = anchors[.port(port)] else { continue }
                        let card = geometry[anchor]
                        let offset = (CGFloat(index) - steps / 2) * step
                        let start = CGPoint(x: machine.maxX, y: machine.midY + offset)
                        let end = CGPoint(x: card.minX, y: card.midY)
                        let bend = (end.x - start.x) * 0.55
                        var wire = Path()
                        wire.move(to: start)
                        wire.addCurve(to: end, control1: CGPoint(x: start.x + bend, y: start.y),
                                      control2: CGPoint(x: end.x - bend, y: end.y))
                        let verified = verifiedPorts.contains(port)
                        let dash: [CGFloat] = verified ? [] : [3, 3]
                        if port == activePort {
                            activeWire = (wire, dash)
                        } else {
                            context.stroke(wire, with: .color(FizzTheme.secondaryInk.opacity(verified ? 0.62 : 0.44)),
                                           style: StrokeStyle(lineWidth: 1, dash: dash))
                        }
                    }
                    if let activeWire {
                        context.stroke(activeWire.path, with: .color(FizzTheme.controlInk.opacity(0.72)),
                                       style: StrokeStyle(lineWidth: 2, dash: activeWire.dash))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func portCards(_ ports: [Int], byPort: [Int: [DeveloperListener]], wired: Bool) -> some View {
        VStack(spacing: FizzSpacing.row) {
            ForEach(ports, id: \.self) { port in
                let card = portCard(port, listeners: byPort[port, default: []])
                if wired {
                    card
                        .overlay {
                            if hoveredPort == port && FizzFocusVisibility.shared.showsKeyboardRing {
                                RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous)
                                    .strokeBorder(FizzTheme.focusStroke, lineWidth: 1)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                        }
                        .anchorPreference(key: FizzTopologyAnchors.self, value: .bounds) { [.port(port): $0] }
                        .onHover { inside in
                            if inside || hoveredPort == port { hoveredPort = inside ? port : nil }
                        }
                        .onDisappear {
                            if hoveredPort == port { hoveredPort = nil }
                        }
                } else {
                    card
                }
            }
        }
    }

    private func portCard(_ port: Int, listeners: [DeveloperListener]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(verbatim: ":\(port)")
                    .font(FizzTypography.mono(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                FizzStatusDot(tint: FizzTheme.statusSuccess)
            }
            ForEach(listeners) { row in
                if row.id != listeners.first?.id { FizzSectionDivider() }
                processRow(row)
            }
        }
        .padding(FizzSpacing.card)
        .fizzCard(radius: FizzRadius.card, fill: FizzTheme.elevatedFill)
    }

    private func processRow(_ row: DeveloperListener) -> some View {
        let project = row.displayProject
        let title = project?.title ?? FizzL10n.text("归属未核实", "Project not verified")
        let command = row.process.displayCommand
        let uid = row.process.uid.map(String.init) ?? FizzL10n.text("未知", "Unknown")
        let details = VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: title)
                    .font(FizzTypography.cardTitle)
                    .foregroundStyle(project == nil ? .secondary : .primary)
                    .truncationMode(.middle)
                if project != nil {
                    Text(row.owner == nil ? FizzL10n.text("外部监听", "External listener") : FizzL10n.text("受管", "Managed"))
                        .font(FizzTypography.micro)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .help(project == nil ? title : row.label)
            Text(verbatim: command)
                .truncationMode(.middle)
                .help(command)
            Text(verbatim: "PID \(row.process.pid) · UID \(uid)")
        }
        .font(FizzTypography.monoSmall)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .textSelection(.enabled)

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: FizzSpacing.row) {
                details.frame(idealWidth: 136, maxWidth: .infinity, alignment: .leading)
                actions(row)
            }
            VStack(alignment: .leading, spacing: 5) {
                details
                actions(row)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

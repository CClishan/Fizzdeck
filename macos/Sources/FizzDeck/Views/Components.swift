import SwiftUI

enum FizzButtonProminence {
    case primary
    case secondary
}

struct FizzCheckboxStyle: ToggleStyle {
    @Environment(\.labelsVisibility) private var labelsVisibility
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false
    var showsFocusRing = true
    var leadingInset: CGFloat = 0

    func makeBody(configuration: Configuration) -> some View {
        let flip = { configuration.isOn.toggle() }
        let box = RoundedRectangle(cornerRadius: FizzRadius.micro)
        return Button(action: flip) {
            HStack(spacing: 8) {
                box.fill(configuration.isOn
                    ? FizzTheme.controlInk.mix(with: FizzTheme.paperWhite, by: hovered ? 0.10 : 0, in: .perceptual)
                    : (hovered ? FizzTheme.selectedFill : .clear))
                    .overlay {
                        if configuration.isOn {
                            FizzIcon(.xs, symbol: "checkmark-stroke", ink: FizzTheme.primaryButtonInk)
                        } else {
                            box.strokeBorder(hovered ? FizzTheme.secondaryInk : FizzTheme.focusStroke, lineWidth: 1)
                        }
                    }
                    .frame(width: 14, height: 14)
                    .frame(minHeight: 20)
                    .opacity(isEnabled ? 1 : 0.46)

                if labelsVisibility != .hidden { configuration.label }
            }
            .padding(.leading, leadingInset)
            .contentShape(RoundedRectangle(cornerRadius: FizzRadius.control))
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: flip)
        .fizzQuietFocus(showsFocusRing)
        .onHover { hovered = $0 && isEnabled }
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: hovered)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
        }
    }
}

enum FizzActionButtonLayout {
    static func maxLabelWidth(fullWidth: Bool) -> CGFloat? {
        fullWidth ? .infinity : nil
    }
}

struct FizzActionButton: View {
    let title: String
    var symbol: String? = nil
    var height: FizzControlHeight = .standard
    var prominence: FizzButtonProminence = .secondary
    var role: ButtonRole? = nil
    var iconInk: Color? = nil
    var keyboardNavigation = false
    var fullWidth = false
    let action: () -> Void

    private var isProminent: Bool { prominence == .primary && role != .destructive }

    var body: some View {
        Button(role: role, action: action) {
            sizedLabel
                .contentShape(Capsule())
                .modifier(FizzGlassLabelInk(prominent: isProminent))
        }
        .buttonBorderShape(.capsule)
        .modifier(FizzGlassButtonAppearance(prominent: isProminent, shape: Capsule()))
        .controlSize(height.glassControlSize)
        .frame(height: height.rawValue)
        .fizzKeyboardAction(keyboardNavigation, action: action)
        .fizzQuietFocus(radius: height.rawValue / 2)
    }

    private var labelRow: some View {
        HStack(spacing: 6) {
            if let symbol {
                FizzIcon(.sm, symbol: symbol, ink: iconInk)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(FizzTypography.body(.medium))
                .lineLimit(1, reservesSpace: false)
        }
        .padding(.horizontal, 10)
        .frame(height: height.rawValue)
    }

    @ViewBuilder private var sizedLabel: some View {
        if let maxWidth = FizzActionButtonLayout.maxLabelWidth(fullWidth: fullWidth) {
            labelRow.frame(maxWidth: maxWidth)
        } else {
            labelRow
        }
    }
}

struct FizzIconButton: View {
    let title: String
    let symbol: String
    var height: FizzControlHeight = .standard
    var prominence: FizzButtonProminence = .secondary
    var role: ButtonRole? = nil
    var iconInk: Color? = nil
    var selected = false
    let action: () -> Void

    private var isProminent: Bool { prominence == .primary && role != .destructive }

    var body: some View {
        let side = height.rawValue
        Button(role: role, action: action) {
            FizzIcon(height == .standard ? .md : .sm, symbol: symbol, ink: iconInk)
                .frame(width: side, height: side)
                .background {
                    if selected {
                        Circle().fill(FizzTheme.selectedFill)
                    }
                }
                .contentShape(Circle())
                .modifier(FizzGlassLabelInk(prominent: isProminent))
        }
        .buttonBorderShape(.circle)
        .modifier(FizzGlassButtonAppearance(prominent: isProminent, shape: Circle()))
        .controlSize(height.glassControlSize)
        .frame(width: height.rawValue, height: height.rawValue)
        .fizzQuietFocus(radius: height.rawValue / 2)
        .accessibilityLabel(title)
        .help(title)
    }
}

struct FizzMenuButton<Items: View>: View {
    let title: String
    var symbol = "ellipsis"
    var height: FizzControlHeight = .compact
    @ViewBuilder let items: Items

    var body: some View {
        let side = height.rawValue
        Menu {
            items
        } label: {
            // The borderless menu still reserves a hidden arrow, which shoves a label icon left of center.
            Color.clear
                .frame(width: side, height: side)
                .contentShape(Circle())
                .accessibilityHidden(true)
        }
        .menuIndicator(.hidden)
        .fizzGlassMenu(height: height, width: side, in: Circle())
        .overlay(alignment: .center) {
            FizzIcon(height == .standard ? .md : .sm, symbol: symbol, ink: FizzTheme.controlInk)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .accessibilityLabel(title)
        .help(title)
    }
}

struct FizzTextMenu<Items: View>: View {
    let title: String
    var height: FizzControlHeight = .standard
    @ViewBuilder let items: Items

    var body: some View {
        Menu {
            items
        } label: {
            Text(title)
                .font(FizzTypography.body(.medium))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .menuIndicator(.visible)
        .fizzGlassMenu(height: height, in: Capsule())
    }
}

struct FizzMenuPicker<Selection: Hashable, Options: View>: View {
    let title: String
    let value: String
    @Binding var selection: Selection
    @ViewBuilder let options: Options

    var body: some View {
        FizzTextMenu(title: value, height: .compact) {
            Picker(title, selection: $selection) { options }
                .pickerStyle(.inline)
                .labelsHidden()
        }
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .help(value)
    }
}

private extension View {
    func fizzGlassMenu(height: FizzControlHeight, width: CGFloat? = nil, in shape: some InsettableShape) -> some View {
        self
            .menuStyle(.borderlessButton)
            .buttonStyle(.plain)
            .controlSize(height.glassControlSize)
            .foregroundStyle(FizzTheme.controlInk)
            .padding(.horizontal, width == nil ? 9 : 0)
            .frame(width: width, height: height.rawValue)
            .contentShape(shape)
            .fizzQuietFocus(radius: height.rawValue / 2)
            // Menu ignores the glass button style and still draws its own gray bezel.
            .modifier(FizzQuietGlass(shape: shape))
    }
}

private extension FizzControlHeight {
    var glassControlSize: ControlSize { self == .standard ? .regular : .small }
}

private struct FizzGlassButtonAppearance<Outline: InsettableShape>: ViewModifier {
    let prominent: Bool
    let shape: Outline

    func body(content: Content) -> some View {
        if prominent {
            content.buttonStyle(FizzPrimaryButtonStyle(shape: shape))
        } else {
            content.buttonStyle(FizzQuietButtonStyle(shape: shape))
        }
    }
}

private struct FizzPrimaryButtonStyle<Outline: Shape>: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered = false
    let shape: Outline

    func makeBody(configuration: Configuration) -> some View {
        // Prominent system glass can drop its tint in macOS windows. Keep the ink pair stable.
        configuration.label
            .background {
                shape.fill(isEnabled ? FizzTheme.primaryButtonTint : FizzTheme.selectedFill)
                    .overlay {
                        if isEnabled {
                            shape.fill(FizzTheme.primaryButtonInk.opacity(configuration.isPressed ? 0.18 : hovered ? 0.08 : 0))
                        }
                    }
            }
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.tactile), value: configuration.isPressed)
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.tactile), value: hovered)
            .onHover { hovered = $0 }
    }
}

private struct FizzQuietButtonStyle<Outline: InsettableShape>: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let shape: Outline

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(FizzQuietGlass(shape: shape))
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.tactile), value: configuration.isPressed)
    }
}

struct FizzMatteControl<Outline: InsettableShape>: View {
    @Environment(\.displayScale) private var scale
    let shape: Outline
    var highlighted = false

    var body: some View {
        shape.fill(FizzTheme.elevatedFill)
            .overlay { shape.fill(highlighted ? FizzTheme.mutedFill : .clear) }
            .overlay { shape.strokeBorder(FizzTheme.stroke, lineWidth: 1 / max(scale, 1)) }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct FizzQuietSurface<Outline: InsettableShape>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var scale
    let shape: Outline
    var highlighted = false

    var body: some View {
        let line = 1 / max(scale, 1)
        Group {
            if colorScheme == .dark {
                FizzMatteControl(shape: shape, highlighted: highlighted)
            } else {
                shape.fill(highlighted ? FizzTheme.mutedFill : FizzTheme.elevatedFill)
                    .overlay { shape.strokeBorder(FizzTheme.stroke, lineWidth: line) }
                    .shadow(color: FizzTheme.shadowInk.opacity(0.04), radius: 1.5, y: 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct FizzQuietGlass<Outline: InsettableShape>: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false
    let shape: Outline

    func body(content: Content) -> some View {
        content
            .background { FizzQuietSurface(shape: shape, highlighted: isEnabled && hovering) }
            .onHover { hovering = $0 }
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.tactile), value: hovering)
    }
}

private struct FizzGlassLabelInk: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    let prominent: Bool

    func body(content: Content) -> some View {
        if prominent {
            let ink = isEnabled ? FizzTheme.primaryButtonInk : FizzTheme.tertiaryInk
            content.foregroundStyle(ink).environment(\.fizzIconInk, ink)
        } else if colorScheme == .dark {
            let ink = isEnabled ? FizzTheme.controlInk : FizzTheme.tertiaryInk
            content.foregroundStyle(ink).environment(\.fizzIconInk, ink)
        } else {
            content
        }
    }
}

struct FizzPageHeader<Period: View>: View {
    let title: String
    let subtitle: String
    private let primaryAction: FizzActionButton?
    private let period: Period

    init(
        title: String,
        subtitle: String,
        primaryAction: FizzActionButton? = nil,
        @ViewBuilder period: () -> Period
    ) {
        self.title = title
        self.subtitle = subtitle
        self.period = period()
        var primaryAction = primaryAction
        primaryAction?.height = .standard
        primaryAction?.prominence = .primary
        primaryAction?.keyboardNavigation = true
        self.primaryAction = primaryAction
    }

    init(title: String, subtitle: String, primaryAction: FizzActionButton? = nil) where Period == EmptyView {
        self.init(title: title, subtitle: subtitle, primaryAction: primaryAction) { EmptyView() }
    }

    var body: some View {
        HStack(alignment: .top, spacing: FizzSpacing.grid) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(FizzTypography.pageTitle)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle)
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: FizzSpacing.row) {
                period
                primaryAction
            }
            .frame(height: FizzControlHeight.standard.rawValue)
            .fixedSize(horizontal: true, vertical: false)
        }
    }
}

struct FizzSheetHeader: View {
    let title: String
    var subtitle: String? = nil
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: FizzSpacing.grid) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(FizzTypography.pageTitle)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(FizzTypography.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            FizzIconButton(title: FizzL10n.text("关闭", "Close"), symbol: "xmark", height: .compact, action: onClose)
        }
    }
}

struct FizzSheetFooter<Actions: View>: View {
    @ViewBuilder let actions: Actions

    var body: some View {
        HStack(spacing: FizzSpacing.row) {
            actions
        }
        .frame(maxWidth: .infinity, minHeight: FizzControlHeight.standard.rawValue, alignment: .trailing)
    }
}

struct FizzEyebrow: View {
    let title: String

    var body: some View {
        Text(verbatim: FizzTypography.eyebrowTitle(title))
            .font(FizzTypography.eyebrow)
            .tracking(FizzTypography.eyebrowTracking)
            .foregroundStyle(.secondary)
            .accessibilityLabel(title)
    }
}

/// A small, stationary engraving. It never represents activity or progress.
struct FizzRasterTexture: View {
    var body: some View {
        Canvas { context, size in
            var strokes = Path()
            for (index, height) in [6, 8, 10, 14, 18, 21, 23, 24, 23, 21, 18, 14, 10, 8, 6].enumerated() {
                let height = CGFloat(height)
                strokes.addRect(CGRect(x: CGFloat(index) * 4, y: (size.height - height) / 2, width: 1.5, height: height))
            }
            context.fill(strokes, with: .color(Color.primary.opacity(0.10)))
        }
        .frame(width: 58, height: 26)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct FizzHeroMetricCard: View {
    let title: String
    let value: String
    let subtitle: String
    var change: Double? = nil
    var samples: [Double?] = []

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            FizzEyebrow(title: title)
                .frame(height: 16)

            HStack(alignment: .firstTextBaseline, spacing: FizzSpacing.row) {
                Text(value)
                    .fizzHeroFigure()
                    .minimumScaleFactor(0.75)
                if let change, change.isFinite {
                    let rounded = (change * 100).rounded() / 100
                    let arrow = switch rounded {
                    case ..<0: "↓"
                    case 0: ""
                    default: "↑"
                    }
                    let percent = abs(rounded).formatted(.percent.precision(.fractionLength(0)))
                    Text("\(arrow)\(percent)")
                        .font(FizzTypography.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(FizzL10n.text("较上期 \(arrow)\(percent)", "\(arrow)\(percent) vs. last period"))
                }
            }
            .frame(minHeight: 36)

            Text(subtitle)
                .font(FizzTypography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)
                .fixedSize(horizontal: false, vertical: true)

            FizzSparkline(samples: samples)
                .stroke(Color.secondary.opacity(0.72), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                .padding(1)
                .frame(height: 20)
                .accessibilityHidden(true)
        }
        .lineLimit(1)
        .fizzSubcard()
        .accessibilityElement(children: .combine)
    }
}

struct FizzSparkline: Shape {
    let samples: [Double?]

    func path(in rect: CGRect) -> Path {
        let known = samples.compactMap { $0 }
        guard samples.count > 1, !rect.isEmpty, known.allSatisfy(\.isFinite),
              let low = known.min(), let high = known.max() else {
            return Path()
        }

        let span = high - low
        guard span.isFinite else { return Path() }
        let step = rect.width / CGFloat(samples.count - 1)
        return Path { path in
            for (index, sample) in samples.enumerated() {
                guard let sample else { continue }
                let fraction = span == 0 ? 0.5 : CGFloat((sample - low) / span)
                let point = CGPoint(x: rect.minX + CGFloat(index) * step, y: rect.maxY - fraction * rect.height)
                if index > 0, samples[index - 1] != nil {
                    path.addLine(to: point)
                } else if index < samples.count - 1, samples[index + 1] != nil {
                    path.move(to: point)
                } else {
                    path.move(to: CGPoint(x: max(rect.minX, point.x - 0.5), y: point.y))
                    path.addLine(to: CGPoint(x: min(rect.maxX, point.x + 0.5), y: point.y))
                }
            }
        }
    }
}

extension View {
    func fizzStatus(_ tint: Color) -> some View {
        HStack(spacing: 5) {
            FizzStatusDot(tint: tint)
            self.foregroundStyle(.primary)
        }
    }

    func fizzSubcard() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(FizzSpacing.card)
            .fizzCard(radius: FizzRadius.card, fill: FizzTheme.elevatedFill)
    }
}

struct TagChip: View {
    let text: String
    var tint: Color = .secondary
    var compact = false

    var body: some View {
        Text(text)
            .font(compact ? FizzTypography.micro : FizzTypography.caption(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, compact ? 6 : 8)
            .padding(.vertical, compact ? 2 : 3)
            .background(tint.opacity(0.11), in: Capsule())
            .lineLimit(1)
    }
}

struct GlassStatCard: View {
    let title: String
    let value: String
    let detail: String?
    let symbol: String
    var tint: Color = .secondary
    var statusColor: Color?
    var valuePlaceholder = false
    var emphasizesValue = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                FizzIcon(.sm, symbol: symbol, ink: tint == .secondary ? nil : tint)
                if emphasizesValue {
                    FizzEyebrow(title: title)
                } else {
                    Text(title).foregroundStyle(.secondary)
                }
            }
            .font(FizzTypography.caption(.medium))

            HStack(spacing: 6) {
                if valuePlaceholder {
                    FizzShimmerPlaceholder(width: 94, height: emphasizesValue ? 30 : 20)
                } else {
                    if let statusColor {
                        FizzStatusDot(tint: statusColor)
                    }
                    Text(value)
                        .font(emphasizesValue ? FizzTypography.heroFigure : FizzTypography.pageTitle)
                        .tracking(emphasizesValue ? FizzTypography.heroTracking : 0)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }

            if let detail {
                Text(detail)
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .fizzSubcard()
    }
}

struct Panel<Content: View, Accessory: View>: View {
    let title: String
    let symbol: String?
    let symbolInk: Color?
    let fillHeight: Bool
    let content: Content
    let accessory: Accessory

    init(title: String, symbol: String? = nil, symbolInk: Color? = nil, fillHeight: Bool = false, @ViewBuilder content: () -> Content) where Accessory == EmptyView {
        self.title = title
        self.symbol = symbol
        self.symbolInk = symbolInk
        self.fillHeight = fillHeight
        self.content = content()
        self.accessory = EmptyView()
    }

    init(
        title: String,
        symbol: String? = nil,
        symbolInk: Color? = nil,
        fillHeight: Bool = false,
        @ViewBuilder content: () -> Content,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.symbol = symbol
        self.symbolInk = symbolInk
        self.fillHeight = fillHeight
        self.content = content()
        self.accessory = accessory()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            HStack(spacing: 7) {
                if let symbol {
                    FizzIcon(.md, symbol: symbol, ink: symbolInk)
                        .frame(width: 16)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(FizzTypography.sectionTitle)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 12)
                accessory
            }
            .frame(minHeight: FizzControlHeight.compact.rawValue)

            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: fillHeight ? .infinity : nil, alignment: .topLeading)
        .padding(FizzSpacing.panel)
        .fizzCard(radius: FizzRadius.panel)
    }
}

struct ProjectAccentDot: View {
    let path: String

    var body: some View {
        Circle()
            .fill(ProjectAccentColor.color(for: path))
            .frame(width: 6, height: 6)
            .accessibilityHidden(true)
    }
}

struct FizzStatusDot: View {
    let tint: Color

    var body: some View {
        Circle().fill(tint).frame(width: 6, height: 6).accessibilityHidden(true)
    }
}

struct RunningPulseDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    var body: some View {
        ZStack {
            if !reduceMotion {
                Circle()
                    .fill(FizzTheme.statusSuccess.opacity(0.32))
                    .frame(width: 6, height: 6)
                    .scaleEffect(pulsing ? 2.2 : 1.0)
                    .opacity(pulsing ? 0 : 0.65)
                    .animation(
                        .easeOut(duration: 2.4).repeatForever(autoreverses: false),
                        value: pulsing
                    )
            }

            FizzStatusDot(tint: FizzTheme.statusSuccess)
        }
        .frame(width: 6, height: 6)
        .onAppear {
            if !reduceMotion {
                pulsing = true
            }
        }
        .accessibilityHidden(true)
    }
}

enum FizzScrollMetrics {
    static let topThreshold: CGFloat = 8

    static func isPastTop(_ offset: CGFloat, threshold: CGFloat = topThreshold) -> Bool {
        offset > threshold
    }
}

struct FizzScrollPastTopKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

private struct FizzScrollPastTopModifier: ViewModifier {
    @State private var pastTop = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { geometry in
                FizzScrollMetrics.isPastTop(geometry.contentOffset.y)
            } action: { _, newValue in
                pastTop = newValue
            }
            .preference(key: FizzScrollPastTopKey.self, value: pastTop)
    }
}

struct FizzSectionDivider: View {
    @Environment(\.displayScale) private var scale
    var axis: Axis = .horizontal

    var body: some View {
        let pixel = 1 / max(scale, 1)
        Rectangle()
            .fill(FizzTheme.hairline)
            .frame(width: axis == .vertical ? pixel : nil,
                   height: axis == .horizontal ? pixel : nil)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

struct FizzScrollTopHairline: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let visible: Bool

    var body: some View {
        FizzSectionDivider()
            .opacity(visible ? 1 : 0)
            .animation(
                FizzMotion.resolved(reduceMotion, FizzMotion.quick),
                value: visible
            )
    }
}

extension View {
    func fizzSwitchStyle() -> some View {
        toggleStyle(.switch).tint(FizzTheme.controlInk).fizzQuietFocus()
    }

    func fizzTracksScrollPastTop() -> some View {
        modifier(FizzScrollPastTopModifier())
    }

    @ViewBuilder func fizzKeyboardAction(_ enabled: Bool = true, action: @escaping () -> Void) -> some View {
        if enabled { modifier(FizzKeyboardAction(action: action)) } else { self }
    }

    @ViewBuilder func fizzQuietFocus(_ enabled: Bool = true, radius: CGFloat = FizzRadius.control) -> some View {
        if enabled { modifier(FizzQuietFocus(radius: radius)) } else { self }
    }
}

private struct FizzQuietFocus: ViewModifier {
    @FocusState private var focused: Bool
    let radius: CGFloat

    func body(content: Content) -> some View {
        let showsRing = focused && FizzFocusVisibility.shared.showsKeyboardRing
        content
            .focused($focused)
            .focusEffectDisabled()
            .overlay {
                if showsRing {
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(FizzTheme.focusStroke, lineWidth: FizzTheme.hairlineWidth)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}

private struct FizzKeyboardAction: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled
    let action: () -> Void

    func body(content: Content) -> some View {
        content
            .focusable(isEnabled, interactions: .edit)
            .focusEffectDisabled()
            .onKeyPress(keys: [.space, .return], phases: .down) { key in
                guard isEnabled, key.modifiers.intersection([.command, .option, .control, .shift]).isEmpty else { return .ignored }
                action()
                return .handled
            }
    }
}

enum FizzSelectionMotion {
    case morph, fade

    init(reduceMotion: Bool) { self = reduceMotion ? .fade : .morph }

    var layoutAnimation: Animation? { self == .morph ? FizzMotion.morph : nil }
    var glassAnimation: Animation { self == .morph ? FizzMotion.morph : FizzMotion.panel }
    func matchedID(_ id: String) -> String? { self == .morph ? id : nil }
}

extension View {
    /// Apply Liquid Glass directly to the content so GlassEffectContainer composites labels above the material.
    func fizzSelectionGlass(visible: Bool, id: String, namespace: Namespace.ID, motion: FizzSelectionMotion) -> some View {
        self
            .glassEffect(visible ? .regular : .identity, in: Capsule())
            .glassEffectID(visible ? motion.matchedID(id) : nil, in: namespace)
            .glassEffectTransition(motion == .morph ? .matchedGeometry : .identity)
    }
}

enum FizzSegmentKeyboard {
    static func target<Item: Equatable>(for key: KeyEquivalent, modifiers: EventModifiers,
                                        focused: Item, items: [Item], direction: LayoutDirection) -> Item? {
        guard modifiers.intersection([.command, .option, .control, .shift]).isEmpty,
              let index = items.firstIndex(of: focused) else { return nil }
        switch key {
        case .space, .return: return focused
        case .leftArrow, .rightArrow:
            let forward = (key == .rightArrow) == (direction == .leftToRight)
            return items[(index + (forward ? 1 : items.count - 1)) % items.count]
        default: return nil
        }
    }
}

struct FizzSegmentedCapsule<Item: Hashable, Label: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction
    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var focusedItem: Item?

    let items: [Item]
    @Binding var selection: Item
    var height: FizzControlHeight
    var horizontalPadding: CGFloat
    var keyboardNavigation: Bool
    let label: (Item, Bool) -> Label

    @Namespace private var namespace
    private let inset: CGFloat = 2

    init(
        items: [Item],
        selection: Binding<Item>,
        height: FizzControlHeight = .standard,
        horizontalPadding: CGFloat = 8,
        keyboardNavigation: Bool = true,
        @ViewBuilder label: @escaping (Item, Bool) -> Label
    ) {
        self.items = items
        self._selection = selection
        self.height = height
        self.horizontalPadding = horizontalPadding
        self.keyboardNavigation = keyboardNavigation
        self.label = label
    }

    var body: some View {
        let motion = FizzSelectionMotion(reduceMotion: reduceMotion)
        GlassEffectContainer(spacing: 0) {
            HStack(spacing: 1) {
                ForEach(items, id: \.self) { item in
                    let selected = selection == item
                    Button { select(item) } label: {
                        label(item, selected)
                            .foregroundStyle(FizzTheme.controlInk.opacity(selected ? 1 : 0.64))
                            .padding(.horizontal, horizontalPadding)
                            .frame(height: height.rawValue - 2 * inset)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .modifier(SegmentSelectionSurface(selected: selected, scheme: colorScheme, namespace: namespace, motion: motion))
                    .focusable(keyboardNavigation && isEnabled, interactions: .edit)
                    .focused($focusedItem, equals: item)
                    .focusEffectDisabled()
                    .overlay {
                        if focusedItem == item && FizzFocusVisibility.shared.showsKeyboardRing {
                            Capsule().strokeBorder(FizzTheme.focusStroke, lineWidth: 1).allowsHitTesting(false)
                        }
                    }
                    .onKeyPress(keys: [.leftArrow, .rightArrow, .space, .return], phases: [.down, .repeat]) { key in
                        guard keyboardNavigation, isEnabled,
                              let target = FizzSegmentKeyboard.target(for: key.key, modifiers: key.modifiers,
                                                                      focused: item, items: items, direction: direction)
                        else { return .ignored }
                        focusedItem = target
                        select(target)
                        return .handled
                    }
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .padding(inset)
        .background(FizzTheme.recessedFill, in: Capsule())
        .fixedSize()
        .animation(motion.layoutAnimation, value: selection)
        .onChange(of: selection) { _, newValue in
            if focusedItem != nil, items.contains(newValue) { focusedItem = newValue }
        }
    }

    private func select(_ item: Item) {
        if item != selection { selection = item }
    }
}

private struct SegmentSelectionSurface: ViewModifier {
    let selected: Bool
    let scheme: ColorScheme
    let namespace: Namespace.ID
    let motion: FizzSelectionMotion

    func body(content: Content) -> some View {
        if scheme == .dark {
            content.background {
                if selected {
                    FizzMatteControl(shape: Capsule())
                        .matchedGeometryEffect(id: "segment", in: namespace)
                }
            }
        } else {
            content.fizzSelectionGlass(visible: selected, id: "segment", namespace: namespace, motion: motion)
        }
    }
}

struct KeyValueRow: View {
    let key: String
    let value: String
    var mono = false
    var tint: Color = .secondary

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key)
                .foregroundStyle(.secondary)
            Spacer(minLength: 16)
            let valueFont: Font = mono ? FizzTypography.codeFont(10) : FizzTypography.font(12)
            Text(value)
                .foregroundStyle(tint)
                .font(valueFont)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(FizzTypography.font(12))
    }
}

struct PortStatusBadge: View {
    let state: PortState
    /// When running, show `:port` instead of the generic label.
    var port: Int? = nil

    var body: some View {
        HStack(spacing: 4) {
            FizzStatusDot(tint: tint)

            Text(displayLabel)
                .font(FizzTypography.font(9.5, weight: .medium))
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(tint.opacity(0.10), in: Capsule())
        .fixedSize()
        .help(state.badgeLabel)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.badgeLabel)
    }

    private var displayLabel: String {
        Self.displayLabel(for: state, port: port)
    }

    static func displayLabel(for state: PortState, port: Int?) -> String {
        if state == .running, let port { return ":\(port)" }
        return state.badgeLabel
    }

    private var tint: Color {
        switch state.badgeTone {
        case .running: FizzTheme.statusSuccess
        case .neutral: .secondary
        case .muted: .secondary.opacity(0.5)
        }
    }
}

enum PortStatusTone: Equatable {
    case running
    case neutral
    case muted
}

extension PortState {
    var badgeTone: PortStatusTone {
        switch self {
        case .running: .running
        case .stopped: .neutral
        case .noPreview: .muted
        }
    }

    var badgeLabel: String {
        switch self {
        case .running: FizzL10n.text("端口运行中", "Port active")
        case .stopped: FizzL10n.text("端口未启动", "Port inactive")
        case .noPreview: FizzL10n.text("无预览端口", "No preview port")
        }
    }
}

struct ProjectQuickActions: View {
    let project: RepoProject

    @State private var editors: [ProjectEditor] = []

    var body: some View {
        let availableEditors = ProjectEditor.cachedAvailable(for: project.path) ?? editors
        Group {
            Button {
                SystemActions.reveal(project.path)
            } label: {
                Label(FizzL10n.text("在 Finder 中显示", "Show in Finder"), systemImage: "folder")
            }

            Button {
                SystemActions.openTerminal(project.path)
            } label: {
                Label(FizzL10n.text("在终端中打开", "Open in Terminal"), systemImage: "terminal")
            }

            if !availableEditors.isEmpty {
                Menu {
                    ForEach(availableEditors) { editor in
                        Button(editor.title) {
                            SystemActions.open(project.path, in: editor)
                        }
                    }
                } label: {
                    Label(FizzL10n.text("在编辑器中打开", "Open in Editor"), systemImage: "chevron.left.forwardslash.chevron.right")
                }
            }

            Divider()

            Button {
                SystemActions.copy(project.path)
            } label: {
                Label(FizzL10n.text("复制路径", "Copy Path"), systemImage: "doc.on.doc")
            }
        }
        .task(id: project.path) {
            let loaded = await ProjectEditor.loadAvailable(for: project.path)
            guard !Task.isCancelled, loaded != editors else { return }
            editors = loaded
        }
    }
}

struct ProjectGroupingMenu: View {
    @Environment(RepositoryStore.self) private var store
    let project: RepoProject

    var body: some View {
        Menu(FizzL10n.text("移动到分组", "Move to Group")) {
            Button(FizzL10n.text("恢复自动分类", "Restore Automatic Group"), systemImage: "arrow.uturn.backward") {
                store.setGroup(nil, for: project)
            }

            Divider()

            ForEach(store.knownGroups, id: \.self) { group in
                Button {
                    store.setGroup(group, for: project)
                } label: {
                    Label(
                        ProjectGrouping.title(for: group),
                        systemImage: project.group == group ? "checkmark" : "circle.fill"
                    )
                }
            }

            Divider()

            Button(FizzL10n.text("新建分组…", "New Group…"), systemImage: "plus") {
                guard let name = SystemActions.promptForGroupName() else { return }
                store.setGroup(name, for: project)
            }
        }
    }
}

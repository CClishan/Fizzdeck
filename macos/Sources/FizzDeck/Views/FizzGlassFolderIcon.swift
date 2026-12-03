import SwiftUI

enum GlassFolderChrome {
    /// Large library folders cap the corner; first-run and hero minis stay lightly rounded.
    static func cornerRadius(width: CGFloat, height: CGFloat) -> CGFloat {
        guard width > 0, height > 0 else { return 0 }
        return min(min(width, height) * 0.125, 16)
    }

    static func backColors(for colorScheme: ColorScheme) -> [Color] {
        if colorScheme == .dark {
            return [FizzMaterial.folderSpine, FizzTheme.shadowInk.opacity(0.92)]
        }
        return [FizzMaterial.folderBackTop, FizzMaterial.folderBackBottom]
    }

    static func backStroke(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? FizzTheme.paperWhite.opacity(0.10) : FizzTheme.stroke
    }

    static func backFill(for colorScheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: backColors(for: colorScheme),
            startPoint: colorScheme == .dark ? .topLeading : .top,
            endPoint: colorScheme == .dark ? .bottomTrailing : .bottom
        )
    }

    static func pocketColors(for colorScheme: ColorScheme, card: Bool) -> [Color] {
        if colorScheme == .dark {
            return card
                ? [FizzMaterial.folderPocket.opacity(0.74), FizzMaterial.folderPocket.opacity(0.96)]
                : [FizzMaterial.folderPocket.opacity(0.58), FizzMaterial.folderPocket.opacity(0.92)]
        }
        // Cool gray-white frost. The lip stays lighter; the foot holds the title.
        return [FizzTheme.recessedFill.opacity(0.84), FizzMaterial.folderPocket.opacity(0.92)]
    }

    static func pocketFill(for colorScheme: ColorScheme, card: Bool) -> LinearGradient {
        let colors = pocketColors(for: colorScheme, card: card)
        if colorScheme == .light {
            return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        return LinearGradient(
            colors: colors,
            startPoint: card ? .top : .topLeading,
            endPoint: card ? .bottom : .bottomTrailing
        )
    }

    static func pocketRim(isHovered: Bool, colorScheme: ColorScheme) -> LinearGradient {
        if colorScheme == .dark {
            return LinearGradient(
                stops: [
                    .init(color: FizzTheme.paperWhite.opacity(isHovered ? 0.30 : 0.24), location: 0),
                    .init(color: FizzTheme.paperWhite.opacity(0.08), location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [FizzTheme.stroke, FizzTheme.stroke],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func pocketRimWidth(colorScheme: ColorScheme, card: Bool) -> CGFloat {
        FizzTheme.hairlineWidth
    }
}

struct GlassFolderPocketVeil: View {
    var colorScheme: ColorScheme
    var card: Bool
    var isHovered: Bool
    var highlightRadius: CGFloat

    var body: some View {
        let shape = GlassFolderFrontShape()
        ZStack {
            shape.fill(GlassFolderChrome.pocketFill(for: colorScheme, card: card))
            if colorScheme == .dark {
                let highlight = isHovered ? 0.14 : 0.08
                shape.fill(RadialGradient(
                    colors: [FizzTheme.paperWhite.opacity(highlight), .clear],
                    center: UnitPoint(x: 0.18, y: 0.24),
                    startRadius: 1,
                    endRadius: max(highlightRadius, 1)
                ))
                shape.stroke(
                    GlassFolderChrome.pocketRim(isHovered: isHovered, colorScheme: colorScheme),
                    lineWidth: GlassFolderChrome.pocketRimWidth(colorScheme: colorScheme, card: card)
                )
            } else {
                shape.fill(LinearGradient(
                    colors: [FizzTheme.paperWhite.opacity(0.36), FizzTheme.paperWhite.opacity(0)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
                shape.stroke(FizzTheme.paperWhite.opacity(0.82), lineWidth: 1)
                shape.stroke(
                    FizzTheme.stroke.opacity(0.75),
                    lineWidth: GlassFolderChrome.pocketRimWidth(colorScheme: .light, card: card)
                )
            }
        }
        .accessibilityHidden(true)
    }
}

/// Papers stay crisp above the pocket mouth and fade once they sit behind the light glass.
private struct GlassFolderSheetMask: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: FizzTheme.paperWhite, location: 0),
                .init(color: FizzTheme.paperWhite, location: 0.30),
                .init(color: FizzTheme.paperWhite.opacity(0.24), location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct FizzGlassFolderIcon: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let width: CGFloat
    let height: CGFloat
    var title: String? = nil
    var isHovered = false
    var depthTier: FirstRunStageMath.DepthTier = .middle

    private let back = GlassFolderBackShape()

    var body: some View {
        let baseShadow: (Double, CGFloat, CGFloat) = switch isHovered ? .foreground : depthTier {
        case .foreground: (0.29, 6, 5)
        case .middle: (0.20, 4, 3)
        case .distant: (0.12, 2.5, 2)
        }
        let shadow: (Double, CGFloat, CGFloat) = colorScheme == .light
            ? (0.07, baseShadow.1, baseShadow.2)
            : baseShadow
        ZStack {
            back.fill(GlassFolderChrome.backFill(for: colorScheme))
                .overlay {
                    back.strokeBorder(
                        GlassFolderChrome.backStroke(for: colorScheme),
                        lineWidth: FizzTheme.hairlineWidth
                    )
                }
                .shadow(color: FizzTheme.shadowInk.opacity(shadow.0), radius: shadow.1, y: shadow.2)

            maskedSheets(papers)
            GlassFolderPocketVeil(
                colorScheme: colorScheme,
                card: false,
                isHovered: isHovered,
                highlightRadius: width * 0.73
            )

            if let title {
                Text(verbatim: title)
                    .font(height < 72 ? FizzTypography.micro(.semibold) : FizzTypography.caption(.semibold))
                    .foregroundStyle(FizzTheme.controlInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.80)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.horizontal, max(7, width * 0.11))
                    .padding(.bottom, height * 0.12)
            }
        }
        .frame(width: width, height: height)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.spring), value: isHovered)
        .accessibilityHidden(true)
    }

    private var papers: some View {
        GlassFolderRuledFan(width: width, height: height, fan: isHovered && !reduceMotion ? 1 : 0)
    }

    @ViewBuilder
    private func maskedSheets<Sheets: View>(_ sheets: Sheets) -> some View {
        if colorScheme == .light {
            sheets.mask { GlassFolderSheetMask() }
        } else {
            sheets
        }
    }
}

struct GlassFolderRuledFan: View {
    let width: CGFloat
    let height: CGFloat
    var fan: Double

    var body: some View {
        ZStack {
            sheet(ink: 0.62)
                .rotationEffect(.degrees(11 + 4 * fan))
                .position(x: width * (0.57 + 0.025 * fan), y: height * (0.42 - 0.04 * fan))
            sheet(ink: 0.76)
                .rotationEffect(.degrees(1 + 3 * fan))
                .position(x: width * 0.52, y: height * (0.43 - 0.07 * fan))
            sheet(ink: 0.96)
                .rotationEffect(.degrees(-8 - 4 * fan))
                .position(x: width * (0.43 - 0.02 * fan), y: height * (0.46 - 0.10 * fan))
        }
        .frame(width: width, height: height)
    }

    private func sheet(ink: Double) -> some View {
        let paper = RoundedRectangle(cornerRadius: height * 0.042)
        return paper.fill(FizzTheme.paperWhite.mix(with: FizzMaterial.folderSpine, by: 1 - ink, in: .perceptual))
            .overlay {
                Canvas { context, size in
                    for (index, length) in [0.44, 0.71, 0.62, 0.71, 0.48].enumerated() {
                        let rule = CGRect(x: size.width * 0.14, y: size.height * (0.19 + CGFloat(index) * 0.13),
                                          width: size.width * length, height: index == 0 ? 1.1 : 0.55)
                        context.fill(Path(roundedRect: rule, cornerRadius: 0.5),
                                     with: .color(FizzMaterial.folderSpine.opacity(index == 0 ? 0.23 : 0.15)))
                    }
                }
            }
            .frame(width: width * 0.61, height: height * 0.56)
            .shadow(color: FizzTheme.shadowInk.opacity(0.22), radius: 1.3, y: 1)
    }
}

struct GlassFolderBackShape: InsettableShape {
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> GlassFolderBackShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }

        let corner = GlassFolderChrome.cornerRadius(width: r.width, height: r.height)
        let tabHeight = r.height * 0.13
        let tabWidth = r.width * 0.38
        let slopeWidth = r.width * 0.13

        return Path { p in
            p.move(to: CGPoint(x: r.minX + corner, y: r.minY))
            p.addLine(to: CGPoint(x: r.minX + tabWidth, y: r.minY))
            p.addCurve(
                to: CGPoint(x: r.minX + tabWidth + slopeWidth, y: r.minY + tabHeight),
                control1: CGPoint(x: r.minX + tabWidth + slopeWidth * 0.55, y: r.minY),
                control2: CGPoint(x: r.minX + tabWidth + slopeWidth * 0.45, y: r.minY + tabHeight)
            )
            p.addLine(to: CGPoint(x: r.maxX - corner, y: r.minY + tabHeight))
            p.addQuadCurve(
                to: CGPoint(x: r.maxX, y: r.minY + tabHeight + corner),
                control: CGPoint(x: r.maxX, y: r.minY + tabHeight)
            )
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - corner))
            p.addQuadCurve(
                to: CGPoint(x: r.maxX - corner, y: r.maxY),
                control: CGPoint(x: r.maxX, y: r.maxY)
            )
            p.addLine(to: CGPoint(x: r.minX + corner, y: r.maxY))
            p.addQuadCurve(
                to: CGPoint(x: r.minX, y: r.maxY - corner),
                control: CGPoint(x: r.minX, y: r.maxY)
            )
            p.addLine(to: CGPoint(x: r.minX, y: r.minY + corner))
            p.addQuadCurve(
                to: CGPoint(x: r.minX + corner, y: r.minY),
                control: CGPoint(x: r.minX, y: r.minY)
            )
            p.closeSubpath()
        }
    }
}

struct GlassFolderFrontShape: Shape {
    func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }

        let corner = GlassFolderChrome.cornerRadius(width: rect.width, height: rect.height)
        let topLeftY = rect.minY + rect.height * 0.24
        let topRightY = rect.minY + rect.height * 0.34
        let shoulderEndX = rect.minX + rect.width * 0.44
        let slopeWidth = rect.width * 0.14

        return Path { p in
            p.move(to: CGPoint(x: rect.minX + corner, y: topLeftY))
            p.addLine(to: CGPoint(x: shoulderEndX, y: topLeftY))
            p.addCurve(
                to: CGPoint(x: shoulderEndX + slopeWidth, y: topRightY),
                control1: CGPoint(x: shoulderEndX + slopeWidth * 0.55, y: topLeftY),
                control2: CGPoint(x: shoulderEndX + slopeWidth * 0.45, y: topRightY)
            )
            p.addLine(to: CGPoint(x: rect.maxX - corner, y: topRightY))
            p.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: topRightY + corner),
                control: CGPoint(x: rect.maxX, y: topRightY)
            )
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - corner))
            p.addQuadCurve(
                to: CGPoint(x: rect.maxX - corner, y: rect.maxY),
                control: CGPoint(x: rect.maxX, y: rect.maxY)
            )
            p.addLine(to: CGPoint(x: rect.minX + corner, y: rect.maxY))
            p.addQuadCurve(
                to: CGPoint(x: rect.minX, y: rect.maxY - corner),
                control: CGPoint(x: rect.minX, y: rect.maxY)
            )
            p.addLine(to: CGPoint(x: rect.minX, y: topLeftY + corner))
            p.addQuadCurve(
                to: CGPoint(x: rect.minX + corner, y: topLeftY),
                control: CGPoint(x: rect.minX, y: topLeftY)
            )
            p.closeSubpath()
        }
    }
}

/// Library card sized like the first-run frosted folder: graphite back, fanned pages, glass pocket.
struct FizzGlassFolderCard<Pocket: View>: View {
    enum Pages {
        case ruled
        case cover(RepoProject)
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var isHovered = false
    var isSelected = false
    var showsFocus = false
    var pages: Pages
    @ViewBuilder var pocket: () -> Pocket

    var body: some View {
        Color.clear
            .overlay {
                GeometryReader { proxy in
                    chrome(in: proxy.size)
                }
            }
    }

    private func chrome(in size: CGSize) -> some View {
        let back = GlassFolderBackShape()
        let fan = isHovered && !reduceMotion ? 1.0 : 0.0
        // Library cards keep today's shadow. The 56×44 hero folder scales it down with its height.
        let shadowScale = min(1, size.height / ProjectFolderCardMetrics.minHeight(showsCoverPreview: false))
        let shadow: (Double, CGFloat, CGFloat) = colorScheme == .light
            ? (0.07, (isHovered ? 12 : 8) * shadowScale, (isHovered ? 5 : 3) * shadowScale)
            : (isHovered
                ? (0.24, 16 * shadowScale, 8 * shadowScale)
                : (0.16, 10 * shadowScale, 5 * shadowScale))
        return ZStack {
            back.fill(GlassFolderChrome.backFill(for: colorScheme))
                .overlay {
                    back.strokeBorder(
                        GlassFolderChrome.backStroke(for: colorScheme),
                        lineWidth: FizzTheme.hairlineWidth
                    )
                }
                .shadow(color: FizzTheme.shadowInk.opacity(shadow.0), radius: shadow.1, y: shadow.2)

            maskedSheets(sheets(in: size, fan: fan))
            GlassFolderPocketVeil(
                colorScheme: colorScheme,
                card: true,
                isHovered: isHovered,
                highlightRadius: size.width * 0.72
            )

            if showsFocus {
                back.strokeBorder(FizzTheme.focusStroke, lineWidth: 1.5)
            } else if isSelected {
                back.strokeBorder(FizzTheme.controlInk.opacity(0.40), lineWidth: 1.25)
            }

            pocket()
                .padding(.horizontal, max(10, size.width * 0.06))
                .padding(.bottom, max(8, size.height * 0.055))
                .padding(.top, size.height * 0.40)
                .frame(width: size.width, height: size.height, alignment: .top)
        }
        .frame(width: size.width, height: size.height)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.spring), value: isHovered)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: isSelected)
    }

    @ViewBuilder
    private func maskedSheets<Sheets: View>(_ sheets: Sheets) -> some View {
        if colorScheme == .light {
            sheets.mask { GlassFolderSheetMask() }
        } else {
            sheets
        }
    }

    private var showsCover: Bool {
        if case .cover = pages { true } else { false }
    }

    /// Cover and ruled pages crossfade in place. The folder shell itself is not replaced.
    @ViewBuilder
    private func sheets(in size: CGSize, fan: Double) -> some View {
        ZStack {
            GlassFolderRuledFan(width: size.width, height: size.height, fan: fan)
                .opacity(showsCover ? 0 : 1)
            if case .cover(let project) = pages {
                GlassFolderCoverPage(project: project, width: size.width, height: size.height, fan: fan)
                    .transition(.opacity)
            }
        }
        .animation(FizzMotion.fade(reduceMotion, FizzMotion.spring), value: showsCover)
    }
}

private struct GlassFolderCoverPage: View {
    let project: RepoProject
    let width: CGFloat
    let height: CGFloat
    let fan: Double

    var body: some View {
        let pageWidth = width * 0.74
        let pageHeight = height * 0.58
        ZStack {
            page(width: pageWidth, height: pageHeight)
                .rotationEffect(.degrees(-7 - 5 * fan))
                .position(
                    x: width * (0.50 - 0.02 * fan),
                    y: height * (0.36 - 0.09 * fan)
                )
        }
        .frame(width: width, height: height)
    }

    private func page(width: CGFloat, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(FizzRadius.control, max(2, height * 0.09)), style: .continuous)
        return shape.fill(FizzTheme.paperWhite)
            .overlay {
                if let path = project.artwork, !path.isEmpty {
                    LibraryCoverImage(path: path) { ruledMarks }
                } else {
                    ruledMarks
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(FizzMaterial.folderSpine.opacity(0.14), lineWidth: 0.6) }
            .shadow(color: FizzTheme.shadowInk.opacity(0.18), radius: 2, y: 1)
            .frame(width: width, height: height)
    }

    private var ruledMarks: some View {
        Canvas { context, size in
            for (index, length) in [0.42, 0.70, 0.58, 0.70, 0.46].enumerated() {
                let rule = CGRect(
                    x: size.width * 0.14,
                    y: size.height * (0.28 + CGFloat(index) * 0.11),
                    width: size.width * length,
                    height: size.height < 48
                        ? (index == 0 ? max(0.7, size.height * 0.045) : max(0.4, size.height * 0.022))
                        : (index == 0 ? 1.15 : 0.55)
                )
                context.fill(
                    Path(roundedRect: rule, cornerRadius: 0.5),
                    with: .color(FizzMaterial.folderSpine.opacity(index == 0 ? 0.26 : 0.15))
                )
            }
        }
        .overlay {
            GeometryReader { proxy in
                let barWidth = min(34, proxy.size.width * 0.46)
                let barHeight = min(3, max(1.5, proxy.size.height * 0.08))
                let leading = min(16, proxy.size.width * 0.14)
                let top = min(12, proxy.size.height * 0.16)
                Capsule()
                    .fill(ProjectAccentColor.color(for: project.path))
                    .frame(width: barWidth, height: barHeight)
                    .position(x: leading + barWidth / 2, y: top + barHeight / 2)
            }
        }
    }
}

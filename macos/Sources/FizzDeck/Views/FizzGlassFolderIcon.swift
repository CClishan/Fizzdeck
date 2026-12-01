import SwiftUI

struct FizzGlassFolderIcon: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let width: CGFloat
    let height: CGFloat
    var title: String? = nil
    var isHovered = false
    var depthTier: FirstRunStageMath.DepthTier = .middle

    private let back = GlassFolderBackShape()
    private let pocket = GlassFolderFrontShape()

    var body: some View {
        let shadow: (Double, CGFloat, CGFloat) = switch isHovered ? .foreground : depthTier {
        case .foreground: (0.29, 6, 5)
        case .middle: (0.20, 4, 3)
        case .distant: (0.12, 2.5, 2)
        }
        ZStack {
            back.fill(LinearGradient(colors: [FizzTheme.folderSpine, FizzTheme.shadowInk.opacity(0.92)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay { back.strokeBorder(FizzTheme.paperWhite.opacity(0.20), lineWidth: 0.65) }
                .shadow(color: FizzTheme.shadowInk.opacity(shadow.0), radius: shadow.1, y: shadow.2)

            // Only the portion behind the frosted pocket is blurred. The exposed edges stay crisp.
            papers.mask {
                Rectangle().fill(FizzTheme.paperWhite)
                    .overlay { pocket.fill(FizzTheme.paperWhite).blendMode(.destinationOut) }
                    .compositingGroup()
            }
            papers.blur(radius: min(3.5, height * 0.13)).clipShape(pocket)

            pocket.fill(LinearGradient(
                colors: [FizzTheme.folderGlass.opacity(0.58), FizzTheme.folderGlass.opacity(0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ))
            pocket.fill(RadialGradient(
                colors: [FizzTheme.paperWhite.opacity(isHovered ? 0.41 : 0.27), .clear],
                center: UnitPoint(x: 0.20, y: 0.32), startRadius: 2, endRadius: width * 0.73
            ))
            pocket.stroke(LinearGradient(
                stops: [.init(color: FizzTheme.paperWhite.opacity(isHovered ? 0.96 : 0.78), location: 0),
                        .init(color: FizzTheme.paperWhite.opacity(0.27), location: 0.65),
                        .init(color: FizzTheme.shadowInk.opacity(colorScheme == .dark ? 0.12 : 0.24), location: 1)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ), lineWidth: 0.85)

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
        let fan = isHovered && !reduceMotion ? 1.0 : 0.0
        return ZStack {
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
        return paper.fill(FizzTheme.paperWhite.mix(with: FizzTheme.folderSpine, by: 1 - ink, in: .perceptual))
            .overlay {
                Canvas { context, size in
                    for (index, length) in [0.44, 0.71, 0.62, 0.71, 0.48].enumerated() {
                        let rule = CGRect(x: size.width * 0.14, y: size.height * (0.19 + CGFloat(index) * 0.13),
                                          width: size.width * length, height: index == 0 ? 1.1 : 0.55)
                        context.fill(Path(roundedRect: rule, cornerRadius: 0.5),
                                     with: .color(FizzTheme.folderSpine.opacity(index == 0 ? 0.23 : 0.15)))
                    }
                }
            }
            .frame(width: width * 0.61, height: height * 0.56)
            .shadow(color: FizzTheme.shadowInk.opacity(0.22), radius: 1.3, y: 1)
    }
}

private struct GlassFolderBackShape: InsettableShape {
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> GlassFolderBackShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        guard r.width > 0, r.height > 0 else { return Path() }

        let corner = min(r.width, r.height) * 0.18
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

private struct GlassFolderFrontShape: Shape {
    func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }

        let corner = min(rect.width, rect.height) * 0.18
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

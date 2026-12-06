import AppKit
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: FizzL10n.text("跟随系统", "Follow System")
        case .light: FizzL10n.text("浅色", "Light")
        case .dark: FizzL10n.text("暗色", "Dark")
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

enum AppearancePreferences {
    static let key = "fizzdeck.appearance"

    static func appearance(in defaults: UserDefaults = .standard) -> AppAppearance {
        guard let raw = defaults.string(forKey: key) else { return .system }
        return AppAppearance(rawValue: raw) ?? .system
    }

    static func set(_ appearance: AppAppearance, in defaults: UserDefaults = .standard) {
        defaults.set(appearance.rawValue, forKey: key)
    }

    @MainActor
    static func apply(_ appearance: AppAppearance) {
        NSApp.appearance = appearance.nsAppearance
    }

    @MainActor
    static func applyStoredAppearance() {
        apply(appearance())
    }
}

enum FizzRadius {
    static let frame: CGFloat = 16
    static let panel: CGFloat = 16
    static let card: CGFloat = 14
    static let inset: CGFloat = 10
    static let control: CGFloat = 8
    static let micro: CGFloat = 4
}

enum FizzSpacing {
    static let page: CGFloat = 24
    static let section: CGFloat = 20
    static let panel: CGFloat = 16
    static let card: CGFloat = 12
    static let grid: CGFloat = 12
    static let row: CGFloat = 8
}

enum FizzIconSize: CGFloat, CaseIterable {
    case xs = 10
    case sm = 12
    case md = 14
    case lg = 22
}

@MainActor enum FizzTypography {
    enum Weight: CaseIterable {
        case regular, medium, semibold, bold

        fileprivate var face: String {
            switch self {
            case .regular: "PingFangSC-Regular"
            case .medium: "PingFangSC-Medium"
            case .semibold, .bold: "PingFangSC-Semibold"
            }
        }

        fileprivate var systemWeight: NSFont.Weight {
            switch self {
            case .regular: .regular
            case .medium: .medium
            case .semibold: .semibold
            case .bold: .bold
            }
        }
    }

    static func font(_ size: CGFloat, weight: Weight = .regular) -> Font {
        Font(NSFont(name: weight.face, size: size) ?? .systemFont(ofSize: size, weight: weight.systemWeight))
    }

    static func codeFont(_ size: CGFloat, weight: Weight = .regular) -> Font {
        font(size, weight: weight).monospacedDigit()
    }

    static let pageTitle = font(22, weight: .semibold)
    static let heroFigure = codeFont(30, weight: .semibold)
    static let heroTracking: CGFloat = -0.45
    static let eyebrow = font(10, weight: .medium)
    static var eyebrowTracking: CGFloat { FizzL10n.isEnglish ? 0.8 : 0 }

    static func eyebrowTitle(_ title: String) -> String {
        FizzL10n.isEnglish ? title.uppercased(with: FizzL10n.locale) : title
    }

    static let sectionTitle = sectionTitle(.semibold)
    static let cardTitle = font(13, weight: .semibold)
    static let body = body(.regular)
    static let caption = caption(.regular)
    static let micro = micro(.medium)
    static let mono = mono(.regular)
    static let monoSmall = monoSmall(.regular)

    static func sectionTitle(_ weight: Weight) -> Font { font(14, weight: weight) }
    static func body(_ weight: Weight) -> Font { font(12.5, weight: weight) }
    static func caption(_ weight: Weight) -> Font { font(11, weight: weight) }
    static func micro(_ weight: Weight) -> Font { font(10, weight: weight) }
    static func mono(_ weight: Weight) -> Font { codeFont(11.5, weight: weight) }
    static func monoSmall(_ weight: Weight) -> Font { codeFont(10.5, weight: weight) }
}

enum FizzControlHeight: CGFloat, CaseIterable {
    case standard = 28
    case compact = 24
}

enum FizzTheme {
    static let hairlineWidth: CGFloat = 0.5
    static let accent = ProjectAccentColor.violet
    static let primaryButtonTint = controlInk
    static let primaryButtonInk = fizzAdaptiveColor(light: .white, dark: .black)
    static let blueInk = paletteInk(ProjectAccentColor.blue)
    static let greenInk = paletteInk(ProjectAccentColor.green)
    static let amberInk = paletteInk(ProjectAccentColor.amber)
    static let violetInk = paletteInk(ProjectAccentColor.violet)
    static let statusDanger = paletteInk(ProjectAccentColor.rose)
    static let statusWarning = amberInk
    static let statusSuccess = greenInk
    static let page = fizzAdaptiveColor(light: 0xF8F9FB, dark: 0x1E1E1F)
    static let cardFill = fizzAdaptiveColor(light: 0xFDFEFF, dark: 0x29292A)
    static let recessedFill = fizzAdaptiveColor(light: 0xF3F5F8, dark: 0x232324)
    static let elevatedFill = fizzAdaptiveColor(light: 0xFFFFFF, dark: 0x333334)
    static let controlInk = fizzAdaptiveColor(light: 0x28282A, dark: 0xEBEBED)
    static let secondaryInk = fizzAdaptiveColor(light: 0x535D6C, dark: 0xB9C1CE)
    static let tertiaryInk = fizzAdaptiveColor(light: 0x616C7B, dark: 0x9BA5B4)
    static let hairline = fizzAdaptiveColor(
        light: NSColor.black.withAlphaComponent(0.055), dark: NSColor.white.withAlphaComponent(0.065)
    )
    static let stroke = fizzAdaptiveColor(
        light: NSColor.black.withAlphaComponent(0.10), dark: NSColor.white.withAlphaComponent(0.11)
    )
    static let focusStroke = controlInk.opacity(0.26)
    static let paperWhite = Color.white
    static let shadowInk = Color.black
    static let selectedFill = fizzAdaptiveColor(
        light: NSColor.black.withAlphaComponent(0.06), dark: NSColor.white.withAlphaComponent(0.10)
    )
    static let mutedFill = fizzAdaptiveColor(
        light: NSColor.black.withAlphaComponent(0.035), dark: NSColor.white.withAlphaComponent(0.055)
    )

    // Small text uses the same swatch with more contrast against the current surface.
    private static func paletteInk(_ color: Color) -> Color {
        color.mix(with: controlInk, by: 0.28, in: .perceptual)
    }
}

enum FizzMaterial {
    static let folderSpine = Color(nsColor: fizzHexColor(0x333335))
    /// Light folder back plate: cool silver-gray so the tab and outline stand off the page.
    static let folderBackTop = Color(nsColor: fizzHexColor(0xC3C8D1))
    static let folderBackBottom = Color(nsColor: fizzHexColor(0xB0B6C1))
    static let folderPocket = fizzAdaptiveColor(light: 0xDDE2EA, dark: 0x373739)

    // Fizzmallow: matte charcoal soft-touch shell, warm ivory visor, violet collar.
    static let mascotShell = fizzHexColor(0x1B1C20)
    static let mascotShellLight = fizzHexColor(0x16171A)
    static let mascotScreen = fizzHexColor(0xEFE1CA)
    static let mascotScreenLight = fizzHexColor(0xFCEFD9)
    static let mascotInk = fizzHexColor(0x141518)
    static let mascotStudio = fizzHexColor(0x242528)
    static let mascotStudioLift = fizzHexColor(0x3C3E42)
    static let mascotRim = fizzHexColor(0xF4EDE2)
    static let mascotAntenna = fizzHexColor(0x6438FF)
    static let mascotAntennaCollar = mascotAntenna

    static func mascotShell(for colorScheme: ColorScheme) -> NSColor {
        colorScheme == .dark ? mascotShell : mascotShellLight
    }

    static func mascotScreen(for colorScheme: ColorScheme) -> NSColor {
        colorScheme == .dark ? mascotScreen : mascotScreenLight
    }
}

/// Avatar Lab's TV material ramp. Kept beside the mascot material tokens so views
/// never carry brand colors inline.
enum FizzAvatarTheme {
    static let avatarBack = Color(nsColor: fizzHexColor(0x0D0D10))
    static let avatarBody = Color(nsColor: fizzHexColor(0x19191C))
    static let avatarInner = Color(nsColor: fizzHexColor(0x050506))
    static let avatarInk = Color(nsColor: fizzHexColor(0x17171A))

    static let avatarSideHi = Color(nsColor: fizzHexColor(0x3A3A40))
    static let avatarSideMid = Color(nsColor: fizzHexColor(0x222226))
    static let avatarSideLo = Color(nsColor: fizzHexColor(0x0D0D10))
    static let avatarSideTopHi = Color(nsColor: fizzHexColor(0x45454B))
    static let avatarSideTopMid = Color(nsColor: fizzHexColor(0x26262A))
    static let avatarSideTopLo = Color(nsColor: fizzHexColor(0x111114))
    static let avatarBevelHi = Color(nsColor: fizzHexColor(0x48484E))
    static let avatarBevelMid = Color(nsColor: fizzHexColor(0x26262A))
    static let avatarBevelLo = Color(nsColor: fizzHexColor(0x111114))
    static let avatarBackBevelHi = Color(nsColor: fizzHexColor(0x2E2E33))
    static let avatarBackBevelMid = Color(nsColor: fizzHexColor(0x1C1C20))
    static let avatarBackBevelLo = Color(nsColor: fizzHexColor(0x0D0D10))

    static let avatarFrontHi = Color(nsColor: fizzHexColor(0x303036))
    static let avatarFrontMid = Color(nsColor: fizzHexColor(0x1B1B1F))
    static let avatarFrontLo = Color(nsColor: fizzHexColor(0x0A0A0C))
    static let avatarScreenHi = Color(nsColor: fizzHexColor(0xFFFDF8))
    static let avatarScreenMid = Color(nsColor: fizzHexColor(0xF7ECD5))
    static let avatarScreenLo = Color(nsColor: fizzHexColor(0xE3D5B9))
    static let avatarShadeTop = Color(nsColor: fizzHexColor(0x18140E)).opacity(0.15)
    static let avatarShadeMid = Color(nsColor: fizzHexColor(0x18140E)).opacity(0)
    static let avatarShadeBottom = Color(nsColor: fizzHexColor(0x18140E)).opacity(0.10)

    static let avatarStemHi = Color(nsColor: fizzHexColor(0x36363C))
    static let avatarStemMid = Color(nsColor: fizzHexColor(0x1C1C20))
    static let avatarStemLo = Color(nsColor: fizzHexColor(0x0C0C0E))
    static let avatarBallHi = Color(nsColor: fizzHexColor(0x404046))
    static let avatarBallMid = Color(nsColor: fizzHexColor(0x232327))
    static let avatarBallLo = Color(nsColor: fizzHexColor(0x0B0B0E))

    static let avatarRim = Color.white.opacity(0.24)
    static let avatarInnerRim = Color.white.opacity(0.14)
    static let avatarShine = Color.white.opacity(0.24)
    static let avatarCollar = Color(nsColor: FizzMaterial.mascotAntenna)
}

extension WeeklyRecapMetric {
    var ink: Color {
        switch self {
        case .sessions: FizzTheme.blueInk
        case .agentTime: FizzTheme.greenInk
        case .cost: FizzTheme.amberInk
        case .tokens: FizzTheme.violetInk
        }
    }
}

enum ProjectAccentColor {
    static let violet = fizzAdaptiveColor(light: 0x744CE8, dark: 0xA88BFF)
    static let blue = fizzAdaptiveColor(light: 0x2B6EF2, dark: 0x6BA4FF)
    static let teal = fizzAdaptiveColor(light: 0x0E9384, dark: 0x35D8C0)
    static let green = fizzAdaptiveColor(light: 0x1D9A56, dark: 0x4CE08A)
    static let amber = fizzAdaptiveColor(light: 0xD96218, dark: 0xFF984F)
    static let rose = fizzAdaptiveColor(light: 0xD9327A, dark: 0xFF70B5)
    static let palette = [violet, blue, teal, green, amber, rose]

    static func color(for projectID: String) -> Color {
        // FNV-1a keeps project colors stable between launches.
        let hash = projectID.utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
        return palette[Int(hash % UInt32(palette.count))]
    }
}

private func fizzAdaptiveColor(light: UInt32, dark: UInt32) -> Color {
    fizzAdaptiveColor(light: fizzHexColor(light), dark: fizzHexColor(dark))
}

private func fizzAdaptiveColor(light: NSColor, dark: NSColor) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
    })
}

private func fizzHexColor(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

enum FizzMotion {
    static let quick = Animation.snappy(duration: 0.16)
    static let tactile = Animation.snappy(duration: 0.14)
    static let standard = Animation.snappy(duration: 0.22)
    static let panel = Animation.easeOut(duration: 0.12)
    static let drawer = Animation.spring(response: 0.30, dampingFraction: 0.88)
    static let spring = Animation.spring(response: 0.34, dampingFraction: 0.84)
    static let morph = Animation.spring(response: 0.38, dampingFraction: 0.82)
    /// First time a receipt slides out of its slot.
    static let receiptInitial = Animation.spring(response: 0.44, dampingFraction: 0.86)
    /// A later receipt in the same panel replaces the one already resting in the slot.
    static let receiptSwitch = Animation.spring(response: 0.28, dampingFraction: 0.88)

    static func resolved(_ reduceMotion: Bool, _ animation: Animation) -> Animation? {
        reduceMotion ? nil : animation
    }

    /// Opacity crossfade used when Reduce Motion is on. Never longer than 150ms.
    static let reducedFade = panel

    /// Spatial motion still goes through `resolved` and disappears under Reduce Motion.
    /// Pure opacity changes use this so the screen eases instead of cutting.
    static func fade(_ reduceMotion: Bool, _ animation: Animation) -> Animation {
        reduceMotion ? reducedFade : animation
    }
}

enum FizzAsset {
    enum MascotArtwork: String, CaseIterable, Sendable {
        case companion = "fizzmallow-companion"
        case rewind = "fizzmallow-rewind"
    }

    private static let lightLogo = loadLogo(for: .light)
    private static let darkLogo = loadLogo(for: .dark)
    private static let mascotCache = NSCache<NSString, NSImage>()

    static let usesAppBundle = Bundle.main.bundleURL.pathExtension == "app"
        && Bundle.main.executableURL?.lastPathComponent == "FizzDeck"

    static func logo(for colorScheme: ColorScheme) -> NSImage? {
        colorScheme == .dark ? darkLogo : lightLogo
    }

    static func logoResourceName(for colorScheme: ColorScheme) -> String {
        colorScheme == .dark ? "FizzDeck_logo_dark" : "FizzDeck_logo_light"
    }

    static func discoveryMascotURL() -> URL? {
        let bundle = usesAppBundle ? Bundle.main : Bundle.module
        return bundle.url(forResource: "DiscoveryScanLogo", withExtension: "usdz")
    }

    static func mascotArtworkURL(_ artwork: MascotArtwork) -> URL? {
        let bundle = usesAppBundle ? Bundle.main : Bundle.module
        return bundle.url(
            forResource: artwork.rawValue,
            withExtension: "png",
            subdirectory: "Mascot"
        )
    }

    static func mascotArtwork(_ artwork: MascotArtwork) -> NSImage? {
        let key = artwork.rawValue as NSString
        if let cached = mascotCache.object(forKey: key) {
            return cached
        }
        guard let url = mascotArtworkURL(artwork),
              let image = NSImage(contentsOf: url) else { return nil }
        mascotCache.setObject(image, forKey: key)
        return image
    }

    private static func loadLogo(for scheme: ColorScheme) -> NSImage? {
        let bundle = usesAppBundle ? Bundle.main : Bundle.module
        return bundle.url(forResource: logoResourceName(for: scheme), withExtension: "svg")
            .flatMap { NSImage(contentsOf: $0) }
    }
}

struct FizzBackground: View {
    var body: some View {
        FizzTheme.page.ignoresSafeArea().allowsHitTesting(false)
    }
}

struct FizzLogo: View {
    @Environment(\.colorScheme) private var colorScheme

    var size: CGFloat = 30

    private var fallbackIconSize: FizzIconSize {
        switch size {
        case ..<24: .xs
        case ..<40: .sm
        case ..<48: .md
        default: .lg
        }
    }

    var body: some View {
        Group {
            if let image = FizzAsset.logo(for: colorScheme) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                ZStack {
                    FizzTheme.elevatedFill
                    FizzIcon(fallbackIconSize, symbol: "bubble.left.fill")
                        .foregroundStyle(.primary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

struct FizzMascotSticker: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    let artwork: FizzAsset.MascotArtwork
    let size: CGFloat

    var body: some View {
        Group {
            switch artwork {
            case .companion:
                companion
            case .rewind:
                rewind
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var companion: some View {
        ZStack {
            if colorScheme == .dark {
                RadialGradient(
                    stops: [
                        .init(color: Color(nsColor: FizzMaterial.mascotRim).opacity(0.12), location: 0),
                        .init(color: Color(nsColor: FizzMaterial.mascotRim).opacity(0.04), location: 0.58),
                        .init(color: .clear, location: 1),
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: size * 0.62
                )
                .frame(width: size * 1.2, height: size * 1.08)
            }

            Ellipse()
                .fill(Color.black.opacity(colorScheme == .dark ? 0.22 : 0.10))
                .frame(width: size * 0.50, height: max(2, size * 0.035))
                .blur(radius: size * 0.018)
                .offset(y: size * 0.455)

            if let image = FizzAsset.mascotArtwork(.companion) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                FizzLogo(size: size * 0.65)
            }
        }
    }

    private var rewind: some View {
        Group {
            if let image = FizzAsset.mascotArtwork(.rewind) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else {
                Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                    .font(FizzTypography.font(size * 0.28))
                    .foregroundStyle(FizzTheme.secondaryInk)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(FizzTheme.elevatedFill)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous)
                .strokeBorder(FizzTheme.stroke, lineWidth: 1 / max(displayScale, 1))
        }
    }
}

extension View {
    func fizzInterfaceStyle() -> some View {
        font(FizzTypography.body)
            .foregroundStyle(FizzTheme.controlInk, FizzTheme.secondaryInk, FizzTheme.tertiaryInk)
            .tint(FizzTheme.controlInk)
    }

    /// Toolbar capsules inherit the window tint. In light mode that tint is charcoal, so hover paints a dark disc.
    func fizzToolbarChrome() -> some View {
        modifier(FizzToolbarChrome())
    }

    func fizzHeroFigure() -> some View {
        font(FizzTypography.heroFigure).tracking(FizzTypography.heroTracking)
    }

    func fizzCard(
        radius: CGFloat = FizzRadius.panel,
        fill: Color = FizzTheme.cardFill
    ) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .fizzOutline(radius: radius)
    }

    func fizzOutline(radius: CGFloat = FizzRadius.panel) -> some View {
        modifier(FizzOutline(radius: radius))
    }
}

enum FizzFocusInput: Equatable {
    case keyboardNavigation
    case otherKey
    case mouseDown
}

/// Keyboard Tab and arrows reveal the focus ring. A mouse press hides it again.
@Observable
@MainActor
final class FizzFocusVisibility {
    static let shared = FizzFocusVisibility(monitorsEvents: true)

    private(set) var showsKeyboardRing = false
    private var monitor: Any?

    init(monitorsEvents: Bool = false) {
        if monitorsEvents {
            installMonitor()
        }
    }

    private func installMonitor() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                self?.apply(Self.input(for: event))
            }
            return event
        }
    }

    func apply(_ input: FizzFocusInput) {
        let next: Bool
        switch input {
        case .keyboardNavigation:
            next = true
        case .mouseDown:
            next = false
        case .otherKey:
            return
        }
        if showsKeyboardRing != next {
            showsKeyboardRing = next
        }
    }

    static func input(for event: NSEvent) -> FizzFocusInput {
        switch event.type {
        case .leftMouseDown, .rightMouseDown:
            return .mouseDown
        case .keyDown where isNavigationKey(event.keyCode):
            return .keyboardNavigation
        default:
            return .otherKey
        }
    }

    static func isNavigationKey(_ keyCode: UInt16) -> Bool {
        keyCode == 48 || (123...126).contains(keyCode)
    }
}

private struct FizzToolbarChrome: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .foregroundStyle(FizzTheme.controlInk)
            .tint(colorScheme == .dark ? FizzTheme.controlInk : FizzTheme.recessedFill)
    }
}

private struct FizzOutline: ViewModifier {
    @Environment(\.displayScale) private var scale
    let radius: CGFloat

    func body(content: Content) -> some View {
        content.overlay {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(FizzTheme.stroke, lineWidth: 1 / max(scale, 1))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

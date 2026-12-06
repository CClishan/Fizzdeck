import AppKit
import CoreText
import SwiftUI
import XCTest
@testable import FizzDeck

final class FizzDesignSystemTests: ChineseInterfaceTestCase {
    func testRadiusTokensMatchLayoutScale() {
        XCTAssertEqual(FizzRadius.frame, 16)
        XCTAssertEqual(FizzRadius.panel, 16)
        XCTAssertEqual(FizzRadius.card, 14)
        XCTAssertEqual(FizzRadius.inset, 10)
        XCTAssertEqual(FizzRadius.control, 8)
        XCTAssertEqual(FizzRadius.micro, 4)
    }

    func testSpacingTokensMatchLayoutScale() {
        XCTAssertEqual(FizzSpacing.page, 24)
        XCTAssertEqual(FizzSpacing.section, 20)
        XCTAssertEqual(FizzSpacing.panel, 16)
        XCTAssertEqual(FizzSpacing.card, 12)
        XCTAssertEqual(FizzSpacing.grid, 12)
        XCTAssertEqual(FizzSpacing.row, 8)
    }

    func testIconSizesMatchTheFourSemanticTiers() {
        XCTAssertEqual(FizzIconSize.allCases, [.xs, .sm, .md, .lg])
        XCTAssertEqual(FizzIconSize.allCases.map(\.rawValue), [10, 12, 14, 22])
    }

    @MainActor func testTypographyUsesTheStandardSizesAndPingFangWeights() {
        let tokens: [(Font, CGFloat, String)] = [
            (FizzTypography.pageTitle, 22, "Semibold"), (FizzTypography.sectionTitle, 14, "Semibold"),
            (FizzTypography.cardTitle, 13, "Semibold"), (FizzTypography.body, 12.5, "Regular"),
            (FizzTypography.caption, 11, "Regular"), (FizzTypography.micro, 10, "Medium"),
            (FizzTypography.heroFigure, 30, "Semibold"), (FizzTypography.mono, 11.5, "Regular"),
            (FizzTypography.monoSmall, 10.5, "Regular"),
        ]
        for (token, size, weight) in tokens {
            let font = token.resolve(in: EnvironmentValues().fontResolutionContext).ctFont
            XCTAssertEqual(CTFontGetSize(font), size)
            XCTAssertEqual(CTFontCopyPostScriptName(font) as String, "PingFangSC-\(weight)")
        }
    }

    @MainActor func testMetricHeadingsTrackEnglishAndPreserveChineseType() {
        XCTAssertLessThan(FizzTypography.heroTracking, 0)
        FizzL10n.$languageOverride.withValue(.english) {
            XCTAssertEqual(FizzTypography.eyebrowTitle(WeeklyRecapMetric.agentTime.title), "AGENT TIME")
            XCTAssertGreaterThan(FizzTypography.eyebrowTracking, 0)
        }
        FizzL10n.$languageOverride.withValue(.chinese) {
            XCTAssertEqual(FizzTypography.eyebrowTitle(WeeklyRecapMetric.agentTime.title), "AI 工作时长")
            XCTAssertEqual(FizzTypography.eyebrowTitle(WeeklyRecapMetric.tokens.title), "Tokens")
            XCTAssertEqual(FizzTypography.eyebrowTracking, 0)
        }
    }

    @MainActor func testInterfaceAndFiguresUseOneFaceForMixedChineseAndEnglish() {
        let weights: [(FizzTypography.Weight, String)] = [
            (.regular, "Regular"), (.medium, "Medium"), (.semibold, "Semibold"), (.bold, "Semibold"),
        ]
        for (weight, face) in weights {
            for token in [FizzTypography.font(13, weight: weight), FizzTypography.codeFont(21, weight: weight)] {
                let font = token.resolve(in: EnvironmentValues().fontResolutionContext).ctFont
                let text = NSAttributedString(string: "FizzDeck 23%，项目【周历】。", attributes: [.font: font])
                let line = CTLineCreateWithAttributedString(text)
                let faces = (CTLineGetGlyphRuns(line) as! [CTRun]).map {
                    CTFontCopyPostScriptName((CTRunGetAttributes($0) as NSDictionary)[kCTFontAttributeName] as! CTFont) as String
                }
                XCTAssertEqual(Set(faces), ["PingFangSC-\(face)"])
            }
        }
    }

    func testViewsDoNotReplaceInterfaceTextFaces() throws {
        let symbol = #"Image\(systemName: [^\n)]+\)\s*\.font\(\.system\(size:"#
        try assertNoSourceModifiers(#"\.font\(\.|\bFont\.system\(|\.monospacedDigit\(|\.fontWeight\(|\bFizzTypography\.\w+\.weight\("#,
                                   allowingIn: ["Support/FizzIcon.swift": symbol, "Views/ToastMicroViz.swift": symbol,
                                                "Support/FizzTheme.swift": #"\bfont\(size, weight: weight\)\.monospacedDigit\(\)"#])
    }

    func testControlHeightsHaveOnlyTwoTiers() {
        XCTAssertEqual(FizzControlHeight.allCases, [.standard, .compact])
        XCTAssertEqual(FizzControlHeight.allCases.map(\.rawValue), [28, 24])
    }

    @MainActor func testNativeGlassMenusMatchActionButtonSizes() {
        func size(_ content: some View) -> CGSize {
            NSHostingView(rootView: content.fizzInterfaceStyle().fixedSize()).fittingSize
        }

        for height in FizzControlHeight.allCases {
            let button = FizzActionButton(title: "添加文档…", symbol: "plus", height: height) {}
            let primary = FizzActionButton(title: "继续", height: height, prominence: .primary) {}
            let textMenu = FizzTextMenu(title: "复制连接配置", height: height) { Button("Codex") {} }
            let iconMenu = FizzMenuButton(title: "更多操作", height: height) { Button("Codex") {} }
            XCTAssertEqual(size(button).height, height.rawValue)
            XCTAssertEqual(size(primary).height, height.rawValue)
            XCTAssertEqual(size(textMenu).height, size(button).height)
            XCTAssertEqual(size(iconMenu), CGSize(width: height.rawValue, height: height.rawValue))
        }

        let picker = FizzMenuPicker(title: "语言", value: "简体中文", selection: .constant("zh")) {
            Text("简体中文").tag("zh")
        }
        XCTAssertEqual(size(picker).height, FizzControlHeight.compact.rawValue)
    }

    @MainActor func testNativeMenuTriggersHaveVisibleRetinaInkInBothAppearances() throws {
        for symbol in ["folder", "ellipsis", "line.3.horizontal.decrease"] {
            func ink(_ scheme: ColorScheme) throws -> Double {
                let image = try XCTUnwrap(FizzIconAsset.menuImage(for: symbol, size: .sm, colorScheme: scheme))
                XCTAssertEqual(image.size, CGSize(width: 12, height: 12))
                let bitmap = try XCTUnwrap(image.representations.first as? NSBitmapImageRep)
                XCTAssertEqual(bitmap.pixelsWide, 24)
                let dense = (0..<bitmap.pixelsHigh).flatMap { y in (0..<bitmap.pixelsWide).compactMap { x in
                    bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB)
                }}.filter { $0.alphaComponent > 0.75 }
                return Double(try XCTUnwrap(dense.first).brightnessComponent)
            }
            XCTAssertLessThan(try ink(.light), 0.3)
            XCTAssertGreaterThan(try ink(.dark), 0.8)
        }
    }

    func testProjectAccentIsStableAndReadableInBothAppearances() {
        let colors = (0..<6).map { ProjectAccentColor.color(for: "/projects/fizz-\($0)") }
        XCTAssertEqual(ProjectAccentColor.color(for: "/projects/FizzDeck"), colors[4])
        XCTAssertEqual(ProjectAccentColor.color(for: "/projects/koroo"), colors[2])
        XCTAssertEqual(ProjectAccentColor.color(for: "/projects/放映室"), colors[1])

        for scheme: ColorScheme in [.light, .dark] {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            let resolved = colors.map { $0.resolve(in: environment) }
            XCTAssertEqual(Set(resolved).count, 6)
            for surface in [FizzTheme.page, FizzTheme.recessedFill, FizzTheme.cardFill] {
                let background = luminance(surface.resolve(in: environment))
                for color in resolved {
                    let foreground = luminance(color)
                    let contrast = (max(background, foreground) + 0.05) / (min(background, foreground) + 0.05)
                    XCTAssertGreaterThanOrEqual(contrast, 3, "Project dot contrast in \(scheme)")
                }
            }
        }
    }

    @MainActor func testSparklineUsesTheAvailableRangeAndCentersConstantValues() {
        let rect = CGRect(x: 10, y: 20, width: 80, height: 20)
        XCTAssertEqual(FizzSparkline(samples: [4, 8, 6]).path(in: rect).boundingRect, rect)
        XCTAssertEqual(
            FizzSparkline(samples: [0, 0, 0]).path(in: rect).boundingRect,
            CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: 0)
        )
    }

    @MainActor func testSparklineLeavesMissingOrInvalidSeriesBlank() {
        let rect = CGRect(x: 0, y: 0, width: 80, height: 20)
        for samples: [Double] in [[], [3], [0, .nan], [0, .infinity]] {
            XCTAssertTrue(FizzSparkline(samples: samples).path(in: rect).isEmpty)
        }
    }

    func testViewsDoNotUseBorderedButtonStyles() throws {
        try assertNoSourceModifiers(#"\.\s*bordered(?:Prominent)?\b"#)
    }

    func testCheckboxesAvoidSystemAccentStyles() throws {
        try assertNoSourceModifiers(#"\.toggleStyle\s*\(\s*\.checkbox\s*\)"#)
    }

    func testOnlySharedGlassMenusUseBorderlessMenuStyle() throws {
        let borderless = #"\.\s*menuStyle\s*\(\s*\.\s*borderlessButton\s*\)"#
        try assertNoSourceModifiers(borderless, allowingIn: ["Views/Components.swift": borderless])
    }

    func testMiniControlSizeIsOnlyAppliedDirectlyToProgressView() throws {
        let mini = #"\.\s*controlSize\s*\(\s*(?:ControlSize\s*)?\.\s*mini\s*\)"#
        let progress = #"\bProgressView\s*\([^(){}]*\)\s*"#
        try assertNoSourceModifiers(mini, allowing: progress + mini)
    }

    func testFizzIconCallsDoNotUseLegacyOrNumericSizes() throws {
        try assertNoSourceModifiers(#"\bFizzIcon\s*\(\s*(?:symbol\s*:|size\s*:|[+-]?\d|\.\d)"#)
    }

    func testPortStatusBadgeReservesOrangeForAttention() {
        XCTAssertEqual(PortState.running.badgeTone, .running)
        XCTAssertEqual(PortState.stopped.badgeTone, .neutral)
        XCTAssertEqual(PortState.noPreview.badgeTone, .muted)

        XCTAssertEqual(PortState.running.badgeLabel, "端口运行中")
        XCTAssertEqual(PortState.stopped.badgeLabel, "端口未启动")
        XCTAssertEqual(PortState.noPreview.badgeLabel, "无预览端口")
    }

    func testLogoSVGLoadsForEachAppearance() {
        XCTAssertEqual(FizzAsset.logoResourceName(for: .light), "FizzDeck_logo_light")
        XCTAssertEqual(FizzAsset.logoResourceName(for: .dark), "FizzDeck_logo_dark")
        XCTAssertNotNil(FizzAsset.logo(for: .light))
        XCTAssertNotNil(FizzAsset.logo(for: .dark))
    }

    func testSurfacesStepUpAndTextStaysReadableInBothAppearances() {
        for scheme: ColorScheme in [.light, .dark] {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            let surfaces = [FizzTheme.page, FizzTheme.cardFill, FizzTheme.elevatedFill]
                .map { luminance($0.resolve(in: environment)) }
            XCTAssertLessThan(surfaces[0], surfaces[1])
            XCTAssertLessThan(surfaces[1], surfaces[2])
            XCTAssertGreaterThanOrEqual(surfaces[0], 0.01)
            XCTAssertLessThan(surfaces[0], 1)
            let stroke = FizzTheme.stroke.resolve(in: environment)
            XCTAssertLessThan(stroke.opacity, 0.15)
            XCTAssertEqual(stroke.linearRed, scheme == .dark ? 1 : 0, accuracy: 0.0001)
            let divider = FizzTheme.hairline.resolve(in: environment)
            XCTAssertLessThan(divider.opacity, stroke.opacity)
            let buttonColor = FizzTheme.primaryButtonTint.resolve(in: environment)
            XCTAssertEqual(buttonColor, FizzTheme.controlInk.resolve(in: environment))
            let channels = [buttonColor.linearRed, buttonColor.linearGreen, buttonColor.linearBlue]
            XCTAssertLessThan((channels.max() ?? 0) - (channels.min() ?? 0), 0.03)
            let button = luminance(buttonColor)
            let label = luminance(FizzTheme.primaryButtonInk.resolve(in: environment))
            XCTAssertGreaterThanOrEqual((max(label, button) + 0.05) / (min(label, button) + 0.05), 4.5)
            for surface in surfaces + [luminance(FizzTheme.recessedFill.resolve(in: environment))] {
                for ink in [FizzTheme.controlInk, FizzTheme.secondaryInk, FizzTheme.tertiaryInk] {
                    let text = luminance(ink.resolve(in: environment))
                    XCTAssertGreaterThanOrEqual((max(surface, text) + 0.05) / (min(surface, text) + 0.05), 4.5,
                                                "Text contrast in \(scheme)")
                }
            }
        }
    }

    @MainActor func testNavigationSymbolsShareOneInkAndStatusSymbolsRemainReadableInBothAppearances() {
        let symbols = ["house", "bubble.left.and.bubble.right", "stethoscope", "calendar", "gearshape", "exclamationmark.circle"]
        let colors = symbols.map { FizzIcon.color(for: $0) }
        let navigation = symbols.map { FizzIcon.color(for: $0, navigation: true) }
        var appearances: [[Color.Resolved]] = []
        for scheme: ColorScheme in [.light, .dark] {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            let resolved = colors.map { $0.resolve(in: environment) }
            appearances.append(resolved)
            XCTAssertEqual(Set(resolved).count, symbols.count)
            XCTAssertEqual(Set(navigation.map { $0.resolve(in: environment) }), [FizzTheme.secondaryInk.resolve(in: environment)])
            for fill in [FizzTheme.recessedFill, FizzTheme.cardFill, FizzTheme.elevatedFill] {
                let background = luminance(fill.resolve(in: environment))
                for color in resolved {
                    let foreground = luminance(color)
                    XCTAssertGreaterThanOrEqual((max(background, foreground) + 0.05) / (min(background, foreground) + 0.05), 3)
                }
            }
        }
        XCTAssertTrue(zip(appearances[0], appearances[1]).allSatisfy { $0 != $1 })
    }

    func testNativeSourceUsesNamedColorTokens() throws {
        let colorNames = "red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|magenta"
        let systemColor = #"(?<!ProjectAccentColor)\.\s*(?i:(?:system)?(?:"# + colorNames + #")|accentColor)\b"#
        try assertNoSourceModifiers(systemColor,
                                   allowingIn: [
            "Models/Models.swift": #"\bcase\s+\.(?:red|green|blue)\s*:"#,
            "Support/TagColor+UI.swift": #"\bcase\s+\.(?:red|green|blue)\s*:"#,
        ])
        let rawColor = #"(?i)\b0x[0-9a-f]{6,8}\b|#colorLiteral\b|\b(?:Color|NSColor)\s*\(\s*(?:(?:\.\w+\s*,\s*)?(?:red|srgbRed|deviceRed|calibratedRed|displayP3Red|hue|hex|white)\s*:|\")"#
        let surfaces = "page|cardFill|recessedFill|elevatedFill|controlInk|secondaryInk|tertiaryInk"
        let projects = "violet|blue|teal|green|amber|rose"
        let pair = #"\b(?:"# + surfaces + "|" + projects + #"|folderPocket)\s*=\s*fizzAdaptiveColor\(light: 0x[\dA-F]{6}, dark: 0x[\dA-F]{6}\)"#
        let material = #"\b(?:mascot(?:Shell(?:Light)?|Screen(?:Light)?|Ink|Studio(?:Lift)?|Rim|Antenna)\s*=\s*fizzHexColor|folder(?:Spine|BackTop|BackBottom)\s*=\s*Color\(nsColor:\s*fizzHexColor)\(0x[\dA-F]{6}\)"#
        let avatar = #"\bavatar[A-Za-z]+\s*=\s*Color\(nsColor:\s*fizzHexColor\(0x[\dA-F]{6}\)\).*"#
        let converter = #"\bNSColor\(\s*srgbRed:\s*CGFloat\(\(hex >> 16\)"#
        try assertNoSourceModifiers(rawColor, allowingIn: ["Support/FizzTheme.swift": [pair, material, avatar, converter].joined(separator: "|")])
        try assertNoSourceModifiers(#"\.\s*(?:foregroundStyle|background)\s*\(\s*FizzTheme\.status(?:Danger|Warning|Success)\b"#)
    }

    func testAccentIsLimitedToExplicitActionsAndData() throws {
        try assertNoSourceModifiers(#"\bFizzTheme\s*\.\s*accent(?:Soft)?\b"#, allowingIn: [
            "Views/FirstRunScanView.swift": #"\.stroke\(FizzTheme\.accent, style: StrokeStyle\(lineWidth: 2, lineCap: \.round\)\)"#,
            "Views/DiscoveryMapView.swift": #"\bfocused\s*\?\s*FizzTheme\.accent\b"#,
            "Views/OverviewTabView.swift": #"\bisDropTargeted \? FizzTheme\.accent : FizzTheme\.stroke\b"#,
        ])
    }

    @MainActor func testStarFillDoesNotReuseTheOutlineAsset() {
        XCTAssertNotNil(FizzIconAsset.image(for: "star"))
        XCTAssertNil(FizzIconAsset.image(for: "star.fill"))
    }

    @MainActor func testBundledSidebarAssets() {
        for symbol in [
            "sidebar.left", "gearshape", "archivebox", "checkmark.circle",
            "house", "stethoscope", "bubble.left.and.bubble.right",
            "square.grid.2x2", "magnifyingglass", "calendar",
        ] {
            XCTAssertTrue(FizzIcon.hasBundledAsset(for: symbol), "Missing bundled SVG for \(symbol)")
        }
    }

    @MainActor func testPortStatusBadgeShowsPortWhenRunning() {
        XCTAssertEqual(PortStatusBadge.displayLabel(for: .running, port: 5173), ":5173")
        XCTAssertEqual(PortStatusBadge.displayLabel(for: .running, port: nil), "端口运行中")
        XCTAssertEqual(PortStatusBadge.displayLabel(for: .stopped, port: 5173), "端口未启动")
    }

    func testCompactFoldersKeepCrispCornersAndColumnPitch() {
        XCTAssertEqual(GlassFolderChrome.cornerRadius(width: 220, height: 160), 16)
        XCTAssertEqual(GlassFolderChrome.cornerRadius(width: 184, height: 142), 16)
        XCTAssertEqual(GlassFolderChrome.cornerRadius(width: 56, height: 44), 5.5)
        XCTAssertEqual(GlassFolderChrome.cornerRadius(width: 48, height: 80), 6)
        XCTAssertEqual(GlassFolderChrome.cornerRadius(width: 0, height: 40), 0)
        XCTAssertLessThan(GlassFolderChrome.cornerRadius(width: 200, height: 160), min(200, 160) * 0.18)

        let library = CGRect(x: 0, y: 0, width: 200, height: 160)
        let back = GlassFolderBackShape().path(in: library)
        XCTAssertFalse(back.isEmpty)
        XCTAssertFalse(GlassFolderFrontShape().path(in: library).isEmpty)
        XCTAssertFalse(back.contains(CGPoint(x: 0.4, y: 0.4)))
        XCTAssertTrue(back.contains(CGPoint(x: library.midX, y: library.midY)))
        XCTAssertFalse(GlassFolderBackShape().path(in: CGRect(x: 0, y: 0, width: 56, height: 44)).isEmpty)

        XCTAssertEqual(LibraryFolderGrid.minimumWidth, 164)
        XCTAssertEqual(LibraryFolderGrid.maximumWidth, 196)
        XCTAssertEqual(LibraryFolderGrid.spacing, 16)
        XCTAssertEqual(LibraryFolderGrid.estimatedColumnCount(for: 960), 5)
        XCTAssertEqual(LibraryFolderGrid.estimatedColumnCount(for: 400), 2)
        XCTAssertEqual(LibraryFolderGrid.estimatedColumnCount(for: 180), 1)
        XCTAssertEqual(ProjectFolderCardMetrics.minHeight(showsCoverPreview: true), 148)
        XCTAssertEqual(ProjectFolderCardMetrics.minHeight(showsCoverPreview: false), 148)
        XCTAssertEqual(ProjectHeroCoverMetrics.size, CGSize(width: 54, height: 42))
        XCTAssertEqual(GlassFolderChrome.pocketRimWidth(colorScheme: .dark, card: true), FizzTheme.hairlineWidth)
        XCTAssertEqual(GlassFolderChrome.pocketRimWidth(colorScheme: .dark, card: false), FizzTheme.hairlineWidth)
        XCTAssertEqual(GlassFolderChrome.pocketRimWidth(colorScheme: .light, card: true), FizzTheme.hairlineWidth)
        XCTAssertEqual(GlassFolderChrome.pocketRimWidth(colorScheme: .light, card: false), FizzTheme.hairlineWidth)
    }

    func testLightFolderGlassStaysCoolAndReadableWhileDarkBackStaysInk() {
        var light = EnvironmentValues()
        light.colorScheme = .light
        var dark = EnvironmentValues()
        dark.colorScheme = .dark

        let pocket = FizzMaterial.folderPocket.resolve(in: light)
        XCTAssertLessThan(luminance(pocket), luminance(FizzTheme.page.resolve(in: light)))
        XCTAssertGreaterThan(luminance(pocket), 0.55)
        XCTAssertLessThan(luminance(pocket), 0.84)
        XCTAssertGreaterThanOrEqual(pocket.blue, pocket.red)

        func contrast(_ foreground: Color, on background: Color, in environment: EnvironmentValues) -> Float {
            let text = luminance(foreground.resolve(in: environment))
            let surface = luminance(background.resolve(in: environment))
            return (max(surface, text) + 0.05) / (min(surface, text) + 0.05)
        }
        XCTAssertGreaterThanOrEqual(contrast(FizzTheme.controlInk, on: FizzMaterial.folderPocket, in: light), 7)
        XCTAssertGreaterThanOrEqual(contrast(FizzTheme.secondaryInk, on: FizzMaterial.folderPocket, in: light), 4.5)

        let lightBack = GlassFolderChrome.backColors(for: .light).map { $0.resolve(in: light) }
        XCTAssertEqual(lightBack.count, 2)
        XCTAssertGreaterThan(luminance(lightBack[0]), luminance(lightBack[1]))
        XCTAssertGreaterThan(luminance(lightBack[0]), 0.50)
        XCTAssertLessThan(luminance(lightBack[0]), 0.65)
        XCTAssertGreaterThan(luminance(lightBack[1]), 0.40)
        XCTAssertLessThan(luminance(lightBack[1]), 0.55)
        XCTAssertLessThan(luminance(lightBack[0]), luminance(FizzTheme.page.resolve(in: light)))
        XCTAssertGreaterThanOrEqual(lightBack[0].blue, lightBack[0].red)
        XCTAssertGreaterThanOrEqual(lightBack[1].blue, lightBack[1].red)
        XCTAssertGreaterThan(luminance(lightBack[1]), luminance(FizzMaterial.folderSpine.resolve(in: light)))
        XCTAssertEqual(lightBack[0], FizzMaterial.folderBackTop.resolve(in: light))
        XCTAssertEqual(lightBack[1], FizzMaterial.folderBackBottom.resolve(in: light))

        let darkBottom = GlassFolderChrome.backColors(for: .dark)[1].resolve(in: dark)
        XCTAssertEqual(darkBottom.opacity, 0.92, accuracy: 0.001)
        XCTAssertLessThan(luminance(darkBottom), 0.02)
        XCTAssertLessThan(luminance(FizzMaterial.folderPocket.resolve(in: dark)), 0.08)
        XCTAssertEqual(GlassFolderChrome.pocketColors(for: .dark, card: true)[0].resolve(in: dark).opacity, 0.74, accuracy: 0.001)
        XCTAssertEqual(GlassFolderChrome.pocketColors(for: .dark, card: true)[1].resolve(in: dark).opacity, 0.96, accuracy: 0.001)
        XCTAssertEqual(GlassFolderChrome.pocketColors(for: .dark, card: false)[0].resolve(in: dark).opacity, 0.58, accuracy: 0.001)
        XCTAssertEqual(GlassFolderChrome.pocketColors(for: .dark, card: false)[1].resolve(in: dark).opacity, 0.92, accuracy: 0.001)
        let lightPocket = GlassFolderChrome.pocketColors(for: .light, card: true).map { $0.resolve(in: light) }
        XCTAssertEqual(lightPocket[0].opacity, 0.84, accuracy: 0.001)
        XCTAssertEqual(lightPocket[1].opacity, 0.92, accuracy: 0.001)
        XCTAssertEqual(GlassFolderChrome.pocketColors(for: .light, card: false)[0].resolve(in: light).opacity, 0.84, accuracy: 0.001)
        XCTAssertEqual(GlassFolderChrome.pocketColors(for: .light, card: false)[1].resolve(in: light).opacity, 0.92, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(contrast(FizzTheme.controlInk, on: FizzMaterial.folderPocket, in: light), 7)
        XCTAssertGreaterThanOrEqual(contrast(FizzTheme.secondaryInk, on: FizzMaterial.folderPocket, in: light), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(FizzTheme.controlInk, on: FizzTheme.cardFill, in: light), 7)
        XCTAssertGreaterThanOrEqual(contrast(FizzTheme.secondaryInk, on: FizzTheme.cardFill, in: light), 4.5)
        XCTAssertEqual(GlassFolderChrome.backStroke(for: .dark).resolve(in: dark).opacity, 0.10, accuracy: 0.001)
    }

    func testQuietControlsUseAMatteSurfaceInsteadOfLiveGlass() throws {
        let source = try String(contentsOf: sourceFile("Views/Components.swift"), encoding: .utf8)
        let start = try XCTUnwrap(source.range(of: "private struct FizzQuietSurface"))
        let end = try XCTUnwrap(source.range(of: "private struct FizzGlassLabelInk"))
        let body = source[start.lowerBound..<end.lowerBound]
        XCTAssertFalse(body.contains("glassEffect"))
        XCTAssertTrue(body.contains("FizzTheme.elevatedFill"))
        XCTAssertTrue(body.contains("FizzTheme.mutedFill"))
        XCTAssertTrue(body.contains("FizzTheme.shadowInk.opacity(0.04)"))
        XCTAssertTrue(body.contains("FizzMatteControl"))
    }

    func testLightFolderFrostSkipsLiveBlur() throws {
        let source = try String(contentsOf: sourceFile("Views/FizzGlassFolderIcon.swift"), encoding: .utf8)
        XCTAssertFalse(source.contains(".blur("))
        XCTAssertFalse(source.contains("ultraThinMaterial"))
        XCTAssertTrue(source.contains("GlassFolderSheetMask"))
        XCTAssertTrue(source.contains("FizzMaterial.folderPocket"))
        XCTAssertTrue(source.contains("FizzTheme.paperWhite.opacity(0.24)"))
    }

    private func sourceFile(_ relativePath: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/FizzDeck", isDirectory: true)
            .appendingPathComponent(relativePath)
    }

    private func luminance(_ color: Color.Resolved) -> Float {
        0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
    }

    private func assertNoSourceModifiers(
        _ disallowed: String, allowing allowed: String? = nil, allowingIn: [String: String] = [:]
    ) throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/FizzDeck", isDirectory: true)
        let files = try FileManager.default.subpathsOfDirectory(atPath: root.path)
            .filter { $0.hasSuffix(".swift") }
            .sorted()
        XCTAssertTrue(files.contains("Views/Components.swift"))

        // Consume comments and string literals before looking for modifiers.
        let trivia = #"//[^\r\n]*|/\*[\s\S]*?\*/|"""[\s\S]*?"""|"(?:\\.|[^"\\])*""#
        for path in files {
            let pattern = [trivia, allowed, allowingIn[path], "(\(disallowed))"].compactMap { $0 }.joined(separator: "|")
            let regex = try NSRegularExpression(pattern: pattern)
            let source = try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
            for match in regex.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                guard let range = Range(match.range(at: 1), in: source) else { continue }
                let line = source[..<range.lowerBound].lazy.filter(\.isNewline).count + 1
                XCTFail("\(path):\(line) uses \(source[range])")
            }
        }
    }
}

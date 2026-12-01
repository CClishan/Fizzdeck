import AppKit
import SwiftUI

struct FizzIcon: View {
    @Environment(\.fizzIconInk) private var inheritedInk
    let symbol: String
    private let side: CGFloat
    private let navigation: Bool
    private let ink: Color?

    init(_ size: FizzIconSize, symbol: String, navigation: Bool = false, ink: Color? = nil) {
        self.symbol = symbol
        self.side = size.rawValue * (navigation ? 1.1 : 1)
        self.navigation = navigation
        self.ink = ink
    }

    var body: some View {
        Group {
            if let image = FizzIconAsset.image(for: symbol) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .renderingMode(.template)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: side, weight: .medium))
                    .symbolRenderingMode(.monochrome)
            }
        }
        .frame(width: side, height: side)
        .foregroundStyle(ink ?? inheritedInk ?? Self.color(for: symbol, navigation: navigation))
    }

    static func color(for symbol: String, navigation: Bool = false) -> Color {
        if navigation { return FizzTheme.secondaryInk }
        // The outline star is a neutral control. Only star.fill is the amber mark.
        if symbol == "star" { return FizzTheme.controlInk }
        return switch symbol.prefix(while: { $0 != "." }) {
        case "bubble", "text", "sparkles", "wand", "atom", "cpu", "brain", "point", "paintpalette", "square", "number": FizzTheme.violetInk
        case "terminal", "play", "checkmark", "checklist", "stethoscope", "lock", "bolt", "power": FizzTheme.greenInk
        case "calendar", "clock", "star", "pin", "bookmark", "folder", "shippingbox", "archivebox", "bell", "key", "diamond", "creditcard": FizzTheme.amberInk
        case "exclamationmark": symbol.contains("triangle") ? FizzTheme.statusWarning : FizzTheme.statusDanger
        case "trash", "stop": FizzTheme.statusDanger
        case "house", "doc", "chart", "globe", "magnifyingglass", "info", "slider", "network", "link", "photo", "desktopcomputer", "book", "plus": FizzTheme.blueInk
        default: FizzTheme.slateInk
        }
    }

    static func hasBundledAsset(for symbol: String) -> Bool {
        FizzIconAsset.image(for: symbol) != nil
    }

    @MainActor static func menuImage(_ symbol: String, size: FizzIconSize, colorScheme: ColorScheme) -> Image {
        if let image = FizzIconAsset.menuImage(for: symbol, size: size, colorScheme: colorScheme) {
            return Image(nsImage: image).renderingMode(.original)
        }
        return Image(systemName: symbol)
    }
}

extension EnvironmentValues {
    @Entry var fizzIconInk: Color? = nil
}

extension Label where Title == Text, Icon == FizzIcon {
    @MainActor init(_ title: String, fizzSymbol: String, size: FizzIconSize = .md) {
        self.init { Text(title) } icon: { FizzIcon(size, symbol: fizzSymbol) }
    }
}

enum FizzIconAsset {
    nonisolated(unsafe) private static let cache = NSCache<NSString, NSImage>()

    private static let productAliases: [String: String] = [
        "book": "reading", "book.closed": "reading",
        "bubble.left": "message", "bubble.left.and.exclamationmark.bubble.right": "feedback",
        "checklist": "todos", "doc": "file", "list.bullet.rectangle": "form",
        "questionmark.bubble": "question", "questionmark.circle": "question",
        "sparkles.rectangle.stack": "progress", "square.and.arrow.down": "save", "square.and.arrow.up": "share",
    ]

    private static let aliases: [String: String] = [
        "archivebox": "archive",
        "arrow.clockwise": "refresh",
        "arrow.clockwise.circle.fill": "refresh",
        "arrow.down": "arrow-down",
        "arrow.down.circle": "circle-arrow-down",
        "arrow.left": "arrow-left",
        "arrow.right": "arrow-right",
        "arrow.right.circle": "circle-arrow-right",
        "arrow.triangle.2.circlepath": "refresh",
        "arrow.triangle.branch": "git-branch",
        "arrow.triangle.merge": "git-merge",
        "arrow.up": "arrow-up",
        "arrow.up.circle": "circle-arrow-up",
        "arrow.up.forward.app": "external-link",
        "arrow.up.forward.square": "external-link",
        "arrow.up.right": "arrow-up-right",
        "arrow.up.right.square": "external-link",
        "arrow.uturn.backward": "undo",
        "arrow.uturn.backward.circle.fill": "undo",
        "at": "mention",
        "atom": "atom",
        "bell": "bell",
        "bell.slash": "bell-off",
        "bolt": "zap",
        "bolt.horizontal": "zap",
        "bookmark": "bookmark",
        "bookmark.circle": "bookmark",
        "bubble.left.and.bubble.right": "message",
        "bubble.left.and.text.bubble.right": "message",
        "bubble.left.fill": "message",
        "calendar": "calendar",
        "calendar.badge.clock": "calendar-clock",
        "chart.bar": "bar-chart",
        "chart.bar.doc.horizontal": "bar-chart",
        "chart.bar.xaxis": "bar-chart",
        "chart.pie": "chart-pie",
        "checkmark": "check",
        "checkmark.bubble": "message",
        "checkmark.circle": "circle-check",
        "checkmark.circle.fill": "circle-check",
        "checkmark.seal": "shield-check",
        "checkmark.shield": "shield-check",
        "checklist": "multi-select",
        "chevron.down": "chevron-down",
        "chevron.left": "chevron-left",
        "chevron.left.forwardslash.chevron.right": "code",
        "chevron.right": "chevron-right",
        "chevron.up": "chevron-up",
        "circle": "circle",
        "circle.lefthalf.filled": "sun-moon",
        "clock": "clock",
        "clock.arrow.circlepath": "clock",
        "cloud": "cloud",
        "cpu": "cpu",
        "desktopcomputer": "monitor",
        "doc.badge.plus": "file-plus",
        "doc.on.clipboard": "copy",
        "doc.on.doc": "copy",
        "doc.plaintext": "file-text",
        "doc.text": "file-text",
        "doc.text.magnifyingglass": "file-search",
        "ellipsis": "more-horizontal",
        "exclamationmark.circle": "alert-circle",
        "exclamationmark.shield": "shield-alert",
        "exclamationmark.triangle": "alert-circle",
        "eye": "eye",
        "eye.slash": "eye-off",
        "folder": "folder",
        "folder.badge.minus": "folder-minus",
        "folder.badge.plus": "folder-plus",
        "folder.badge.questionmark": "folder",
        "folder.fill": "folder",
        "gamecontroller": "gamepad",
        "gearshape": "settings",
        "globe": "globe",
        "hand.raised": "hand",
        "house": "home",
        "info.circle": "info",
        "internaldrive": "hard-drive",
        "key": "key",
        "line.3.horizontal.decrease": "filter",
        "line.3.horizontal.decrease.circle": "filter",
        "link": "external-link",
        "link.badge.plus": "external-link",
        "list.bullet": "list-bullet",
        "list.bullet.rectangle": "list-bullet",
        "lock.shield": "shield-lock",
        "magnifyingglass": "search",
        "network": "server",
        "note.text": "edit",
        "paintpalette": "edit",
        "photo": "image",
        "photo.badge.checkmark": "image",
        "photo.badge.plus": "image",
        "photo.on.rectangle": "image",
        "pin": "pin",
        "play.circle": "play-circle",
        "play.fill": "play",
        "plus": "plus",
        "point.3.connected.trianglepath.dotted": "workflow",
        "power": "power",
        "rectangle.on.rectangle": "layers",
        "rectangle.stack": "layers",
        "shippingbox": "box",
        "sidebar.left": "sidebar",
        "slider.horizontal.3": "sliders",
        "sparkles": "sparkles",
        "sparkles.rectangle.stack": "sparkles",
        "square.and.pencil": "edit",
        "square.grid.2x2": "grid",
        "square.grid.3x3": "grid-3x3",
        "square.stack.3d.up": "layers",
        "star": "star",
        "star.slash": "star-off",
        "stethoscope": "stethoscope",
        "stop": "stop",
        "stop.circle": "stop-circle",
        "terminal": "terminal",
        "text.bubble": "message",
        "text.quote": "message",
        "trash": "trash",
        "trash.slash": "trash",
        "triangle": "triangle",
        "xmark": "close",
        "xmark.circle": "x-circle",
        "xmark.circle.fill": "x-circle",
    ]

    static func image(for symbol: String) -> NSImage? {
        // "star" is the outline asset. "star.fill" must stay the native filled symbol;
        // dropping ".fill" would resolve the same outline through aliases["star"].
        if symbol == "star.fill" { return nil }
        let base = symbol.hasSuffix(".fill") ? String(symbol.dropLast(5)) : symbol
        let name = aliases[symbol] ?? aliases[base] ?? base
        let productName = productAliases[symbol] ?? productAliases[base] ?? name
        let key = symbol as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let bundle = FizzAsset.usesAppBundle ? Bundle.main : Bundle.module
        let folder = FizzAsset.usesAppBundle ? "Icons/Product" : "Product"
        let product = bundle.url(forResource: productName, withExtension: "svg", subdirectory: folder)
        guard let image = product.flatMap({ NSImage(contentsOf: $0) })
            ?? assetURL(named: name).flatMap({ NSImage(contentsOf: $0) }) else { return nil }
        image.isTemplate = true
        cache.setObject(image, forKey: key)
        return image
    }

    @MainActor static func menuImage(for symbol: String, size: FizzIconSize, colorScheme: ColorScheme) -> NSImage? {
        let key = "menu:\(size.rawValue):\(colorScheme == .dark):\(symbol)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let side = size.rawValue
        let systemImage = { NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: side, weight: .medium)) }
        guard let image = image(for: symbol) ?? systemImage() else { return nil }
        let pixels = Int(side * 2)
        var bounds = CGRect(x: 0, y: 0, width: pixels, height: pixels)
        guard let glyph = image.cgImage(forProposedRect: &bounds, context: nil, hints: nil),
              let bitmap = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                     space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let scale = CGFloat(pixels) / CGFloat(max(glyph.width, glyph.height))
        let w = CGFloat(glyph.width) * scale, h = CGFloat(glyph.height) * scale
        bitmap.interpolationQuality = .high
        bitmap.draw(glyph, in: CGRect(x: (CGFloat(pixels) - w) / 2, y: (CGFloat(pixels) - h) / 2, width: w, height: h))
        var environment = EnvironmentValues()
        environment.colorScheme = colorScheme
        bitmap.setBlendMode(.sourceIn)
        bitmap.setFillColor(FizzTheme.controlInk.resolve(in: environment).cgColor)
        bitmap.fill(CGRect(x: 0, y: 0, width: pixels, height: pixels))
        guard let rendered = bitmap.makeImage() else { return nil }
        // The native menu trigger can discard SVG template tint; hand it a precolored Retina bitmap.
        let pointSize = NSSize(width: side, height: side)
        let raster = NSBitmapImageRep(cgImage: rendered)
        raster.size = pointSize
        let trigger = NSImage(size: pointSize)
        trigger.addRepresentation(raster)
        cache.setObject(trigger, forKey: key)
        return trigger
    }

    private static func assetURL(named name: String) -> URL? {
        if let url = Bundle.main.url(
            forResource: name,
            withExtension: "svg",
            subdirectory: "Icons"
        ) {
            return url
        }

        let current = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let candidates = [
            current.appendingPathComponent("Resources/Icons/\(name).svg"),
            current.appendingPathComponent("macos/Resources/Icons/\(name).svg"),
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }
}

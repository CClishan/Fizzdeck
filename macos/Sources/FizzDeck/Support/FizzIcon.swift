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
            if let image = FizzIconAsset.image(for: symbol, side: side) {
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

    static func templateImage(for symbol: String, side: CGFloat) -> NSImage? {
        FizzIconAsset.image(for: symbol, side: side)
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

private enum FizzIconAsset {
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
        "star.fill": "star",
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

    static func image(for symbol: String, side: CGFloat = FizzIconSize.md.rawValue) -> NSImage? {
        let base = symbol.hasSuffix(".fill") ? String(symbol.dropLast(5)) : symbol
        let name = aliases[symbol] ?? aliases[base] ?? base
        let productName = productAliases[symbol] ?? productAliases[base] ?? name
        let key = "\(symbol)#\(Int((side * 100).rounded()))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let bundle = FizzAsset.usesAppBundle ? Bundle.main : Bundle.module
        let folder = FizzAsset.usesAppBundle ? "Icons/Product" : "Product"
        let product = bundle.url(forResource: productName, withExtension: "svg", subdirectory: folder)
        guard let source = product.flatMap({ NSImage(contentsOf: $0) })
            ?? assetURL(named: name).flatMap({ NSImage(contentsOf: $0) }) else { return nil }
        let image = FizzAsset.sizedTemplateImage(from: source, canvasSide: side)
        cache.setObject(image, forKey: key)
        return image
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

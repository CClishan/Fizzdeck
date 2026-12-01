import AppKit
import SwiftUI

struct FizzTopologyAnchors: PreferenceKey {
    enum Node: Hashable { case machine, project(String), attention, port(Int) }

    static let defaultValue: [Node: Anchor<CGRect>] = [:]

    static func reduce(value: inout [Node: Anchor<CGRect>], nextValue: () -> [Node: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

/// The two topologies share the same locally detected Mac and anchor at the artwork edges.
struct FizzMacNode: View {
    var detail: String? = nil
    @State private var hardware: MacHardware?

    var body: some View {
        let family = hardware?.family ?? .unknown
        let artwork = hardware.flatMap(MacHardwareArtwork.image)
        VStack(spacing: 6) {
            GeometryReader { proxy in
                let sourceSize = artwork?.size ?? CGSize(width: 100, height: 82)
                let scale = min(proxy.size.width / sourceSize.width, proxy.size.height / sourceSize.height) * (artwork == nil ? 0.76 : 1)
                Group {
                    if let artwork {
                        Image(nsImage: artwork).resizable().interpolation(.high)
                    } else {
                        Image(systemName: family.symbol).resizable().scaledToFit().foregroundStyle(FizzTheme.secondaryInk)
                    }
                }
                .frame(width: sourceSize.width * scale, height: sourceSize.height * scale)
                .anchorPreference(key: FizzTopologyAnchors.self, value: .bounds) { [.machine: $0] }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)
            }
            .frame(height: 104)

            Text(verbatim: family.title).font(FizzTypography.cardTitle)
            if let detail {
                Text(verbatim: detail).font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .task {
            let detected = await MacHardware.current.value
            if !Task.isCancelled { hardware = detected }
        }
    }
}

@MainActor
private enum MacHardwareArtwork {
    private static var cached: (hardware: MacHardware, image: NSImage?)?

    static func image(for hardware: MacHardware) -> NSImage? {
        if let cached, cached.hardware == hardware { return cached.image }
        let image = load(hardware)
        cached = (hardware, image)
        return image
    }

    private static func load(_ hardware: MacHardware) -> NSImage? {
        let names = hardware.family.iconNames(identifier: hardware.identifier)
        guard !names.isEmpty else { return nil }
        let contents = URL(fileURLWithPath: "/System/Library/CoreServices/CoreTypes.bundle/Contents", isDirectory: true)
        let bundles = (try? FileManager.default.contentsOfDirectory(at: contents.appendingPathComponent("Library"),
                                                                    includingPropertiesForKeys: nil)) ?? []
        let roots = [contents.appendingPathComponent("Resources")] + bundles
            .filter { $0.pathExtension == "bundle" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { $0.appendingPathComponent("Contents/Resources") }
        for name in names {
            for root in roots {
                let url = root.appendingPathComponent(name).appendingPathExtension("icns")
                if let image = NSImage(contentsOf: url), let tight = cropped(image) { return tight }
            }
        }
        return nil
    }

    private static func cropped(_ image: NSImage) -> NSImage? {
        var rect = CGRect(x: 0, y: 0, width: 384, height: 384)
        guard let source = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return nil }
        let scale = 384.0 / CGFloat(max(source.width, source.height))
        let width = max(1, Int(CGFloat(source.width) * scale)), height = max(1, Int(CGFloat(source.height) * scale))
        let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: flags), let data = context.data else { return nil }
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        context.interpolationQuality = .high
        context.draw(source, in: frame)
        let pixels = data.assumingMemoryBound(to: UInt8.self)
        var left = width, right = -1, top = height, bottom = -1
        for y in 0..<height {
            for x in 0..<width where pixels[y * context.bytesPerRow + x * 4 + 3] > 14 {
                left = min(left, x); right = max(right, x)
                top = min(top, y); bottom = max(bottom, y)
            }
        }
        guard left <= right, top <= bottom else { return nil }
        // System icons have large transparent margins; wires should meet the hardware, not that padding.
        let bounds = CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
            .insetBy(dx: -2, dy: -2).intersection(frame)
        guard let result = context.makeImage()?.cropping(to: bounds) else { return nil }
        return NSImage(cgImage: result, size: bounds.size)
    }
}

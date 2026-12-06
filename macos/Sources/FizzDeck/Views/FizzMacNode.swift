import AppKit
import SwiftUI

enum MascotDockLayout {
    static let footprintRatio = MascotStageLayout.contactY
    static let outerShadowWidthRatio: CGFloat = 0.42
    static let innerShadowWidthRatio: CGFloat = 0.30
    static let outerShadowHeightRatio: CGFloat = 0.055
    static let innerShadowHeightRatio: CGFloat = 0.025
    static let projectedFootSpanRatio: CGFloat = 0.408
    static let footContactTolerance: CGFloat = 0.02
    static let workbenchBubblePaddingRatio: CGFloat = 1.14
    static let workbenchBubbleFixedPadding: CGFloat = 10

    static func footprint(in size: CGFloat) -> CGFloat {
        size * footprintRatio
    }

    static func dockOffset(renderedHeight: CGFloat, mascotSize: CGFloat, desktop: Bool) -> CGFloat {
        renderedHeight * (desktop ? 0.21 : 0.03) - footprint(in: mascotSize)
    }

    static func workbenchBubbleTopPadding(mascotSize: CGFloat) -> CGFloat {
        mascotSize * workbenchBubblePaddingRatio + workbenchBubbleFixedPadding
    }
}

struct FizzTopologyAnchors: PreferenceKey {
    enum Node: Hashable { case machine, project(String), attention, port(Int) }

    static let defaultValue: [Node: Anchor<CGRect>] = [:]

    static func reduce(value: inout [Node: Anchor<CGRect>], nextValue: () -> [Node: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

/// Use the same locally detected Mac and anchor at the artwork edges.
struct FizzMacNode: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var detail: String? = nil
    var artworkHeight: CGFloat = 104
    var scanLogo: DiscoveryScanLogo? = nil
    var scanPulseID: UUID? = nil
    var isScanning: Bool = false
    var ingestionAt: ContinuousClock.Instant? = nil

    @State private var hardware: MacHardware?
    @State private var pulseActive = false
    @State private var ringOne = false
    @State private var ringTwo = false
    @State private var completionPulse = false
    @State private var completionExpanded = false

    var body: some View {
        let family = hardware?.family ?? .unknown
        let artwork = hardware.flatMap(MacHardwareArtwork.image)
        VStack(spacing: 6) {
            GeometryReader { proxy in
                let sourceSize = artwork?.size ?? CGSize(width: 100, height: 82)
                let scale = min(proxy.size.width / sourceSize.width, proxy.size.height / sourceSize.height) * (artwork == nil ? 0.76 : 1)
                let renderedSize = CGSize(width: sourceSize.width * scale, height: sourceSize.height * scale)

                ZStack {
                    if !reduceMotion && (isScanning || pulseActive) {
                        sonarBackdrop(baseSize: max(renderedSize.width, renderedSize.height))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }

                    if completionPulse && !reduceMotion {
                        Capsule()
                            .strokeBorder(FizzTheme.controlInk.opacity(completionExpanded ? 0 : 0.30), lineWidth: 1)
                            .frame(width: renderedSize.width, height: renderedSize.height * 0.77)
                            .scaleEffect(completionExpanded ? 1.48 : 0.92)
                            .blur(radius: 1)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }

                    Group {
                        if let artwork {
                            Image(nsImage: artwork).resizable().interpolation(.high)
                        } else {
                            FizzIcon(.lg, symbol: family.symbol, ink: FizzTheme.secondaryInk)
                                .scaleEffect(min(renderedSize.width, renderedSize.height) / FizzIconSize.lg.rawValue)
                        }
                    }
                    .frame(width: renderedSize.width, height: renderedSize.height)
                    .anchorPreference(key: FizzTopologyAnchors.self, value: .bounds) { [.machine: $0] }
                    .accessibilityHidden(true)
                    .overlay(alignment: .top) {
                        if let scanLogo {
                            mascotDock(scanLogo: scanLogo, family: family, renderedSize: renderedSize)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(height: artworkHeight)

            if scanLogo == nil { Text(verbatim: family.title).font(FizzTypography.cardTitle) }
            if let detail {
                Text(verbatim: detail).font(FizzTypography.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: scanLogo == nil ? .combine : .contain)
        .task {
            let detected = await MacHardware.current.value
            if !Task.isCancelled { hardware = detected }
        }
        .task(id: reduceMotion ? nil : scanPulseID) {
            guard scanPulseID != nil, !reduceMotion else {
                pulseActive = false
                ringOne = false
                ringTwo = false
                return
            }
            pulseActive = true
            ringOne = false
            ringTwo = false
            withAnimation(.easeOut(duration: 0.92)) { ringOne = true }
            try? await Task.sleep(for: .milliseconds(170))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.92)) { ringTwo = true }
            try? await Task.sleep(for: .milliseconds(820))
            guard !Task.isCancelled else { return }
            pulseActive = false
            ringOne = false
            ringTwo = false
        }
        .task(id: reduceMotion ? nil : ingestionAt) {
            completionPulse = false
            completionExpanded = false
            guard let ingestionAt, !reduceMotion else { return }
            do { try await Task.sleep(until: ingestionAt + FirstRunIngestion.completionPulse, clock: .continuous) }
            catch { return }
            guard !Task.isCancelled else { return }
            completionPulse = true
            withAnimation(.easeOut(duration: 0.15)) { completionExpanded = true }
        }
    }

    @ViewBuilder
    private func mascotDock(scanLogo: DiscoveryScanLogo, family: MacHardwareFamily, renderedSize: CGSize) -> some View {
        let size = scanLogo.size
        let footprint = MascotDockLayout.footprint(in: size)
        let desktop = family == .mini || family == .studio
        ZStack {
            Ellipse()
                .fill(FizzTheme.shadowInk.opacity(0.16))
                .frame(
                    width: size * MascotDockLayout.outerShadowWidthRatio,
                    height: size * MascotDockLayout.outerShadowHeightRatio
                )
                .blur(radius: 3)
                .position(x: size / 2, y: footprint)
                .allowsHitTesting(false)

            Ellipse()
                .fill(FizzTheme.shadowInk.opacity(0.28))
                .frame(
                    width: size * MascotDockLayout.innerShadowWidthRatio,
                    height: size * MascotDockLayout.innerShadowHeightRatio
                )
                .blur(radius: 1.2)
                .position(x: size / 2, y: footprint)
                .allowsHitTesting(false)

            scanLogo
        }
        .frame(width: size, height: size)
        .offset(x: desktop ? renderedSize.width * 0.13 : 0,
                y: MascotDockLayout.dockOffset(renderedHeight: renderedSize.height, mascotSize: size, desktop: desktop))
    }

    @ViewBuilder
    private func sonarBackdrop(baseSize: CGFloat) -> some View {
        ZStack {
            if isScanning {
                Circle()
                    .fill(FizzTheme.controlInk.opacity(0.08))
                    .frame(width: baseSize * 1.15, height: baseSize * 1.15)
                    .blur(radius: 18)
            }
            if pulseActive {
                Circle()
                    .strokeBorder(FizzTheme.controlInk.opacity(ringOne ? 0 : 0.28), lineWidth: 1.25)
                    .frame(width: baseSize * 0.92, height: baseSize * 0.92)
                    .scaleEffect(ringOne ? 1.85 : 0.74)

                Circle()
                    .strokeBorder(FizzTheme.controlInk.opacity(ringTwo ? 0 : 0.20), lineWidth: 1)
                    .frame(width: baseSize * 0.92, height: baseSize * 0.92)
                    .scaleEffect(ringTwo ? 1.72 : 0.74)
            }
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

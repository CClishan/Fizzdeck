import AppKit
import ImageIO
import SwiftUI

enum ProjectIconThumbnail {
    static let cache = NSCache<NSString, NSImage>()

    static func cachedImage(at path: String, pixelSize: Int) -> NSImage? {
        cache.object(forKey: currentKey(for: path, pixelSize: pixelSize))
    }

    static func loadSync(at path: String, pixelSize: Int) -> NSImage? {
        let key = currentKey(for: path, pixelSize: pixelSize)
        if let cached = cache.object(forKey: key) { return cached }
        guard let cgImage = downsampledImage(at: path, maxPixelSize: pixelSize) else { return nil }
        let size = NSSize(width: cgImage.width, height: cgImage.height)
        let image = NSImage(cgImage: cgImage, size: size)
        cache.setObject(image, forKey: key)
        return image
    }

    static func load(at path: String, pixelSize: Int) async -> NSImage? {
        let key = currentKey(for: path, pixelSize: pixelSize)
        if let cached = cache.object(forKey: key) { return cached }
        let cgImage = await Task.detached(priority: .utility) {
            downsampledImage(at: path, maxPixelSize: pixelSize)
        }.value
        guard let cgImage else { return nil }
        return await MainActor.run {
            let size = NSSize(width: cgImage.width, height: cgImage.height)
            let image = NSImage(cgImage: cgImage, size: size)
            cache.setObject(image, forKey: currentKey(for: path, pixelSize: pixelSize))
            return image
        }
    }

    static func cacheKey(path: String, modified: Date?, bytes: Int?, pixelSize: Int) -> NSString {
        let stamp = modified.map { String($0.timeIntervalSince1970) } ?? "-"
        let size = bytes.map(String.init) ?? "-"
        return "\(path)|\(stamp)|\(size)|\(pixelSize)" as NSString
    }

    private static func currentKey(for path: String, pixelSize: Int) -> NSString {
        let values = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        return cacheKey(path: path, modified: values?.contentModificationDate, bytes: values?.fileSize, pixelSize: pixelSize)
    }

    private nonisolated static func downsampledImage(at path: String, maxPixelSize: Int) -> CGImage? {
        let url = URL(fileURLWithPath: path)
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil) {
            let options = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixelSize),
            ] as [CFString: Any]
            if let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                return image
            }
        }
        guard let image = NSImage(contentsOf: url) else { return nil }
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let scale = min(1, CGFloat(maxPixelSize) / max(image.size.width, image.size.height))
        let target = NSSize(
            width: max(1, (image.size.width * scale).rounded()),
            height: max(1, (image.size.height * scale).rounded())
        )
        let scaled = NSImage(size: target, flipped: false) { rect in
            image.draw(in: rect)
            return true
        }
        var proposed = NSRect(origin: .zero, size: target)
        return scaled.cgImage(forProposedRect: &proposed, context: nil, hints: nil)
    }
}

struct ProjectIdentityIcon: View {
    enum Fallback {
        case monogram
        case miniFolder
    }

    let project: RepoProject
    var size: CGFloat = 18
    var fallback: Fallback = .monogram
    @State private var image: NSImage?

    init(project: RepoProject, size: CGFloat = 18, fallback: Fallback = .monogram) {
        self.project = project
        self.size = size
        self.fallback = fallback
        let pixels = max(1, Int((size * 2).rounded()))
        let initial = project.iconPath.flatMap { ProjectIconThumbnail.cachedImage(at: $0, pixelSize: pixels) }
        _image = State(initialValue: initial)
    }

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(size * 0.10)
                    .frame(width: size, height: size)
                    .background {
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .fill(FizzTheme.elevatedFill)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            } else {
                fallbackView
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .task(id: "\(project.iconPath ?? "")|\(size)") {
            guard let path = project.iconPath else {
                image = nil
                return
            }
            let pixels = max(1, Int((size * 2).rounded()))
            if let cached = ProjectIconThumbnail.cachedImage(at: path, pixelSize: pixels) {
                image = cached
                return
            }
            image = nil
            let loaded = await ProjectIconThumbnail.load(at: path, pixelSize: pixels)
            guard !Task.isCancelled else { return }
            image = loaded
        }
    }

    @ViewBuilder
    private var fallbackView: some View {
        switch fallback {
        case .monogram:
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(ProjectAccentColor.color(for: project.path).opacity(0.15))
                Text(verbatim: Self.monogram(for: project.displayName))
                    .font(FizzTypography.font(size * 0.44, weight: .semibold))
                    .foregroundStyle(ProjectAccentColor.color(for: project.path))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        case .miniFolder:
            FizzGlassFolderIcon(width: size, height: size * 0.80)
                .frame(width: size, height: size)
        }
    }

    static func monogram(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "?" }
        if first.unicodeScalars.first?.isASCII == false {
            return String(first)
        }
        let words = trimmed
            .components(separatedBy: CharacterSet(charactersIn: "-_").union(.whitespacesAndNewlines))
            .filter { !$0.isEmpty }
        if words.count >= 2 {
            return words.prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
        }
        return String(trimmed.prefix(2)).uppercased()
    }
}

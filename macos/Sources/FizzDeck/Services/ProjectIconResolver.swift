import AppKit
import Foundation
import ImageIO

enum ProjectIconResolver {
    static let maxBytes = 2 * 1024 * 1024

    private static let fixedCandidates = [
        "public/favicon.svg", "public/favicon.png", "public/favicon.ico",
        "public/icon.svg", "public/icon.png",
        "public/apple-touch-icon.png",
        "public/logo.svg", "public/logo.png",
        "app/icon.svg", "app/icon.png",
        "app/favicon.ico", "app/favicon.svg", "app/favicon.png",
        "src/app/icon.svg", "src/app/icon.png",
        "src/app/favicon.ico", "src/app/favicon.svg", "src/app/favicon.png",
        "static/favicon.svg", "static/favicon.png", "static/favicon.ico",
        "favicon.svg", "favicon.png", "favicon.ico",
        "src/assets/logo.svg", "src/assets/logo.png",
        "assets/icon.png", "assets/icon.svg",
        "assets/logo.png", "assets/logo.svg",
    ]

    private static let appIconSets = [
        "AppIcon.appiconset",
        "Assets.xcassets/AppIcon.appiconset",
        "macos/Assets.xcassets/AppIcon.appiconset",
        "Resources/AppIcon.appiconset",
        "macos/Resources/AppIcon.appiconset",
    ]

    static func find(in directory: URL) -> String? {
        let root = directory.standardizedFileURL
        for html in [root.appendingPathComponent("index.html"), root.appendingPathComponent("public/index.html")] {
            let markup = DoctorInputs.text(html, limit: 8 * 1024, prefixOnly: true)
            guard !markup.isEmpty else { continue }
            for href in iconHrefs(in: markup) {
                for candidate in candidateURLs(for: href, root: root) {
                    if let path = validated(candidate, root: root) { return path }
                }
            }
        }

        for relative in fixedCandidates {
            if let path = validated(root.appendingPathComponent(relative), root: root) { return path }
        }
        return nativeIcon(in: root)
    }

    private static func iconHrefs(in markup: String) -> [String] {
        guard let tagRegex = try? NSRegularExpression(pattern: #"<link\b[^>]*>"#, options: [.caseInsensitive]) else {
            return []
        }
        let nsMarkup = markup as NSString
        return tagRegex.matches(in: markup, range: NSRange(location: 0, length: nsMarkup.length)).compactMap { match in
            let tag = nsMarkup.substring(with: match.range)
            guard let rel = attribute("rel", in: tag)?.lowercased(), rel.contains("icon"),
                  let href = attribute("href", in: tag)
            else { return nil }
            return href
        }
    }

    private static func attribute(_ name: String, in tag: String) -> String? {
        let pattern = #"\b"# + NSRegularExpression.escapedPattern(for: name) + #"\s*=\s*["']([^"']*)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let nsTag = tag as NSString
        guard let match = regex.firstMatch(in: tag, range: NSRange(location: 0, length: nsTag.length)),
              match.numberOfRanges > 1
        else { return nil }
        return nsTag.substring(with: match.range(at: 1))
    }

    private static func candidateURLs(for href: String, root: URL) -> [URL] {
        let trimmed = href.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let lower = trimmed.lowercased()
        guard !lower.hasPrefix("http://"), !lower.hasPrefix("https://"),
              !lower.hasPrefix("data:"), !lower.hasPrefix("//")
        else { return [] }

        let withoutFragment = trimmed.split(separator: "#", maxSplits: 1).first.map(String.init) ?? trimmed
        let rawPath = withoutFragment.split(separator: "?", maxSplits: 1).first.map(String.init) ?? withoutFragment
        let decoded = rawPath.removingPercentEncoding ?? rawPath
        let relative = decoded.hasPrefix("/") ? String(decoded.dropFirst()) : decoded
        guard !relative.isEmpty,
              !relative.split(separator: "/").contains(".."),
              !relative.hasPrefix("~")
        else { return [] }

        let primary = root.appendingPathComponent(relative)
        let publicPath = root.appendingPathComponent("public").appendingPathComponent(relative)
        return [primary, publicPath]
    }

    private static func validated(_ candidate: URL, root: URL) -> String? {
        let standardized = candidate.standardizedFileURL
        let resolvedRoot = root.resolvingSymlinksInPath().standardizedFileURL
        let resolved = standardized.resolvingSymlinksInPath().standardizedFileURL
        guard resolved.path.hasPrefix(resolvedRoot.path + "/"),
              let values = try? resolved.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
              values.isRegularFile == true,
              let size = values.fileSize,
              size <= maxBytes,
              isDecodableImage(resolved)
        else { return nil }
        return standardized.path
    }

    private static func isDecodableImage(_ url: URL) -> Bool {
        switch url.pathExtension.lowercased() {
        case "svg":
            guard let data = try? Data(contentsOf: url),
                  let text = String(data: data, encoding: .utf8)?.lowercased()
            else { return false }
            return text.contains("<svg") && text.contains("</svg>")
        case "icns", "ico":
            return NSImage(contentsOf: url) != nil
        default:
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return false }
            return CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
        }
    }

    private static func nativeIcon(in root: URL) -> String? {
        for relative in ["macos/Resources", "Resources"] {
            let directory = root.appendingPathComponent(relative)
            guard let entries = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            else { continue }
            let candidates = entries.filter {
                ["png", "icns"].contains($0.pathExtension.lowercased())
                    && $0.lastPathComponent.localizedCaseInsensitiveContains("icon")
            }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            for candidate in candidates {
                if let path = validated(candidate, root: root) { return path }
            }
        }

        for relative in appIconSets {
            guard let best = largestSquarePNG(in: root.appendingPathComponent(relative)) else { continue }
            if let path = validated(best, root: root) { return path }
        }
        return nil
    }

    private static func largestSquarePNG(in directory: URL) -> URL? {
        guard let entries = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        else { return nil }
        var best: (url: URL, pixels: Int)?
        for entry in entries where entry.pathExtension.lowercased() == "png" {
            guard let pixels = squarePixelSize(entry), pixels > (best?.pixels ?? 0) else { continue }
            best = (entry, pixels)
        }
        return best?.url
    }

    private static func squarePixelSize(_ url: URL) -> Int? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width == height,
              width > 0
        else { return nil }
        return width
    }
}

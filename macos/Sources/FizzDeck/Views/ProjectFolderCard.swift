import ImageIO
import SwiftUI

enum ProjectFolderCardMetrics {
    static func minHeight(showsCoverPreview: Bool) -> CGFloat {
        148
    }
}

struct ProjectFolderCard: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.projectNavigationFlight) private var navigationFlight
    @Environment(\.handoffPeekMorph) private var handoffMorph
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let project: RepoProject
    var selecting = false
    var selected = false
    var focused = false
    var showsCoverPreview = true
    var reportsLibraryFrame = false
    var toggleSelection: () -> Void = {}

    @State private var hovering = false

    var body: some View {
        let showsKeyboardFocus = focused && FizzFocusVisibility.shared.showsKeyboardRing
        return Button(action: activate) {
            FizzGlassFolderCard(
                isHovered: hovering,
                isSelected: selected,
                showsFocus: showsKeyboardFocus,
                pages: showsCoverPreview ? .cover(project) : .ruled
            ) {
                pocket
            }
            .frame(
                maxWidth: .infinity,
                minHeight: ProjectFolderCardMetrics.minHeight(showsCoverPreview: showsCoverPreview),
                maxHeight: .infinity,
                alignment: .topLeading
            )
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: hovering && !showsKeyboardFocus)
            .animation(FizzMotion.fade(reduceMotion, FizzMotion.spring), value: showsCoverPreview)
            .contentShape(GlassFolderBackShape())
            .background {
                if reportsLibraryFrame {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: LibraryCardFrameKey.self,
                            value: [project.path: proxy.frame(in: .named(LibraryBrowserSpace.name))]
                        )
                    }
                }
            }
        }
        .buttonStyle(ProjectFolderPressStyle())
        .background {
            ProjectNavigationAnchorProbe(kind: .libraryCard, projectPath: project.path)
        }
        .focusEffectDisabled()
        .onHover { value in
            withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) {
                hovering = value
            }
        }
        .help(selecting
            ? (selected ? FizzL10n.text("取消选择 \(project.displayName)", "Deselect \(project.displayName)") : FizzL10n.text("选择 \(project.displayName)", "Select \(project.displayName)"))
            : FizzL10n.text("打开 \(project.displayName)", "Open \(project.displayName)"))
        .accessibilityLabel(selecting
            ? (selected ? FizzL10n.text("取消选择 \(project.displayName)", "Deselect \(project.displayName)") : FizzL10n.text("选择 \(project.displayName)", "Select \(project.displayName)"))
            : FizzL10n.text("打开 \(project.displayName)", "Open \(project.displayName)"))
        .accessibilityHint(selecting ? FizzL10n.text("点击或按空格切换选择", "Click or press Space to toggle selection") : FizzL10n.text("点击或按回车打开项目详情，Command 加回车继续最近 AI 会话", "Press Return to open project details, or Command-Return to resume the latest AI session"))
        .fizzPeekAnchor(for: .project(project.path))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .contextMenu {
            Button(project.starred ? FizzL10n.text("取消星标", "Unstar") : FizzL10n.text("设为星标", "Star")) {
                store.toggleStar(project)
            }
            Menu(FizzL10n.text("标签颜色", "Tag color")) {
                Button(FizzL10n.text("无标签", "No tag")) { store.setColor(nil, for: project) }
                ForEach(TagColor.allCases) { color in
                    Button(color.label) { store.setColor(color, for: project) }
                }
            }
            ProjectGroupingMenu(project: project)
            Divider()
            ProjectQuickActions(project: project)
        }
    }

    private func activate() {
        if selecting {
            toggleSelection()
        } else {
            if handoffMorph?.isFlying == true { handoffMorph?.cancel() }
            navigationFlight?.beginEnter(
                projectPath: project.path,
                title: project.displayName,
                kind: .libraryCard,
                origin: .library,
                reduceMotion: reduceMotion,
                handoffMorphActive: false
            )
            store.selectedPath = project.path
        }
    }

    private var pocket: some View {
        HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    ProjectAccentDot(path: project.path)
                    Text(project.displayName)
                        .font(FizzTypography.cardTitle)
                        .foregroundStyle(FizzTheme.controlInk)
                        .lineLimit(1)
                    if project.starred {
                        FizzIcon(.xs, symbol: "star.fill", ink: FizzTheme.amberInk)
                    }
                }
                Text(projectSubtitle)
                    .font(FizzTypography.caption)
                    .foregroundStyle(FizzTheme.secondaryInk)
                    .lineLimit(1)
                Text(Format.relative(project.recent))
                    .font(FizzTypography.micro)
                    .foregroundStyle(FizzTheme.tertiaryInk)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            statusMark
        }
    }

    @ViewBuilder
    private var statusMark: some View {
        if selecting {
            FizzIcon(.md, symbol: selected ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selected ? Color.primary : Color.secondary.opacity(0.55))
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
        } else if project.port == .running {
            PortStatusBadge(state: project.port, port: store.developmentPort(for: project))
        }
    }

    private var projectSubtitle: String {
        var parts = [project.groupTitle]
        if let branch = project.branch, !branch.isEmpty {
            parts.append(branch)
        }
        if project.dirtyCount > 0 {
            parts.append(FizzL10n.text("\(project.dirtyCount) 个改动", SessionSummaryText.englishCount(project.dirtyCount, "change")))
        }
        return parts.joined(separator: " · ")
    }

}

struct ProjectRasterPattern {
    let dailyActivity: [Double]

    init(weekly: [String: Int], sessions: [SessionRecord], now: Date, calendar: Calendar) {
        let start = DashboardMetrics.sevenDayWindowStart(now: now, calendar: calendar)
        let window = calendar.startOfDay(for: start)...now
        var conversations: [String: Int] = [:]
        for session in sessions where session.kind == .conversation && window.contains(session.modified) {
            let key = WorkbenchMetrics.dayKey(session.modified, calendar: calendar)
            conversations[key, default: 0] += 1
        }
        dailyActivity = WorkbenchMetrics.lastSevenDays(counts: weekly, now: now, calendar: calendar).map { day in
            Double(day.count) + Double(conversations[day.key, default: 0])
        }
    }

    func bars(in size: CGSize, ticks: Int = 42) -> [CGRect] {
        guard size.width.isFinite, size.width > 0, size.height.isFinite, size.height > 0, ticks > 0 else { return [] }
        let count = min(ticks, dailyActivity.count * 6)
        let pitch = size.width / CGFloat(count)
        let width = min(3, pitch / 2)
        let heights = dailyActivity.map { min(size.height, 2 + 8 * CGFloat(log2(1 + $0))) }
        return (0..<count).map { index in
            // The five-tick header keeps the peak of each group of days, including the last day.
            let start = index * heights.count / count
            let end = max(start + 1, (index + 1) * heights.count / count)
            let height = heights[start..<end].max() ?? 0
            let center = (CGFloat(index) + 0.5) * pitch
            return CGRect(x: center - width / 2, y: (size.height - height) / 2, width: width, height: height)
        }
    }
}

enum LibraryCoverThumbnail {
    static let maxPixelSize = 480
    static let cache = NSCache<NSString, NSImage>()

    static func cacheKey(path: String, modified: Date?, bytes: Int?) -> NSString {
        let stamp = modified.map { String($0.timeIntervalSince1970) } ?? "-"
        let size = bytes.map(String.init) ?? "-"
        return "\(path)|\(stamp)|\(size)" as NSString
    }

    static func cachedImage(at path: String) -> NSImage? {
        cache.object(forKey: currentKey(for: path))
    }

    static func load(at path: String) async -> NSImage? {
        let key = currentKey(for: path)
        if let cached = cache.object(forKey: key) { return cached }
        let cgImage = await Task.detached(priority: .utility) {
            downsampledImage(at: path)
        }.value
        guard let cgImage else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        return await MainActor.run {
            let image = NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
            cache.setObject(image, forKey: currentKey(for: path))
            return image
        }
    }

    private static func currentKey(for path: String) -> NSString {
        let values = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        return cacheKey(path: path, modified: values?.contentModificationDate, bytes: values?.fileSize)
    }

    private nonisolated static func downsampledImage(at path: String) -> CGImage? {
        let url = URL(fileURLWithPath: path) as CFURL
        guard let source = CGImageSourceCreateWithURL(url, nil) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as [CFString: Any]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

struct LibraryCoverImage<Placeholder: View>: View {
    let path: String
    private let placeholder: () -> Placeholder
    @State private var image: NSImage?

    init(path: String, @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.path = path
        self.placeholder = placeholder
        _image = State(initialValue: LibraryCoverThumbnail.cachedImage(at: path))
    }

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.medium)
                    .scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: path) {
            if let cached = LibraryCoverThumbnail.cachedImage(at: path) {
                image = cached
                return
            }
            image = nil
            let loaded = await LibraryCoverThumbnail.load(at: path)
            guard !Task.isCancelled else { return }
            image = loaded
        }
    }
}

private struct ProjectFolderPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(FizzMotion.resolved(reduceMotion, FizzMotion.spring), value: configuration.isPressed)
    }
}

struct HomeToolBadge: View {
    let tool: String
    var compact = false

    var body: some View {
        HStack(spacing: 3) {
            FizzIcon(.xs, symbol: symbol)
            if !compact {
                Text(title)
            }
        }
        .font(FizzTypography.micro)
        .foregroundStyle(.secondary)
        .padding(.horizontal, compact ? 4 : 5)
        .padding(.vertical, 2)
        .background(FizzTheme.mutedFill, in: Capsule())
        .lineLimit(1)
        .help(title)
    }

    private var title: String {
        HomeDashboardModel.toolTitle(tool)
    }

    private var symbol: String {
        HomeDashboardModel.toolSymbol(tool)
    }

}

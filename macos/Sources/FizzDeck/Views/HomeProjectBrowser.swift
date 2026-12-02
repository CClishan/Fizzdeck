import SwiftUI

enum LibraryFolderGrid {
    static let minimumWidth: CGFloat = 164
    static let maximumWidth: CGFloat = 196
    static let spacing: CGFloat = 16

    static var columns: [GridItem] {
        [GridItem(.adaptive(minimum: minimumWidth, maximum: maximumWidth), spacing: spacing)]
    }

    static func estimatedColumnCount(for width: CGFloat) -> Int {
        let pitch = minimumWidth + spacing
        guard pitch > 0 else { return 1 }
        return max(1, Int((width + spacing) / pitch))
    }
}

struct HomeProjectBrowser: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let projects: [RepoProject]
    let mode: HomeViewMode
    let selectionMode: Bool
    @Binding var selectedPaths: Set<String>
    let showsCoverPreview: Bool
    let focusedProjectPath: String?
    let onToggleSelection: (RepoProject) -> Void
    var viewport: CGRect = .null

    @State private var visualMode: HomeViewMode?
    @State private var cardFrames: [String: CGRect] = [:]
    @State private var listOrder: [String] = []
    @State private var browserFrame: CGRect = .zero
    @State private var contentOpacity: Double = 1
    @State private var morphTokens: [LibraryViewModeTransition.Token] = []
    @State private var morphProgress: CGFloat = 0
    @State private var morphing = false
    @State private var morphArmed = false
    @State private var morphGeneration = 0
    @State private var pendingSource: [LibraryViewModeTransition.Item] = []

    private var shownMode: HomeViewMode { visualMode ?? mode }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(FizzL10n.text("项目", "Projects"))
                    .font(FizzTypography.font(15, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("\(projects.count)")
                    .font(FizzTypography.micro(.regular))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
            }

            ZStack(alignment: .topLeading) {
                Group {
                    switch shownMode {
                    case .cards:
                        cards
                    case .list:
                        LibraryTableView(projects: projects, selectedPaths: $selectedPaths)
                    }
                }
                .opacity(contentOpacity)
                .background {
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { browserFrame = proxy.frame(in: .named(LibraryScrollSpace.name)) }
                            .onChange(of: proxy.size) { _, _ in
                                browserFrame = proxy.frame(in: .named(LibraryScrollSpace.name))
                            }
                    }
                }

                if morphing, !morphTokens.isEmpty {
                    LibraryModeMorphOverlay(tokens: morphTokens, progress: morphProgress)
                }
            }
            .coordinateSpace(name: LibraryBrowserSpace.name)
        }
        .onPreferenceChange(LibraryCardFrameKey.self) { frames in
            guard shownMode == .cards, !frames.isEmpty else { return }
            cardFrames = frames
            resolveMorph()
        }
        .onPreferenceChange(LibraryTableOrderKey.self) { ids in
            guard shownMode == .list, !ids.isEmpty else { return }
            listOrder = ids
        }
        .onChange(of: mode) { _, newMode in
            transition(to: newMode)
        }
        .onAppear {
            if visualMode == nil { visualMode = mode }
        }
    }

    private var cards: some View {
        LazyVGrid(
            columns: LibraryFolderGrid.columns,
            spacing: LibraryFolderGrid.spacing
        ) {
            ForEach(projects) { project in
                ProjectFolderCard(
                    project: project,
                    selecting: selectionMode,
                    selected: selectedPaths.contains(project.path),
                    focused: focusedProjectPath == project.path,
                    showsCoverPreview: showsCoverPreview,
                    reportsLibraryFrame: true,
                    toggleSelection: { onToggleSelection(project) }
                )
                .transition(.opacity)
            }
        }
    }

    private var titles: [String: String] {
        Dictionary(uniqueKeysWithValues: projects.map { ($0.path, $0.displayName) })
    }

    private var localViewport: CGRect {
        guard viewport.width > 1, viewport.height > 1, browserFrame.width > 1 else {
            let height = browserFrame.height > 1 ? browserFrame.height : 10_000
            let width = browserFrame.width > 1 ? browserFrame.width : 10_000
            return CGRect(x: 0, y: 0, width: width, height: height)
        }
        return viewport.offsetBy(dx: -browserFrame.minX, dy: -browserFrame.minY)
    }

    private var tableBounds: CGRect {
        CGRect(
            x: 0,
            y: 0,
            width: max(browserFrame.width, 1),
            height: CGFloat(projects.count) * LibraryViewModeTransition.rowPitch + LibraryViewModeTransition.headerInset
        )
    }

    private var orderedIDs: [String] {
        if !listOrder.isEmpty { return listOrder }
        return LibraryTableRow.makeRows(from: projects)
            .sorted(using: [LibraryRowComparator(column: .recentTimestamp, order: .reverse)])
            .map(\.id)
    }

    private func items(for mode: HomeViewMode) -> [LibraryViewModeTransition.Item] {
        switch mode {
        case .cards:
            let frames = cardFrames.map { LibraryViewModeTransition.Item(id: $0.key, frame: $0.value) }
            return LibraryViewModeTransition.visible(frames, in: localViewport)
        case .list:
            return LibraryViewModeTransition.listFrames(
                orderedIDs: orderedIDs,
                tableBounds: tableBounds,
                viewport: localViewport
            )
        }
    }

    private func transition(to newMode: HomeViewMode) {
        let previous = visualMode ?? mode
        guard previous != newMode else { return }
        morphGeneration += 1
        let generation = morphGeneration
        morphArmed = false
        morphTokens = []
        morphProgress = 0
        if reduceMotion {
            visualMode = newMode
            morphing = false
            pendingSource = []
            contentOpacity = 0
            withAnimation(FizzMotion.reducedFade) { contentOpacity = 1 }
            return
        }
        pendingSource = items(for: previous)
        visualMode = newMode
        morphing = true
        contentOpacity = 0
        resolveMorph(generation: generation)
    }

    private func resolveMorph(generation: Int? = nil) {
        let generation = generation ?? morphGeneration
        guard morphing, generation == morphGeneration, !morphArmed else { return }
        let destination = items(for: shownMode)
        guard !destination.isEmpty || shownMode == .list else { return }
        let paired = LibraryViewModeTransition.tokens(
            from: pendingSource,
            to: destination,
            titles: titles,
            reduceMotion: reduceMotion
        )
        morphArmed = true
        if paired.isEmpty {
            morphing = false
            morphTokens = []
            withAnimation(FizzMotion.fade(reduceMotion, FizzMotion.spring)) { contentOpacity = 1 }
            return
        }
        morphTokens = paired
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard generation == morphGeneration else { return }
                withAnimation(FizzMotion.spring) {
                    morphProgress = 1
                    contentOpacity = 1
                } completion: {
                    guard generation == morphGeneration else { return }
                    morphing = false
                    morphTokens = []
                    morphProgress = 0
                    pendingSource = []
                }
            }
        }
    }
}

private struct LibraryModeMorphOverlay: View {
    let tokens: [LibraryViewModeTransition.Token]
    var progress: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(tokens) { token in
                LibraryMorphToken(token: token, progress: progress)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct LibraryMorphToken: View, Animatable {
    let token: LibraryViewModeTransition.Token
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let frame = LibraryViewModeTransition.interpolate(token.from, token.to, progress, reduceMotion: false)
        RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous)
            .fill(FizzTheme.cardFill)
            .overlay {
                RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous)
                    .strokeBorder(FizzTheme.stroke, lineWidth: FizzTheme.hairlineWidth)
            }
            .overlay(alignment: .leading) {
                HStack(spacing: 6) {
                    ProjectAccentDot(path: token.id)
                    Text(token.title)
                        .font(FizzTypography.cardTitle)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
            }
            .frame(width: max(frame.width, 1), height: max(frame.height, 1))
            .position(x: frame.midX, y: frame.midY)
    }
}

/// Secondary labels inside the selection island fade; the accessibility tree follows `selecting` immediately.
enum LibrarySelectionIslandMotion {
    static let secondaryEnterDelay: TimeInterval = 0.18
    static let secondaryEnterDuration: TimeInterval = 0.16
    static let secondaryExitDuration: TimeInterval = 0.08

    static var secondaryEnterAnimation: Animation {
        .easeOut(duration: secondaryEnterDuration).delay(secondaryEnterDelay)
    }

    static var secondaryExitAnimation: Animation {
        .easeOut(duration: secondaryExitDuration)
    }

    /// Fade mode lets the outer bar own opacity. Morph mode reveals labels only after the capsule is halfway open.
    static func secondaryOpacity(motion: FizzSelectionMotion, selecting: Bool, revealed: Bool) -> Double {
        switch motion {
        case .fade:
            return 1
        case .morph:
            return selecting && revealed ? 1 : 0
        }
    }

    /// Buttons are present exactly when selection mode is on, even while their labels are still transparent.
    static func controlsAccessible(selecting: Bool) -> Bool {
        selecting
    }
}

struct LibrarySelectionIsland: View {
    @Namespace private var namespace
    @State private var secondaryVisible = false

    let selecting: Bool
    let motion: FizzSelectionMotion
    let selectedCount: Int
    let hasVisibleProjects: Bool
    let allVisibleSelected: Bool
    let allSelectedStarred: Bool
    let batchRunning: Bool
    let isScanning: Bool
    let knownGroups: [String]
    let onToggleMode: () -> Void
    let onStar: (Bool) -> Void
    let onGroup: (String?) -> Void
    let onFetch: () -> Void
    let onCopyCleanup: () -> Void
    let onRescan: () -> Void
    let onToggleSelectAll: () -> Void
    let onClear: () -> Void

    private let glassID = "library-selection"
    private var canRunBatch: Bool { selectedCount > 0 && !batchRunning && !isScanning }

    var body: some View {
        GlassEffectContainer(spacing: 0) {
            ZStack(alignment: .trailing) {
                if motion == .fade {
                    batchBar
                        .opacity(selecting ? 1 : 0)
                        .frame(width: selecting ? nil : 0, alignment: .trailing)
                        .disabled(!selecting)
                        .allowsHitTesting(selecting)
                        .accessibilityHidden(!selecting)

                    modeButton(done: false)
                        .opacity(selecting ? 0 : 1)
                        .disabled(selecting)
                        .allowsHitTesting(!selecting)
                        .accessibilityHidden(selecting)
                } else if selecting {
                    batchBar.transition(.identity)
                } else {
                    modeButton(done: false).transition(.identity)
                }
            }
        }
        .fixedSize()
        .animation(motion.layoutAnimation, value: selecting)
        .animation(motion.glassAnimation, value: selecting)
        .onAppear { secondaryVisible = selecting }
        .onChange(of: motion) { _, _ in secondaryVisible = selecting }
        .onChange(of: selecting) { _, isSelecting in
            guard motion == .morph else { return }
            if isSelecting {
                withAnimation(LibrarySelectionIslandMotion.secondaryEnterAnimation) {
                    secondaryVisible = true
                }
            } else {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { secondaryVisible = false }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("项目选择", "Project selection"))
    }

    private func modeButton(done: Bool) -> some View {
        Button(action: onToggleMode) { modeLabel(done: done) }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)
            .fizzSelectionGlass(visible: motion == .morph || selecting == done, id: glassID, namespace: namespace, motion: motion)
            .fizzKeyboardAction(action: onToggleMode)
            .accessibilityLabel(done ? FizzL10n.text("完成选择", "Finish selecting projects") : FizzL10n.text("批量选择项目", "Select projects"))
            .accessibilityAddTraits(done ? .isSelected : [])
    }

    private var secondaryOpacity: Double {
        LibrarySelectionIslandMotion.secondaryOpacity(
            motion: motion, selecting: selecting, revealed: secondaryVisible
        )
    }

    private var batchBar: some View {
        HStack(spacing: FizzSpacing.row) {
            HStack(spacing: FizzSpacing.row) {
                Text(FizzL10n.text("已选 \(selectedCount) 个", "\(selectedCount) selected"))
                    .font(FizzTypography.caption(.medium))
                    .foregroundStyle(.primary)
                actionsMenu
                    .foregroundStyle(.primary)
                Button(action: onRescan) {
                    Text(batchRunning ? FizzL10n.text("扫描中…", "Scanning…") : FizzL10n.text("重新扫描", "Rescan"))
                        .font(FizzTypography.caption)
                        .frame(height: FizzControlHeight.compact.rawValue)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fizzKeyboardAction(action: onRescan)
                .disabled(!canRunBatch)
            }
            .opacity(secondaryOpacity)
            Button(action: onToggleMode) { modeLabel(done: true) }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
                .fizzKeyboardAction(action: onToggleMode)
                .accessibilityLabel(FizzL10n.text("完成选择", "Finish selecting projects"))
                .accessibilityAddTraits(.isSelected)
        }
        .padding(.leading, FizzSpacing.card)
        .fixedSize()
        .fizzSelectionGlass(visible: motion == .morph || selecting, id: glassID, namespace: namespace, motion: motion)
    }

    private func modeLabel(done: Bool) -> some View {
        Text(done ? FizzL10n.text("完成", "Done") : FizzL10n.text("多选", "Select"))
            .font(FizzTypography.body(.medium))
            .padding(.horizontal, FizzSpacing.card)
            .frame(height: FizzControlHeight.standard.rawValue)
            .contentShape(Capsule())
    }

    private var actionsMenu: some View {
        let title = FizzL10n.text("更多批量操作", "More actions for selected projects")
        return Menu {
            Button(allSelectedStarred ? FizzL10n.text("取消星标", "Unstar") : FizzL10n.text("设星标", "Star")) {
                onStar(!allSelectedStarred)
            }
            .disabled(selectedCount == 0)

            Menu(FizzL10n.text("改分组", "Change group")) {
                ForEach(knownGroups, id: \.self) { group in
                    Button(ProjectGrouping.title(for: group)) { onGroup(group) }
                }
                if !knownGroups.isEmpty { Divider() }
                Button(FizzL10n.text("自动分组", "Automatic group")) { onGroup(nil) }
                Button(FizzL10n.text("自定义…", "Custom…")) {
                    if let group = SystemActions.promptForGroupName() { onGroup(group) }
                }
            }
            .disabled(selectedCount == 0)

            Button(GitSyncAction.fetch.title, action: onFetch).disabled(!canRunBatch)
            Button(FizzL10n.text("复制清理命令", "Copy cleanup commands"), action: onCopyCleanup)
                .disabled(selectedCount == 0)
            Divider()
            Button(allVisibleSelected ? FizzL10n.text("取消全选", "Deselect all") : FizzL10n.text("全选", "Select all"), action: onToggleSelectAll)
                .disabled(!hasVisibleProjects)
            Button(FizzL10n.text("清除", "Clear"), action: onClear).disabled(selectedCount == 0)
        } label: {
            FizzIcon(.sm, symbol: "ellipsis")
                .frame(width: FizzControlHeight.compact.rawValue, height: FizzControlHeight.compact.rawValue)
                .contentShape(Circle())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
    }
}

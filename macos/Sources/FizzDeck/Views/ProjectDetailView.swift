import SwiftUI

/// Direction of a project-tab change, and the opacity/offset curves for that move.
enum ProjectTabTransitionPolicy {
    /// Incoming pages travel just far enough to read as a direction, not a slide.
    static let travel: CGFloat = 15
    /// Outgoing pages finish fading inside the first 30% of the 160ms move.
    static let outgoingPortion: CGFloat = 0.3

    struct Motion: Equatable {
        var direction: Int
        var changeID: Int

        static let identity = Motion(direction: 0, changeID: 0)
    }

    static func direction(from previous: ProjectTab, to next: ProjectTab) -> Int {
        let tabs = ProjectTab.allCases
        guard let start = tabs.firstIndex(of: previous), let end = tabs.firstIndex(of: next) else { return 0 }
        if end > start { return 1 }
        if end < start { return -1 }
        return 0
    }

    static func animation(reduceMotion: Bool) -> Animation {
        FizzMotion.fade(reduceMotion, FizzMotion.quick)
    }

    /// `progress` is 0 offstage and 1 settled. Reduce Motion keeps the offset at zero.
    static func incomingOffset(progress: CGFloat, direction: Int, reduceMotion: Bool) -> CGFloat {
        let distance = reduceMotion ? 0 : CGFloat(direction) * travel
        let settled = min(1, max(0, progress))
        return distance * (1 - settled)
    }

    static func incomingOpacity(progress: CGFloat) -> CGFloat {
        min(1, max(0, progress))
    }

    /// `progress` is 0 still visible and 1 gone. Reduce Motion fades across the whole interval.
    static func outgoingOpacity(progress: CGFloat, reduceMotion: Bool) -> CGFloat {
        let gone = min(1, max(0, progress))
        if reduceMotion { return 1 - gone }
        if gone >= outgoingPortion { return 0 }
        return 1 - gone / outgoingPortion
    }

    static func transition(direction: Int, reduceMotion: Bool) -> AnyTransition {
        let insertion = AnyTransition.modifier(
            active: ProjectTabIncomingStyle(progress: 0, direction: direction, reduceMotion: reduceMotion),
            identity: ProjectTabIncomingStyle(progress: 1, direction: direction, reduceMotion: reduceMotion)
        )
        let removal = AnyTransition.modifier(
            active: ProjectTabOutgoingStyle(progress: 1, reduceMotion: reduceMotion),
            identity: ProjectTabOutgoingStyle(progress: 0, reduceMotion: reduceMotion)
        )
        return .asymmetric(insertion: insertion, removal: removal)
    }
}

struct ProjectDetailView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.handoffPeekMorph) private var handoffMorph
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    let project: RepoProject

    @State private var tab: ProjectTab = .progress
    @State private var tabMotion = ProjectTabTransitionPolicy.Motion.identity
    @State private var versionEntranceProject = ""
    @State private var tabsReady = false
    @State private var detail: ProjectDetail = .empty
    @State private var loadingDetail = false
    @State private var scrolledPastTop = false
    @State private var showingCleanupSheet = false
    @State private var inspector: ProjectInspectorSelection?
    @State private var displayedInspector: ProjectInspectorSelection?
    @State private var gitRefreshToken = 0

    var body: some View {
        workspace
        .task(id: project.path) {
            if store.requestedHandoffPath == project.path {
                scheduleHandoff()
            } else {
                inspector = nil
                displayedInspector = nil
            }
            store.startWatchingGit(for: project.path)
            let target = project.path
            loadingDetail = true
            detail = .empty
            let value = await store.detail(for: project)
            guard !Task.isCancelled, target == project.path else { return }
            detail = value
            loadingDetail = false
        }
        .onDisappear {
            store.stopWatchingGit()
            if handoffMorph?.suppressesOriginFlight(for: project.path) == true {
                handoffMorph?.cancel()
            }
        }
        .onAppear {
            applyRequestedTab()
            applyRequestedCleanupSheet()
        }
        .onChange(of: store.requestedTab) {
            applyRequestedTab()
        }
        .onChange(of: store.requestedCleanupSheet) {
            applyRequestedCleanupSheet()
        }
        .onChange(of: tab) {
            if store.requestedHandoffPath == project.path {
                scheduleHandoff()
            } else {
                if handoffMorph?.suppressesOriginFlight(for: project.path) == true {
                    handoffMorph?.cancel()
                }
                inspector = nil
                displayedInspector = nil
            }
        }
        .onChange(of: inspector?.id) { _, _ in
            if let inspector { displayedInspector = inspector }
        }
        .onChange(of: store.requestedHandoffPath) { scheduleHandoff() }
        .onAppear { scheduleHandoff() }
        .onPreferenceChange(FizzScrollPastTopKey.self) { value in
            scrolledPastTop = value
        }
        .sheet(isPresented: $showingCleanupSheet) {
            VStack(spacing: 0) {
                FizzSheetHeader(title: FizzL10n.text("清理空间 · \(project.displayName)", "Free up space · \(project.displayName)")) {
                    showingCleanupSheet = false
                }
                .padding(FizzSpacing.panel)
                FizzSectionDivider()
                CleanupTabView(project: project)
            }
            .frame(minWidth: 680, minHeight: 460)
        }
        .focusedSceneValue(\.fizzProjectTab, tabBinding)
        .toolbar {
            ToolbarItem(placement: .principal) {
                FizzSegmentedCapsule(items: ProjectTab.allCases, selection: tabBinding, height: .compact, keyboardNavigation: true) { item, _ in
                    Text(item.title(for: copyMode)).font(FizzTypography.caption)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(FizzL10n.text("项目页签", "Project tabs"))
                .accessibilityValue(tab.title(for: copyMode))
            }
            .sharedBackgroundVisibility(.hidden)
        }
    }

    @ViewBuilder private var workspace: some View {
        if tab == .version {
            GitTabView(project: project, detail: detail, loading: loadingDetail, inspector: $inspector,
                       displayedInspector: $displayedInspector,
                       refreshToken: gitRefreshToken, scrolledPastTop: scrolledPastTop,
                       onInspectorGitChanged: refreshAfterInspectorGitChange, onSyncCompleted: {
                await store.refreshGit(for: project.path)
                await reloadDetail()
            }, tabDirection: tabMotion.direction,
               animatesTabEntrance: animatesVersionEntrance,
               header: { hero })
            .id(project.path)
        } else {
            let shown = inspector ?? displayedInspector
            let panel = shown.map { selection in
                ProjectInspectorPanel(project: project, detail: detail, selection: selection,
                                      onClose: { closeInspector() }, onGitChanged: refreshAfterInspectorGitChange,
                                      onSelect: { inspector = $0 })
            }
            ProjectDetailColumns(
                scrolledPastTop: scrolledPastTop,
                inspector: panel,
                inspectorID: inspector?.id,
                inspectorOriginID: shown.map(ProjectInspectorOrigin.id(for:)),
                inspectorWidth: shown.map(ProjectInspectorLayoutPolicy.columnWidth(for:)) ?? ProjectInspectorLayoutPolicy.idealColumnWidth,
                onInspectorDismissed: {
                    if inspector == nil { displayedInspector = nil }
                },
                originFlightSuppressed: handoffMorphOwnsFlight,
                header: { hero },
                main: { tabContent }
            )
        }
    }

    private var hero: some View {
        ProjectHero(
            project: project,
            handoffOpen: isHandoffOpen,
            onToggleHandoff: toggleHandoff,
            onShowHandoff: { inspector = .handoff(.resume) }
        )
    }

    private var isHandoffOpen: Bool {
        if case .handoff = inspector { true } else { false }
    }

    /// The peek morph owns this open, so the row-origin flight stays on the ground.
    private var handoffMorphOwnsFlight: Bool {
        guard handoffMorph?.suppressesOriginFlight(for: project.path) == true else { return false }
        if case .handoff = inspector ?? displayedInspector { return true }
        return false
    }

    private func closeInspector() {
        if handoffMorphOwnsFlight { handoffMorph?.cancel() }
        inspector = nil
    }

    private func toggleHandoff() {
        if isHandoffOpen {
            inspector = nil
        } else {
            inspector = .handoff(.resume)
        }
    }

    private func scheduleHandoff() {
        guard store.requestedHandoffPath == project.path else { return }
        Task { @MainActor in
            await Task.yield()
            guard store.requestedHandoffPath == project.path, let scenario = store.requestedHandoffScenario else { return }
            inspector = .handoff(scenario)
            store.requestedHandoffPath = nil
            store.requestedHandoffScenario = nil
        }
    }

    private var tabBinding: Binding<ProjectTab> {
        Binding(get: { tab }, set: { updateTab($0) })
    }

    private var animatesVersionEntrance: Bool {
        tabMotion.changeID != 0 && tabMotion.direction != 0 && versionEntranceProject == project.path
    }

    private func updateTab(_ newTab: ProjectTab) {
        guard newTab != tab else { return }
        tabMotion = ProjectTabTransitionPolicy.Motion(
            direction: ProjectTabTransitionPolicy.direction(from: tab, to: newTab),
            changeID: tabMotion.changeID &+ 1
        )
        if newTab == .version {
            versionEntranceProject = project.path
        }
        tab = newTab
    }

    @ViewBuilder private var tabContent: some View {
        let page = ProjectTabTransitionPolicy.transition(direction: tabMotion.direction, reduceMotion: reduceMotion)
        ZStack {
            switch tab {
            case .progress:
                ProgressTabView(project: project, inspector: $inspector)
                    .transition(page)
            case .run:
                RunTabView(project: project, inspector: $inspector)
                    .transition(page)
            case .version:
                EmptyView()
            case .info:
                ProjectInfoTabView(project: project, docs: detail.docs, saveNote: { note in
                    try store.setNote(note, for: project)
                }, onShowCleanup: { showingCleanupSheet = true }, inspector: $inspector)
                    .transition(page)
            }
        }
        .animation(tabsReady ? ProjectTabTransitionPolicy.animation(reduceMotion: reduceMotion) : nil, value: tab)
        .modifier(ProjectTabPageEntrance(direction: tabMotion.direction, animatesOnAppear: tabMotion.changeID != 0))
        .onAppear { tabsReady = true }
    }

    private func applyRequestedCleanupSheet() {
        guard store.requestedCleanupSheet else { return }
        showingCleanupSheet = true
        store.requestedCleanupSheet = false
    }

    private func applyRequestedTab() {
        guard let requested = store.requestedTab else { return }
        updateTab(requested)
        Task { @MainActor in
            await Task.yield()
            if store.requestedTab == requested {
                store.requestedTab = nil
            }
        }
    }

    private func reloadDetail() async {
        let target = project.path
        let value = await store.detail(for: project)
        guard !Task.isCancelled, target == project.path else { return }
        detail = value
    }

    private func refreshAfterInspectorGitChange() async {
        await store.refreshGit(for: project.path)
        await reloadDetail()
        gitRefreshToken &+= 1
    }
}

struct ProjectTabPageEntrance: ViewModifier {
    let direction: Int
    let animatesOnAppear: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat

    init(direction: Int, animatesOnAppear: Bool) {
        self.direction = direction
        self.animatesOnAppear = animatesOnAppear
        _progress = State(initialValue: animatesOnAppear && direction != 0 ? 0 : 1)
    }

    func body(content: Content) -> some View {
        content
            .offset(x: ProjectTabTransitionPolicy.incomingOffset(progress: progress, direction: direction, reduceMotion: reduceMotion))
            .opacity(ProjectTabTransitionPolicy.incomingOpacity(progress: progress))
            .onAppear {
                guard progress < 1 else { return }
                withAnimation(ProjectTabTransitionPolicy.animation(reduceMotion: reduceMotion)) {
                    progress = 1
                }
            }
    }
}

private struct ProjectTabIncomingStyle: ViewModifier, Animatable {
    var progress: CGFloat
    var direction: Int
    var reduceMotion: Bool

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content
            .offset(x: ProjectTabTransitionPolicy.incomingOffset(progress: progress, direction: direction, reduceMotion: reduceMotion))
            .opacity(ProjectTabTransitionPolicy.incomingOpacity(progress: progress))
    }
}

private struct ProjectTabOutgoingStyle: ViewModifier, Animatable {
    var progress: CGFloat
    var reduceMotion: Bool

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(ProjectTabTransitionPolicy.outgoingOpacity(progress: progress, reduceMotion: reduceMotion))
    }
}

struct ProjectDetailColumns<Header: View, Main: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let scrolledPastTop: Bool
    let inspector: ProjectInspectorPanel?
    /// Requested selection. `nil` asks the mounted card to fly home before unmounting.
    var inspectorID: String? = nil
    var inspectorOriginID: String? = nil
    var inspectorWidth: CGFloat = ProjectInspectorLayoutPolicy.idealColumnWidth
    var onInspectorDismissed: () -> Void = {}
    /// Peek-to-handoff morph is already flying, so this column must not launch a second one.
    var originFlightSuppressed = false
    @ViewBuilder var header: Header
    @ViewBuilder var main: Main

    @State private var flight = ProjectInspectorFlight.closed
    @State private var progress: CGFloat = 0
    @State private var placement = ProjectInspectorOriginMotion.Placement.identity
    @State private var presentedWidth = ProjectInspectorLayoutPolicy.idealColumnWidth
    @State private var flightToken = 0
    @State private var origins: [String: CGRect] = [:]

    var body: some View {
        GeometryReader { proxy in
            let container = CGRect(origin: .zero, size: proxy.size)
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    header
                    main
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(alignment: .top) { FizzScrollTopHairline(visible: scrolledPastTop) }
                }
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .transaction { transaction in
                    if flight.suppressesMainLayout { transaction.disablesAnimations = true }
                }

                if flight.keepsMounted, let inspector {
                    inspector
                        .environment(\.fizzInspectorEntrance, entrance)
                        .frame(width: max(0, presentedWidth - FizzSpacing.page))
                        .modifier(InspectorCardFlight(
                            progress: progress,
                            dx: placement.dx,
                            dy: placement.dy,
                            scale: placement.scale,
                            reduceMotion: reduceMotion,
                            spatial: flight.spatial
                        ))
                        .padding([.vertical, .trailing], FizzSpacing.page)
                }
            }
            .overlayPreferenceValue(ProjectInspectorOriginKey.self) { anchors in
                GeometryReader { overlay in
                    let frames = Dictionary(uniqueKeysWithValues: anchors.map { key, anchor in
                        (key, overlay[anchor])
                    })
                    Color.clear
                        .allowsHitTesting(false)
                        .onAppear { origins = frames }
                        .onChange(of: originToken(frames)) { _, _ in origins = frames }
                }
            }
            .onAppear { sync(requestedID: inspectorID, container: container) }
            .onChange(of: inspectorID) { _, id in
                sync(requestedID: id, container: container)
            }
        }
    }

    private var entrance: FizzInspectorEntrance {
        switch flight.phase {
        case .opening: .opening
        case .switching: .switching
        case .closing: .closing
        case .open, .closed: .settled
        }
    }

    private func originToken(_ frames: [String: CGRect]) -> Int {
        var hasher = Hasher()
        for key in frames.keys.sorted() {
            guard let rect = frames[key] else { continue }
            hasher.combine(key)
            hasher.combine(Int(rect.minX.rounded()))
            hasher.combine(Int(rect.minY.rounded()))
            hasher.combine(Int(rect.width.rounded()))
            hasher.combine(Int(rect.height.rounded()))
        }
        return hasher.finalize()
    }

    private func sync(requestedID: String?, container: CGRect) {
        let event: ProjectInspectorFlight.Event = if let requestedID {
            .present(id: requestedID, originID: inspectorOriginID)
        } else {
            .dismiss
        }
        let next = ProjectInspectorFlight.reduce(flight, event: event, reduceMotion: reduceMotion)
        if next == flight { return }
        if requestedID == nil, inspector == nil {
            hardDismiss()
            return
        }
        switch next.phase {
        case .opening:
            beginOpen(next, container: container)
        case .switching:
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                flight = next
                progress = 1
                presentedWidth = inspectorWidth
            }
        case .closing:
            beginClose(next, container: container)
        case .closed:
            hardDismiss()
        case .open:
            flight = next
        }
    }

    private func beginOpen(_ next: ProjectInspectorFlight, container: CGRect) {
        if originFlightSuppressed {
            flightToken += 1
            let settled = ProjectInspectorFlight.reduce(next, event: .settleOpen, reduceMotion: reduceMotion)
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                flight = settled
                progress = 1
                placement = .identity
                presentedWidth = inspectorWidth
            }
            return
        }
        flightToken += 1
        let token = flightToken
        placement = makePlacement(container: container, originID: next.originID, width: inspectorWidth)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            flight = next
            progress = 0
            presentedWidth = inspectorWidth
        }
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard token == flightToken else { return }
                withAnimation(ProjectInspectorOriginMotion.flightAnimation(reduceMotion: reduceMotion)) {
                    progress = 1
                } completion: {
                    guard token == flightToken else { return }
                    flight = ProjectInspectorFlight.reduce(flight, event: .settleOpen, reduceMotion: reduceMotion)
                }
            }
        }
    }

    private func beginClose(_ next: ProjectInspectorFlight, container: CGRect) {
        flightToken += 1
        let token = flightToken
        placement = makePlacement(container: container, originID: next.originID, width: presentedWidth)
        flight = next
        withAnimation(ProjectInspectorOriginMotion.flightAnimation(reduceMotion: reduceMotion)) {
            progress = 0
        } completion: {
            guard token == flightToken else { return }
            hardDismiss()
        }
    }

    private func hardDismiss() {
        flightToken += 1
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            flight = .closed
            progress = 0
        }
        onInspectorDismissed()
    }

    private func makePlacement(container: CGRect, originID: String?, width: CGFloat) -> ProjectInspectorOriginMotion.Placement {
        let column = ProjectInspectorOriginMotion.columnRect(
            container: container,
            columnWidth: width,
            pageInset: FizzSpacing.page
        )
        return ProjectInspectorOriginMotion.placement(
            source: originID.flatMap { origins[$0] },
            column: column,
            container: container,
            reduceMotion: reduceMotion
        )
    }
}

struct InspectorCardFlight: ViewModifier, Animatable {
    var progress: CGFloat
    var dx: CGFloat
    var dy: CGFloat
    var scale: CGFloat
    var reduceMotion: Bool
    var spatial: Bool

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let visual = ProjectInspectorOriginMotion.visual(
            placement: ProjectInspectorOriginMotion.Placement(
                dx: dx, dy: dy, scale: scale, fellBackToTrailingEdge: false
            ),
            progress: progress,
            reduceMotion: reduceMotion,
            spatial: spatial
        )
        content
            .scaleEffect(visual.scale, anchor: .topLeading)
            .offset(x: visual.dx, y: visual.dy)
            .opacity(visual.opacity)
    }
}

extension FocusedValues {
    @Entry var fizzProjectTab: Binding<ProjectTab>?
}

private struct ProjectHero: View {
    let project: RepoProject
    let handoffOpen: Bool
    let onToggleHandoff: () -> Void
    let onShowHandoff: () -> Void
    @State private var wide = true

    var body: some View {
        let layout = wide ? AnyLayout(HStackLayout(alignment: .top, spacing: FizzSpacing.grid))
                          : AnyLayout(VStackLayout(alignment: .leading, spacing: FizzSpacing.row))
        layout {
            HStack(alignment: .center, spacing: FizzSpacing.grid) {
                ProjectHeroCover(project: project)
                heroIdentity
            }
            ProjectHeroActions(project: project, handoffOpen: handoffOpen, onToggleHandoff: onToggleHandoff, onShowHandoff: onShowHandoff)
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding([.top, .horizontal], FizzSpacing.page)
        .onGeometryChange(for: Bool.self) { geometry in
            geometry.size.width - 2 * FizzSpacing.page >= ProjectDetailLayoutPolicy.wideHeroMinimumWidth
        } action: { wide = $0 }
    }

    private var heroIdentity: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 7) {
                Text(project.displayName)
                    .font(FizzTypography.pageTitle)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help(project.displayName)
                    .accessibilityAddTraits(.isHeader)

                if project.port == .running {
                    RunningPulseDot()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            heroMeta
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroMeta: some View {
        HStack(spacing: 4) {
            Text(project.groupTitle)
                .fixedSize(horizontal: true, vertical: false)
            if let branch = project.branch, !branch.isEmpty {
                metaDot
                FizzIcon(.xs, symbol: "arrow.triangle.branch")
                    .accessibilityHidden(true)
                Text(verbatim: branch)
                    .font(FizzTypography.monoSmall)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .help(branch)
            }
            if project.dirtyCount > 0 {
                metaDot
                Text(FizzL10n.text("\(project.dirtyCount) 个改动", SessionSummaryText.englishCount(project.dirtyCount, "change")))
                    .fixedSize(horizontal: true, vertical: false)
            }
            metaDot
            Text(verbatim: PathTools.displayPath(project.path))
                .font(FizzTypography.monoSmall)
                .lineLimit(1)
                .truncationMode(.middle)
                .layoutPriority(-1)
                .help(project.path)
        }
        .font(FizzTypography.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    private var metaDot: some View {
        Text("·")
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityHidden(true)
    }
}

enum ProjectHeroCoverMetrics {
    static let size = CGSize(width: 54, height: 42)
}

private struct ProjectHeroCover: View {
    let project: RepoProject

    var body: some View {
        FizzGlassFolderCard(pages: .cover(project)) {
            EmptyView()
        }
        .frame(width: ProjectHeroCoverMetrics.size.width, height: ProjectHeroCoverMetrics.size.height)
        .accessibilityHidden(true)
    }
}

private struct ProjectHeroActions: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    let project: RepoProject
    let handoffOpen: Bool
    let onToggleHandoff: () -> Void
    let onShowHandoff: () -> Void

    @State private var removalRequest: ProjectRemovalRequest?
    @State private var removalError: String?
    @State private var removalWorking = false

    private var starTitle: String {
        copyMode == .plain
            ? (project.starred ? FizzL10n.text("取消关注", "Unfollow") : FizzL10n.text("加入关注", "Follow"))
            : (project.starred ? FizzL10n.text("取消星标", "Unstar") : FizzL10n.text("设为星标", "Star"))
    }

    var body: some View {
        HStack(spacing: FizzSpacing.row) {
            FizzIconButton(
                title: FizzL10n.text("展开接力卡", "Show handoff card"),
                symbol: "doc.on.clipboard",
                height: .compact,
                selected: handoffOpen
            ) {
                onToggleHandoff()
            }
            .fizzInspectorOrigin(ProjectInspectorOrigin.handoff)
            .help(FizzL10n.text("展开接力卡", "Show handoff card"))
            .accessibilityAddTraits(handoffOpen ? .isSelected : [])

            FizzIconButton(
                title: starTitle,
                symbol: project.starred ? "star.fill" : "star",
                height: .compact,
                iconInk: project.starred ? FizzTheme.amberInk : nil
            ) {
                withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) {
                    store.toggleStar(project)
                }
            }
            .modifier(StarSymbolBounce(active: !reduceMotion, starred: project.starred))

            FizzMenuButton(title: FizzL10n.text("打开方式", "Open with"), symbol: "folder") {
                ProjectQuickActions(project: project)
            }

            FizzMenuButton(title: FizzL10n.text("更多项目操作", "More project actions")) {
                projectMenuItems
            }

            SessionContinueButton(project: project, style: .hero)
                .id(project.path)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("项目操作", "Project actions"))
        .sheet(item: $removalRequest) { request in
            ProjectRemovalSheet(
                project: project,
                mode: request.mode,
                blockedReason: removalBlockedReason,
                onCancel: { removalRequest = nil },
                onConfirm: { confirmation in
                    removalRequest = nil
                    removalWorking = true
                    Task {
                        let result = await store.removeProject(
                            project,
                            mode: request.mode,
                            confirmation: confirmation,
                            testRunning: actions.testRun(for: project.path)?.status == .running
                        )
                        removalWorking = false
                        if !result.success {
                            removalError = result.message
                        }
                    }
                }
            )
        }
        .alert(
            FizzL10n.text("无法移除项目", "Couldn’t remove project"),
            isPresented: Binding(
                get: { removalError != nil },
                set: { if !$0 { removalError = nil } }
            )
        ) {
            Button(FizzL10n.text("好", "OK")) { removalError = nil }
        } message: {
            Text(removalError ?? "")
        }
    }

    @ViewBuilder
    private var projectMenuItems: some View {
        Menu(FizzL10n.text("标签颜色", "Label color")) {
            Button(FizzL10n.text("无标签", "No label")) { store.setColor(nil, for: project) }
            ForEach(TagColor.allCases) { color in
                Button(color.label) { store.setColor(color, for: project) }
            }
        }
        ProjectGroupingMenu(project: project)
        Divider()

        Button {
            if let url = ArtworkFilePicker.pickImageURL(),
               store.setCustomArtwork(from: url, for: project) {
                ToastCenter.shared.show(FizzL10n.text("已更新项目封面", "Updated project cover"), symbol: "photo.badge.checkmark", tint: Color.secondary)
            }
        } label: {
            Label(project.artwork == nil ? FizzL10n.text("上传项目截图…", "Upload project screenshot…") : FizzL10n.text("替换项目截图…", "Replace project screenshot…"), systemImage: "photo.badge.plus")
        }
        if project.customArtwork != nil {
            Button(FizzL10n.text("恢复自动识别截图", "Restore automatic screenshot"), systemImage: "arrow.uturn.backward") {
                store.clearCustomArtwork(for: project)
                ToastCenter.shared.show(FizzL10n.text("已恢复自动识别封面", "Restored automatic cover"), symbol: "arrow.uturn.backward.circle.fill", tint: .secondary)
            }
        }

        Divider()

        Button(FizzL10n.text("复制接力卡", "Copy handoff card"), systemImage: "doc.on.clipboard") {
            let result = HandoffCardBuilder.build(project: project, copyMode: copyMode)
            SystemActions.copy(result.markdown, feedback: nil)
            let subtitle = result.redactedCount > 0
                ? FizzL10n.text("\(result.characterCount) 字 · 已打码 \(result.redactedCount) 处密钥", "\(result.characterCount) characters · Secrets redacted: \(result.redactedCount)")
                : FizzL10n.text("\(result.characterCount) 字 · 含 \(result.includedSessionCount) 次对话", "\(result.characterCount) characters · Sessions: \(result.includedSessionCount)")
            ToastCenter.shared.show(
                FizzL10n.text("接力卡已复制", "Handoff card copied"),
                symbol: "doc.on.clipboard.fill",
                tint: Color.secondary,
                subtitle: subtitle,
                action: ToastAction(title: FizzL10n.text("预览", "Preview"), symbol: "eye") { onShowHandoff() }
            )
        }
        Button(FizzL10n.text("预览接力卡…", "Preview handoff card…"), systemImage: "text.viewfinder", action: onShowHandoff)

        Divider()

        Button(FizzL10n.text("移入废纸篓…", "Move to Trash…"), role: .destructive) {
            removalRequest = ProjectRemovalRequest(mode: .trash)
        }
        Button(FizzL10n.text("永久删除…", "Delete permanently…"), role: .destructive) {
            removalRequest = ProjectRemovalRequest(mode: .permanent)
        }
    }

    private var removalBlockedReason: String? {
        if removalWorking { return FizzL10n.text("正在处理移除操作。", "Removal is in progress.") }
        if project.port == .running { return FizzL10n.text("先停止运行中的开发服务。", "Stop the development service first.") }
        if actions.testRun(for: project.path)?.status == .running {
            return FizzL10n.text("先停止运行中的测试。", "Stop the running tests first.")
        }
        if actions.isBusy(project.path) { return FizzL10n.text("正在启动或停止服务，稍后再试。", "A service is starting or stopping. Try again shortly.") }
        return nil
    }
}

private struct StarSymbolBounce: ViewModifier {
    let active: Bool
    let starred: Bool

    func body(content: Content) -> some View {
        if active {
            content.symbolEffect(.bounce, value: starred)
        } else {
            content
        }
    }
}

private struct ProjectRemovalRequest: Identifiable {
    let mode: ProjectRemovalMode

    var id: String { mode.rawValue }
}

private struct ProjectRemovalSheet: View {
    let project: RepoProject
    let mode: ProjectRemovalMode
    let blockedReason: String?
    let onCancel: () -> Void
    let onConfirm: (String) -> Void

    @State private var confirmation = ""

    private var expectedName: String {
        URL(fileURLWithPath: project.path).lastPathComponent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.panel) {
            FizzSheetHeader(title: "\(mode.title) \(project.displayName)", onClose: onCancel)

            Label {
                Text(mode.explanation)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                FizzIcon(.lg, symbol: mode.symbol)
                    .foregroundStyle(.secondary)
            }
            .font(FizzTypography.body)

            if let blockedReason {
                Label(blockedReason, fizzSymbol: "exclamationmark.triangle")
                    .font(FizzTypography.body)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(FizzL10n.text("输入目录名「\(expectedName)」确认", "Type the folder name “\(expectedName)” to confirm"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
                TextField(expectedName, text: $confirmation)
                    .textFieldStyle(.roundedBorder)
                    .fizzQuietFocus()
                    .font(FizzTypography.body)
            }

            FizzSheetFooter {
                FizzActionButton(title: FizzL10n.text("取消", "Cancel"), role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                FizzActionButton(title: mode.actionTitle, prominence: .primary, role: .destructive) {
                    onConfirm(confirmation)
                }
                .disabled(confirmation != expectedName || blockedReason != nil)
            }
        }
        .padding(FizzSpacing.page)
        .frame(width: 440)
    }
}

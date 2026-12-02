import OSLog
import SwiftUI

struct ContentView: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(SidebarLayout.collapsedKey) private var sidebarCollapsed = false

    @State private var pendingRoute: AppRouting.ProjectRequest?
    @State private var handoff: RepoProject?
    @State private var navigationFlight = ProjectNavigationFlightController()
    @State private var handoffMorph = HandoffPeekMorphController()
    private static let routeLog = Logger(subsystem: "com.a003.fizzdeck", category: "routing")

    var body: some View {
        Group {
            if store.isFirstRunPresented {
                FirstRunScanView()
            } else {
                ZStack {
                    FizzBackground()

                    HStack(spacing: 0) {
                        SidebarView(collapsed: sidebarCollapsed)
                            .frame(
                                width: sidebarCollapsed
                                    ? SidebarLayout.collapsedWidth
                                    : SidebarLayout.expandedWidth
                            )
                            .padding(.leading, SidebarLayout.outerInset)
                            .padding(.vertical, SidebarLayout.outerInset)
                            .zIndex(1)

                        detail
                    }
                    .overlay {
                        ProjectNavigationFlightOverlay()
                            .allowsHitTesting(false)
                            .zIndex(2)
                    }
                    .fizzHoverPeekHost()
                    .environment(\.projectNavigationFlight, navigationFlight)
                    .environment(\.handoffPeekMorph, handoffMorph)
                    .coordinateSpace(name: ProjectNavigationSpace.name)
                    .animation(
                        FizzMotion.resolved(reduceMotion, FizzMotion.standard),
                        value: sidebarCollapsed
                    )
                }
                .overlay(alignment: .topTrailing) {
                    ToastOverlayView(center: ToastCenter.shared)
                        .padding(.top, 14)
                        .padding(.trailing, 20)
                }
            }
        }
        .toolbar(removing: .title)
        .toolbar(removing: .sidebarToggle)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                if !store.isFirstRunPresented {
                    Button {
                        sidebarCollapsed.toggle()
                    } label: {
                        FizzIcon(.md, symbol: "sidebar.left", navigation: true)
                    }
                    .fizzToolbarChrome()
                    .help(sidebarCollapsed ? FizzL10n.text("展开侧栏", "Show sidebar") : FizzL10n.text("折叠侧栏", "Hide sidebar"))
                    .accessibilityLabel(sidebarCollapsed ? FizzL10n.text("展开侧栏", "Show sidebar") : FizzL10n.text("折叠侧栏", "Hide sidebar"))
                    if let project = store.selectedProject {
                        Button {
                            leaveProject(to: .workbench) { store.openDashboard() }
                        } label: {
                            FizzIcon(.md, symbol: "chevron.left", navigation: true)
                        }
                        .fizzToolbarChrome()
                        .help(FizzL10n.text("返回工作台", "Back to Workbench"))
                        .accessibilityLabel(FizzL10n.text("返回工作台", "Back to Workbench"))

                        Button {
                            Task {
                                await store.rescanProjects([project])
                                announceProjectRescan(project)
                            }
                        } label: {
                            FizzIcon(.md, symbol: "arrow.clockwise", navigation: true)
                                .symbolEffect(
                                    .rotate,
                                    options: .repeating,
                                    isActive: store.phase == .scanning && !reduceMotion
                                )
                        }
                        .fizzToolbarChrome()
                        .help(FizzL10n.text("重新扫描 \(project.displayName)", "Rescan \(project.displayName)"))
                        .accessibilityLabel(FizzL10n.text("重新扫描项目", "Rescan projects"))
                        .disabled(store.phase == .scanning)
                    } else {
                        Button {
                            Task {
                                await store.scan()
                                announceWorkspaceRescan()
                            }
                        } label: {
                            Label {
                                Text(FizzL10n.text("重新扫描", "Rescan"))
                            } icon: {
                                FizzIcon(.md, symbol: "arrow.clockwise", navigation: true)
                                    .symbolEffect(
                                        .rotate,
                                        options: .repeating,
                                        isActive: store.phase == .scanning && !reduceMotion
                                    )
                            }
                        }
                        .fizzToolbarChrome()
                        .help(FizzL10n.text("重新扫描已添加的文件夹", "Rescan added folders"))
                        .disabled(store.phase == .scanning)

                        Button {
                            Task { await store.addRoot() }
                        } label: {
                            Label {
                                Text(FizzL10n.text("文件夹", "Folders"))
                            } icon: {
                                FizzIcon(.md, symbol: "folder", navigation: true)
                            }
                        }
                        .fizzToolbarChrome()
                        .help(FizzL10n.text("查看已加入文件夹，或扫描新目录", "View added folders or scan a new one"))
                    }
                }
            }

        }
        .overlay {
            if store.isCommandPalettePresented {
                CommandPaletteView()
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .overlay {
            if store.isFolderManagerPresented {
                AddProjectsSheet()
                    .environment(store)
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    .zIndex(20)
            }
        }
        .onOpenURL { url in
            // SwiftUI has already activated/reused the destination window.
            let roots = store.phase == .idle ? RootStore.load() : store.roots
            if let request = AppRouting.projectRequest(from: url, managedRoots: roots) {
                pendingRoute = request
                applyProjectRequest()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AppRouting.openProjectNotification)) { _ in
            receiveProjectRequest()
        }
        .onAppear {
            receiveProjectRequest()
        }
        .onChange(of: store.phase) { applyProjectRequest() }
        .sheet(item: $handoff) { HandoffCardSheet(project: $0) }
        .animation(
            FizzMotion.fade(reduceMotion, FizzMotion.panel),
            value: store.isCommandPalettePresented
        )
        .animation(
            FizzMotion.resolved(reduceMotion, FizzMotion.panel),
            value: store.isFolderManagerPresented
        )
        .focusEffectDisabled()
    }

    private var detail: some View {
        ZStack {
            detailContent
                .id(store.destination)
                .transition(.opacity)
        }
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, FizzSpacing.row)
        .clipped()
        .animation(FizzMotion.fade(reduceMotion, FizzMotion.standard), value: store.destination)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .named(ProjectNavigationSpace.name)).minX
        } action: { minX in
            navigationFlight.noteDetailMinX(minX)
        }
    }

    /// Back to a workspace. A peek morph still in flight is cancelled so it does not race the return.
    private func leaveProject(to origin: ProjectNavigationTransition.Origin, navigate: () -> Void) {
        let morphing = handoffMorph.isFlying
        if morphing { handoffMorph.cancel() }
        navigationFlight.beginReturn(
            projectPath: store.destination.projectPath,
            to: origin,
            reduceMotion: reduceMotion,
            handoffMorphActive: morphing
        )
        navigate()
    }

    @ViewBuilder
    private var detailContent: some View {
        switch store.destination {
        case .dashboard:
            WorkbenchDashboardView()
        case .conversations:
            ConversationsWorkspaceView(onShowRecap: store.openRecap)
        case .recap:
            RecapWorkspaceView()
        case .library(let query):
            LibraryView(query: query)
        case .cleanup:
            DoctorWorkspaceView()
        case .project:
            if let project = store.selectedProject {
                ProjectDetailView(project: project)
            } else {
                WelcomeView()
            }
        }
    }

    private func announceWorkspaceRescan() {
        let counts = Dictionary(grouping: store.projects, by: \.group)
            .values
            .map { Double($0.count) }
            .sorted(by: >)
        ToastCenter.shared.show(
            FizzL10n.text("重新扫描完成", "Rescan complete"),
            symbol: "arrow.clockwise.circle.fill",
            tint: Color.secondary,
            subtitle: FizzL10n.text("\(store.projects.count) 个项目 · \(Format.relative(store.scannedAt ?? Date()))", "\(SessionSummaryText.englishCount(store.projects.count, "project")) · \(Format.relative(store.scannedAt ?? Date()))"),
            microViz: .bars(values: counts, improved: false)
        )
    }

    private func announceProjectRescan(_ project: RepoProject) {
        let values = project.weekly
            .sorted { $0.key < $1.key }
            .suffix(8)
            .map { Double($0.value) }
        ToastCenter.shared.show(
            FizzL10n.text("已刷新 \(project.displayName)", "Refreshed \(project.displayName)"),
            symbol: "arrow.clockwise.circle.fill",
            tint: Color.secondary,
            subtitle: project.branch ?? project.groupTitle,
            microViz: .bars(values: values, improved: false)
        )
    }

    private func receiveProjectRequest() {
        if let request = AppRouting.consumePendingProject() { pendingRoute = request }
        applyProjectRequest()
    }

    private func applyProjectRequest() {
        guard let request = pendingRoute else { return }
        guard let project = store.projects.first(where: { $0.path == request.path }) else {
            if store.phase == .ready { pendingRoute = nil }
            return
        }
        pendingRoute = nil
        if request.showHandoff { handoff = project }
        store.selectedPath = request.path
        store.requestedTab = request.tab
        store.isCommandPalettePresented = false
        Self.routeLog.info("Applied project route: handoff=\(request.showHandoff, privacy: .public), tab=\(request.tab?.rawValue ?? "default", privacy: .public)")
    }
}

/// Horizontal identity token. This is the only view that reads `flight`, so anchor updates never redraw Workbench.
private struct ProjectNavigationFlightOverlay: View {
    @Environment(\.projectNavigationFlight) private var navigationFlight

    var body: some View {
        GeometryReader { proxy in
            if let flight = navigationFlight?.flight, flight.active {
                ProjectNavigationFlightToken(
                    flight: flight,
                    viewport: proxy.frame(in: .named(ProjectNavigationSpace.name))
                )
                .id(flight.token)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ProjectNavigationFlightToken: View {
    let flight: ProjectNavigationFlightController.Flight
    let viewport: CGRect
    @Environment(\.projectNavigationFlight) private var navigationFlight
    @State private var progress: CGFloat = 0

    var body: some View {
        ProjectNavigationAnimatedToken(
            flight: flight,
            viewport: viewport,
            progress: progress
        )
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear(perform: launch)
    }

    private func launch() {
        let token = flight.token
        let navigationFlight = navigationFlight
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard navigationFlight?.flight?.token == token else { return }
                withAnimation(FizzMotion.standard) {
                    progress = 1
                } completion: {
                    guard navigationFlight?.flight?.token == token else { return }
                    navigationFlight?.finish(token: token)
                }
            }
        }
    }
}

private struct ProjectNavigationAnimatedToken: View, Animatable {
    let flight: ProjectNavigationFlightController.Flight
    let viewport: CGRect
    var progress: CGFloat

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let named = ProjectNavigationTransition.frame(
            source: flight.sourceFrame,
            heroX: flight.heroX,
            progress: progress,
            direction: flight.direction
        )
        let rect = named.offsetBy(dx: -viewport.minX, dy: -viewport.minY)
        HStack(spacing: 6) {
            ProjectAccentDot(path: flight.projectPath)
            Text(verbatim: flight.title)
                .font(FizzTypography.cardTitle)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(width: max(rect.width, 1), height: max(rect.height, 1), alignment: .leading)
        .background(FizzTheme.cardFill, in: RoundedRectangle(cornerRadius: FizzRadius.card, style: .continuous))
        .fizzOutline(radius: FizzRadius.card)
        .position(x: rect.midX, y: rect.midY)
        .opacity(ProjectNavigationTransition.overlayOpacity(progress: progress, direction: flight.direction))
    }
}

private struct WelcomeView: View {
    @Environment(RepositoryStore.self) private var store

    var body: some View {
        ContentUnavailableView {
            Label(FizzL10n.text("把本地项目收进 FizzDeck", "Add local projects to FizzDeck"), fizzSymbol: "square.stack.3d.up", size: .lg)
        } description: {
            Text(FizzL10n.text("扫描常用目录，查看体积、Git 状态、AI 会话和可清理项。文件不会被修改。", "Scan your folders to see project sizes, Git status, AI sessions, and reclaimable space. Your files stay unchanged."))
        } actions: {
            FizzActionButton(title: FizzL10n.text("添加项目目录", "Add project folder"), prominence: .primary) {
                Task { await store.addRoot() }
            }
        }
    }
}

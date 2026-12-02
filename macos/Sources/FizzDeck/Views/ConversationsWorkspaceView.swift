import SwiftUI

struct ConversationsWorkspaceView: View {
    private enum Page: CaseIterable {
        case recent, statistics
        var title: String {
            self == .recent ? FizzL10n.text("最近对话", "Recent conversations") : FizzL10n.text("用量统计", "Usage statistics")
        }
    }

    private struct Source: Equatable {
        let count: Int
        let scan: Date?
        let revision: UInt
    }

    private struct Refresh: Equatable {
        let source: Source
        let linked: Bool
        let scope: ConversationScope
        let active: Set<String>
        let day: Date
    }

    private struct Search: Equatable {
        let query: String
        let selection: UUID?
        let indexed: Bool
        let linked: Bool
    }

    @Environment(RepositoryStore.self) private var store
    @State private var page: Page = .recent
    @State private var scope = ConversationScope()
    @State private var source: Source?
    @State private var catalog: ConversationCatalog?
    @State private var selection: ConversationSelection?
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var searchQuery = ""
    @State private var search: (Search, [WorkbenchSearchHit])?
    @State private var selectedID: ConversationItem.ID?
    let onShowRecap: () -> Void

    private var request: Search {
        Search(query: page == .recent ? searchQuery.trimmingCharacters(in: .whitespacesAndNewlines) : "", selection: selection?.id,
               indexed: store.hasIndexedSessionSearch, linked: store.localSessionsLinked)
    }

    var body: some View {
        let linked = store.localSessionsLinked
        let refresh = Refresh(source: Source(count: store.projects.count, scan: store.scannedAt, revision: store.sessionIndexRevision),
                              linked: linked, scope: scope, active: scope.status == .active ? store.activeAISessionIDs : [], day: day)
        let request = request
        FizzRightDrawerHost(
            item: selectedID,
            width: ProjectInspectorLayoutPolicy.idealColumnWidth,
            onDismissRequest: { selectedID = nil },
            main: {
                workspace(linked: linked, request: request)
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            },
            drawer: { id in
                sessionDetail(for: id)
            }
        )
        .task(id: refresh) { await reload(refresh) }
        .task(id: request) { await runSearch(request) }
        .onChange(of: page) { selectedID = nil }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in day = Calendar.current.startOfDay(for: .now) }
    }

    private func workspace(linked: Bool, request: Search) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                FizzPageHeader(title: FizzCopy.conversationsNavTitle,
                               subtitle: FizzL10n.text("已关联到项目的本机对话", "Local conversations linked to projects")) {
                    FizzActionButton(title: FizzCopy.statisticsNavTitle, symbol: "calendar.badge.clock", keyboardNavigation: true, action: onShowRecap)
                }
                if linked {
                    navigation
                    filters
                    if let selection { ConversationMetricBand(selection: selection) }
                }
            }
            .padding([.horizontal, .top], FizzSpacing.page)
            .padding(.bottom, FizzSpacing.grid)

            if !linked {
                ContentUnavailableView {
                    Label(FizzL10n.text("尚未关联本机对话", "Local conversations aren’t linked"), fizzSymbol: "bubble.left.and.bubble.right", size: .lg)
                } description: {
                    Text(FizzL10n.text("允许 FizzDeck 读取与已添加项目有关的本机对话。", "Allow FizzDeck to read local conversations for added projects."))
                } actions: {
                    FizzActionButton(title: FizzL10n.text("关联本机对话", "Link local conversations"), prominence: .primary, action: store.linkLocalSessions)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let selection, !(catalog?.entries.isEmpty == true && store.isLoadingLocalSessions) {
                if page == .statistics {
                    ConversationStatisticsView(selection: selection, openProject: { path in
                        scope.project = path
                        showRecent()
                    }, openModel: { model in
                        scope.model = model
                        showRecent()
                    }, selectSession: select)
                } else {
                    recents(selection, request: request)
                }
            } else {
                loading(FizzL10n.text("正在读取本机对话…", "Reading local conversations…"))
            }
        }
    }

    @ViewBuilder private func sessionDetail(for selectedID: ConversationItem.ID) -> some View {
        if let selection, let position = selection.positions[selectedID] {
            let item = selection.rows[position]
            if let project = store.projects.first(where: { $0.path == item.path }) {
                ProjectInspectorPanel(
                    project: project,
                    detail: .empty,
                    selection: .session(item.record),
                    onClose: { self.selectedID = nil },
                    onGitChanged: { await store.refreshGit(for: project.path) },
                    onOpenProject: { store.openProject(project, tab: .progress, sessionID: item.record.id) }
                )
                .id(item.id)
            } else {
                Color.clear
            }
        } else {
            Color.clear
        }
    }

    private var navigation: some View {
        HStack(spacing: FizzSpacing.grid) {
            FizzSegmentedCapsule(items: Page.allCases, selection: $page, height: .compact, keyboardNavigation: true) { item, _ in
                Text(item.title).font(FizzTypography.caption(.medium))
            }
            Spacer(minLength: 0)
            FizzSegmentedCapsule(items: WeeklyRecapRange.allCases, selection: $scope.range, height: .compact, keyboardNavigation: true) { range, _ in
                Text(range.shortTitle).font(FizzTypography.caption(.medium))
            }
            .help(FizzL10n.text("按会话最后活动日归期", "Grouped by the date of last activity"))
        }
    }

    private var filters: some View {
        let allTools = FizzL10n.text("全部工具", "All tools")
        let allProjects = FizzL10n.text("全部项目", "All projects")
        let allModels = FizzL10n.text("全部模型", "All models")
        let selectedProject = catalog?.projects.first { $0.id == scope.project }?.name
        return FlowLayout(spacing: FizzSpacing.row) {
            if page == .recent { searchField.frame(width: 212) }
            FizzMenuPicker(title: FizzL10n.text("工具筛选", "Filter by tool"), value: scope.tool.map(HomeDashboardModel.toolTitle) ?? allTools,
                           selection: $scope.tool) {
                Text(allTools).tag(nil as String?)
                ForEach(catalog?.tools ?? [], id: \.self) { Text(HomeDashboardModel.toolTitle($0)).tag(Optional($0)) }
            }
            .frame(maxWidth: 150)
            FizzMenuPicker(title: FizzL10n.text("项目筛选", "Filter by project"), value: selectedProject ?? allProjects,
                           selection: $scope.project) {
                Text(allProjects).tag(nil as String?)
                ForEach(catalog?.projects ?? []) { Text($0.name).tag(Optional($0.id)) }
            }
            .frame(maxWidth: 154)
            FizzMenuPicker(title: FizzL10n.text("模型筛选", "Filter by model"), value: scope.model ?? allModels,
                           selection: $scope.model) {
                Text(allModels).tag(nil as String?)
                ForEach(catalog?.models ?? [], id: \.self) { Text($0).tag(Optional($0)) }
            }
            .frame(maxWidth: 154)
            FizzMenuPicker(title: FizzL10n.text("状态筛选", "Filter by status"), value: scope.status.title,
                           selection: $scope.status) {
                ForEach(ConversationScope.Status.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .frame(maxWidth: 124)
            if page == .recent, !request.query.isEmpty, let search, search.0 == request {
                Text(search.1.count == 60 ? FizzL10n.text("前 60 条结果", "Top 60 matches") : FizzL10n.text("\(search.1.count) 条结果", "\(search.1.count) \(search.1.count == 1 ? "match" : "matches")"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            FizzIcon(.sm, symbol: "magnifyingglass").accessibilityHidden(true)
            TextField(FizzL10n.text("搜索对话、报错或文件", "Search conversations or files"), text: $searchQuery)
                .textFieldStyle(.plain)
                .font(FizzTypography.body)
                .accessibilityLabel(FizzL10n.text("搜索对话", "Search conversations"))
                .help(FizzL10n.text("在所选日期与筛选范围内搜索", "Search within the selected dates and filters"))
            if !searchQuery.isEmpty {
                if !request.query.isEmpty, search?.0 != request {
                    ProgressView().controlSize(.mini).accessibilityLabel(FizzL10n.text("正在搜索", "Searching"))
                }
                Button { searchQuery = "" } label: {
                    FizzIcon(.sm, symbol: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(FizzL10n.text("清除对话搜索", "Clear conversation search"))
            }
        }
        .padding(.horizontal, 8)
        .frame(height: FizzControlHeight.compact.rawValue)
        .fizzCard(radius: FizzRadius.control, fill: FizzTheme.recessedFill)
    }

    @ViewBuilder private func recents(_ selection: ConversationSelection, request: Search) -> some View {
        let searching = !request.query.isEmpty
        // Keep the list mounted during debounce. Never reuse hits outside the selected scope.
        let hits = searching && search?.0.selection == selection.id ? search?.1 : nil
        if selection.rows.isEmpty || (searching && search?.0 == request && hits?.isEmpty == true) {
            ContentUnavailableView {
                Label(FizzL10n.text("没有符合条件的对话", "No matching conversations"), fizzSymbol: "bubble.left.and.bubble.right", size: .lg)
            } description: {
                Text(FizzL10n.text("试试扩大日期范围或调整筛选。", "Try a wider date range or different filters."))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let active = store.activeAISessionIDs
            let calendar = Calendar.current
            ScrollView(.vertical) {
                LazyVStack(spacing: 2) {
                    if let hits, !hits.isEmpty {
                        ForEach(hits) { hit in
                            if let position = selection.positions[hit.id] {
                                row(selection.rows[position], active: active, hit: hit)
                            }
                        }
                    } else {
                        ForEach(selection.rows) { item in
                            VStack(spacing: 2) {
                                if let index = selection.positions[item.id], index > 0,
                                   !calendar.isDate(item.record.modified, inSameDayAs: selection.rows[index - 1].record.modified) {
                                    FizzSectionDivider()
                                        .padding(.horizontal, FizzSpacing.card)
                                        .padding(.vertical, 4)
                                }
                                row(item, active: active)
                            }
                        }
                    }
                }
                .padding(4)
            }
            .scrollIndicators(.hidden)
            .clipShape(RoundedRectangle(cornerRadius: FizzRadius.card))
            .fizzCard(radius: FizzRadius.card)
            .padding([.horizontal, .bottom], FizzSpacing.page)
        }
    }

    private func row(_ item: ConversationItem, active: Set<String>, hit: WorkbenchSearchHit? = nil) -> some View {
        ConversationSessionRow(item: item, live: active.contains(item.record.stableID), hit: hit,
                               selected: selectedID == item.id) { select(item) }
    }

    private func loading(_ label: String) -> some View {
        ProgressView(label).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func showRecent() {
        searchQuery = ""
        page = .recent
    }

    private func select(_ item: ConversationItem) {
        selectedID = item.id
    }

    private func reload(_ refresh: Refresh) async {
        guard refresh.linked else { catalog = nil; source = nil; selection = nil; selectedID = nil; return }
        let cached = source == refresh.source ? catalog : nil
        let projects = cached == nil ? store.projects : []
        let task = Task.detached(priority: .userInitiated) {
            let catalog = try cached ?? ConversationCatalog(projects: projects)
            return (catalog, try catalog.select(refresh.scope, active: refresh.active))
        }
        let result = try? await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
        guard !Task.isCancelled, let (catalog, next) = result else { return }
        self.catalog = catalog
        source = refresh.source
        selection = next
        if let selectedID, next.positions[selectedID] == nil { self.selectedID = nil }
        if let path = scope.project, !catalog.projects.contains(where: { $0.id == path }) { scope.project = nil }
        if let tool = scope.tool, !catalog.tools.contains(tool) { scope.tool = nil }
        if let model = scope.model, !catalog.models.contains(model) { scope.model = nil }
    }

    private func runSearch(_ request: Search) async {
        guard request.linked, !request.query.isEmpty, let selection else { search = nil; return }
        try? await Task.sleep(for: .milliseconds(120))
        guard !Task.isCancelled else { return }
        // Apply the exact visible scope before the search limit, including models and live status.
        let results = await store.searchSessions(query: request.query, limit: 60, allowedIDs: selection.allowedIDs)
        guard !Task.isCancelled else { return }
        let hits = WorkbenchSearchHit.make(results, query: request.query)
        search = (request, hits)
        if let selectedID, !hits.contains(where: { $0.id == selectedID }) { self.selectedID = nil }
    }
}

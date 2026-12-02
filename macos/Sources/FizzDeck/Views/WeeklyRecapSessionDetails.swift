import SwiftUI

struct WeeklyRecapSessionProject: Identifiable, Sendable {
    let id: String
    let name: String
    let sessions: [WeeklyRecapSession]
    let totals: WeeklyRecapTotals

    static func group(_ recentFirst: [WeeklyRecapSession]) -> [Self] {
        Dictionary(grouping: recentFirst.lazy.filter { !$0.isArchived }, by: \.projectPath)
            .compactMap { path, sessions -> Self? in
                guard let latest = sessions.first else { return nil }
                let totals = sessions.reduce(into: WeeklyRecapTotals()) { $0.add($1) }
                return Self(id: path, name: latest.projectName, sessions: sessions, totals: totals)
            }
            .sorted {
                let lhs = $0.sessions[0].record.modified, rhs = $1.sessions[0].record.modified
                return lhs == rhs ? $0.id < $1.id : lhs > rhs
            }
    }

    var countLabel: String {
        let count = sessions.count
        return FizzL10n.text("\(count) 次会话", SessionSummaryText.englishCount(count, "session"))
    }
}

struct WeeklyRecapDetails: View {
    let projects: [WeeklyRecapSessionProject]
    @Binding var selection: String?

    var body: some View {
        Panel(title: FizzL10n.text("会话明细", "Session details"), symbol: "bubble.left.and.text.bubble.right") {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(projects) { project in
                    let summary = summary(project)
                    ProjectInspectRow(selected: selection == project.id, action: { selection = project.id }) {
                        ProjectAccentDot(path: project.id)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: project.name).font(FizzTypography.body(.semibold))
                                .lineLimit(1).truncationMode(.middle)
                            Text(verbatim: summary).font(FizzTypography.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .help(project.id)
                    .accessibilityLabel(project.name)
                    .accessibilityValue(summary)
                    .accessibilityIdentifier("recap.details.project.\(project.id)")
                    .id(project.id)
                    .anchorPreference(key: WeeklyRecapOriginKey.self, value: .bounds) { [project.id: $0] }
                }
            }
        }
    }

    private func summary(_ project: WeeklyRecapSessionProject) -> String {
        let time = project.totals.value(.agentTime).map { "\(WeeklyRecapMetric.agentTime.title) \(WeeklyRecapMetric.agentTime.label($0))" }
        return [project.countLabel, time, recapTurns(project.totals.prompts)].compactMap { $0 }.joined(separator: " · ")
    }
}

struct WeeklyRecapProjectInspector: View {
    let project: WeeklyRecapSessionProject?
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: FizzSpacing.row) {
                if let project { ProjectAccentDot(path: project.id).padding(.top, 6) }
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: project?.name ?? FizzL10n.text("会话明细", "Session details"))
                        .font(FizzTypography.sectionTitle).lineLimit(2).truncationMode(.middle)
                        .accessibilityAddTraits(.isHeader)
                    if let project {
                        Text(project.countLabel).font(FizzTypography.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                FizzIconButton(title: FizzL10n.text("关闭详情", "Close details"), symbol: "xmark", height: .compact, action: onClose)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(FizzSpacing.panel)
            FizzSectionDivider().padding(.horizontal, FizzSpacing.panel)
            if let project {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: FizzSpacing.card) {
                        ForEach(project.sessions) { row in
                            sessionRow(row)
                        }
                    }
                    .padding(FizzSpacing.panel)
                }
                .scrollIndicators(.hidden)
            } else {
                ProgressView(FizzL10n.text("正在汇总本机记录…", "Gathering local activity…"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .fizzCard(radius: FizzRadius.panel)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(FizzL10n.text("右侧详情", "Details"))
    }

    private func sessionRow(_ row: WeeklyRecapSession) -> some View {
        let record = row.record
        let tool = HomeDashboardModel.toolTitle(record.tool)
        let title = record.primaryIntent ?? FizzL10n.text("\(tool) 会话", "\(tool) session")
        let activity = Format.shortDate(record.modified)
        let time = record.agentTimeSeconds.flatMap { $0 > 0 ? WeeklyRecapMetric.agentTime.label(Double($0)) : nil }
        let magpie: String? = switch row.magpie {
        case .api(let usd): Format.cost(usd, estimated: true).map { FizzL10n.text("Magpie 估算 \($0)", "Magpie estimate \($0)") }
        case .subscription: FizzL10n.text("订阅用量", "Subscription usage")
        case nil: nil
        }
        let metrics = [time.map { "\(WeeklyRecapMetric.agentTime.title) \($0)" }, recapTurns(record.turnCount), magpie]
            .compactMap { $0 }.joined(separator: " · ")
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .top, spacing: FizzSpacing.row) {
                ConversationSessionIcon(record: record)
                Text(verbatim: title).font(FizzTypography.body(.semibold)).lineLimit(2).help(title)
            }
            Text(verbatim: "\(tool) · \(activity)").font(FizzTypography.caption).foregroundStyle(.secondary)
            if !metrics.isEmpty {
                Text(verbatim: metrics).font(FizzTypography.caption).foregroundStyle(.secondary)
            }
            if let result = record.testResult {
                testChip(result)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(FizzSpacing.card)
        .fizzCard(radius: FizzRadius.card, fill: FizzTheme.elevatedFill)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func testChip(_ result: SessionTestResult) -> some View {
        switch result {
        case .passed: TagChip(text: FizzL10n.text("测试通过", "Tests passed"), tint: FizzTheme.statusSuccess, compact: true)
        case .failed: TagChip(text: FizzL10n.text("测试失败", "Tests failed"), tint: FizzTheme.statusDanger, compact: true)
        case .notRun: TagChip(text: FizzL10n.text("未运行测试", "Tests not run"), compact: true)
        }
    }
}

private func recapTurns(_ turns: Int?) -> String? {
    turns.map { FizzL10n.text("\($0) 轮", SessionSummaryText.englishCount($0, "turn")) }
}

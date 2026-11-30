import SwiftUI

struct WeeklyRecapRhythmPanel: View {
    let analysis: WeeklyRecapAnalysis

    var body: some View {
        Panel(title: FizzL10n.text("活跃节奏", "Activity"), symbol: "calendar") {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                HStack(alignment: .center, spacing: FizzSpacing.panel) {
                    heatmap
                    VStack(alignment: .leading, spacing: FizzSpacing.row) {
                        number(FizzL10n.text("活跃天数", "Active days"), value: analysis.activeDays)
                        number(FizzL10n.text("连续活跃", "Current streak"), value: analysis.streak)
                    }
                }
                Divider().opacity(0.35)
                VStack(spacing: 5) {
                    fact(FizzL10n.text("最忙的一天", "Busiest day"), analysis.busiestDay.map {
                        let date = Format.monthDay($0.date)
                        return FizzL10n.text("\(date) · \($0.sessions) 次", "\(date) · \(SessionSummaryText.englishCount($0.sessions, "session"))")
                    } ?? "—")
                    fact(FizzL10n.text("最长一次对话", "Longest session"), WeeklyRecapMetric.agentTime.label(analysis.longestSession?.record.agentTimeSeconds.map(Double.init)))
                    fact(FizzL10n.text("平均单次时长", "Average session time"), WeeklyRecapMetric.agentTime.label(analysis.totals.averageSeconds))
                    fact(FizzL10n.text("平均单次花费", "Average session cost"), WeeklyRecapMetric.cost.label(analysis.totals.averageCost))
                }
            }
        }
    }

    private var heatmap: some View {
        let cells = analysis.heatmap
        let blanks = analysis.heatmapLeadingBlanks
        let columns = (cells.count + blanks + 6) / 7
        let peak = max(1, cells.map(\.sessions).max() ?? 0)
        return HStack(alignment: .top, spacing: 4) {
            ForEach(0..<columns, id: \.self) { column in
                FizzRasterHeatColumn(spacing: 4) { inkOffset in
                    ForEach(0..<7) { row in
                        let index = column * 7 + row - blanks
                        if cells.indices.contains(index) {
                            let cell = cells[index]
                            let level = FizzRasterHeatCell.level(count: cell.sessions, peak: peak)
                            let date = cell.date.formatted(.dateTime.year().month().day().locale(FizzL10n.locale))
                            let text = FizzL10n.text("\(date) · \(cell.sessions) 次对话", "\(date) · \(SessionSummaryText.englishCount(cell.sessions, "session"))")
                            FizzRasterHeatCell(level: level)
                                .fill(level == 0 ? FizzTheme.selectedFill : Color.secondary.opacity(0.25 + 0.125 * Double(level)))
                                .frame(width: 11, height: 11)
                                .offset(y: inkOffset)
                                .contentShape(Rectangle())
                                .help(text)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(text)
                                .accessibilityAddTraits(.isStaticText)
                        } else {
                            Color.clear.frame(width: 11, height: 11).accessibilityHidden(true)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(cells.count == 42 ? FizzL10n.text("最近 42 天的对话热力图", "Session activity over the last 42 days") : FizzL10n.text("本周期对话热力图", "Session activity in this period"))
        .frame(minWidth: 105, alignment: .leading)
    }

    private func number(_ label: String, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(FizzTypography.caption).foregroundStyle(.secondary)
            Text(value.formatted(.number.locale(FizzL10n.locale)))
                .font(FizzTypography.codeFont(14, weight: .semibold))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(FizzL10n.text("\(value) 天", "\(SessionSummaryText.englishCount(value, "day"))"))
    }

    private func fact(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer(minLength: FizzSpacing.row)
            Text(value)
        }
        .font(FizzTypography.caption)
        .accessibilityElement(children: .combine)
    }
}

struct WeeklyRecapDetails: View {
    let analysis: WeeklyRecapAnalysis
    @Binding var selectedProject: String?

    var body: some View {
        let rows = selectedProject.map { path in analysis.sessions.filter { $0.projectPath == path } } ?? analysis.sessions
        Panel(title: FizzL10n.text("会话明细", "Session details"), symbol: "bubble.left.and.text.bubble.right") {
            Table(rows) {
                TableColumn(FizzL10n.text("对话", "Session")) { row in
                    Text(verbatim: row.record.primaryIntent ?? row.projectName)
                        .font(FizzTypography.body).lineLimit(1)
                        .help(row.record.primaryIntent ?? row.projectName)
                }
                TableColumn(FizzL10n.text("项目", "Project")) { row in
                    HStack(spacing: 6) {
                        ProjectAccentDot(path: row.projectPath)
                        Text(verbatim: row.projectName).font(FizzTypography.caption).lineLimit(1).truncationMode(.middle)
                    }
                    .help(row.projectName)
                }
                .width(min: 80, ideal: 150, max: 190)
                TableColumn(FizzL10n.text("工具", "Tool")) { row in
                    Text(HomeDashboardModel.toolTitle(row.record.tool))
                        .lineLimit(1)
                }
                .width(min: 64, ideal: 68)
                TableColumn(FizzL10n.text("AI 工作时长", "Agent time")) { row in
                    number(WeeklyRecapMetric.agentTime.label(row.record.agentTimeSeconds.map(Double.init)))
                }
                .width(94)
                TableColumn(FizzL10n.text("轮数", "Turns")) { row in
                    number(row.record.turnCount?.formatted(.number.locale(FizzL10n.locale)) ?? "—")
                }
                .width(45)
                TableColumn(FizzL10n.text("测试", "Tests")) { row in testCell(row.record.testResult) }
                    .width(62)
            }
            .accessibilityLabel(FizzL10n.text("会话明细", "Session details"))
            .frame(height: CGFloat(min(260, max(77, 28 + min(12, rows.count) * 25))))
        } accessory: {
            Text(FizzL10n.text("\(rows.count) 次", SessionSummaryText.englishCount(rows.count, "session")))
                .font(FizzTypography.caption).foregroundStyle(.secondary)
            if let project = analysis.projects.first(where: { $0.id == selectedProject }) {
                Button { selectedProject = nil } label: {
                    HStack(spacing: 5) {
                        ProjectAccentDot(path: project.id)
                        Text(verbatim: project.name).lineLimit(1).truncationMode(.middle)
                        FizzIcon(.xs, symbol: "xmark")
                    }
                    .font(FizzTypography.caption).padding(.horizontal, 7).frame(height: 23)
                    .background(FizzTheme.selectedFill, in: Capsule()).contentShape(Capsule())
                }
                .buttonStyle(.plain).fizzKeyboardAction { selectedProject = nil }
                .help(FizzL10n.text("显示所有项目的会话", "Show sessions from all projects"))
                .accessibilityLabel(FizzL10n.text("清除项目筛选：\(project.name)", "Clear project filter: \(project.name)"))
            } else {
                FizzMenuButton(title: FizzL10n.text("全部项目", "All projects"), symbol: "line.3.horizontal.decrease", height: .compact) {
                    ForEach(analysis.projects) { project in
                        Button(project.name) { selectedProject = project.id }
                    }
                }
            }
        }
    }

    private func number(_ value: String) -> some View {
        Text(value)
            .font(FizzTypography.monoSmall)
            .foregroundStyle(value == "—" ? Color.secondary : Color.primary)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    @ViewBuilder private func testCell(_ result: SessionTestResult?) -> some View {
        switch result {
        case .passed: TagChip(text: FizzL10n.text("通过", "Passed"), tint: FizzTheme.statusSuccess, compact: true)
        case .failed: TagChip(text: FizzL10n.text("失败", "Failed"), tint: FizzTheme.statusDanger, compact: true)
        case .notRun: TagChip(text: FizzL10n.text("未运行", "Not run"), compact: true)
        case nil: number("—").accessibilityLabel(FizzL10n.text("测试结果未知", "Test result unknown"))
        }
    }
}


struct WeeklyRecapToolsPanel: View {
    let analysis: WeeklyRecapAnalysis

    var body: some View {
        Panel(title: FizzL10n.text("按工具", "By tool"), symbol: "cpu") {
            Grid(alignment: .leading, horizontalSpacing: FizzSpacing.row, verticalSpacing: 8) {
                GridRow {
                    Text(FizzL10n.text("工具", "Tool"))
                    Text(FizzL10n.text("未计价", "Unpriced")).gridColumnAlignment(.trailing)
                    Text(FizzL10n.text("报错率", "Error rate")).gridColumnAlignment(.trailing)
                }
                .foregroundStyle(.secondary)
                ForEach(analysis.tools) { tool in
                    GridRow {
                        Text(HomeDashboardModel.toolTitle(tool.id)).lineLimit(1)
                        Text(tool.totals.cost.unpriced.formatted(.number.locale(FizzL10n.locale)))
                            .help(tool.totals.detail(.cost))
                        Text(tool.totals.errorRate, format: .percent.precision(.fractionLength(0...1)).locale(FizzL10n.locale))
                            .help(FizzL10n.text("\(tool.totals.errors) / \(tool.totals.sessions) 次对话以报错结束", "\(tool.totals.errors) of \(SessionSummaryText.englishCount(tool.totals.sessions, "session")) ended with an error"))
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .font(FizzTypography.caption)
        }
    }
}

import SwiftUI

struct ProjectActivityPanel: View {
    let project: RepoProject
    @State private var counts: [String: Int]?
    @State private var readingGit = false

    var body: some View {
        let now = Date()
        let gitStatus = readingGit || project.gitLoadState != .ready ? FizzL10n.text("读取中…", "Loading…") : (project.branch == nil ? FizzL10n.text("未开启版本保护", "Version protection off") : FizzL10n.text("暂无数据", "No data"))
        ProjectActivityChart(history: ProjectActivityDay.series(sessions: project.sessions.recentSessions, commits: counts, days: 30, now: now),
                             sessionsReady: project.sessionLoadState == .ready, gitStatus: counts == nil ? gitStatus : nil)
            .task(id: [project.path, project.lastCommit?.hash ?? "", project.branch ?? "", WorkbenchMetrics.dayKey(now)]) {
                counts = nil
                guard project.lastCommit != nil else {
                    if project.branch != nil { counts = [:] }
                    readingGit = false
                    return
                }
                readingGit = true
                let result = await GitService.dailyCommitCounts(URL(fileURLWithPath: project.path), days: 30, now: now)
                guard !Task.isCancelled else { return }
                counts = result
                readingGit = false
            }
    }
}

private struct ProjectActivityChart: View {
    let history: [ProjectActivityDay]
    let sessionsReady: Bool
    let gitStatus: String?
    @State private var days = 14

    var body: some View {
        let series = history.suffix(days)
        let cost = series.reduce(into: SessionCostTotal()) { $0.add($1.cost) }
        let commitTotal = series.compactMap(\.commits).reduce(0, +)

        Panel(title: FizzL10n.text("项目活动", "Project activity"), symbol: "chart.bar.xaxis", fillHeight: true) {
            HStack(alignment: .top, spacing: FizzSpacing.grid) {
                VStack(alignment: .leading, spacing: 5) {
                    activityColumn(series, costRow: true, value: sessionsReady ? cost.amountLabel : FizzL10n.text("读取中…", "Loading…"))
                    if sessionsReady && cost.unpriced > 0 {
                        Label(FizzL10n.text("\(cost.unpriced) 次未计价", SessionSummaryText.englishCount(cost.unpriced, "unpriced session")),
                              fizzSymbol: "diamond", size: .xs)
                            .font(FizzTypography.caption).foregroundStyle(.secondary)
                            .help(FizzL10n.text("会话费用归入最后活动的本地日期；空心菱形表示有未计价的会话。", "Session costs use the local date of last activity. A hollow diamond marks a day with unpriced sessions."))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                FizzSectionDivider(axis: .vertical)
                activityColumn(series, costRow: false, value: gitStatus ?? FizzL10n.text("\(commitTotal) 次", "\(commitTotal)"))
            }
            .fixedSize(horizontal: false, vertical: true)
        } accessory: {
            FizzSegmentedCapsule(items: [14, 30], selection: $days, height: .compact) { dayCount, _ in
                Text(FizzL10n.text("\(dayCount) 天", "\(dayCount) days"))
                    .font(FizzTypography.caption)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(FizzL10n.text("活动范围", "Activity range"))
        }
    }

    private func activityColumn(_ series: ArraySlice<ProjectActivityDay>, costRow: Bool, value: String) -> some View {
        let tint = costRow ? WeeklyRecapMetric.cost.ink : FizzTheme.violetInk
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                FizzIcon(.sm, symbol: costRow ? "creditcard" : "arrow.triangle.branch", ink: tint)
                    .accessibilityHidden(true)
                Text(costRow ? FizzL10n.text("AI 估算费用", "Estimated AI cost") : FizzL10n.text("提交", "Commits"))
                    .font(FizzTypography.caption).foregroundStyle(.secondary)
            }
            Text(verbatim: value)
                .font(FizzTypography.codeFont(19, weight: .semibold))
                .lineLimit(1).minimumScaleFactor(0.7)
            bars(series, costRow: costRow, tint: tint)
            if let first = series.first, let last = series.last {
                HStack {
                    Text(first.date, format: .dateTime.month(.abbreviated).day().locale(FizzL10n.locale))
                    Spacer(minLength: 4)
                    Text(last.date, format: .dateTime.month(.abbreviated).day().locale(FizzL10n.locale))
                }
                .font(FizzTypography.micro).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func bars(_ series: ArraySlice<ProjectActivityDay>, costRow: Bool, tint: Color) -> some View {
        let peak = series.map { costRow ? $0.cost.subtotal : Double($0.commits ?? 0) }.max() ?? 0
        return HStack(alignment: .bottom, spacing: series.count > 14 ? 1.5 : 3) {
            ForEach(series) { day in
                let value = costRow ? day.cost.amount : day.commits.map(Double.init)
                let date = day.date.formatted(.dateTime.year().month(.abbreviated).day().locale(FizzL10n.locale))
                let unknown = costRow && day.cost.unpriced > 0
                let detail = costRow ? day.cost.description : (day.commits.map { FizzL10n.text("\($0) 次提交", "\($0) \($0 == 1 ? "commit" : "commits")") } ?? FizzL10n.text("暂无提交数据", "No commit data"))
                VStack(spacing: 1) {
                    if unknown {
                        Rectangle()
                            .strokeBorder(tint, lineWidth: 1)
                            .aspectRatio(1, contentMode: .fit)
                            .frame(maxWidth: 4).frame(height: 4)
                            .rotationEffect(.degrees(45))
                    }
                    RoundedRectangle(cornerRadius: FizzRadius.micro)
                        .fill((value ?? 0) > 0 || (costRow && day.cost.priced > 0) ? tint.opacity(0.82) : FizzTheme.hairline)
                        .frame(height: value.map { peak > 0 ? max(2, 44 * $0 / peak) : 2 } ?? 1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(FizzL10n.text("\(date)，\(detail)", "\(date), \(detail)"))
                .help("\(date) · \(detail)")
            }
        }
        .frame(height: 52)
    }
}

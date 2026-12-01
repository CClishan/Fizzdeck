import SwiftUI

struct ProjectTestInspector: View {
    @Environment(RepositoryStore.self) private var store
    @Environment(ProjectActions.self) private var actions
    let project: RepoProject

    var body: some View {
        let run = actions.testRun(for: project.path)
        VStack(alignment: .leading, spacing: FizzSpacing.grid) {
            VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                let state = status(run)
                ProjectRunFeedback(title: state.title, phase: state.phase, startedAt: run?.startedAt,
                                   duration: run?.duration, followsFailure: run?.followsFailure == true)
                if let run, run.status == .passed || run.status == .failed,
                   let summary = TestOutcomeSummary.parse(run.output) {
                    HStack(spacing: FizzSpacing.row) {
                        ToastMicroVizView(viz: .tests(passed: summary.passed, failed: summary.failed))
                            .accessibilityHidden(true)
                        Text(verbatim: summary.label)
                            .font(FizzTypography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                controls(run)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(FizzSpacing.card)
            .fizzCard(radius: FizzRadius.card, fill: FizzTheme.elevatedFill)

            ProjectInspectorCard(title: FizzL10n.text("输出", "Output"), symbol: "terminal") {
                ProjectInspectorCodeSurface(
                    text: run.map { LogTailReader.tail($0.output) } ?? "",
                    emptyText: run?.status == .running
                        ? FizzL10n.text("等待输出…", "Waiting for output…")
                        : FizzL10n.text("暂无输出", "No output"),
                    height: 250
                )
            }
        }
    }

    private func status(_ run: TestRunState?) -> (title: String, phase: ProjectRunFeedback.Phase) {
        switch run?.status {
        case .running:
            (run?.followsFailure == true ? FizzL10n.text("正在重跑", "Rerunning") : FizzL10n.text("正在测试", "Running tests"),
             .running)
        case .passed: (FizzL10n.text("测试通过", "Tests passed"), .succeeded)
        case .failed: (FizzL10n.text("测试失败", "Tests failed"), .failed)
        case .stopped: (FizzL10n.text("已停止", "Stopped"), .stopped)
        case nil:
            (project.test == nil ? FizzL10n.text("未识别测试命令", "No test command") : FizzL10n.text("尚未运行", "Not run yet"),
             .idle)
        }
    }

    private func controls(_ run: TestRunState?) -> some View {
        let running = run?.status == .running
        let title = running ? FizzL10n.text("停止", "Stop")
            : run == nil ? FizzL10n.text("运行测试", "Run tests") : FizzL10n.text("重跑", "Rerun")
        return HStack(spacing: FizzSpacing.row) {
            FizzActionButton(
                title: title, symbol: running ? "stop.fill" : run == nil ? "play.fill" : "arrow.clockwise",
                height: .compact, prominence: running ? .secondary : .primary
            ) {
                if running { actions.stopTests(project) }
                else { actions.runTests(project, store: store) }
            }
            .disabled(project.test == nil)
            FizzActionButton(title: FizzL10n.text("完整日志", "Full log"), symbol: "terminal", height: .compact) {
                actions.openLog(for: project, test: true)
            }
        }
    }
}

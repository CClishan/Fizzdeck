import SwiftUI

struct DoctorAgentHandoff: View {
    @Environment(RepositoryStore.self) private var store
    let project: RepoProject
    let issue: DoctorIssue

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsPrompt = true
    @State private var waking = false
    @State private var codexCLI = false
    @State private var claudeCLI = false

    private var prompt: String {
        DoctorAgentPromptBuilder.build(project: project, issue: issue)
    }

    private var channel: DoctorAgentChannel {
        DoctorAgentChannel.preview(
            DoctorAgentWake.choice(for: project, codexCLI: codexCLI, claudeCLI: claudeCLI)
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            Button {
                withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) {
                    showsPrompt.toggle()
                }
            } label: {
                HStack(spacing: FizzSpacing.row) {
                    FizzEyebrow(title: FizzL10n.text("交给 Agent 处理", "Hand off to an agent"))
                    Spacer(minLength: 0)
                    FizzIcon(.xs, symbol: "chevron.right", ink: FizzTheme.secondaryInk)
                        .rotationEffect(.degrees(showsPrompt ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(FizzL10n.text("交给 Agent 处理", "Hand off to an agent"))
            .accessibilityValue(showsPrompt ? FizzL10n.text("已展开", "Expanded") : FizzL10n.text("已折叠", "Collapsed"))

            if showsPrompt {
                ScrollView {
                    Text(verbatim: prompt)
                        .font(FizzTypography.monoSmall)
                        .foregroundStyle(FizzTheme.secondaryInk)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 148)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            VStack(alignment: .leading, spacing: FizzSpacing.row) {
                FizzActionButton(
                    title: FizzL10n.text("复制给 Agent", "Copy for Agent"),
                    symbol: "doc.on.clipboard",
                    height: .compact
                ) {
                    SystemActions.copy(
                        prompt,
                        feedback: FizzL10n.text("已复制修复提示词", "Copied the fix prompt")
                    )
                }
                channelPreview
                FizzActionButton(
                    title: waking
                        ? FizzL10n.text("正在唤醒…", "Opening…")
                        : FizzL10n.text("唤醒 Agent 解决", "Open an agent"),
                    symbol: channel.mark == .terminal ? "terminal" : "play.fill",
                    height: .compact,
                    prominence: .primary
                ) {
                    waking = true
                    store.markDoctorRecheckNeeded(for: project.path)
                    let text = prompt
                    Task {
                        await DoctorAgentWake.wake(project: project, prompt: text)
                        waking = false
                    }
                }
                .disabled(waking)
            }
        }
        .padding(FizzSpacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fizzCard(radius: FizzRadius.control, fill: FizzTheme.recessedFill)
        .animation(FizzMotion.resolved(reduceMotion, FizzMotion.quick), value: showsPrompt)
        .task(id: project.path) {
            let codex = await SessionResumeService.probe(tool: "codex")
            let claude = await SessionResumeService.probe(tool: "claude")
            guard !Task.isCancelled else { return }
            codexCLI = codex.cli.isAvailable
            claudeCLI = claude.cli.isAvailable
        }
    }

    private var channelPreview: some View {
        HStack(spacing: 6) {
            channelMark
            Text(verbatim: channel.title)
                .font(FizzTypography.caption)
                .lineLimit(1)
            Spacer(minLength: 4)
            HStack(spacing: 3) {
                FizzIcon(.xs, symbol: "lock", ink: FizzTheme.secondaryInk)
                    .accessibilityHidden(true)
                Text(FizzL10n.text("已脱敏", "Redacted"))
                    .font(FizzTypography.micro)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(FizzTheme.cardFill, in: Capsule())
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(FizzL10n.text("\(channel.title)，已脱敏", "\(channel.title), redacted"))
    }

    @ViewBuilder
    private var channelMark: some View {
        switch channel.mark {
        case .conversation(let tool):
            ConversationSessionIcon(tool: tool, model: nil)
        case .terminal:
            FizzIcon(.sm, symbol: "terminal")
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
        }
    }
}

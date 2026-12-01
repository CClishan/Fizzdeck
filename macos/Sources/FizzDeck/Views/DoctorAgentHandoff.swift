import SwiftUI

struct DoctorAgentHandoff: View {
    let project: RepoProject
    let issue: DoctorIssue

    @State private var showsPrompt = true
    @State private var waking = false

    private var prompt: String {
        DoctorAgentPromptBuilder.build(project: project, issue: issue)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            Button {
                showsPrompt.toggle()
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
                FizzActionButton(
                    title: waking
                        ? FizzL10n.text("正在唤醒…", "Opening…")
                        : FizzL10n.text("唤醒 Agent 解决", "Open an agent"),
                    symbol: "terminal",
                    height: .compact,
                    prominence: .primary
                ) {
                    waking = true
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
    }
}

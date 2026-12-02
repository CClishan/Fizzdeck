import SwiftUI

struct HandoffInspectorView: View {
    private enum Edition: String, CaseIterable, Identifiable {
        case rule, ai

        var id: String { rawValue }

        var title: String {
            switch self {
            case .rule: FizzL10n.text("规则版", "Local")
            case .ai: FizzL10n.text("AI 版", "AI")
            }
        }
    }

    private struct RepairSnapshot {
        let projectPath: String
        let failure: HandoffFailure?
    }

    let project: RepoProject
    let scenario: HandoffCardScenario
    let onScenario: (HandoffCardScenario) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.handoffPeekMorph) private var handoffMorph
    @Environment(ProjectActions.self) private var actions
    @Environment(RepositoryStore.self) private var store
    @AppStorage(CopyModePreferences.key) private var copyMode: CopyMode = .plain
    @AppStorage(SummaryPreferences.enabledKey) private var aiEnabled = false
    @AppStorage(SummaryPreferences.consentAcceptedKey) private var summaryConsent = false
    @State private var sessionLimit = 3
    @State private var repairSnapshot: RepairSnapshot?
    @State private var editors: [ProjectEditor] = []
    @State private var edition: Edition = .rule
    @State private var aiMarkdown: String?
    @State private var isGeneratingAI = false
    @State private var aiTimedOutToRule = false
    @State private var aiReadyBanner = false
    @State private var aiTask: Task<Void, Never>?
    @State private var showsMarkdown = false
    @State private var copiedPulse = false
    @State private var copiedPulseTask: Task<Void, Never>?
    @State private var morphProgress: CGFloat = 0
    @State private var armedMorphToken = 0

    private struct ReceiptTrigger: Equatable {
        let path: String
        let scenario: HandoffCardScenario
        let showsAI: Bool
    }

    private var receiptTrigger: ReceiptTrigger {
        ReceiptTrigger(path: project.path, scenario: scenario, showsAI: edition == .ai)
    }

    private var canUseAI: Bool { scenario == .resume && aiEnabled && summaryConsent }
    private var repairPath: String? { scenario == .fixError ? project.path : nil }

    private var scenarioSelection: Binding<HandoffCardScenario> {
        Binding(get: { scenario }, set: { choice in
            guard choice != scenario else { return }
            onScenario(choice)
        })
    }

    private var editionSelection: Binding<Edition> {
        Binding(get: { edition }, set: { choice in
            guard choice != edition else { return }
            resetAI()
            if choice == .ai, canUseAI {
                edition = .ai
                startAIGeneration()
            }
        })
    }

    var body: some View {
        let waitingForRepair = repairPath != nil && repairSnapshot?.projectPath != repairPath
        let rule = HandoffCardBuilder.snapshot(
            project: project,
            scenario: scenario,
            sessionLimit: sessionLimit,
            copyMode: copyMode,
            localFailure: waitingForRepair ? nil : repairSnapshot?.failure
        )
        let polished = canUseAI && edition == .ai && !aiTimedOutToRule ? aiMarkdown : nil
        let markdown = polished ?? rule.markdown

        VStack(spacing: 0) {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: FizzSpacing.grid) {
                    controls
                    aiStatus
                    if waitingForRepair {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel(FizzL10n.text("正在整理本地失败记录", "Gathering local error reports"))
                            .frame(maxWidth: .infinity, minHeight: 160)
                    } else {
                        FizzReceiptSlot(trigger: receiptTrigger) {
                            HandoffVisualCard(snapshot: rule, project: project, style: .full)
                                .scaleEffect(copiedPulse ? 0.985 : 1)
                                .animation(FizzMotion.resolved(reduceMotion, FizzMotion.tactile), value: copiedPulse)
                        }
                        markdownDisclosure(markdown)
                    }
                }
                .padding(FizzSpacing.panel)
            }
            .scrollIndicators(.hidden)

            FizzSectionDivider()
            footer(markdown)
                .disabled(waitingForRepair)
                .padding(.horizontal, FizzSpacing.panel)
                .padding(.vertical, FizzSpacing.grid)
        }
        .opacity(morphBodyOpacity)
        .onAppear(perform: armMorphFade)
        .onChange(of: handoffMorph?.flight?.token) { armMorphFade() }
        .task(id: project.path) {
            let available = await ProjectEditor.loadAvailable(for: project.path)
            guard !Task.isCancelled else { return }
            editors = available
        }
        .task(id: repairPath) {
            guard let path = repairPath else { return }
            let failure = await HandoffCardBuilder.loadLocalFailure(
                for: project, actions: actions, projectPaths: store.projects.map(\.path)
            )
            guard !Task.isCancelled else { return }
            repairSnapshot = RepairSnapshot(projectPath: path, failure: failure)
        }
        .onChange(of: scenario) {
            resetAI()
            repairSnapshot = nil
        }
        .onChange(of: canUseAI) { if !canUseAI { resetAI() } }
        .onChange(of: sessionLimit) { resetAI() }
        .onChange(of: FizzL10n.isEnglish) { resetAI() }
        .onChange(of: copyMode) { resetAI() }
        .onChange(of: project.path) { resetAI() }
        .onDisappear {
            aiTask?.cancel()
            copiedPulseTask?.cancel()
        }
    }

    /// Hidden through the first half of the peek morph, then faded in with the card.
    private var morphBodyOpacity: CGFloat {
        guard handoffMorph?.suppressesOriginFlight(for: project.path) == true else { return 1 }
        return HoverPeekHandoffMorph.secondaryOpacity(progress: morphProgress)
    }

    private func armMorphFade() {
        guard let token = handoffMorph?.flight?.token, handoffMorph?.suppressesOriginFlight(for: project.path) == true else {
            morphProgress = 1
            return
        }
        guard token != armedMorphToken else { return }
        armedMorphToken = token
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { morphProgress = 0 }
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard handoffMorph?.flight?.token == token else { return }
                withAnimation(FizzMotion.morph) { morphProgress = 1 }
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            picker(FizzL10n.text("接力场景", "Handoff type"), items: HandoffCardScenario.allCases, selection: scenarioSelection) { $0.title }
            Text(scenarioHint)
                .font(FizzTypography.caption)
                .foregroundStyle(FizzTheme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            if scenario == .resume {
                HStack(spacing: FizzSpacing.row) {
                    if canUseAI {
                        picker(FizzL10n.text("版本", "Version"), items: Edition.allCases, selection: editionSelection) { $0.title }
                            .help(FizzL10n.text("选择 AI 版会发送脱敏后的项目接力信息进行润色", "Send the redacted handoff to your AI provider for editing."))
                    }
                    picker(FizzL10n.text("对话条数", "Sessions to include"), items: [1, 3, 5], selection: $sessionLimit) {
                        FizzL10n.text("最近 \($0) 次", "Last \($0)")
                    }
                }
            }
        }
    }

    private var scenarioHint: String {
        switch scenario {
        case .resume:
            FizzL10n.text(
                "换工具接着做：带上最近目标和改动，让另一个 AI 直接继续。",
                "Resume elsewhere: carry the latest goal and changes into another AI tool."
            )
        case .fixError:
            FizzL10n.text(
                "修报错：附上可核对的失败记录，方便 AI 定位原因。",
                "Troubleshoot: include checkable failure evidence so AI can find the cause."
            )
        case .notes:
            FizzL10n.text(
                "交接说明：整理项目背景与启动方式，交给队友接手。",
                "Handoff notes: summarize the project background and run steps for a teammate."
            )
        }
    }

    private func picker<Item: Hashable>(
        _ title: String, items: [Item], selection: Binding<Item>, label: @escaping (Item) -> String
    ) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            FizzSegmentedCapsule(items: items, selection: selection, height: .compact, keyboardNavigation: true) { item, _ in
                Text(label(item)).font(FizzTypography.caption(.medium))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private var aiStatus: some View {
        if canUseAI && aiTimedOutToRule && isGeneratingAI {
            HStack(spacing: FizzSpacing.row) {
                ProgressView().controlSize(.mini)
                Text(FizzL10n.text("AI 仍在整理中，先显示规则版，不用干等…", "Showing the local version while AI finishes…"))
                    .font(FizzTypography.caption)
                    .foregroundStyle(.secondary)
            }
        } else if canUseAI && aiReadyBanner {
            HStack(spacing: FizzSpacing.row) {
                FizzIcon(.sm, symbol: "sparkles")
                Text(FizzL10n.text("AI 版已就绪", "The AI version is ready."))
                    .font(FizzTypography.caption(.medium))
                Spacer(minLength: 0)
                FizzActionButton(title: FizzL10n.text("切换查看", "Show AI Version"), height: .compact) {
                    aiTimedOutToRule = false
                    aiReadyBanner = false
                }
            }
            .padding(FizzSpacing.row)
            .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.control, style: .continuous))
        }
    }

    private func markdownDisclosure(_ markdown: String) -> some View {
        VStack(alignment: .leading, spacing: FizzSpacing.row) {
            Button {
                withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) { showsMarkdown.toggle() }
            } label: {
                HStack(spacing: FizzSpacing.row) {
                    Text(showsMarkdown
                         ? FizzL10n.text("收起 Markdown 原文", "Hide Markdown")
                         : FizzL10n.text("查看 Markdown 原文", "View Markdown"))
                        .font(FizzTypography.caption(.medium))
                    Spacer(minLength: 0)
                    FizzIcon(.xs, symbol: "chevron.right")
                        .rotationEffect(.degrees(showsMarkdown ? 90 : 0))
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .fizzKeyboardAction { withAnimation(FizzMotion.resolved(reduceMotion, FizzMotion.quick)) { showsMarkdown.toggle() } }
            .focusEffectDisabled()
            if showsMarkdown {
                Text(verbatim: markdown)
                    .font(FizzTypography.monoSmall)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(FizzSpacing.card)
                    .background(FizzTheme.recessedFill, in: RoundedRectangle(cornerRadius: FizzRadius.inset, style: .continuous))
                    .transition(.opacity)
            }
        }
    }

    private func footer(_ markdown: String) -> some View {
        HStack(spacing: FizzSpacing.row) {
            FizzActionButton(
                title: FizzL10n.text("复制并打开终端", "Copy and Open Terminal"),
                symbol: "terminal",
                height: .compact,
                prominence: .primary
            ) {
                copy(markdown) { SystemActions.openTerminal(project.path) }
            }
            Spacer(minLength: 0)
            FizzMenuButton(title: FizzL10n.text("其他复制方式", "More copy options"), symbol: "ellipsis", height: .compact) {
                Button(FizzL10n.text("只复制 Markdown", "Copy Markdown only"), systemImage: "doc.on.clipboard") {
                    copy(markdown)
                }
                Button(FizzL10n.text("复制卡片图片 PNG", "Copy card image PNG"), systemImage: "photo") {
                    let snapshot = HandoffCardBuilder.snapshot(
                        project: project, scenario: scenario, sessionLimit: sessionLimit, copyMode: copyMode,
                        localFailure: scenario == .fixError && repairSnapshot?.projectPath == project.path ? repairSnapshot?.failure : nil
                    )
                    if HandoffCardImageExporter.copyPNG(snapshot: snapshot, project: project, colorScheme: colorScheme) {
                        pulseCopiedCard()
                    }
                }
                if !editors.isEmpty {
                    Divider()
                    ForEach(editors) { editor in
                        Button(FizzL10n.text("复制并打开 \(editor.title)", "Copy and Open \(editor.title)")) {
                            copy(markdown) { SystemActions.open(project.path, in: editor) }
                        }
                    }
                }
            }
        }
    }

    private func copy(_ markdown: String, then open: () -> Void = {}) {
        let text = SecretRedactor.redact(markdown).text
        SystemActions.copy(text, feedback: nil)
        ToastCenter.shared.show(
            FizzL10n.text("接力卡已复制", "Handoff card copied"),
            symbol: "doc.on.clipboard.fill",
            tint: FizzTheme.statusSuccess,
            subtitle: FizzL10n.text("\(text.count) 字", "\(SessionSummaryText.englishCount(text.count, "character"))")
        )
        open()
        pulseCopiedCard()
    }

    private func pulseCopiedCard() {
        guard !reduceMotion else { return }
        copiedPulseTask?.cancel()
        copiedPulse = true
        copiedPulseTask = Task {
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            copiedPulse = false
        }
    }

    private func resetAI() {
        aiTask?.cancel()
        aiTask = nil
        edition = .rule
        aiMarkdown = nil
        aiReadyBanner = false
        aiTimedOutToRule = false
        isGeneratingAI = false
    }

    private func startAIGeneration() {
        guard canUseAI, edition == .ai else { return }
        isGeneratingAI = true
        aiTask = Task {
            guard !Task.isCancelled, canUseAI, edition == .ai else { return }
            let timeoutTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled, isGeneratingAI, aiMarkdown == nil else { return }
                aiTimedOutToRule = true
            }
            let generated = await withTaskCancellationHandler {
                await SummaryEngine.shared.generateHandoffMarkdown(
                    for: project, sessionLimit: sessionLimit, copyMode: copyMode
                )
            } onCancel: {
                timeoutTask.cancel()
            }
            timeoutTask.cancel()
            guard !Task.isCancelled, canUseAI, edition == .ai else { return }
            isGeneratingAI = false
            if let generated, !generated.isEmpty {
                aiMarkdown = SecretRedactor.redact(generated).text
                if aiTimedOutToRule { aiReadyBanner = true }
            } else {
                aiTimedOutToRule = true
            }
        }
    }
}

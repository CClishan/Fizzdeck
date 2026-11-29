import Foundation

enum HoverPeekTarget: Equatable, Sendable {
    case project(String)
    case activity(TimelineBlock, day: Date)

    var path: String {
        switch self {
        case .project(let path): path
        case .activity(let block, _): block.projectPath
        }
    }
}

/// Both entry points project the same indexed project. Only the caption belongs to the hovered event.
struct HoverPeekModel: Equatable, Sendable {
    let title: String
    let metadata: String
    let conversationSummary: String?
    let gitStatus: String
    let portStatus: String
    let resumeSession: SessionRecord?

    static func make(
        _ target: HoverPeekTarget, project: RepoProject, copyMode: CopyMode,
        summaries: [String: SessionAISummary], projectStatus: ProjectStatusDot = .none
    ) -> Self? {
        guard target.path == project.path else { return nil }
        let conversations = project.sessions.recentSessions.lazy.filter { $0.kind == .conversation }
        let latest = conversations.min(by: newestFirst)
        let resumable: SessionRecord?
        if let latest, canResume(latest) { resumable = latest }
        else { resumable = conversations.filter(canResume).min(by: newestFirst) }

        var caption: [String] = []
        switch target {
        case .activity(let block, let day):
            caption = [Format.monthDay(day), block.detail]
        case .project:
            if let latest { caption = [HomeDashboardModel.toolTitle(latest.tool), Format.shortDate(latest.modified)] }
            else if let date = project.recent { caption = [Format.shortDate(date)] }
            if let branch = project.branch, !branch.isEmpty { caption.append(branch) }
        }
        if projectStatus == .aiWorking { caption.append(FizzL10n.text("AI 正在工作", "AI is working")) }
        if projectStatus == .broken { caption.append(FizzL10n.text("运行或对话报错", "Run or conversation failed")) }

        let hasGit = project.branch != nil || project.lastCommit != nil || project.dirtyCount > 0 || project.ahead > 0 || project.behind > 0
        return Self(
            title: SecretRedactor.redact(project.displayName).text,
            metadata: SecretRedactor.redact(caption.joined(separator: " · ")).text,
            conversationSummary: latest.flatMap { headline($0, summaries) },
            gitStatus: project.gitLoadState == .ready && hasGit
                ? FizzCopy.projectStatusSummary(dirtyCount: project.dirtyCount, ahead: project.ahead, behind: project.behind, mode: copyMode)
                : FizzL10n.text("改动状态未知", "Change status unavailable"),
            portStatus: portStatus(for: project), resumeSession: resumable
        )
    }

    private static func newestFirst(_ a: SessionRecord, _ b: SessionRecord) -> Bool {
        a.modified == b.modified ? a.stableID < b.stableID : a.modified > b.modified
    }

    private static func canResume(_ session: SessionRecord) -> Bool {
        DetectedTool(rawValue: session.tool)?.supportsResume == true && session.resumeCommand != nil
    }

    private static func headline(_ session: SessionRecord, _ summaries: [String: SessionAISummary]) -> String? {
        if let cached = summaries[session.stableID], cached.sessionStableID == session.stableID,
           cached.fingerprint == SummaryCacheStore.sessionFingerprint(for: session), let text = clean(cached.headline) { return text }
        return session.firstUser.flatMap(clean) ?? session.lastUser.flatMap(clean)
    }

    private static func clean(_ raw: String) -> String? {
        let text = SessionSummaryText.clean(SecretRedactor.redact(raw).text)
        return text.isEmpty ? nil : text
    }

    private static func portStatus(for project: RepoProject) -> String {
        guard let port = project.run?.port, (1...65_535).contains(port) else { return project.port.badgeLabel }
        // A cached configuration may be available before the scanner has confirmed a listener.
        if project.port == .noPreview { return FizzL10n.text("预览端口 :\(port)（状态未知）", "Preview port :\(port) (status unknown)") }
        return "\(project.port.badgeLabel) · :\(port)"
    }
}

import Foundation

enum HoverPeekTarget: Equatable, Sendable {
    case project(String)
    case session(projectPath: String, sessionID: String)

    var path: String {
        switch self {
        case .project(let path): path
        case .session(let projectPath, _): projectPath
        }
    }
}

struct SessionTicket: Equatable, Sendable {
    let projectName: String
    let projectPath: String
    let sessionID: String
    let tool: String
    let model: String?
    let relativeTime: String
    let duration: String?
    let turnCount: Int?
    let question: String?
    let conclusion: String?
    let files: [String]
    let aiWorking: Bool
    let canResume: Bool
    let endedWithError: Bool
    let session: SessionRecord

    var handoffScenario: HandoffCardScenario {
        Self.handoffScenario(endedWithError: endedWithError)
    }

    var timingLine: String {
        var parts = [relativeTime]
        if let duration { parts.append(duration) }
        if let turns = turnCount {
            parts.append(FizzL10n.text("\(turns) 轮", SessionSummaryText.englishCount(turns, "turn")))
        }
        return parts.joined(separator: " · ")
    }

    static func handoffScenario(endedWithError: Bool) -> HandoffCardScenario {
        endedWithError ? .fixError : .resume
    }

    static func make(
        project: RepoProject,
        sessionID: String,
        summaries: [String: SessionAISummary] = [:],
        activeSessionIDs: Set<String> = [],
        now: Date = Date()
    ) -> SessionTicket? {
        guard let session = project.sessions.recentSessions.first(where: {
            $0.kind == .conversation && ($0.stableID == sessionID || $0.id == sessionID)
        }) else { return nil }

        let conclusion = session.endedWithError
            ? excerpt(session.lastError)
            : matchingSummary(session, summaries: summaries).flatMap { excerpt($0.blockerOrNext) }
        let duration = durationText(session)

        return SessionTicket(
            projectName: SecretRedactor.redact(project.displayName).text,
            projectPath: project.path,
            sessionID: session.stableID,
            tool: session.tool,
            model: session.model.flatMap { value in
                let text = SecretRedactor.redact(value).text
                return text.isEmpty ? nil : text
            },
            relativeTime: Format.relative(session.modified, now: now),
            duration: duration,
            turnCount: session.turnCount,
            question: excerpt(session.lastUser) ?? excerpt(session.firstUser),
            conclusion: conclusion,
            files: Array(session.touchedFiles.prefix(4)).map { SecretRedactor.redact($0).text },
            aiWorking: activeSessionIDs.contains(session.stableID),
            canResume: HoverPeekModel.canResume(session),
            endedWithError: session.endedWithError,
            session: session
        )
    }

    private static func matchingSummary(_ session: SessionRecord, summaries: [String: SessionAISummary]) -> SessionAISummary? {
        guard let cached = summaries[session.stableID],
              cached.sessionStableID == session.stableID,
              cached.fingerprint == SummaryCacheStore.sessionFingerprint(for: session) else { return nil }
        return cached
    }

    private static func durationText(_ session: SessionRecord) -> String? {
        if let minutes = session.durationMinutes, minutes > 0 {
            return FizzL10n.text("\(minutes) 分钟", "\(minutes) min")
        }
        if let seconds = session.agentTimeSeconds, seconds > 0 {
            return FizzL10n.text("\(seconds) 秒", "\(seconds) sec")
        }
        return nil
    }

    private static func excerpt(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let text = SessionSummaryText.clean(SecretRedactor.redact(raw).text)
        guard !text.isEmpty else { return nil }
        let limit = 220
        guard text.count > limit else { return text }
        return String(text.prefix(limit)) + "…"
    }
}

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
        guard case .project(let path) = target, path == project.path else { return nil }
        let conversations = project.sessions.recentSessions.lazy.filter { $0.kind == .conversation }
        let latest = conversations.min(by: newestFirst)
        let resumable: SessionRecord?
        if let latest, canResume(latest) { resumable = latest }
        else { resumable = conversations.filter(canResume).min(by: newestFirst) }

        var caption: [String] = []
        if let latest { caption = [HomeDashboardModel.toolTitle(latest.tool), Format.shortDate(latest.modified)] }
        else if let date = project.recent { caption = [Format.shortDate(date)] }
        if let branch = project.branch, !branch.isEmpty { caption.append(branch) }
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

    static func canResume(_ session: SessionRecord) -> Bool {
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

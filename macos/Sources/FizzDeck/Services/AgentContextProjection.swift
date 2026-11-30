import FizzDeckContext
import Foundation

struct AgentContextInput: Sendable {
    let root: String
    let grant: UUID
    let now: Date
    let project: RepoProject
    let localSessionsLinked: Bool
    let indexedAt: Date?
    let aiSummariesEnabled: Bool
    let cachedSummaries: [String: SessionAISummary]
    let status: ProjectContext.Status

    func snapshot(previous: ProjectContext?) -> ProjectContext {
        let previous = previous?.grant == grant ? previous : nil
        let scoped = scopedRecords()
        let fileScope = PathTools.canonical(project.path)
        let records = scoped.prefix(ProjectContext.sessionLimit).map { projectSession($0, fileScope: fileScope) }
        let truncated = scoped.count > ProjectContext.sessionLimit
        let sessions = ProjectContext.Sessions(indexedAt: localSessionsLinked ? indexedAt : nil,
                                               linked: localSessionsLinked, records: records, truncated: truncated)
        let status = ProjectContext.Status(git: status.git,
                                           doctor: status.doctor ?? previous?.status.doctor,
                                           service: status.service, protection: status.protection)
        return ProjectContext(project: root, grant: grant, snapshotAt: now, sessions: sessions, status: status)
    }

    func transcripts(scope: UUID) -> ProjectTranscripts {
        let sources = scopedRecords().prefix(ProjectContext.sessionLimit).filter {
            ProjectTranscripts.supportedAgents.contains($0.tool)
        }.prefix(ProjectTranscripts.sessionLimit)
        var inputBudget = 32 * 1024 * 1024
        var textBudget = ProjectTranscripts.projectBytes
        var sessions: [String: ProjectTranscripts.Conversation] = [:]
        for source in sources where inputBudget > 0 && textBudget > 0 {
            guard let conversation = AgentTranscriptReader.read(source, project: root, textBudget: textBudget, inputBudget: &inputBudget) else { continue }
            textBudget -= conversation.messages.reduce(0) { $0 + $1.text.utf8.count }
            sessions[reference(source)] = conversation
        }
        return .init(project: root, scope: scope, indexedAt: localSessionsLinked ? indexedAt : nil,
                     snapshotAt: now, sessions: sessions)
    }

    private func scopedRecords() -> [SessionRecord] {
        guard indexedAt != nil, localSessionsLinked else { return [] }
        var records: [SessionRecord] = []
        var seen = Set<String>()
        for session in project.sessions.recentSessions {
            guard !session.isWorkspaceSummary, let cwd = session.cwd,
                  cwd == root || cwd == project.path || ProjectContextDisk.canonical(cwd) == root,
                  seen.insert(session.stableID).inserted else { continue }
            records.append(session)
            if records.count > ProjectContext.sessionLimit { break }
        }
        return records
    }

    private func reference(_ session: SessionRecord) -> String {
        "\(session.tool):\(SummaryCacheStore.sha256Hex(root + "\u{0}" + session.stableID))"
    }

    private func projectSession(_ session: SessionRecord, fileScope: String) -> ProjectContext.Session {
        let headline: String? = if aiSummariesEnabled {
            cachedAIHeadline(for: session).flatMap { AgentContextText.excerpt($0, maxBytes: 320) }
        } else { nil }
        let opening = AgentContextText.excerpt(session.primaryIntent, maxBytes: 320)
        let summary = headline ?? opening
        let last = AgentContextText.excerpt(session.lastUser, maxBytes: 320)
        var seen = Set<String>()
        var files: [String] = []
        for raw in session.touchedFiles {
            guard let relative = PathTools.projectRelativeFile(raw, in: fileScope), relative.utf8.count <= 160,
                  relative.rangeOfCharacter(from: .controlCharacters) == nil,
                  !SecretRedactor.containsSecret(relative), seen.insert(relative).inserted else { continue }
            files.append(relative)
            if files.count == 12 { break }
        }
        return .init(ref: reference(session),
                     agent: session.tool, model: AgentContextText.excerpt(session.model, maxBytes: 80),
                     startedAt: session.startedAt, updatedAt: session.modified,
                     summary: summary, summarySource: headline != nil ? "cached_ai" : opening.map { _ in "request_excerpt" },
                     openingRequest: opening == summary ? nil : opening,
                     lastRequest: last == summary || last == opening ? nil : last,
                     error: AgentContextText.excerpt(session.lastError, maxBytes: 320),
                     endedWithError: session.endedWithError, files: files)
    }

    private func cachedAIHeadline(for session: SessionRecord) -> String? {
        let fingerprint = SummaryCacheStore.sessionFingerprint(for: session)
        if let memory = cachedSummaries[session.stableID], memory.fingerprint == fingerprint {
            return memory.isAIGenerated && memory.sourceProjectPath == root ? memory.headline : nil
        }
        let stored = SummaryCacheStore.loadSession(stableID: session.stableID, fingerprint: fingerprint)
        return stored?.isAIGenerated == true && stored?.sourceProjectPath == root ? stored?.headline : nil
    }
}

enum AgentContextText {
    // Apply redaction to the complete input before selecting a line or cutting its length.
    private static let extra = [
        #"(?is)-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----.*?(?:-----END [A-Z0-9 ]*PRIVATE KEY-----|\z)"#,
        #"(?i)(?:[A-Z][A-Z0-9+.-]*://)[^/@\s]+@[^\s<>"']+"#,
        #"(?i)\b[\w.-]*(?:secret|password|token|api[_-]?key|private[_-]?key)[\w.-]*["']?\s*[:=]\s*(?:"[^"\r\n]*"|'[^'\r\n]*'|[^\s,;}\]]+)"#,
        #"(?i)\b(?:authorization\s*[:=]\s*)?(?:bearer|basic)\s+[A-Z0-9+/_=.-]{8,}"#,
        #"(?:"(?:file://|~)?/[^"\r\n]*"|'(?:file://|~)?/[^'\r\n]*'|(?<![\w.%/:-])(?:file://|~)?/[^\s<>"'`|,;:()\[\]{}]+)"#,
    ].compactMap { try? NSRegularExpression(pattern: $0) }

    static func excerpt(_ raw: String?, maxBytes: Int) -> String? {
        guard let raw, raw.utf8.count <= 64 * 1024 else { return nil }
        let clean = extra.reduce(SecretRedactor.redact(raw).text) { text, regex in
            regex.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "[redacted]")
        }
        guard let line = clean.split(whereSeparator: \.isNewline).first(where: { !$0.allSatisfy(\.isWhitespace) }) else { return nil }
        let flat = line.split(whereSeparator: { $0.isWhitespace || $0.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) }).joined(separator: " ")
        let bounded = String(decoding: flat.utf8.prefix(maxBytes), as: UTF8.self)
        return bounded.isEmpty ? nil : bounded
    }
}

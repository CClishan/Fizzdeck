import FizzDeckContext
import Foundation

enum AgentTranscriptReader {
    private static let perSessionBytes = 256 * 1024
    private static let perSessionMessages = 1_000
    private static let sourceBytes = 8 * 1024 * 1024

    static func read(_ session: SessionRecord, project: String, home: URL = AppPaths.home,
                     textBudget: Int, inputBudget: inout Int) -> ProjectTranscripts.Conversation? {
        guard let input = session.transcriptPath, input.hasSuffix(".jsonl"), inputBudget > 0 else { return nil }
        let sourceDirectory: String
        switch session.tool {
        case "codex": sourceDirectory = ".codex/sessions"
        case "claude": sourceDirectory = ".claude/projects"
        default: return nil
        }
        guard let sourceRoot = ProjectContextDisk.canonical(home.appendingPathComponent(sourceDirectory).path),
              let file = AgentSourceFile(path: input, root: sourceRoot),
              let (data, sourceCut) = try? file.read(upTo: min(inputBudget, sourceBytes)) else { return nil }
        inputBudget -= data.count
        var lines = data.split(separator: 10)
        if sourceCut, data.last != 10, !lines.isEmpty { lines.removeLast() }
        guard !lines.isEmpty else { return nil }

        var verified = false
        var prior: (role: String, text: String, format: String)?
        var messages: [ProjectTranscripts.Message] = []
        var remaining = min(textBudget, perSessionBytes)
        var truncated = sourceCut
        var checkedPaths: [String: Bool] = [:]
        func owns(_ path: String) -> Bool {
            if let match = checkedPaths[path] { return match }
            let match = path == project || ProjectContextDisk.canonical(path) == project
            checkedPaths[path] = match
            return match
        }

        for (position, line) in lines.enumerated() {
            guard let entry = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any] else {
                if position == 0, session.tool == "codex" { return nil }
                truncated = true
                continue
            }
            let isCodex = session.tool == "codex"
            let kind = entry["type"] as? String
            let message: (role: String, text: String, format: String)?
            if isCodex {
                guard let payload = entry["payload"] as? [String: Any] else { continue }
                if position == 0 || kind == "session_meta" {
                    let id = SessionIndex.codexRolloutID(payload["id"] as? String, legacyID: payload["session_id"] as? String)
                    guard kind == "session_meta", id == session.id, let cwd = payload["cwd"] as? String, owns(cwd) else { return nil }
                    verified = true
                    continue
                }
                message = codex(kind: kind, payload: payload)
            } else {
                guard entry["isSidechain"] as? Bool != true, entry["isMeta"] as? Bool != true,
                      entry["isCompactSummary"] as? Bool != true, let role = kind, ["user", "assistant"].contains(role),
                      let payload = entry["message"] as? [String: Any], payload["role"] as? String == role,
                      let text = plainText(payload["content"], types: ["text"]) else { continue }
                guard entry["sessionId"] as? String == session.id, let cwd = entry["cwd"] as? String else {
                    truncated = true
                    continue
                }
                guard owns(cwd) else { return nil }
                verified = true
                message = (role, text, "message")
            }
            guard verified, let message, visible(message.text, role: message.role) else { continue }
            if let previous = prior, previous.role == message.role, previous.text == message.text, previous.format != message.format {
                prior = nil
                continue
            }
            prior = message
            let bytes = message.text.utf8.count
            guard messages.count < perSessionMessages, bytes <= remaining else { truncated = true; break }
            remaining -= bytes
            messages.append(.init(role: message.role, text: message.text))
        }
        guard verified, !messages.isEmpty || truncated else { return nil }
        let identity = messages.map { "\($0.role)\u{0}\($0.text.utf8.count)\u{0}\($0.text)" }.joined() + (truncated ? "+" : "-")
        return .init(revision: SummaryCacheStore.sha256Hex(identity), messages: messages, sourceTruncated: truncated)
    }

    private static func codex(kind: String?, payload: [String: Any]) -> (role: String, text: String, format: String)? {
        switch (kind, payload["type"] as? String) {
        case ("event_msg", "user_message"):
            return (payload["message"] as? String).map { ("user", $0, "event") }
        case ("event_msg", "agent_message"):
            return (payload["message"] as? String).map { ("assistant", $0, "event") }
        case ("response_item", "message"):
            guard let role = payload["role"] as? String, ["user", "assistant"].contains(role),
                  let text = plainText(payload["content"], types: ["input_text", "output_text", "text"]) else { return nil }
            return (role, text, "message")
        default: return nil
        }
    }

    private static func plainText(_ content: Any?, types: Set<String>) -> String? {
        if let text = content as? String { return text }
        let parts = (content as? [[String: Any]])?.compactMap { item -> String? in
            guard let type = item["type"] as? String, types.contains(type) else { return nil }
            return item["text"] as? String
        } ?? []
        return parts.isEmpty ? nil : parts.joined(separator: "\n")
    }

    private static func visible(_ text: String, role: String) -> Bool {
        guard !text.isEmpty else { return false }
        guard role == "user" else { return true }
        let prefixes = ["<environment_context>", "# AGENTS.md instructions for ", "<local-command-caveat>", "<local-command-stdout>"]
        return !prefixes.contains(where: { text.hasPrefix($0) })
    }
}

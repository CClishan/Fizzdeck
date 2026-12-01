import Darwin
import Foundation

/// Recap input only. This cache has no transcript path, message text, or resume command.
struct ArchivedCodexStatistics: Codable, Equatable, Sendable {
    let id: String
    let lastActivity: Date
    let model: String?
    let usage: TokenUsage?
    let prompts: Int?
    let agentSeconds: Int?
}

enum CodexArchiveIndex {
    static let relativeRoot = ".codex/archived_sessions"

    private struct Stamp: Codable, Equatable {
        let inode: UInt64
        let seconds: Int
        let nanos: Int
        let size: Int64

        init?(_ info: stat) {
            guard info.st_mode & S_IFMT == S_IFREG else { return nil }
            inode = info.st_ino
            seconds = info.st_mtimespec.tv_sec
            nanos = info.st_mtimespec.tv_nsec
            size = info.st_size
        }

        init?(_ file: URL) {
            var info = stat()
            guard lstat(file.path, &info) == 0 else { return nil }
            self.init(info)
        }
    }

    private struct Entry: Codable, Equatable {
        let stamp: Stamp
        let cwd: String
        let stats: ArchivedCodexStatistics
        let usesCodexRolloutID: Bool?
        var checkedModelAliases: Bool? = nil
    }

    static func build(
        projectPaths: [String], homeDirectory: URL = AppPaths.home, cacheFile: URL? = AppPaths.codexArchiveCacheFile
    ) -> [String: [ArchivedCodexStatistics]]? {
        let paths = Dictionary(projectPaths.sorted().map { (PathTools.canonical($0), $0) }, uniquingKeysWith: { first, _ in first })
        guard !paths.isEmpty else { return [:] }
        let root = homeDirectory.appendingPathComponent(relativeRoot, isDirectory: true)
        let files: [URL]
        do {
            files = try FileTools.manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            files = []
        } catch { return nil }

        let decoder = JSONDecoder()
        let previous = cacheFile.flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? decoder.decode([String: Entry].self, from: $0) } ?? [:]
        let ignoredPath = homeDirectory.appendingPathComponent(".repodeck/llm-workdir", isDirectory: true)
        var entries: [String: Entry] = [:]
        var unique: [String: Entry] = [:]
        for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard !Task.isCancelled else { return nil }
            let name = file.lastPathComponent
            guard name.hasPrefix("rollout-"), file.pathExtension == "jsonl", let stamp = Stamp(file) else { continue }
            let cached = previous[name].flatMap { $0.stamp == stamp && paths[$0.cwd] != nil ? $0 : nil }
            let needsModelCheck = cached.map { $0.stats.model == nil && $0.stats.usage != nil && $0.checkedModelAliases != true } == true
            let entry: Entry
            if let cached, cached.usesCodexRolloutID == true, !needsModelCheck {
                entry = cached
            } else {
                guard let parsed = read(file, stamp: stamp, decoder: decoder, reusing: needsModelCheck ? nil : cached, includesCWD: {
                    paths[$0] != nil && !SessionIndex.isInternalLLMWorkdir($0, excludedCwd: ignoredPath)
                }) else { continue }
                entry = parsed
            }
            entries[name] = entry
            if let old = unique[entry.stats.id]?.stats {
                if old.lastActivity > entry.stats.lastActivity { continue }
                if old.lastActivity == entry.stats.lastActivity,
                   (old.usage?.totalTokens ?? 0) >= (entry.stats.usage?.totalTokens ?? 0) { continue }
            }
            unique[entry.stats.id] = entry
        }
        guard !Task.isCancelled else { return nil }
        if entries != previous, let cacheFile, let data = try? JSONEncoder().encode(entries) {
            try? FileTools.manager.createDirectory(at: cacheFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            if (try? data.write(to: cacheFile, options: .atomic)) != nil {
                try? FileTools.manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: cacheFile.path)
            }
        }
        var result: [String: [ArchivedCodexStatistics]] = [:]
        for entry in unique.values.sorted(by: { $0.stats.id < $1.stats.id }) {
            if let path = paths[entry.cwd] { result[path, default: []].append(entry.stats) }
        }
        return result
    }

    private struct Event: Decodable {
        let type: String
        let timestamp: String?
        let payload: Payload?

        private enum CodingKeys: CodingKey { case type, timestamp, payload }

        init(from decoder: Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            type = try fields.decode(String.self, forKey: .type)
            timestamp = try fields.decodeIfPresent(String.self, forKey: .timestamp)
            if type == "session_meta" || type == "turn_context" || type == "event_msg" {
                payload = try? fields.decode(Payload.self, forKey: .payload)
            } else { payload = nil }
        }
    }

    private struct Payload: Decodable {
        let id: String?, sessionId: String?, cwd: String?, timestamp: String?
        let type: String?, model: String?, turnId: String?
        let startedAt: Int?, completedAt: Int?, durationMs: Int?
        let info: UsageInfo?

        struct UsageInfo: Decodable { let totalTokenUsage: Usage? }
    }

    private struct Usage: Decodable {
        let inputTokens: Int?, cachedInputTokens: Int?, cacheWriteInputTokens: Int?
        let outputTokens: Int?, reasoningOutputTokens: Int?, totalTokens: Int?

        var value: TokenUsage? {
            let input = inputTokens ?? 0, output = outputTokens ?? 0
            let (sum, overflow) = input.addingReportingOverflow(output)
            let total = totalTokens ?? 0
            guard input >= 0, output >= 0, !overflow, total >= 0, total > 0 || sum > 0 else { return nil }
            return TokenUsage(inputTokens: input, cachedInputTokens: max(0, cachedInputTokens ?? 0),
                              cacheWriteInputTokens: max(0, cacheWriteInputTokens ?? 0), outputTokens: output,
                              reasoningOutputTokens: max(0, reasoningOutputTokens ?? 0), totalTokens: total == 0 ? sum : total)
        }
    }

    private static func read(_ file: URL, stamp: Stamp, decoder: JSONDecoder,
                             reusing cached: Entry?, includesCWD: (String) -> Bool) -> Entry? {
        let fd = open(file.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { return nil }
        guard let stream = fdopen(fd, "r") else { close(fd); return nil }
        var line: UnsafeMutablePointer<CChar>?
        var capacity = 0
        defer { free(line); fclose(stream) }
        var opened = stat()
        guard fstat(fd, &opened) == 0, Stamp(opened) == stamp else { return nil }

        decoder.keyDecodingStrategy = .convertFromSnakeCase
        var bytesRead = 0
        func next() -> (event: Event?, count: Int)? {
            let count = getline(&line, &capacity, stream)
            guard count > 0, let line else { return nil }
            bytesRead += count
            // Borrow the line only for this decode. Message bodies are never decoded into strings.
            let data = Data(bytesNoCopy: UnsafeMutableRawPointer(line), count: count, deallocator: .none)
            return (try? decoder.decode(Event.self, from: data), count)
        }

        guard let meta = next()?.event, meta.type == "session_meta", let payload = meta.payload,
              let id = SessionIndex.codexRolloutID(payload.id, legacyID: payload.sessionId), id.utf8.count <= 128,
              let raw = payload.cwd, raw.hasPrefix("/"), !raw.utf8.contains(0) else { return nil }
        let cwd = PathTools.canonical(raw)
        guard includesCWD(cwd) else { return nil }
        if let cached {
            guard Stamp(file) == stamp else { return nil }
            let stats = cached.stats
            return Entry(stamp: stamp, cwd: cwd, stats: .init(id: id, lastActivity: stats.lastActivity, model: stats.model,
                         usage: stats.usage, prompts: stats.prompts, agentSeconds: stats.agentSeconds), usesCodexRolloutID: true,
                         checkedModelAliases: cached.checkedModelAliases)
        }

        let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        let plain = Date.ISO8601FormatStyle()
        func date(_ raw: String?) -> Date? {
            guard let raw else { return nil }
            return (try? fractional.parse(raw)) ?? (try? plain.parse(raw))
        }
        func milliseconds(_ seconds: Int?) -> Int? {
            guard let seconds, seconds > 0, seconds <= Int.max / 1_000 else { return nil }
            return seconds * 1_000
        }

        var lastActivity: Date?
        var models = Set<String>()
        var usage: TokenUsage?
        var prompts = 0
        var time = SessionLogMetrics.AgentTime()
        var openTurns: [String: Int] = [:]
        var endedTurns = Set<String>()
        while !Task.isCancelled, bytesRead < stamp.size, let line = next() {
            guard let event = line.event, event.type != "session_meta" else { continue }
            let timestamp = date(event.timestamp)
            if let timestamp { lastActivity = max(lastActivity ?? timestamp, timestamp) }
            guard let eventPayload = event.payload else { continue }
            if event.type == "turn_context", let model = eventPayload.model, !model.isEmpty, model.utf8.count <= 256 {
                models.insert(model)
            } else if event.type == "event_msg" {
                switch eventPayload.type {
                case "user_message": prompts += 1
                case "token_count":
                    // total_token_usage is cumulative. Never add the intermediate snapshots.
                    if let current = eventPayload.info?.totalTokenUsage?.value { usage = current }
                case "task_started", "turn_started":
                    if let id = eventPayload.turnId {
                        openTurns[id] = milliseconds(eventPayload.startedAt) ?? timestamp.flatMap { Int(exactly: ($0.timeIntervalSince1970 * 1_000).rounded()) }
                    }
                case "task_complete", "turn_complete", "turn_aborted":
                    guard let id = eventPayload.turnId, endedTurns.insert(id).inserted else { continue }
                    let started = openTurns.removeValue(forKey: id)
                    let end = milliseconds(eventPayload.completedAt) ?? timestamp.flatMap { Int(exactly: ($0.timeIntervalSince1970 * 1_000).rounded()) }
                    if let duration = eventPayload.durationMs, duration >= 0 {
                        if let end, end > duration { time.add(start: end - duration, end: end) }
                        else { time.add(milliseconds: duration) }
                    } else if let start = milliseconds(eventPayload.startedAt) ?? started, let end { time.add(start: start, end: end) }
                default: break
                }
            }
        }
        guard !Task.isCancelled, bytesRead == stamp.size, Stamp(file) == stamp,
              let lastActivity = lastActivity ?? date(meta.timestamp) ?? date(payload.timestamp) else { return nil }
        return Entry(stamp: stamp, cwd: cwd, stats: .init(id: id, lastActivity: lastActivity,
                     model: PricingCatalog.singleRecordedModel(models), usage: usage, prompts: prompts > 0 ? prompts : nil,
                     agentSeconds: time.seconds), usesCodexRolloutID: true, checkedModelAliases: true)
    }
}

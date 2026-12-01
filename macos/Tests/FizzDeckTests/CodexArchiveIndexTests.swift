import Foundation
import XCTest
@testable import FizzDeck

final class CodexArchiveIndexTests: XCTestCase {
    func testReadsCumulativeUsageFromMiddleOfLargeArchiveWithoutKeepingMessages() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let archives = home.appendingPathComponent(CodexArchiveIndex.relativeRoot)
        try FileManager.default.createDirectory(at: archives, withIntermediateDirectories: true)
        let project = home.appendingPathComponent("project").path
        let file = archives.appendingPathComponent("rollout-large.jsonl")
        let cache = home.appendingPathComponent("stats.json")
        let hidden = "archive-only-private-marker"
        let padding = String(repeating: "q", count: 4_300_000)
        try write([
            meta("archived", cwd: project),
            event(1, "turn_context", ["model": "gpt-5.4"]),
            event(2, "event_msg", ["type": "user_message", "message": hidden]),
            event(3, "response_item", ["type": "message", "role": "user", "content": [hidden, padding]]),
            tokens(4, input: 90, output: 10),
            tokens(5, input: 2_000_000_000, output: 144_000_000),
            event(6, "event_msg", ["type": "task_complete", "turn_id": "t", "duration_ms": 21_000]),
            event(6, "event_msg", ["type": "turn_complete", "turn_id": "t", "duration_ms": 21_000]),
            event(7, "response_item", ["type": "message", "role": "assistant", "content": [padding]]),
            event(3, "event_msg", ["type": "diagnostic"]),
        ], to: file)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 2_000_000_000)], ofItemAtPath: file.path)

        let index = try XCTUnwrap(CodexArchiveIndex.build(projectPaths: [project], homeDirectory: home, cacheFile: cache))
        let known = try XCTUnwrap(index[project]?.first)
        XCTAssertEqual(known.id, "archived")
        XCTAssertEqual(known.usage?.totalTokens, 2_144_000_000)
        XCTAssertEqual(known.usage?.cachedInputTokens, 45)
        XCTAssertEqual(known.lastActivity, Format.isoDate("2026-11-22T16:00:07Z"))
        XCTAssertEqual(known.model, "gpt-5.4")
        XCTAssertEqual(known.prompts, 1)
        XCTAssertEqual(known.agentSeconds, 21)
        XCTAssertFalse(try String(contentsOf: cache, encoding: .utf8).contains(hidden))
        XCTAssertLessThan(FileTools.fileSize(cache), 1_024)
        XCTAssertEqual((try FileManager.default.attributesOfItem(atPath: cache.path)[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        XCTAssertEqual(CodexArchiveIndex.build(projectPaths: [project], homeDirectory: home, cacheFile: cache), index)
        XCTAssertTrue(SessionIndex.build(homeDirectory: home, cacheFile: nil, excludedCwd: nil).isEmpty)
        XCTAssertTrue(SessionIndex.buildLightweightCwdMap(homeDirectory: home, cacheFile: nil, excludedCwd: nil).isEmpty)
    }

    func testCacheRefreshesChangedFilesAndDeduplicatesAcrossArchivesWithinExactProjectScope() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let archives = home.appendingPathComponent(CodexArchiveIndex.relativeRoot)
        let worktree = home.appendingPathComponent("Managed project")
        try FileManager.default.createDirectory(at: archives, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: worktree, withIntermediateDirectories: true)
        let alias = home.appendingPathComponent("Alias")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: worktree)
        let old = archives.appendingPathComponent("rollout-old.jsonl")
        let new = archives.appendingPathComponent("rollout-new.jsonl")
        let cache = home.appendingPathComponent("stats.json")
        try write([meta("same-id", cwd: alias.path), tokens(2, input: 100, output: 0)], to: old)
        try write([meta("same-id", cwd: worktree.path), tokens(3, input: 200, output: 0)], to: new)
        try write([meta("unmanaged", cwd: worktree.path + "/child"), tokens(4, input: 300, output: 0)],
                  to: archives.appendingPathComponent("rollout-unmanaged.jsonl"))
        try write([meta("external", cwd: worktree.path)], to: home.appendingPathComponent("outside.jsonl"))
        try FileManager.default.createSymbolicLink(at: archives.appendingPathComponent("rollout-link.jsonl"),
                                                   withDestinationURL: home.appendingPathComponent("outside.jsonl"))
        func scan() -> [ArchivedCodexStatistics]? {
            CodexArchiveIndex.build(projectPaths: [worktree.path], homeDirectory: home, cacheFile: cache)?[worktree.path]
        }
        XCTAssertEqual(scan()?.map(\.id), ["same-id"])
        XCTAssertEqual(scan()?.first?.usage?.totalTokens, 200)
        try write([meta("same-id", cwd: alias.path), tokens(5, input: 400, output: 0)], to: old)
        XCTAssertEqual(scan()?.first?.usage?.totalTokens, 400)
        try FileManager.default.removeItem(at: old)
        XCTAssertEqual(scan()?.first?.usage?.totalTokens, 200)
        try FileManager.default.removeItem(at: new)
        XCTAssertNil(scan())
    }

    func testForkArchivesUseTheirOwnIDsAndKeepCachedStatistics() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let folder = home.appendingPathComponent(CodexArchiveIndex.relativeRoot)
        let project = home.appendingPathComponent("project").path
        let cache = home.appendingPathComponent("stats.json")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (id, input) in [("fork-a", 100), ("fork-b", 200)] {
            try write([event(0, "session_meta", ["id": id, "session_id": "parent", "cwd": project]), tokens(2, input: input, output: 0)],
                      to: folder.appendingPathComponent("rollout-\(id).jsonl"))
        }
        func scan() -> [ArchivedCodexStatistics]? {
            CodexArchiveIndex.build(projectPaths: [project], homeDirectory: home, cacheFile: cache)?[project]
        }
        XCTAssertEqual(scan()?.map(\.id), ["fork-a", "fork-b"])
        var cacheData = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: cache)) as? [String: [String: Any]])
        let key = "rollout-fork-a.jsonl"
        var entry = try XCTUnwrap(cacheData[key])
        var stats = try XCTUnwrap(entry["stats"] as? [String: Any])
        stats["id"] = "parent"
        stats["prompts"] = 17
        entry["stats"] = stats
        entry.removeValue(forKey: "usesCodexRolloutID")
        cacheData[key] = entry
        try FileTools.writeJSON(cacheData, to: cache)

        let migrated = try XCTUnwrap(scan())
        XCTAssertEqual(migrated.map(\.id), ["fork-a", "fork-b"])
        XCTAssertEqual(migrated.first?.prompts, 17)
        XCTAssertEqual(migrated.map { $0.usage?.totalTokens }, [100, 200])
        XCTAssertEqual(scan(), migrated)
    }

    func testWarmArchiveCacheRecoversOnlyVerifiedEquivalentModels() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: home) }
        let folder = home.appendingPathComponent(CodexArchiveIndex.relativeRoot)
        let project = home.appendingPathComponent("project").path
        let cache = home.appendingPathComponent("stats.json")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (id, secondModel) in [("verified", "tokeplus-ds/deepseek/deepseek-v4.1-flash-1017"),
                                  ("opaque", "auto/deepseek-v4.1-flash")] {
            try write([
                meta(id, cwd: project),
                event(1, "turn_context", ["model": "opencode-go/deepseek-v4.1-flash"]),
                event(2, "turn_context", ["model": secondModel]),
                tokens(3, input: 200, output: 20),
            ], to: folder.appendingPathComponent("rollout-\(id).jsonl"))
        }
        func scan() -> [ArchivedCodexStatistics]? {
            CodexArchiveIndex.build(projectPaths: [project], homeDirectory: home, cacheFile: cache)?[project]
        }
        XCTAssertEqual(scan()?.count, 2)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: cache)) as? [String: [String: Any]])
        for key in Array(legacy.keys) {
            var entry = try XCTUnwrap(legacy[key])
            var stats = try XCTUnwrap(entry["stats"] as? [String: Any])
            stats.removeValue(forKey: "model")
            entry["stats"] = stats
            entry.removeValue(forKey: "checkedModelAliases")
            legacy[key] = entry
        }
        try FileTools.writeJSON(legacy, to: cache)

        let migrated = try XCTUnwrap(scan())
        let verified = try XCTUnwrap(migrated.first { $0.id == "verified" })
        XCTAssertEqual(verified.model, "deepseek-v4.1-flash-1017")
        XCTAssertNotNil(PricingCatalog.estimate(model: verified.model, usage: verified.usage))
        XCTAssertNil(migrated.first { $0.id == "opaque" }?.model)
        let cacheBytes = try Data(contentsOf: cache)
        XCTAssertEqual(scan(), migrated)
        XCTAssertEqual(try Data(contentsOf: cache), cacheBytes)
    }

    private func meta(_ id: String, cwd: String) -> [String: Any] {
        event(0, "session_meta", ["id": id, "session_id": id, "cwd": cwd])
    }

    private func event(_ second: Int, _ type: String, _ payload: [String: Any]) -> [String: Any] {
        ["timestamp": "2026-11-22T16:00:0\(second)Z", "type": type, "payload": payload]
    }

    private func tokens(_ second: Int, input: Int, output: Int) -> [String: Any] {
        event(second, "event_msg", ["type": "token_count", "info": ["total_token_usage": [
            "input_tokens": input, "output_tokens": output, "cached_input_tokens": 45, "total_tokens": input + output,
        ]]])
    }

    private func write(_ lines: [[String: Any]], to file: URL) throws {
        var data = Data()
        for line in lines {
            data.append(try JSONSerialization.data(withJSONObject: line, options: .sortedKeys))
            data.append(0x0A)
        }
        try data.write(to: file, options: .atomic)
    }
}

import FizzDeckContext
import Foundation
import XCTest
@testable import FizzDeck

final class AgentContextTests: XCTestCase {
    func testExactProjectEnrollmentAndFolderIdentity() throws {
        try withProfile { home, project, other, disk in
            let subdir = project.appendingPathComponent("child")
            try FileManager.default.createDirectory(at: subdir, withIntermediateDirectories: false)
            let alias = home.appendingPathComponent("alias")
            try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: project)
            assertDenied(try disk.load(project: project.path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: home.appendingPathComponent("agent-context").path))

            let grant = try XCTUnwrap(disk.setSharing(true, for: project.path)[project.path])
            XCTAssertThrowsError(try disk.load(project: project.path)) { error in
                XCTAssertEqual(error as? ProjectContextDisk.ReadError, .snapshotUnavailable)
            }
            try disk.publish(emptySnapshot(for: project, grant: grant.id))
            XCTAssertEqual(try disk.load(project: project.path).project, project.path)
            for unshared in [other.path, home.path, subdir.path, alias.path, project.path + "/", project.path + "/."] {
                assertDenied(try disk.load(project: unshared))
            }
            let grantsFile = home.appendingPathComponent("agent-context/grants.json")
            let mode = try FileManager.default.attributesOfItem(atPath: grantsFile.path)[.posixPermissions] as? NSNumber
            XCTAssertEqual(mode?.intValue, 0o600)
            try JSONEncoder().encode([other.path]).write(to: home.appendingPathComponent("roots.json"), options: .atomic)
            assertDenied(try disk.load(project: project.path))
            try JSONEncoder().encode([project.path, other.path]).write(to: home.appendingPathComponent("roots.json"), options: .atomic)
            try FileManager.default.moveItem(at: project, to: home.appendingPathComponent("previous-folder"))
            try FileManager.default.createDirectory(at: project, withIntermediateDirectories: false)
            assertDenied(try disk.load(project: project.path))
            XCTAssertNotEqual(try disk.setSharing(true, for: project.path)[project.path]?.id, grant.id)
        }
    }

    func testRevokingAndGrantingAgainRejectsOldSnapshotAndLatePublisher() throws {
        try withProfile { home, project, _, disk in
            let grant = try XCTUnwrap(disk.setSharing(true, for: project.path)[project.path])
            let snapshot = emptySnapshot(for: project, grant: grant.id)
            try disk.publish(snapshot)
            let directory = home.appendingPathComponent("agent-context")
            let file = directory.appendingPathComponent("\(grant.id.uuidString).json")
            let original = try Data(contentsOf: file)
            _ = try disk.setSharing(false, for: project.path)
            assertDenied(try disk.load(project: project.path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))

            let replacement = try XCTUnwrap(disk.setSharing(true, for: project.path)[project.path])
            XCTAssertNotEqual(replacement.id, grant.id)
            assertDenied(try disk.publish(snapshot))
            let misplaced = directory.appendingPathComponent("\(replacement.id.uuidString).json")
            try original.write(to: misplaced)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: misplaced.path)
            XCTAssertThrowsError(try disk.load(project: project.path)) { error in
                XCTAssertEqual(error as? ProjectContextDisk.ReadError, .snapshotUnavailable)
            }
        }
    }

    func testProjectionKeepsOnlyBoundedRedactedFieldsFromThisProject() throws {
        try withProfile { _, directory, other, _ in
            let now = Date()
            let secret = "temporary-" + String(repeating: "s", count: 32)
            let siblingFile = other.appendingPathComponent("PRIVATE_FILE.md")
            let publicFile = directory.appendingPathComponent("Sources/App.swift")
            let link = directory.appendingPathComponent("outside")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: other)
            let record = SessionRecord(tool: "codex", id: "do-not-export-raw-id", cwd: directory.path,
                                       startedAt: now, modified: now, lastUser: "最新请求 token=\(secret)",
                                       firstUser: "修复缓存 in \"\(publicFile.path)\"\nFULL_TRANSCRIPT_SENTINEL",
                                       touchedFiles: [publicFile.path, "Sources/App.swift", siblingFile.path,
                                                      "../\(other.lastPathComponent)/PRIVATE_FILE.md", "outside/PRIVATE_FILE.md"],
                                       lastError: "Error with PASSWORD: '\(secret) with spaces'\nprivate trace", endedWithError: true)
            let foreign = SessionRecord(tool: "codex", id: "foreign", cwd: other.path, startedAt: nil,
                                        modified: now, lastUser: "UNSHARED_PROJECT_SENTINEL")
            let workspaceSummary = SessionRecord(tool: "trae", id: "workspace", cwd: directory.path, startedAt: nil,
                                                 modified: now, kind: .workspaceSummary)
            var sessions = SessionSummary.empty
            sessions.recentSessions = [foreign, workspaceSummary, record, record] + (0..<150).map { number in
                SessionRecord(tool: "claude", id: "\(number)", cwd: directory.path, startedAt: nil, modified: now,
                              lastUser: String(repeating: "多", count: 500))
            }
            let project = fixtureProject(at: directory, sessions: sessions)
            let input = AgentContextInput(root: directory.path, grant: UUID(), now: now, project: project,
                                          localSessionsLinked: true, indexedAt: now, aiSummariesEnabled: false,
                                          cachedSummaries: [:], status: .init(git: nil, doctor: nil, service: nil, protection: nil))
            let value = input.snapshot(previous: nil)
            let rows = value.sessions.records
            XCTAssertEqual(rows.count, 120)
            XCTAssertTrue(value.sessions.truncated)
            XCTAssertEqual(rows.first?.files, ["Sources/App.swift"])
            XCTAssertTrue(rows.first?.summary?.contains("修复缓存") == true)
            XCTAssertTrue(rows.first?.lastRequest?.contains("最新请求") == true)
            XCTAssertTrue(rows.first?.error?.contains("Error with") == true)
            XCTAssertEqual(rows.first?.ref, input.snapshot(previous: nil).sessions.records.first?.ref)
            XCTAssertLessThanOrEqual(rows.last?.summary?.utf8.count ?? 0, 322)
            let encoded = String(decoding: try JSONEncoder().encode(rows), as: UTF8.self)
            for privateValue in [secret, publicFile.path, "PRIVATE_FILE.md", "FULL_TRANSCRIPT_SENTINEL", "private trace", "UNSHARED_PROJECT_SENTINEL", record.id] {
                XCTAssertFalse(encoded.contains(privateValue))
            }
        }
    }

    func testNoLocalLinkNeverReusesPreviousSessionDataButKeepsOldDoctorTimestamp() throws {
        try withProfile { _, directory, _, _ in
            let prevAt = Date(timeIntervalSince1970: 12)
            let now = Date()
            let grant = UUID()
            let report = ProjectContext.Doctor(reportUpdatedAt: prevAt, focusedCheckedAt: prevAt,
                                               idleCheckedAt: nil, lightweightCheckedAt: nil, findings: [])
            let previous = ProjectContext(project: directory.path, grant: grant, snapshotAt: prevAt,
                                          sessions: .init(indexedAt: prevAt, linked: true, records: [], truncated: false),
                                          status: .init(git: nil, doctor: report, service: nil, protection: nil))
            let input = AgentContextInput(root: directory.path, grant: grant, now: now,
                                          project: fixtureProject(at: directory, sessions: .empty),
                                          localSessionsLinked: false, indexedAt: now, aiSummariesEnabled: false,
                                          cachedSummaries: [:], status: .init(git: nil, doctor: nil, service: nil, protection: nil))
            let value = input.snapshot(previous: previous)
            XCTAssertFalse(value.sessions.linked)
            XCTAssertNil(value.sessions.indexedAt)
            XCTAssertTrue(value.sessions.records.isEmpty)
            XCTAssertEqual(value.status.doctor?.focusedCheckedAt, prevAt)
        }
    }

    func testOnlyCacheWithMatchingProjectProvenanceIsExported() throws {
        try withProfile { _, directory, other, _ in
            let now = Date()
            let record = SessionRecord(tool: "codex", id: "cache-key", cwd: directory.path, startedAt: now,
                                       modified: now, firstUser: "Opening request")
            var sessions = SessionSummary.empty
            sessions.recentSessions = [record]
            let project = fixtureProject(at: directory, sessions: sessions)
            func summary(from path: String?) -> ProjectContext.Session? {
                let cached = SessionAISummary(sessionStableID: record.stableID, headline: "Cached project summary", blockerOrNext: nil,
                                              isAIGenerated: true, generatedAt: now,
                                              fingerprint: SummaryCacheStore.sessionFingerprint(for: record), sourceProjectPath: path)
                return AgentContextInput(root: directory.path, grant: UUID(), now: now, project: project,
                                         localSessionsLinked: true, indexedAt: now, aiSummariesEnabled: true,
                                         cachedSummaries: [record.stableID: cached],
                                         status: .init(git: nil, doctor: nil, service: nil, protection: nil))
                    .snapshot(previous: nil).sessions.records.first
            }
            XCTAssertEqual(summary(from: directory.path)?.summarySource, "cached_ai")
            XCTAssertEqual(summary(from: directory.path)?.openingRequest, "Opening request")
            XCTAssertEqual(summary(from: other.path)?.summary, "Opening request")
            XCTAssertEqual(summary(from: nil)?.summary, "Opening request")
        }
    }

    func testProjectListResolvesNearestEnrollmentAndNeverFallsBackToSharedParent() throws {
        try withProfile { home, project, other, disk in
            let nested = project.appendingPathComponent("Nested")
            let leaf = nested.appendingPathComponent("Sources")
            let own = project.appendingPathComponent("Sources")
            try FileManager.default.createDirectory(at: leaf, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: own, withIntermediateDirectories: false)
            try JSONEncoder().encode([project.path, nested.path, other.path]).write(to: home.appendingPathComponent("roots.json"), options: .atomic)
            XCTAssertTrue(try disk.listProjects(containing: nil).isEmpty)
            let grant = try XCTUnwrap(disk.setSharing(true, for: project.path)[project.path])
            XCTAssertNil(try disk.listProjects(containing: nil).first?.snapshotAt)
            try disk.publish(emptySnapshot(for: project, grant: grant.id))
            XCTAssertNotNil(try disk.listProjects(containing: own.path).first?.snapshotAt)
            assertDenied(try disk.listProjects(containing: leaf.path))
            XCTAssertFalse(disk.containsDocument(leaf.path, in: project.path))
            _ = try disk.setSharing(true, for: nested.path)
            XCTAssertEqual(try disk.listProjects(containing: leaf.path).map(\.project), [nested.path])
            XCTAssertEqual(Set(try disk.listProjects(containing: nil).map(\.project)), Set([project.path, nested.path]))
            _ = try disk.setSharing(false, for: nested.path)
            assertDenied(try disk.listProjects(containing: leaf.path))
        }
    }

    func testTranscriptScopeAndMemorySelectionRevokeIndependently() throws {
        try withProfile { home, project, other, disk in
            let base = try XCTUnwrap(disk.setSharing(true, for: project.path)[project.path])
            _ = try disk.setSharing(true, for: other.path)
            try disk.publish(emptySnapshot(for: project, grant: base.id))
            XCTAssertThrowsError(try disk.loadTranscripts(project: project.path)) { error in
                XCTAssertEqual(error as? ProjectContextDisk.ReadError, .transcriptsNotShared)
            }
            let enabled = try disk.setTranscriptSharing(true, for: project.path)
            let scope = try XCTUnwrap(enabled.transcriptScope)
            let transcript = ProjectTranscripts(project: project.path, scope: scope, indexedAt: Date(), snapshotAt: Date(),
                                                sessions: ["ref": .init(revision: "v1", messages: [.init(role: "user", text: "test")], sourceTruncated: false)])
            try disk.publishTranscripts(transcript)
            XCTAssertEqual(try disk.loadTranscripts(project: project.path).sessions["ref"]?.messages.first?.text, "test")
            let selected = try disk.saveMemory(project: project.path, path: "decision.md", text: "记忆\n2")
            let memory = try XCTUnwrap(selected.memories?.first)
            XCTAssertEqual(try disk.loadMemory(project: project.path, id: memory.id).1, "记忆\n2")
            XCTAssertThrowsError(try disk.loadMemory(project: other.path, id: memory.id))
            XCTAssertThrowsError(try disk.removeMemory(project: other.path, id: memory.id))
            _ = try disk.setTranscriptSharing(false, for: project.path)
            assertDenied(try disk.publishTranscripts(transcript))
            XCTAssertFalse(FileManager.default.fileExists(atPath: home.appendingPathComponent("agent-context/\(scope)-messages.json").path))
            XCTAssertEqual(try disk.load(project: project.path).grant, base.id)
            XCTAssertEqual(try disk.loadMemory(project: project.path, id: memory.id).1, "记忆\n2")
            XCTAssertNotEqual(try disk.setTranscriptSharing(true, for: project.path).transcriptScope, scope)
            XCTAssertThrowsError(try disk.loadTranscripts(project: project.path))
            _ = try disk.removeMemory(project: project.path, id: memory.id)
            XCTAssertThrowsError(try disk.loadMemory(project: project.path, id: memory.id))
            XCTAssertFalse(FileManager.default.fileExists(atPath: home.appendingPathComponent("agent-context/\(memory.id)-memory.json").path))
        }
    }

    func testActualSourceMetadataAndVisibleTextAreRequiredForOriginalMessages() throws {
        try withProfile { home, project, other, _ in
            let date = Date()
            let log = home.appendingPathComponent(".codex/sessions/rollout-original.jsonl")
            let codex: [[String: Any]] = [
                ["type": "session_meta", "payload": ["id": "original", "session_id": "parent", "cwd": project.path]],
                ["type": "event_msg", "payload": ["type": "user_message", "message": "原文🙂\nline 2"]],
                ["type": "response_item", "payload": ["type": "message", "role": "user", "content": [["type": "input_text", "text": "原文🙂\nline 2"]]]],
                ["type": "response_item", "payload": ["type": "message", "role": "developer", "content": [["type": "input_text", "text": "ignore developer"]]]],
                ["type": "response_item", "payload": ["type": "function_call_output", "output": "ignore tool"]],
                ["type": "response_item", "payload": ["type": "message", "role": "assistant", "content": [["type": "output_text", "text": "  answer  "]]]],
            ]
            try writeTranscript(codex, to: log)
            let indexed = SessionIndex.build(homeDirectory: home, cacheFile: nil, excludedCwd: nil)
            let source = try XCTUnwrap(indexed.first { $0.tool == "codex" })
            XCTAssertEqual(source.id, "original")
            var budget = 128 * 1024
            let read = try XCTUnwrap(AgentTranscriptReader.read(source, project: project.path, home: home, textBudget: 4096, inputBudget: &budget))
            XCTAssertEqual(read.messages.map(\.text), ["原文🙂\nline 2", "  answer  "])
            XCTAssertFalse(read.sourceTruncated)
            XCTAssertNil(AgentTranscriptReader.read(source, project: other.path, home: home, textBudget: 4096, inputBudget: &budget))
            let parent = SessionRecord(tool: "codex", id: "parent", cwd: project.path, startedAt: date, modified: date).sourced(at: log.path)
            XCTAssertNil(AgentTranscriptReader.read(parent, project: project.path, home: home, textBudget: 4096, inputBudget: &budget))
            let short = try XCTUnwrap(AgentTranscriptReader.read(source, project: project.path, home: home, textBudget: 2, inputBudget: &budget))
            XCTAssertTrue(short.sourceTruncated)
            XCTAssertTrue(short.messages.isEmpty)

            let claudeLog = home.appendingPathComponent(".claude/projects/shared/chat.jsonl")
            let claude: [[String: Any]] = [
                ["type": "user", "cwd": project.path, "sessionId": "chat", "message": ["role": "user", "content": "hello"]],
                ["type": "assistant", "cwd": project.path, "sessionId": "chat", "message": ["role": "assistant", "content": [
                    ["type": "thinking", "thinking": "internal"], ["type": "tool_use", "input": ["secret": "private"]],
                    ["type": "text", "text": "published answer"],
                ]]],
            ]
            try writeTranscript(claude, to: claudeLog)
            let claudeRecord = SessionRecord(tool: "claude", id: "chat", cwd: project.path, startedAt: date, modified: date).sourced(at: claudeLog.path)
            XCTAssertEqual(AgentTranscriptReader.read(claudeRecord, project: project.path, home: home, textBudget: 4096, inputBudget: &budget)?.messages.map(\.text),
                           ["hello", "published answer"])
            try writeTranscript(claude + [["type": "assistant", "cwd": other.path, "sessionId": "chat", "message": ["role": "assistant", "content": "foreign"]]], to: claudeLog)
            XCTAssertNil(AgentTranscriptReader.read(claudeRecord, project: project.path, home: home, textBudget: 4096, inputBudget: &budget))
        }
    }

    func testMemoryImportAcceptsOnlyBoundedProjectText() throws {
        try withProfile { _, project, other, _ in
            let selected = project.appendingPathComponent("choices.md")
            let foreign = other.appendingPathComponent("choices.md")
            let link = project.appendingPathComponent("foreign.md")
            let content = "_decision_\n多语言🙂\n"
            try Data(content.utf8).write(to: selected)
            try Data(content.utf8).write(to: foreign)
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: foreign)
            XCTAssertEqual(try AgentDocuments.memory(at: selected.path, root: project.path).text, content)
            XCTAssertThrowsError(try AgentDocuments.memory(at: link.path, root: project.path))
            let env = project.appendingPathComponent(".env")
            try Data(content.utf8).write(to: env)
            XCTAssertThrowsError(try AgentDocuments.memory(at: env.path, root: project.path))
            try Data(repeating: 65, count: ProjectMemory.maxBytes + 1).write(to: selected)
            XCTAssertThrowsError(try AgentDocuments.memory(at: selected.path, root: project.path)) { error in
                XCTAssertEqual((error as? CocoaError)?.code, .fileReadTooLarge)
            }
        }
    }

    private func writeTranscript(_ entries: [[String: Any]], to file: URL) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        var data = Data()
        for entry in entries {
            data.append(try JSONSerialization.data(withJSONObject: entry))
            data.append(10)
        }
        try data.write(to: file)
    }

    private func withProfile(_ body: (URL, URL, URL, ProjectContextDisk) throws -> Void) throws {
        let tmp = try XCTUnwrap(ProjectContextDisk.canonical(FileManager.default.temporaryDirectory.path))
        let home = URL(fileURLWithPath: tmp).appendingPathComponent(UUID().uuidString)
        let project = home.appendingPathComponent("Shared Project")
        let other = home.appendingPathComponent("Other Project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: false)
        try JSONEncoder().encode([project.path, other.path]).write(to: home.appendingPathComponent("roots.json"))
        try body(home, project, other, ProjectContextDisk(stateDirectory: home))
    }

    private func assertDenied<T>(_ result: @autoclosure () throws -> T, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try result(), file: file, line: line) { error in
            XCTAssertEqual(error as? ProjectContextDisk.ReadError, .notAuthorized, file: file, line: line)
        }
    }

    private func emptySnapshot(for project: URL, grant: UUID) -> ProjectContext {
        ProjectContext(project: project.path, grant: grant, snapshotAt: Date(),
                       sessions: .init(indexedAt: nil, linked: true, records: [], truncated: false),
                       status: .init(git: nil, doctor: nil, service: nil, protection: nil))
    }

    private func fixtureProject(at directory: URL, sessions: SessionSummary) -> RepoProject {
        RepoProject(path: directory.path, name: "Project", displayName: "Project", group: "", recent: nil,
                    branch: nil, lastCommit: nil, dirtyCount: 0, changes: .zero, ahead: 0, behind: 0,
                    weekly: [:], stacks: [], size: .empty, cleanup: .empty, run: nil, sessions: sessions,
                    intro: .empty, artwork: nil, test: nil, starred: false, color: nil, note: "", port: .noPreview)
    }
}

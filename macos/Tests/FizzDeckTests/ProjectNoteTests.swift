import XCTest
@testable import FizzDeck

final class ProjectNoteTests: XCTestCase {
    @MainActor func testNoteRoundTripKeepsOtherProjectNotesAndMetadata() async throws {
        try await QuietFetchTestProcess.run(self, phases: ["save", "reopen"]) { home, phase in
            let first = PathTools.normalize(home.appendingPathComponent("first").path)
            let second = PathTools.normalize(home.appendingPathComponent("second").path)
            let legacyFirst = first + "/"
            let oldNote = "原有备注\nOriginal note"
            let otherNote = "Second project · 保留"
            let newNote = String(repeating: "中A👩🏽‍💻\n", count: 50)
            if phase == "save" {
                for path in [first, second] {
                    try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: false)
                }
                try RootStore.save([first, second])
                try FileTools.writeJSON([legacyFirst: ["note": oldNote], second: ["note": otherNote]], to: AppPaths.metaFile)
            }

            let preferences = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
            preferences.setVolatileDomain([OnboardingStore.localSessionsKey: false], forName: UserDefaults.argumentDomain)
            let store = RepositoryStore(preferences: preferences)
            await store.prepare()
            let project = try XCTUnwrap(store.projects.first { $0.path == first })
            if phase == "save" {
                XCTAssertEqual(project.note, oldNote)
                XCTAssertThrowsError(try store.setNote(newNote + "字", for: project))
                XCTAssertEqual(MetaStore.load()[first]?.note, oldNote)

                // A web client can write to the same file after the app loads it.
                let updatedState: [String: [String: Any]] = [
                    first: ["note": oldNote, "futureField": 42],
                    legacyFirst: ["note": oldNote],
                    second: ["note": otherNote, "starred": true],
                ]
                try FileTools.writeJSON(updatedState, to: AppPaths.metaFile)
                try store.setNote(newNote, for: project)
            } else {
                XCTAssertEqual(store.projects.first { $0.path == second }?.starred, true)
            }

            XCTAssertEqual(store.projects.first { $0.path == first }?.note, newNote)
            XCTAssertEqual(store.projects.first { $0.path == second }?.note, otherNote)
            let data = try Data(contentsOf: AppPaths.metaFile)
            let raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: [String: Any]])
            XCTAssertEqual(raw[first]?["futureField"] as? Int, 42)
            XCTAssertEqual(raw[legacyFirst]?["note"] as? String, newNote)
            XCTAssertEqual(raw[second]?["starred"] as? Bool, true)
        }
    }

    @MainActor func testWriteFailureKeepsThePreviousNoteAndAllowsRetry() async throws {
        try await QuietFetchTestProcess.run(self) { home, _ in
            let fm = FileManager.default
            let folder = home.appendingPathComponent("project", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: false)
            let path = PathTools.normalize(folder.path)
            let oldNote = "已经保存 · Already saved"
            let draft = "重试 · Retry"
            try MetaStore.saveNote(oldNote, for: path)

            let store = RepositoryStore()
            store.projects = await RepositoryScanner.scanFast(paths: [path], meta: MetaStore.load(), includeLocalSessions: false)
            let project = try XCTUnwrap(store.projects.first)

            let backup = home.appendingPathComponent("saved-state", isDirectory: true)
            try fm.moveItem(at: AppPaths.stateDir, to: backup)
            let blocker = URL(fileURLWithPath: AppPaths.stateDir.path)
            try Data("not a directory".utf8).write(to: blocker)

            XCTAssertThrowsError(try store.setNote(draft, for: project))
            XCTAssertEqual(store.projects.first?.note, oldNote)

            try fm.removeItem(at: blocker)
            try fm.moveItem(at: backup, to: AppPaths.stateDir)
            XCTAssertEqual(MetaStore.load()[path]?.note, oldNote)
            try store.setNote(draft, for: project)
            XCTAssertEqual(store.projects.first?.note, draft)
            XCTAssertEqual(MetaStore.load()[path]?.note, draft)
        }
    }
}

import XCTest
@testable import FizzDeck

final class InitialDiscoveryPersistenceTests: XCTestCase {
    func testAddingPersistsOnlySelectedProjectsAndPreservesOfflineRoots() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let parent = tmp.appendingPathComponent("projects")
        let selected = parent.appendingPathComponent("Selected")
        try FileManager.default.createDirectory(at: selected, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let roots = tmp.appendingPathComponent("state/roots.json")
        let offline = tmp.appendingPathComponent("disconnected-volume").path
        try FileTools.writeJSON([offline], to: roots)

        XCTAssertEqual(try RootStore.adding([selected.path, selected.path], to: roots), [PathTools.canonical(selected.path)])
        XCTAssertEqual(try RootStore.savedPaths(from: roots), [offline, PathTools.canonical(selected.path)])
        XCTAssertThrowsError(try RootStore.adding([parent.path, offline + "/missing"], to: roots))
        XCTAssertEqual(try RootStore.savedPaths(from: roots), [offline, PathTools.canonical(selected.path)])
    }

    func testAddingDoesNotOverwriteBrokenRootFile() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }
        let roots = tmp.appendingPathComponent("roots.json")
        let broken = Data("{broken".utf8)
        try broken.write(to: roots)

        XCTAssertThrowsError(try RootStore.adding([tmp.path], to: roots))
        XCTAssertEqual(try Data(contentsOf: roots), broken)
    }

    func testFirstRunDefaultsOffAndPreservesExplicitChoiceAfterImport() throws {
        let domain = "FizzDeckTests.InitialDiscovery.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        XCTAssertFalse(OnboardingStore.localSessionsLinked(preferences: defaults, firstRun: true))
        XCTAssertTrue(OnboardingStore.localSessionsLinked(preferences: defaults, firstRun: false))
        defaults.set(false, forKey: OnboardingStore.localSessionsKey)
        XCTAssertFalse(OnboardingStore.localSessionsLinked(preferences: defaults, firstRun: false))
        defaults.set(true, forKey: OnboardingStore.localSessionsKey)
        XCTAssertTrue(OnboardingStore.localSessionsLinked(preferences: defaults, firstRun: true))
    }
}

import Foundation
import XCTest
@testable import FizzDeck

final class DoctorServiceTests: XCTestCase {
    // Synthetic fixture for tracked-secret detection; not a real credential.
    private let syntheticCredential = SyntheticCredentials.openAI

    private func makeTempDirectory(name: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("fizzdeck-doctor-\(name)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func testMachineToolsRecognizeDeepSeekAppAndDistinguishOldRecordsFromInstallation() throws {
        let home = try makeTempDirectory(name: "toolchain")
        defer { try? FileManager.default.removeItem(at: home) }
        let applications = home.appendingPathComponent("Applications")
        let application = applications.appendingPathComponent("DeepSeek Harness.app")
        let contents = application.appendingPathComponent("Contents")
        let macOS = contents.appendingPathComponent("MacOS")
        let bin = home.appendingPathComponent(".local/bin")
        let records = home.appendingPathComponent(".dsh/storages/session_projcache/sessions")
        for directory in [macOS, bin, records] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        func executable(at path: URL) throws {
            try Data("#!/bin/sh\nexit 1\n".utf8).write(to: path)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: path.path)
        }
        let info: [String: String] = ["CFBundleIdentifier": "com.deepseek.dsh", "CFBundlePackageType": "APPL",
                                      "CFBundleExecutable": "DeepSeek Harness", "CFBundleShortVersionString": "0.2.2-rc.5"]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        try executable(at: macOS.appendingPathComponent("DeepSeek Harness"))
        try executable(at: bin.appendingPathComponent("pnpm"))
        try executable(at: bin.appendingPathComponent("uv"))
        try FileManager.default.createDirectory(at: bin.appendingPathComponent("bun"), withIntermediateDirectories: false)
        try Data("{}".utf8).write(to: records.appendingPathComponent("session.json"))

        func read() -> (environment: [MachineToolStatus], agents: [MachineToolStatus]) {
            DoctorToolchainInventory.read(versions: .init(go: "1.25.0", swift: "6.4.2"), gitAvailable: false,
                                          home: home, applications: [applications], executableDirectories: [bin.path])
        }
        let tools = read()
        let dsh = try XCTUnwrap(tools.agents.first { $0.id == "deepseek" })
        XCTAssertEqual(dsh.path, application.path)
        XCTAssertEqual(dsh.version, "0.2.2-rc.5")
        XCTAssertFalse(dsh.isLocalRecord)
        XCTAssertEqual(tools.environment.first { $0.id == "go" }?.version, "1.25.0")
        XCTAssertEqual(tools.environment.first { $0.id == "swift" }?.version, "6.4.2")
        XCTAssertEqual(tools.environment.map(\.id), ["git", "node", "pnpm", "python", "uv", "go", "swift"])
        XCTAssertTrue(tools.environment.allSatisfy { $0.introduction != nil })

        try FileManager.default.removeItem(at: application)
        let remaining = try XCTUnwrap(read().agents.first { $0.id == "deepseek" })
        XCTAssertEqual(remaining.path, records.path)
        XCTAssertNil(remaining.version)
        XCTAssertTrue(remaining.isLocalRecord)
    }

    private func makeProject(path: String, run: RunConfig? = nil) -> RepoProject {
        let now = Date()
        return RepoProject(
            path: path,
            name: URL(fileURLWithPath: path).lastPathComponent,
            displayName: URL(fileURLWithPath: path).lastPathComponent,
            group: "dev",
            kind: .web,
            detectedTools: [],
            recent: now,
            branch: "main",
            lastCommit: nil,
            dirtyCount: 0,
            changes: .zero,
            ahead: 0,
            behind: 0,
            weekly: [:],
            stacks: [StackGroup(key: "frontend", label: "前端", items: ["React", "Vite"])],
            size: .empty,
            cleanup: .empty,
            run: run,
            sessions: SessionSummary(
                detected: ["claude"],
                lastSessionAt: now,
                lastUserMessage: "修一下登录",
                lastSessionID: "s1",
                lastTool: "claude",
                sessionCount: 1,
                byTool: [],
                recentSessions: [
                    SessionRecord(
                        tool: "claude",
                        id: "s1",
                        cwd: path,
                        startedAt: now,
                        modified: now,
                        touchedFiles: ["\(path)/src/Login.tsx", "\(path)/package.json"]
                    ),
                ]
            ),
            intro: .empty,
            artwork: nil,
            test: nil,
            starred: true,
            color: nil,
            note: "",
            port: .noPreview
        )
    }

    func testDetectInstallCommandInfersPackageManagerFromLockfile() throws {
        let root = try makeTempDirectory(name: "pm")
        defer { try? FileManager.default.removeItem(at: root) }

        XCTAssertEqual(DoctorService.detectInstallCommand(in: root), "npm install")

        let pnpmDir = root.appendingPathComponent("pnpm", isDirectory: true)
        try FileManager.default.createDirectory(at: pnpmDir, withIntermediateDirectories: true)
        try "".write(to: pnpmDir.appendingPathComponent("pnpm-lock.yaml"), atomically: true, encoding: .utf8)
        XCTAssertEqual(DoctorService.detectInstallCommand(in: pnpmDir), "pnpm install")

        let yarnDir = root.appendingPathComponent("yarn", isDirectory: true)
        try FileManager.default.createDirectory(at: yarnDir, withIntermediateDirectories: true)
        try "".write(to: yarnDir.appendingPathComponent("yarn.lock"), atomically: true, encoding: .utf8)
        XCTAssertEqual(DoctorService.detectInstallCommand(in: yarnDir), "yarn install")

        let bunDir = root.appendingPathComponent("bun", isDirectory: true)
        try FileManager.default.createDirectory(at: bunDir, withIntermediateDirectories: true)
        try "".write(to: bunDir.appendingPathComponent("bun.lockb"), atomically: true, encoding: .utf8)
        XCTAssertEqual(DoctorService.detectInstallCommand(in: bunDir), "bun install")
    }

    func testInspectProjectRespectsFocusedVsIdleScopes() async throws {
        let dir = try makeTempDirectory(name: "scopes")
        defer { try? FileManager.default.removeItem(at: dir) }

        try #"{"name":"demo"}"#.write(to: dir.appendingPathComponent("package.json"), atomically: true, encoding: .utf8)
        try "API_KEY=".write(to: dir.appendingPathComponent(".env.example"), atomically: true, encoding: .utf8)

        let project = makeProject(path: dir.path)

        let focused = await DoctorService.inspectProject(project, scope: .focused, copyMode: .plain)
        let focusedKinds = Set(focused.issues.map(\.kind))
        XCTAssertTrue(focusedKinds.contains(.missingDependencies))
        XCTAssertTrue(focusedKinds.contains(.missingEnvFile))
        XCTAssertTrue(focusedKinds.contains(.notAGitRepo))
        XCTAssertEqual(focused.severity, .critical)

        let idle = await DoctorService.inspectProject(project, scope: .idle, copyMode: .plain)
        let idleKinds = Set(idle.issues.map(\.kind))
        XCTAssertFalse(idleKinds.contains(.missingDependencies))
        XCTAssertFalse(idleKinds.contains(.missingEnvFile))
        XCTAssertTrue(idleKinds.contains(.notAGitRepo))
    }

    func testDoctorGroupsFindingsByCoreCheckAndKeepsIdleSecurityVisible() throws {
        let first = makeProject(path: "/tmp/first-qa-project")
        let second = makeProject(path: "/tmp/second-qa-project")
        let focus = FocusPartition(focused: [.init(project: first, reason: .manual)], overflowActiveCount: 0, idle: [second])
        func report(_ project: RepoProject, _ kinds: [DoctorIssueKind]) -> DoctorProjectReport {
            DoctorProjectReport(projectPath: project.path, checkedAt: .now, issues: kinds.map { kind in
                DoctorIssue(projectPath: project.path, kind: kind, severity: .warning, title: kind.rawValue, detail: "", fixAction: nil)
            })
        }
        let groups = DoctorCheckGroup.build(focus, reports: [
            first.path: report(first, [.missingDependencies, .runtimeVersionMismatch, .cloudBehind]),
            second.path: report(second, [.trackedSecrets, .notAGitRepo]),
        ])
        let runtime = try XCTUnwrap(groups[.runtime])
        XCTAssertEqual(runtime.map(\.id), [first.path])
        XCTAssertEqual(runtime.first?.issues.map(\.kind), [.missingDependencies, .runtimeVersionMismatch])
        XCTAssertEqual(groups[.version]?.map(\.id), [first.path])
        XCTAssertEqual(groups[.configuration]?.first?.id, second.path)
        XCTAssertEqual(groups[.configuration]?.first?.idle, true)
        XCTAssertNil(groups[.ports])
    }

    func testCategoryCleanupOnlyMovesChosenCategoryInChosenProject() async throws {
        let root = try makeTempDirectory(name: "category-cleanup")
        defer { try? FileManager.default.removeItem(at: root) }
        let projectA = root.appendingPathComponent("project-a"), projectB = root.appendingPathComponent("project-b")
        for directory in [projectA, projectB] {
            for name in ["node_modules", ".next", "dist"] {
                try FileManager.default.createDirectory(at: directory.appendingPathComponent(name), withIntermediateDirectories: true)
            }
        }
        var first = makeProject(path: projectA.path), second = makeProject(path: projectB.path)
        first.cleanup = await CleanupScanner.scan(projectA, precomputedDirectoryBytes: ["node_modules": 1_200, ".next": 80, "dist": 120])
        second.cleanup = await CleanupScanner.scan(projectB, precomputedDirectoryBytes: ["node_modules": 600, ".next": 40, "dist": 60])
        let groups = DoctorCleanupGroup.build([second, first])
        XCTAssertEqual(groups.map(\.id), [.dependencies, .builds])
        XCTAssertEqual(groups.map(\.bytes), [1_800, 300])
        let dependency = try XCTUnwrap(groups.first?.projects.first)
        XCTAssertEqual(dependency.id, projectA.path)
        XCTAssertEqual(dependency.items.map(\.label), ["node_modules"])
        let target = root.appendingPathComponent("moved-for-test")
        let result = DoctorService.trashCleanupItems(dependency.items, in: projectA) { source in
            try FileManager.default.moveItem(at: source, to: target)
        }
        XCTAssertNil(result.error)
        XCTAssertEqual(result.trashedCount, 1)
        XCTAssertTrue(FileTools.exists(target))
        XCTAssertFalse(FileTools.exists(projectA.appendingPathComponent("node_modules")))
        XCTAssertTrue(FileTools.exists(projectA.appendingPathComponent(".next")))
        XCTAssertTrue(FileTools.exists(projectA.appendingPathComponent("dist")))
        XCTAssertTrue(FileTools.exists(projectB.appendingPathComponent("node_modules")))
    }

    func testMachineCPUUsesSampleDeltaAndHandlesCounterWrap() throws {
        let start = MachineLoad.CPU(user: .max - 2, system: 60, idle: 50, nice: 30)
        let next = MachineLoad.CPU(user: 1, system: 62, idle: 68, nice: 30)
        XCTAssertNil(start.fraction(since: start))
        XCTAssertEqual(try XCTUnwrap(next.fraction(since: start)), 0.25, accuracy: 0.0001)
    }

    func testGPUUsesDriverPercentAndKeepsMissingDistinctFromIdle() {
        let device = "Device Utilization %"
        let activity = "GPU Activity(%)"
        XCTAssertEqual(MachineLoad.gpuFraction(in: [device: 0, activity: 74]), 0)
        XCTAssertEqual(MachineLoad.gpuFraction(in: [device: true, activity: 32.5]), 0.325)
        XCTAssertNil(MachineLoad.gpuFraction(in: [:]))
        for invalid in [-1.0, 101, Double.infinity, Double.nan] {
            XCTAssertNil(MachineLoad.gpuFraction(in: [device: invalid]))
        }
    }

    func testInspectProjectDetectsTrackedSecretsOnlyInCommittedFiles() async throws {
        let dir = try makeTempDirectory(name: "secrets")
        defer { try? FileManager.default.removeItem(at: dir) }

        let initOut = await Shell.run("git", ["init"], cwd: dir, timeout: 10)
        XCTAssertEqual(initOut?.succeeded, true)

        try "const key = '\(syntheticCredential)';\n".write(
            to: dir.appendingPathComponent("config.js"),
            atomically: true,
            encoding: .utf8
        )
        // Tailwind's mask property used to look like an sk- token to the scanner.
        let cssVariable = ["--tw-mask", "bottom", "from", "position"].joined(separator: "-")
        try ":root{\(cssVariable):0%}\n".write(
            to: dir.appendingPathComponent("styles.css"),
            atomically: true,
            encoding: .utf8
        )
        _ = await Shell.run("git", ["add", "config.js", "styles.css"], cwd: dir, timeout: 10)
        let commitOut = await Shell.run(
            "git",
            ["-c", "user.name=Test", "-c", "user.email=test@example.com", "commit", "-m", "init"],
            cwd: dir,
            timeout: 10
        )
        XCTAssertEqual(commitOut?.succeeded, true)

        try ".env\n".write(to: dir.appendingPathComponent(".gitignore"), atomically: true, encoding: .utf8)
        try "OPENAI_API_KEY=\(syntheticCredential)\n".write(
            to: dir.appendingPathComponent(".env"),
            atomically: true,
            encoding: .utf8
        )

        let project = makeProject(path: dir.path)
        let report = await DoctorService.inspectProject(project, scope: .idle, copyMode: .plain)
        let secretIssue = report.issues.first { $0.kind == .trackedSecrets }
        XCTAssertNotNil(secretIssue)
        XCTAssertEqual(secretIssue?.severity, .critical)
        if case .inspectTrackedSecrets(let files) = secretIssue?.fixAction {
            XCTAssertEqual(files, ["config.js"])
        } else {
            XCTFail("Expected inspectTrackedSecrets fix action")
        }
        XCTAssertFalse(report.issues.contains { $0.kind == .unignoredEnvFile })
    }

    func testTrackedPublicEnvStaysQuietButPrivateKeysAndTokensRemainCritical() async throws {
        let publicRepo = try await makeGitRepo(name: "public-env")
        defer { try? FileManager.default.removeItem(at: publicRepo) }
        let envURL = publicRepo.appendingPathComponent(".env.production")
        try """
        # Public build configuration
        VITE_API_BASE=https://api.example.com
        export NEXT_PUBLIC_SITE_URL=https://example.com
        """.write(to: envURL, atomically: true, encoding: .utf8)
        try await commitAll(in: publicRepo)

        var issue = await trackedSecretIssue(in: publicRepo)
        XCTAssertNil(issue)

        try """
        VITE_API_BASE=https://api.example.com
        VITE_SECRET_KEY=not_a_real_value
        """.write(to: envURL, atomically: true, encoding: .utf8)
        try await commitAll(in: publicRepo)
        issue = await trackedSecretIssue(in: publicRepo)
        XCTAssertEqual(issue?.severity, .critical)
        XCTAssertTrue(inspectedFiles(issue).contains(".env.production"))

        _ = await Shell.run("git", ["rm", "--cached", "-q", ".env.production"], cwd: publicRepo, timeout: 10)
        issue = await trackedSecretIssue(in: publicRepo)
        XCTAssertNil(issue)

        let databaseRepo = try await makeGitRepo(name: "database-env")
        defer { try? FileManager.default.removeItem(at: databaseRepo) }
        try ("DATABASE_URL=postgres://user:" + SyntheticCredentials.plain + "@example.com/app\n")
            .write(to: databaseRepo.appendingPathComponent(".env.staging"), atomically: true, encoding: .utf8)
        try await commitAll(in: databaseRepo)
        let databaseIssue = await trackedSecretIssue(in: databaseRepo)
        XCTAssertEqual(databaseIssue?.severity, .critical)

        let tokenRepo = try await makeGitRepo(name: "token-env")
        defer { try? FileManager.default.removeItem(at: tokenRepo) }
        try "VITE_API_BASE=\(SyntheticCredentials.openAI)\n"
            .write(to: tokenRepo.appendingPathComponent(".env.production"), atomically: true, encoding: .utf8)
        try await commitAll(in: tokenRepo)
        let tokenIssue = await trackedSecretIssue(in: tokenRepo)
        XCTAssertEqual(tokenIssue?.severity, .critical)

        let rootEnvRepo = try await makeGitRepo(name: "root-env")
        defer { try? FileManager.default.removeItem(at: rootEnvRepo) }
        try "PORT=3000\n"
            .write(to: rootEnvRepo.appendingPathComponent(".env"), atomically: true, encoding: .utf8)
        try await commitAll(in: rootEnvRepo)
        let rootEnvIssue = await trackedSecretIssue(in: rootEnvRepo)
        XCTAssertEqual(rootEnvIssue?.severity, .critical)
        XCTAssertTrue(inspectedFiles(rootEnvIssue).contains(".env"))
    }

    func testTrackedPublicVueCliEnvDoesNotWarnForIgnoreOrSecrets() async throws {
        let repo = try await makeGitRepo(name: "vue-public-env")
        defer { try? FileManager.default.removeItem(at: repo) }

        let files = [
            ".env.development": """
            VUE_APP_TITLE=上屏管家
            ENV='development'
            VUE_APP_BASE_API='/dev-api'
            VUE_CLI_BABEL_TRANSPILE_MODULES=true
            """,
            ".env.production": """
            VUE_APP_TITLE=上屏管家
            ENV='production'
            VUE_APP_BASE_API='https://tsys.example.com/tsys-api'
            """,
            ".env.staging": """
            VUE_APP_TITLE=上屏管家
            NODE_ENV=production
            ENV='staging'
            VUE_APP_BASE_API='/stage-api'
            """,
        ]
        for (name, text) in files {
            try text.write(to: repo.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
        try await commitAll(in: repo)

        let project = makeProject(path: repo.path)
        var report = await DoctorService.inspectProject(project, scope: .idle, copyMode: .plain)
        XCTAssertFalse(report.issues.contains { $0.kind == .unignoredEnvFile })
        XCTAssertFalse(report.issues.contains { $0.kind == .trackedSecrets })

        try """
        VUE_APP_TITLE=上屏管家
        ENV='production'
        VUE_APP_SECRET_KEY=not_a_real_value
        """.write(to: repo.appendingPathComponent(".env.production"), atomically: true, encoding: .utf8)
        try await commitAll(in: repo)

        report = await DoctorService.inspectProject(project, scope: .idle, copyMode: .plain)
        XCTAssertTrue(report.issues.contains { $0.kind == .unignoredEnvFile })
        XCTAssertTrue(report.issues.contains { $0.kind == .trackedSecrets })
    }

    func testTrackedLocalOverrideRemainsCriticalEvenWithPublicContent() async throws {
        let repo = try await makeGitRepo(name: "local-override-env")
        defer { try? FileManager.default.removeItem(at: repo) }

        try "VITE_API_BASE=http://localhost:3000\n".write(
            to: repo.appendingPathComponent(".env.development.local"),
            atomically: true,
            encoding: .utf8
        )
        try await commitAll(in: repo)

        let project = makeProject(path: repo.path)
        let report = await DoctorService.inspectProject(project, scope: .idle, copyMode: .plain)
        XCTAssertTrue(report.issues.contains { $0.kind == .unignoredEnvFile })

        let secretIssue = report.issues.first { $0.kind == .trackedSecrets }
        XCTAssertEqual(secretIssue?.severity, .critical)
        XCTAssertTrue(inspectedFiles(secretIssue).contains(".env.development.local"))
    }

    private func makeGitRepo(name: String) async throws -> URL {
        let directory = try makeTempDirectory(name: name)
        let initResult = await Shell.run("git", ["init", "-q"], cwd: directory, timeout: 10)
        XCTAssertEqual(initResult?.succeeded, true)
        return directory
    }

    private func commitAll(in directory: URL) async throws {
        _ = await Shell.run("git", ["add", "-f", "-A"], cwd: directory, timeout: 10)
        let result = await Shell.run(
            "git",
            ["-c", "user.name=Test", "-c", "user.email=test@example.com", "commit", "-qm", "fixture"],
            cwd: directory,
            timeout: 10
        )
        XCTAssertEqual(result?.succeeded, true)
    }

    private func trackedSecretIssue(in directory: URL) async -> DoctorIssue? {
        let project = makeProject(path: directory.path)
        let report = await DoctorService.inspectProject(project, scope: .idle, copyMode: .plain)
        return report.issues.first { $0.kind == .trackedSecrets }
    }

    private func inspectedFiles(_ issue: DoctorIssue?) -> [String] {
        guard case .inspectTrackedSecrets(let files)? = issue?.fixAction else { return [] }
        return files
    }

    func testSafeRepairHelpersCreateEnvInitGitAndTrashCleanupWithinRoot() async throws {
        let dir = try makeTempDirectory(name: "repairs")
        let outsideDir = try makeTempDirectory(name: "outside")
        defer {
            try? FileManager.default.removeItem(at: dir)
            try? FileManager.default.removeItem(at: outsideDir)
        }

        // createEnvFromExample
        try "PORT=3000\n".write(to: dir.appendingPathComponent(".env.example"), atomically: true, encoding: .utf8)
        let createdEnv = DoctorService.createEnvFromExample(in: dir)
        XCTAssertNotNil(createdEnv)
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent(".env"), encoding: .utf8), "PORT=3000\n")

        // Never overwrite existing .env
        try "PORT=4000\n".write(to: dir.appendingPathComponent(".env"), atomically: true, encoding: .utf8)
        XCTAssertNil(DoctorService.createEnvFromExample(in: dir))
        XCTAssertEqual(try String(contentsOf: dir.appendingPathComponent(".env"), encoding: .utf8), "PORT=4000\n")

        // initGitRepository
        let gitInit = await DoctorService.initGitRepository(in: dir, marksFile: outsideDir.appendingPathComponent("marks.json"), tmpDir: outsideDir)
        XCTAssertTrue(gitInit.succeeded)
        XCTAssertTrue(GitService.hasGit(dir))
        let gitignoreContent = try String(contentsOf: dir.appendingPathComponent(".gitignore"), encoding: .utf8)
        XCTAssertTrue(gitignoreContent.contains(".env"))

        // trashCleanupItems refuses outside traversal, trashes inside directory
        let cacheDir = dir.appendingPathComponent("node_modules", isDirectory: true)
        try FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        try "junk".write(to: cacheDir.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)

        let outsideItem = CleanupItem(
            label: "outside",
            path: outsideDir.path,
            bytes: 10,
            reason: "test",
            regen: "",
            kind: "deps"
        )
        let blocked = DoctorService.trashCleanupItems([outsideItem], in: dir)
        XCTAssertNotNil(blocked.error)
        XCTAssertTrue(FileTools.exists(outsideDir))

        let insideItem = CleanupItem(
            label: "node_modules",
            path: cacheDir.path,
            bytes: 4_096,
            reason: "依赖目录",
            regen: "npm install",
            kind: "deps"
        )
        let trashed = DoctorService.trashCleanupItems([insideItem], in: dir) { url in
            try FileManager.default.removeItem(at: url)
        }
        XCTAssertNil(trashed.error)
        XCTAssertEqual(trashed.trashedCount, 1)
        XCTAssertEqual(trashed.freedBytes, 4_096)
        XCTAssertFalse(FileTools.exists(cacheDir))
    }

    func testLogErrorHelperExtractsExplainsAndRedactsPrompt() {
        let benignLog = "Build succeeded with 0 errors and 0 warnings."
        XCTAssertNil(LogErrorHelper.extractError(from: benignLog))

        let errorLog = """
        > vite build
        Loaded env \(syntheticCredential)
        Error: Cannot find module 'react-dnd'
            at Function.Module._resolveFilename (node:internal/modules/cjs/loader:1144:15)
        """
        let match = LogErrorHelper.extractError(from: errorLog)
        XCTAssertNotNil(match)
        XCTAssertEqual(match?.category, "missing_module")
        XCTAssertFalse(match?.contextBlock.contains(syntheticCredential) ?? true)

        let project = makeProject(path: "/tmp/demo-app")
        let prompt = LogErrorHelper.buildHelpPrompt(project: project, match: match!)
        XCTAssertTrue(prompt.contains("demo-app"))
        XCTAssertTrue(prompt.contains("React / Vite"))
        XCTAssertTrue(prompt.contains("Login.tsx"))
        XCTAssertTrue(prompt.contains("Cannot find module"))
        XCTAssertFalse(prompt.contains(syntheticCredential))
    }

    func testRuntimeVersionMismatchIsFocusedOnlyAndCarriesCopyCommand() async throws {
        let dir = try makeTempDirectory(name: "runtime")
        defer { try? FileManager.default.removeItem(at: dir) }

        try ">=999\n".write(
            to: dir.appendingPathComponent(".nvmrc"),
            atomically: true,
            encoding: .utf8
        )
        try "999\n".write(
            to: dir.appendingPathComponent(".python-version"),
            atomically: true,
            encoding: .utf8
        )
        let project = makeProject(path: dir.path)
        let runtimeEnvironment = RuntimeVersionEnvironment(node: "22.0.0", python: "3.12.0")

        let focused = await DoctorService.inspectProject(
            project,
            scope: .focused,
            copyMode: .plain,
            runtimeEnvironment: runtimeEnvironment
        )
        let issues = focused.issues.filter { $0.kind == .runtimeVersionMismatch }
        XCTAssertEqual(issues.count, 2)
        XCTAssertEqual(Set(issues.map(\.id)).count, 2)
        XCTAssertTrue(issues.allSatisfy { $0.severity == .warning })
        XCTAssertTrue(issues.contains {
            $0.title.contains("Node")
                && $0.fixAction == .copyShellCommand(command: "nvm use")
        })
        XCTAssertTrue(issues.contains {
            $0.title.contains("Python")
                && $0.fixAction == .copyShellCommand(
                    command: "pyenv install 999 && pyenv local 999"
                )
        })

        let idle = await DoctorService.inspectProject(
            project,
            scope: .idle,
            copyMode: .plain,
            runtimeEnvironment: runtimeEnvironment
        )
        XCTAssertFalse(idle.issues.contains { $0.kind == .runtimeVersionMismatch })
    }

    func testL0ReadsOnlyStaticInputsAndCriticalIssuesCannotBeExempted() async throws {
        let root = try makeTempDirectory(name: "l0")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appendingPathComponent(".git"), withIntermediateDirectories: false)
        for (name, text) in [("package.json", "{}"), (".env.example", ""), (".env.staging", ""),
                             (".gitignore", ".env.*\n!.env.staging\n"), (".nvmrc", ">=999")] {
            try text.write(to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
        let project = makeProject(path: root.path)
        let raw = await DoctorService.inspectL0(project)
        XCTAssertEqual(Set(raw.issues.map(\.kind)), [.missingDependencies, .missingEnvFile, .unignoredEnvFile])
        let filtered = await DoctorService.inspectL0(project, exemptions: [.missingEnvFile, .missingDependencies, .unignoredEnvFile])
        XCTAssertEqual(Set(filtered.issues.map(\.kind)), [.missingDependencies, .unignoredEnvFile])
        XCTAssertEqual(filtered.severity, .critical)
        XCTAssertFalse(FileTools.exists(root.appendingPathComponent(".env")))
    }

    func testStateRoundTripKeepsExemptionsLocalAndPreservesUnrelatedMetadata() throws {
        let dir = try makeTempDirectory(name: "settings")
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("state.json"), a = dir.appendingPathComponent("a").path, b = dir.appendingPathComponent("b").path
        try FileTools.writeJSON([a: ["note": "keep", "futureField": 42, "doctorExemptions": ["trackedSecrets", "runtimeVersionMismatch"]],
                                 b: ["customArtwork": "art", "futureField": [1, 2]]], to: file)
        XCTAssertEqual(MetaStore.load(from: file)[a]?.doctorExemptions, [.runtimeVersionMismatch])
        try MetaStore.saveDoctorExemptions([.cloudBehind, .portConflict], for: b, to: file)
        var metadata = MetaStore.load(from: file)
        XCTAssertEqual(metadata[b]?.doctorExemptions, [.cloudBehind]); XCTAssertEqual(metadata[b]?.customArtwork, "art")
        metadata[a]?.starred = true
        try MetaStore.save(metadata, to: file)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: [String: Any]])
        XCTAssertEqual(json[a]?["futureField"] as? Int, 42); XCTAssertEqual(json[b]?["futureField"] as? [Int], [1, 2])
        XCTAssertEqual(json[a]?["doctorExemptions"] as? [String], ["runtimeVersionMismatch"])
        try MetaStore.saveDoctorExemptions([], for: a, to: file)
        XCTAssertEqual(MetaStore.load(from: file)[a]?.doctorExemptions, []); XCTAssertEqual(MetaStore.load(from: file)[b]?.doctorExemptions, [.cloudBehind])
        try Data("invalid".utf8).write(to: file)
        XCTAssertThrowsError(try MetaStore.saveDoctorExemptions([], for: b, to: file))
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "invalid")
    }

    @MainActor func testFullDoctorPageRotatesFocusedProjectsWithinItsBudget() async throws {
        let root = try makeTempDirectory(name: "full-batches")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = RepositoryStore()
        store.projects = try (0..<10).map { i in
            let dir = root.appendingPathComponent("project-\(i)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
            return makeProject(path: dir.path)
        }
        await store.refreshDoctorForFocused(force: false)
        XCTAssertEqual(store.doctorReports.count, 8)
        await store.refreshDoctorForFocused(force: false)
        XCTAssertEqual(store.doctorReports.count, 8, "Reopening the page within five minutes must remain cheap")
        await store.refreshDoctorForFocused(force: true)
        XCTAssertEqual(Set(store.doctorReports.keys), Set(store.projects.map(\.path)))
    }

    func testAttentionQueueSurfacesFocusedDoctorCriticalIssuesOnly() {
        let focusedProject = makeProject(path: "/tmp/focused-app")
        var idleProject = makeProject(path: "/tmp/idle-app")
        idleProject.starred = false

        let reports: [String: DoctorProjectReport] = [
            focusedProject.path: DoctorProjectReport(
                projectPath: focusedProject.path,
                checkedAt: Date(),
                issues: [
                    DoctorIssue(
                        projectPath: focusedProject.path,
                        kind: .missingDependencies,
                        severity: .critical,
                        title: "项目需要的零件还没装",
                        detail: "缺少 node_modules",
                        fixAction: .installDependencies(command: "npm install")
                    ),
                ]
            ),
            idleProject.path: DoctorProjectReport(
                projectPath: idleProject.path,
                checkedAt: Date(),
                issues: [
                    DoctorIssue(
                        projectPath: idleProject.path,
                        kind: .unignoredEnvFile,
                        severity: .critical,
                        title: ".env 可能泄露",
                        detail: "建议加入忽略",
                        fixAction: .addEnvToGitignore
                    ),
                ]
            ),
        ]

        let items = ProjectAttentionQueue.items(
            projects: [focusedProject, idleProject],
            testRuns: [:],
            focusedPaths: [focusedProject.path],
            copyMode: .plain,
            doctorReports: reports
        )
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.kind, .doctorCritical)
        XCTAssertEqual(items.first?.project.path, focusedProject.path)
        XCTAssertEqual(items.first?.title, "项目需要的零件还没装")
    }
}

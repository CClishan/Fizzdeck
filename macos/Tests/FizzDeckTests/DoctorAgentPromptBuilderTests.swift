import Foundation
import XCTest
@testable import FizzDeck

final class DoctorAgentPromptBuilderTests: XCTestCase {
    // Synthetic fixture for redaction tests; not a real credential.
    private let secret = SyntheticCredentials.openAI

    func testTrackedSecretsPromptListsRelativePathsAndHidesSecretValues() {
        let project = makeProject(path: "/Users/dev/studio", branch: "main")
        let issue = DoctorIssue(
            projectPath: project.path,
            kind: .trackedSecrets,
            severity: .critical,
            title: "跟踪文件命中疑似密钥",
            detail: "命中文件里有 \(secret)，建议移入 .env",
            fixAction: .inspectTrackedSecrets(files: [
                "src/config.ts",
                "/Users/dev/studio/app/.env.example",
                "/tmp/outside/keys.txt",
            ])
        )

        FizzL10n.$languageOverride.withValue(.chinese) {
            let prompt = DoctorAgentPromptBuilder.build(project: project, issue: issue)
            XCTAssertTrue(prompt.contains("项目：Studio"))
            XCTAssertTrue(prompt.contains("路径：/Users/dev/studio"))
            XCTAssertTrue(prompt.contains("分支：main"))
            XCTAssertTrue(prompt.contains("- src/config.ts"))
            XCTAssertTrue(prompt.contains("- app/.env.example"))
            XCTAssertEqual(issue.matchedFileCount, 3)
            XCTAssertTrue(prompt.contains("- keys.txt"))
            XCTAssertFalse(prompt.contains("/tmp/outside/keys.txt"))
            XCTAssertTrue(prompt.contains(".env"))
            XCTAssertTrue(prompt.contains(".gitignore"))
            XCTAssertTrue(prompt.contains("测试样例"))
            XCTAssertFalse(prompt.contains(secret))
            XCTAssertTrue(prompt.contains("[已脱敏]"))
        }

        FizzL10n.$languageOverride.withValue(.english) {
            let prompt = DoctorAgentPromptBuilder.build(project: project, issue: issue)
            XCTAssertTrue(prompt.contains("Project: Studio"))
            XCTAssertTrue(prompt.contains("Path: /Users/dev/studio"))
            XCTAssertTrue(prompt.contains("test fixture"))
            XCTAssertTrue(prompt.contains(".gitignore"))
            XCTAssertFalse(prompt.contains(secret))
            XCTAssertTrue(prompt.contains("[redacted]"))
        }
    }

    func testInstallAndPortPromptsCarryTheCheckContext() {
        let project = makeProject(path: "/Users/dev/studio", branch: "feature/login")
        FizzL10n.$languageOverride.withValue(.chinese) {
            let install = DoctorAgentPromptBuilder.build(
                project: project,
                issue: DoctorIssue(
                    projectPath: project.path,
                    kind: .missingDependencies,
                    severity: .critical,
                    title: "缺少依赖",
                    detail: "还没有 node_modules",
                    fixAction: .installDependencies(command: "npm install")
                )
            )
            XCTAssertTrue(install.contains("/Users/dev/studio"))
            XCTAssertTrue(install.contains("`npm install`"))
            XCTAssertTrue(install.contains("分支：feature/login"))

            let conflict = PortConflict(
                port: 5173,
                occupants: [PortOccupant(pid: 4242, name: "node")],
                note: nil
            )
            let port = DoctorAgentPromptBuilder.build(
                project: project,
                issue: DoctorIssue(
                    projectPath: project.path,
                    kind: .portConflict,
                    severity: .warning,
                    title: "端口被占用",
                    detail: "5173 已被占用",
                    fixAction: .resolvePortConflict(conflict)
                )
            )
            XCTAssertTrue(port.contains("5173"))
            XCTAssertTrue(port.contains("node"))
            XCTAssertTrue(port.contains("4242"))
            XCTAssertFalse(port.contains(secret))
        }
    }

    func testIssueWithoutAnActionStillNamesTheProjectAndTheFinding() {
        let project = makeProject(path: "/Users/dev/studio", branch: nil)
        let issue = DoctorIssue(
            projectPath: project.path,
            kind: .cloudBehind,
            severity: .warning,
            title: "云端领先 2 个提交",
            detail: "可在版本页查看并决定是否拉取",
            fixAction: nil
        )
        FizzL10n.$languageOverride.withValue(.chinese) {
            let prompt = DoctorAgentPromptBuilder.build(project: project, issue: issue)
            XCTAssertTrue(prompt.contains("路径：/Users/dev/studio"))
            XCTAssertTrue(prompt.contains("分支：未知"))
            XCTAssertTrue(prompt.contains("云端领先 2 个提交"))
            XCTAssertTrue(prompt.contains("最小修复"))
            XCTAssertFalse(prompt.contains(secret))
        }
    }

    func testWakeChoicePrefersAResumableSessionThenAnInstalledCLIThenATerminal() {
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        var project = makeProject(path: "/Users/dev/studio", branch: "main")
        project.sessions.recentSessions = [
            SessionRecord(tool: "claude", id: "claude1", cwd: project.path, startedAt: now, modified: now),
            SessionRecord(tool: "codex", id: "codex1", cwd: project.path, startedAt: now, modified: now.addingTimeInterval(60)),
        ]
        project.sessions.lastTool = "codex"
        XCTAssertEqual(
            DoctorAgentWake.choice(for: project, codexCLI: true, claudeCLI: true),
            .resume(tool: "codex", command: "codex resume codex1")
        )

        project.sessions.recentSessions = []
        XCTAssertEqual(
            DoctorAgentWake.choice(for: project, codexCLI: true, claudeCLI: true),
            .startCLI(tool: "codex")
        )
        project.sessions.lastTool = "claude"
        XCTAssertEqual(
            DoctorAgentWake.choice(for: project, codexCLI: false, claudeCLI: true),
            .startCLI(tool: "claude")
        )
        XCTAssertEqual(
            DoctorAgentWake.choice(for: project, codexCLI: false, claudeCLI: false),
            .openTerminal
        )
    }

    func testChannelPreviewNamesTheResumeCLIOrTerminal() {
        FizzL10n.$languageOverride.withValue(.chinese) {
            let resume = DoctorAgentChannel.preview(.resume(tool: "codex", command: "codex resume codex1"))
            XCTAssertEqual(resume.mark, .conversation(tool: "codex"))
            XCTAssertEqual(resume.title, "继续 Codex 对话")
            let cli = DoctorAgentChannel.preview(.startCLI(tool: "claude"))
            XCTAssertEqual(cli.mark, .conversation(tool: "claude"))
            XCTAssertEqual(cli.title, "打开 Claude Code")
            let terminal = DoctorAgentChannel.preview(.openTerminal)
            XCTAssertEqual(terminal.mark, .terminal)
            XCTAssertEqual(terminal.title, "打开终端")
        }
        FizzL10n.$languageOverride.withValue(.english) {
            XCTAssertEqual(
                DoctorAgentChannel.preview(.resume(tool: "claude", command: "claude --resume id")).title,
                "Resume Claude Code"
            )
            XCTAssertEqual(DoctorAgentChannel.preview(.startCLI(tool: "codex")).title, "Open Codex")
            XCTAssertEqual(DoctorAgentChannel.preview(.openTerminal).title, "Open Terminal")
        }
    }

    private func makeProject(path: String, branch: String?) -> RepoProject {
        RepoProject(
            path: path,
            name: "Studio",
            displayName: "Studio",
            group: "dev",
            recent: nil,
            branch: branch,
            lastCommit: nil,
            dirtyCount: 0,
            changes: .zero,
            ahead: 0,
            behind: 0,
            weekly: [:],
            stacks: [],
            size: .empty,
            cleanup: .empty,
            run: nil,
            sessions: .empty,
            intro: .empty,
            artwork: nil,
            test: nil,
            starred: true,
            color: nil,
            note: "",
            port: .stopped
        )
    }
}

import Foundation
import SwiftUI

enum DoctorAgentLaunchChoice: Equatable, Sendable {
    case resume(tool: String, command: String)
    case startCLI(tool: String)
    case openTerminal
}

struct DoctorAgentChannel: Equatable, Sendable {
    enum Mark: Equatable, Sendable {
        case conversation(tool: String)
        case terminal
    }

    let mark: Mark
    let title: String

    static func preview(_ choice: DoctorAgentLaunchChoice) -> Self {
        switch choice {
        case .resume(let tool, _):
            Self(
                mark: .conversation(tool: tool),
                title: FizzL10n.text(
                    "继续 \(HomeDashboardModel.toolTitle(tool)) 对话",
                    "Resume \(HomeDashboardModel.toolTitle(tool))"
                )
            )
        case .startCLI(let tool):
            Self(
                mark: .conversation(tool: tool),
                title: FizzL10n.text(
                    "打开 \(HomeDashboardModel.toolTitle(tool))",
                    "Open \(HomeDashboardModel.toolTitle(tool))"
                )
            )
        case .openTerminal:
            Self(mark: .terminal, title: FizzL10n.text("打开终端", "Open Terminal"))
        }
    }
}

enum DoctorAgentPromptBuilder {
    static func build(project: RepoProject, issue: DoctorIssue) -> String {
        let branch = project.branch?.trimmingCharacters(in: .whitespacesAndNewlines)
        let branchText = (branch?.isEmpty == false) ? branch! : FizzL10n.text("未知", "unknown")
        var lines = [
            FizzL10n.text(
                "请在这个本地项目里修复下面的体检问题。只改完成修复所需要的文件，不要改无关代码。",
                "Fix the doctor finding below in this local project. Change only the files the fix needs."
            ),
            "",
            FizzL10n.text("项目：\(project.displayName)", "Project: \(project.displayName)"),
            FizzL10n.text("路径：\(project.path)", "Path: \(project.path)"),
            FizzL10n.text("分支：\(branchText)", "Branch: \(branchText)"),
            "",
            FizzL10n.text("问题：\(issue.title)", "Finding: \(issue.title)"),
            FizzL10n.text("说明：\(issue.detail)", "Detail: \(issue.detail)"),
            "",
            FizzL10n.text("请这样处理：", "Do this:"),
        ]
        lines.append(contentsOf: instructions(project: project, issue: issue))
        lines.append("")
        lines.append(FizzL10n.text(
            "完成后用简短列表说明改了什么、为什么，并运行与这次改动相关的测试或检查。不要在回复、提交说明或日志里粘贴密钥、令牌或密码。",
            "When you finish, list what you changed and why, then run the tests or checks that cover the change. Do not paste secrets, tokens, or passwords into the reply, commit message, or logs."
        ))
        return SecretRedactor.redact(lines.joined(separator: "\n")).text
    }

    private static func instructions(project: RepoProject, issue: DoctorIssue) -> [String] {
        switch issue.fixAction {
        case .inspectTrackedSecrets(let files):
            let paths = files.map { relativePath($0, projectPath: project.path) }.filter { !$0.isEmpty }
            var lines = [
                FizzL10n.text(
                    "下面是体检点名的相对路径。逐个打开，判断是真实密钥还是测试样例、占位符。不要把文件内容抄进回复。",
                    "These are the relative paths from the check. Open each one and decide whether it is a real secret or a test fixture or placeholder. Do not paste file contents into the reply."
                ),
            ]
            if paths.isEmpty {
                lines.append(FizzL10n.text(
                    "体检没有给出具体文件。请在已跟踪的文件里查找疑似密钥，仍然不要输出明文。",
                    "The check did not name files. Look through tracked files for likely secrets, and still do not print secret values."
                ))
            } else {
                lines.append(contentsOf: paths.map { "- \($0)" })
            }
            lines.append(FizzL10n.text(
                "真实密钥移入项目根目录的 .env，代码改为读取环境变量，并把 .env 写入 .gitignore。测试样例可以保留，但要标明它不是真实凭证。",
                "Move real secrets into .env at the project root, read them from the environment, and add .env to .gitignore. Test fixtures can stay if you mark that they are not real credentials."
            ))
            lines.append(FizzL10n.text(
                "如果像 `.env.production` 这样的文件只含公开前端地址或公开变量、没有真实凭证，不要为了消除体检而把它复制到 `.env`，以免覆盖本地开发配置。若它本就不应被 Git 跟踪，用 `git rm --cached <文件>` 移出跟踪，并确认 `.gitignore` 规则覆盖它。",
                "If a file such as `.env.production` only contains public front-end URLs or public variables and no real credentials, do not copy it into `.env` just to clear the check; that can overwrite local development settings. If it should not be tracked, use `git rm --cached <file>` and confirm the `.gitignore` rule covers it."
            ))
            return lines
        case .installDependencies(let command):
            return [FizzL10n.text(
                "在项目目录安装依赖，命令是 `\(command)`。如果失败，根据错误修锁文件或配置后再试。不要改无关文件。",
                "Install dependencies from the project directory with `\(command)`. If it fails, fix the lockfile or config from the error and retry. Do not edit unrelated files."
            )]
        case .resolvePortConflict(let conflict):
            return [FizzL10n.text(
                "端口 \(conflict.port) 被占用（\(conflict.occupantSummary)）。先判断这是本项目的旧进程还是别的程序。不要结束无法确认归属的进程。如果应改本项目的开发端口，只改端口配置。",
                "Port \(conflict.port) is in use (\(conflict.occupantSummary)). Decide whether that is a leftover process from this project or another program. Do not stop a process you cannot identify. If this project should use another port, change only its port configuration."
            )]
        case .copyShellCommand(let command):
            return [FizzL10n.text(
                "本机运行时版本和项目要求不一致。先阅读再决定要不要运行这条切换命令：`\(command)`。切换后确认版本，并重新跑相关检查。",
                "The runtime on this Mac does not match the project. Read this switch command before you run it: `\(command)`. After switching, confirm the version and rerun the related checks."
            )]
        case .createEnvFromExample:
            return [FizzL10n.text(
                "根目录已有 .env.example。复制成 .env，只补缺失的键。不要把真实密钥写回仓库，并确认 .env 被忽略。",
                "The project root has .env.example. Copy it to .env and fill in only the missing keys. Do not commit real secrets, and make sure .env is ignored."
            )]
        case .addEnvToGitignore:
            return [FizzL10n.text(
                "把 .env 加入 .gitignore，并确认它没有被继续跟踪。不要展示 .env 的内容。",
                "Add .env to .gitignore and make sure it is not still tracked. Do not show the contents of .env."
            )]
        case .initGitRepository:
            return [FizzL10n.text(
                "这个目录还没有 Git 仓库。初始化仓库并补上合理的 .gitignore。不要提交密钥、依赖目录或构建产物。",
                "This directory is not a Git repository. Initialize one and add a sensible .gitignore. Do not commit secrets, dependency folders, or build output."
            )]
        case nil:
            return [FizzL10n.text(
                "根据上面的问题说明做最小修复。信息不够时，先指出需要确认的一点，再改代码。",
                "Make the smallest fix that addresses the finding above. If something important is missing, name that one question before editing."
            )]
        }
    }

    private static func relativePath(_ file: String, projectPath: String) -> String {
        var path = file.replacingOccurrences(of: "\\", with: "/")
        let root = projectPath.replacingOccurrences(of: "\\", with: "/")
        if path.hasPrefix(root + "/") {
            path = String(path.dropFirst(root.count + 1))
        } else if path.hasPrefix("/") {
            path = URL(fileURLWithPath: path).lastPathComponent
        }
        return path
    }
}

enum DoctorAgentWake {
    static func choice(for project: RepoProject, codexCLI: Bool, claudeCLI: Bool) -> DoctorAgentLaunchChoice {
        if let session = resumableSession(in: project), let command = session.resumeCommand {
            return .resume(tool: session.tool, command: command)
        }
        if let tool = installedAgent(for: project, codexCLI: codexCLI, claudeCLI: claudeCLI) {
            return .startCLI(tool: tool)
        }
        return .openTerminal
    }

    @MainActor
    static func wake(project: RepoProject, prompt: String) async {
        let copied = SystemActions.writeClipboard(prompt)
        let codex = await SessionResumeService.probe(tool: "codex")
        let claude = await SessionResumeService.probe(tool: "claude")
        switch choice(for: project, codexCLI: codex.cli.isAvailable, claudeCLI: claude.cli.isAvailable) {
        case .resume:
            if let session = resumableSession(in: project) {
                let result = await SessionResumeService.resume(session: session, projectPath: project.path)
                if result.success {
                    announce(copied: copied, subtitle: result.message, succeeded: true)
                    return
                }
            }
            if let tool = installedAgent(for: project, codexCLI: codex.cli.isAvailable, claudeCLI: claude.cli.isAvailable) {
                await launch(tool: tool, command: tool, project: project, copied: copied)
                return
            }
            openTerminal(project, copied: copied)
        case .startCLI(let tool):
            await launch(tool: tool, command: tool, project: project, copied: copied)
        case .openTerminal:
            openTerminal(project, copied: copied)
        }
    }

    private static func resumableSession(in project: RepoProject) -> SessionRecord? {
        project.sessions.recentSessions
            .filter { $0.kind == .conversation && ($0.tool == "codex" || $0.tool == "claude") && $0.resumeCommand != nil }
            .max { $0.modified < $1.modified }
    }

    private static func installedAgent(for project: RepoProject, codexCLI: Bool, claudeCLI: Bool) -> String? {
        switch project.sessions.lastTool {
        case "codex" where codexCLI: return "codex"
        case "claude" where claudeCLI: return "claude"
        default:
            if codexCLI { return "codex" }
            if claudeCLI { return "claude" }
            return nil
        }
    }

    @MainActor
    private static func launch(tool: String, command: String, project: RepoProject, copied: Bool) async {
        let outcome = await TerminalLauncher.launch(
            tool: tool,
            cwd: project.path,
            command: command,
            terminal: TerminalLauncher.effectiveTerminal()
        )
        if outcome.success {
            announce(copied: copied, subtitle: outcome.message, succeeded: true)
        } else {
            openTerminal(project, copied: copied, subtitle: outcome.message)
        }
    }

    @MainActor
    private static func openTerminal(_ project: RepoProject, copied: Bool, subtitle: String? = nil) {
        SystemActions.openTerminal(project.path)
        announce(copied: copied, subtitle: subtitle, succeeded: copied)
    }

    @MainActor
    private static func announce(copied: Bool, subtitle: String?, succeeded: Bool) {
        let title = copied
            ? FizzL10n.text("已复制修复提示词，直接粘贴即可开始", "Copied the fix prompt. Paste it to begin.")
            : FizzL10n.text("无法写入剪贴板，请先点「复制给 Agent」", "Couldn’t copy the prompt. Use Copy for Agent first.")
        ToastCenter.shared.show(
            title,
            symbol: "terminal",
            tint: succeeded ? FizzTheme.statusSuccess : FizzTheme.statusWarning,
            subtitle: subtitle
        )
    }
}

import Foundation

struct MachineToolStatus: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let path: String?
    var version: String? = nil
    var isLocalRecord = false

    var label: String? {
        if isLocalRecord { return FizzL10n.text("有本机记录", "Local records") }
        guard path != nil || version != nil else { return nil }
        return version ?? FizzL10n.text("可用", "Ready")
    }

    var introduction: String? {
        switch id {
        case "git": FizzL10n.text("记录代码改动。可以比较版本、撤回改动，也能与他人协作。", "Tracks changes so you can compare versions, undo changes, and collaborate.")
        case "node": FizzL10n.text("让 JavaScript 在浏览器之外运行。网页项目常用它启动本地预览。", "Runs JavaScript outside the browser. Web projects often use it to start a local preview.")
        case "npm", "pnpm", "yarn": FizzL10n.text("安装网页项目需要的代码库，也能运行项目里定义的启动、测试和构建命令。", "Installs libraries for web projects and runs their start, test, and build commands.")
        case "bun": FizzL10n.text("运行 JavaScript 和 TypeScript，也能装依赖、打包网页和跑测试。", "Runs JavaScript and TypeScript, installs dependencies, bundles sites, and runs tests.")
        case "deno": FizzL10n.text("运行 JavaScript 和 TypeScript，常用于命令行脚本和网页后端。", "Runs JavaScript and TypeScript for scripts and web servers.")
        case "python": FizzL10n.text("运行 Python 脚本，常用来自动处理文件、分析数据或搭建后端。", "Runs Python scripts for tasks such as automating files, analyzing data, and building servers.")
        case "uv": FizzL10n.text("给 Python 项目准备独立环境，并安装它需要的代码库。", "Sets up a separate environment and installs the libraries a Python project needs.")
        case "pipx": FizzL10n.text("单独安装 Python 命令行工具，避免它们的依赖影响其他项目。", "Installs Python command-line tools in separate environments so their dependencies stay isolated.")
        case "go": FizzL10n.text("构建和运行 Go 程序，常用来做服务端和命令行工具。", "Builds and runs Go programs, often servers and command-line tools.")
        case "rustc": FizzL10n.text("把 Rust 代码编译成可运行的程序，常见于系统和性能敏感的工具。", "Compiles Rust code into runnable programs, often for systems and performance-sensitive tools.")
        case "cargo": FizzL10n.text("为 Rust 项目装依赖、编译和跑测试。", "Installs dependencies, builds, and runs tests for Rust projects.")
        case "ruby": FizzL10n.text("运行 Ruby 脚本和应用，比如用 Rails 写的网页后端。", "Runs Ruby scripts and apps, including web backends built with Rails.")
        case "swift": FizzL10n.text("构建和运行 Swift 代码。Mac、iPhone 应用经常用到它。", "Builds and runs Swift code, commonly used for Mac and iPhone apps.")
        case "xcode": FizzL10n.text("Apple 的开发环境，用来编写、运行和调试 Mac、iPhone 等平台的应用。", "Apple’s development environment for writing, running, and debugging apps for Mac, iPhone, and other Apple platforms.")
        case "java": FizzL10n.text("运行 Java 程序，常用于后端服务和部分项目的构建工具。", "Runs Java programs, often backend services and project build tools.")
        case "docker": FizzL10n.text("在隔离的环境里启动应用和依赖，比如给项目临时开一个数据库。", "Starts apps and their dependencies in isolated environments, such as a local database for a project.")
        case "brew": FizzL10n.text("在 Mac 上安装和更新常用开发工具，比如 Git 和 Python。", "Installs and updates developer tools on a Mac, such as Git and Python.")
        case "claude", "codex", "gemini", "deepseek", "grok", "opencode":
            FizzL10n.text("在本机项目中协助读代码、修改文件和运行检查的 AI 工具。", "An AI tool for reading code, editing files, and running checks in a local project.")
        case "cursor", "trae", "windsurf", "agy":
            FizzL10n.text("带有 AI 助手的开发环境，可以一边编辑项目，一边查看和处理代码改动。", "An editor with an AI assistant for working on a project and reviewing code changes.")
        default: nil
        }
    }
}

enum DoctorToolchainInventory {
    static let runtimes: Set<RuntimeKind> = [.node, .python, .go, .rust, .ruby, .swift]

    static func read(
        versions: RuntimeVersionEnvironment,
        gitAvailable: Bool,
        home: URL = AppPaths.home,
        applications: [URL]? = nil,
        executableDirectories: [String]? = nil
    ) -> (environment: [MachineToolStatus], agents: [MachineToolStatus]) {
        let localBins = [
            ".local/bin", ".npm-global/bin", "Library/pnpm", ".bun/bin", ".cargo/bin", ".deno/bin",
            ".grok/bin", ".opencode/bin", ".volta/bin", ".asdf/shims", ".mise/shims", ".pyenv/shims",
            ".sdkman/candidates/java/current/bin", ".docker/bin", ".dsh/bin",
        ].map { home.appendingPathComponent($0).path }
        let cliPath = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        let bins = executableDirectories ?? cliPath.filter { $0.hasPrefix("/") } + localBins + [
            "/opt/homebrew/bin", "/usr/local/bin", "/opt/local/bin", "/usr/local/go/bin",
            "/opt/homebrew/opt/openjdk/bin", "/usr/local/opt/openjdk/bin", "/usr/bin",
        ]
        let appRoots = applications ?? [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]

        func isExecutable(_ path: String) -> Bool {
            var directory: ObjCBool = false
            return FileManager.default.fileExists(atPath: path, isDirectory: &directory)
                && !directory.boolValue && FileManager.default.isExecutableFile(atPath: path)
        }

        func executable(_ name: String, ignoring excluded: Set<String> = []) -> String? {
            bins.lazy.map { "\($0)/\(name)" }.first { !excluded.contains(PathTools.normalize($0)) && isExecutable($0) }
        }

        func app(_ name: String) -> (path: String, version: String?)? {
            for root in appRoots {
                let url = root.appendingPathComponent(name + ".app")
                guard let bundle = Bundle(url: url), let binary = bundle.executableURL, isExecutable(binary.path) else { continue }
                return (url.path, bundle.infoDictionary?["CFBundleShortVersionString"] as? String)
            }
            return nil
        }

        func version(_ runtime: RuntimeKind) -> String? {
            versions[runtime].flatMap(RuntimeVersion.init)?.description
        }

        var environment: [MachineToolStatus] = [
            .init(id: "git", title: "Git", path: gitAvailable ? (executable("git") ?? DoctorCommand.git) : nil),
            .init(id: "node", title: "Node.js", path: executable("node"), version: version(.node)),
        ]
        let extras: [(String, String, RuntimeKind?)] = [
            ("npm", "npm", nil), ("pnpm", "pnpm", nil), ("yarn", "Yarn", nil), ("bun", "Bun", nil),
            ("deno", "Deno", nil), ("python", "Python", .python), ("uv", "uv", nil), ("pipx", "pipx", nil), ("go", "Go", .go),
            ("rustc", "Rust", .rust), ("cargo", "Cargo", nil), ("ruby", "Ruby", .ruby),
            ("swift", "Swift", .swift), ("xcode", "Xcode", nil), ("java", "Java", nil), ("docker", "Docker", nil), ("brew", "Homebrew", nil),
        ]
        for (id, title, runtime) in extras {
            if id == "xcode" {
                if let installed = app(title) {
                    environment.append(.init(id: id, title: title, path: installed.path, version: installed.version))
                }
                continue
            }
            let command = id == "python" ? "python3" : id
            let ignored: Set<String> = ["python", "java", "swift"].contains(id) ? ["/usr/bin/\(command)"] : []
            let path = executable(command, ignoring: ignored)
            let detectedVersion = runtime.flatMap { version($0) }
            if id == "python" || path != nil || detectedVersion != nil {
                environment.append(.init(id: id, title: title, path: path, version: detectedVersion))
            }
        }

        let specifications: [(DetectedTool, String, String?)] = [
            (.claude, "claude", nil), (.codex, "codex", "Codex"), (.gemini, "gemini", nil),
            (.deepseek, "deepseek-harness", "DeepSeek Harness"), (.grok, "grok", "Grok"),
            (.opencode, "opencode", "OpenCode"), (.cursor, "cursor", "Cursor"), (.trae, "trae", "Trae"),
            (.windsurf, "windsurf", "Windsurf"), (.agy, "agy", "Antigravity"),
        ]
        let agents = specifications.compactMap { (tool, command, bundle) -> MachineToolStatus? in
            let title = tool == .codex ? "Codex CLI" : tool.title
            if let path = executable(command) { return .init(id: tool.id, title: title, path: path) }
            if let bundle, let installed = app(bundle) {
                return .init(id: tool.id, title: tool.title, path: installed.path, version: installed.version)
            }
            if tool == .deepseek {
                let dsh = home.appendingPathComponent(".dsh/bin/dsh").path
                if isExecutable(dsh) { return .init(id: tool.id, title: title, path: dsh) }
                let directory = home.appendingPathComponent(".dsh/storages/session_projcache/sessions")
                if FileTools.childEntries(of: directory).contains(where: { $0.pathExtension == "json" }) {
                    return .init(id: tool.id, title: title, path: directory.path, isLocalRecord: true)
                }
            }
            return [.claude, .codex, .gemini, .deepseek].contains(tool) ? .init(id: tool.id, title: title, path: nil) : nil
        }
        return (environment, agents)
    }
}

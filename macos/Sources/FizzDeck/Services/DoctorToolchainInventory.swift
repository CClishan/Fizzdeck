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
            .init(id: "python", title: "Python", path: executable("python3", ignoring: ["/usr/bin/python3"]), version: version(.python)),
        ]
        let extras: [(String, String, RuntimeKind?)] = [
            ("npm", "npm", nil), ("pnpm", "pnpm", nil), ("yarn", "Yarn", nil), ("bun", "Bun", nil),
            ("deno", "Deno", nil), ("uv", "uv", nil), ("pipx", "pipx", nil), ("go", "Go", .go),
            ("rustc", "Rust", .rust), ("cargo", "Cargo", nil), ("ruby", "Ruby", .ruby),
            ("swift", "Swift", .swift), ("java", "Java", nil), ("docker", "Docker", nil), ("brew", "Homebrew", nil),
        ]
        for (id, title, runtime) in extras {
            let ignored: Set<String> = id == "java" ? ["/usr/bin/java"] : (id == "swift" ? ["/usr/bin/swift"] : [])
            let path = executable(id, ignoring: ignored)
            let detectedVersion = runtime.flatMap { version($0) }
            if path != nil || detectedVersion != nil {
                environment.append(.init(id: id, title: title, path: path, version: detectedVersion))
            }
        }
        if let xcode = app("Xcode") { environment.append(.init(id: "xcode", title: "Xcode", path: xcode.path, version: xcode.version)) }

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

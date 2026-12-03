import AppKit
import SwiftUI

enum ConversationModelMark: String, CaseIterable {
    case openAI = "openai"
    case claude = "claude-color"
    case gemini = "gemini-color"
    case deepSeek = "deepseek-color"
    case qwen = "qwen-color"
    case kimi = "kimi-color"
    case glm = "zai"
    case grok = "grok"
    case minimax = "minimax-color"
    case mistral = "mistral-color"
    case llama = "meta-color"
    case doubao = "doubao-color"
    case codex, cursor, opencode, windsurf
    case trae = "trae-color"
    case antigravity = "antigravity-color"

    init?(model: String?) {
        // Only the last component identifies the model. Gateway and provider prefixes can differ.
        guard let id = model?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .split(separator: "/").last?.split(separator: ":", maxSplits: 1).first else { return nil }

        func matches(_ stems: String...) -> Bool {
            stems.contains { stem in
                guard id.hasPrefix(stem) else { return false }
                guard let next = id.dropFirst(stem.count).first else { return true }
                return next == "-" || next == "." || next.isNumber
            }
        }

        if matches("gpt", "chatgpt", "codex-mini") || ["o1", "o3", "o4"].contains(where: {
            id == $0 || id.hasPrefix($0 + "-")
        }) { self = .openAI }
        else if matches("claude", "anthropic.claude", "us.anthropic.claude", "eu.anthropic.claude", "apac.anthropic.claude", "global.anthropic.claude") { self = .claude }
        else if matches("gemini") { self = .gemini }
        else if matches("deepseek") { self = .deepSeek }
        else if matches("qwen", "qwq", "qvq") { self = .qwen }
        else if matches("kimi", "moonshot") { self = .kimi }
        else if matches("glm", "chatglm") { self = .glm }
        else if matches("grok") { self = .grok }
        else if matches("minimax") { self = .minimax }
        else if matches("mistral", "mixtral", "ministral", "codestral", "devstral", "magistral", "pixtral") { self = .mistral }
        else if matches("llama", "meta-llama") { self = .llama }
        else if matches("doubao") { self = .doubao }
        else { return nil }
    }

    init?(model: String?, tool: DetectedTool?) {
        if let mark = Self(model: model) {
            self = mark
            return
        }
        switch tool {
        case .codex: self = .codex
        case .claude: self = .claude
        case .gemini: self = .gemini
        case .deepseek: self = .deepSeek
        case .grok: self = .grok
        case .cursor: self = .cursor
        case .opencode: self = .opencode
        case .windsurf: self = .windsurf
        case .trae: self = .trae
        case .agy: self = .antigravity
        case .pi: self = .opencode
        case nil: return nil
        }
    }

    func usesTemplate(dark: Bool) -> Bool {
        switch self {
        case .openAI, .glm, .grok, .codex, .cursor, .opencode, .windsurf: true
        case .qwen, .kimi: dark
        default: false
        }
    }

    var templateInk: Color {
        switch self {
        case .openAI, .windsurf: FizzTheme.greenInk
        case .glm, .kimi, .codex: FizzTheme.blueInk
        case .qwen, .opencode: FizzTheme.violetInk
        default: FizzTheme.secondaryInk
        }
    }

    @MainActor var image: NSImage? { Self.images[self] }

    @MainActor private static let images: [Self: NSImage] = {
        let main = Bundle.main
        let packaged = main.bundleURL.pathExtension == "app" && main.executableURL?.lastPathComponent == "FizzDeck"
        let bundle = packaged ? main : Bundle.module
        let folder = packaged ? "Icons/Models" : "Models"
        return allCases.reduce(into: [:]) { images, mark in
            if let url = bundle.url(forResource: mark.rawValue, withExtension: "png", subdirectory: folder) {
                images[mark] = NSImage(contentsOf: url)
            }
        }
    }()
}

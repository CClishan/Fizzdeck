import Foundation

enum PricingCatalog {
    enum UnpricedReason: CaseIterable, Error {
        case unresolvedRoute, missingModel, missingPrice, missingUsage, incompleteUsage, cacheWrite, inputTier, unusableCost

        var title: String {
            switch self {
            case .unresolvedRoute: FizzL10n.text("路由未记录实际型号", "Route did not report its model")
            case .missingModel: FizzL10n.text("缺少可确认的型号", "No confirmed model")
            case .missingPrice: FizzL10n.text("无匹配价目", "No matching price")
            case .missingUsage: FizzL10n.text("没有用量记录", "No usage recorded")
            case .incompleteUsage: FizzL10n.text("用量分项不足", "Incomplete usage breakdown")
            case .cacheWrite: FizzL10n.text("缺少缓存写入档位", "Unknown cache write tier")
            case .inputTier: FizzL10n.text("缺少单次输入档位", "Unknown input tier per request")
            case .unusableCost: FizzL10n.text("没有可用金额", "No usable amount")
            }
        }
    }

    // USD per million tokens. See docs/MODEL_PRICING.md for sources and limits.
    private struct Price {
        let input: Double
        let cachedInput: Double?
        let output: Double
        var maxStandardInput: Int? = nil
    }

    static func estimate(model: String?, usage: TokenUsage?, tool: String? = nil) -> Double? {
        try? quote(model: model, usage: usage, tool: tool).get()
    }

    static func quote(model: String?, usage: TokenUsage?, tool: String?) -> Result<Double, UnpricedReason> {
        guard let usage, !usage.isEmpty else { return .failure(.missingUsage) }
        guard let model = model?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !model.isEmpty, model != "<synthetic>" else { return .failure(.missingModel) }
        guard let price = price(for: model) else {
            let path = model.split(separator: "/", maxSplits: 1)
            let route = path.count > 1 && ["auto", "agentrouter", "65535-space", "workbuddy-ai"].contains(path[0])
            return .failure(route ? .unresolvedRoute : .missingPrice)
        }
        guard usage.inputTokens >= 0, usage.cachedInputTokens >= 0, usage.outputTokens >= 0,
              usage.reasoningOutputTokens >= 0, usage.cacheWriteInputTokens >= 0 else { return .failure(.incompleteUsage) }
        guard usage.cacheWriteInputTokens == 0 else { return .failure(.cacheWrite) }

        // Claude logs cache reads beside input; Gemini CLI logs thinking beside output.
        let cached = Double(usage.cachedInputTokens)
        let reasoning = Double(usage.reasoningOutputTokens)
        let input = Double(usage.inputTokens) + (tool == "claude" ? cached : 0)
        let output = Double(usage.outputTokens) + (tool == "gemini" ? reasoning : 0)
        guard input + output == Double(usage.totalTokens), cached <= input, reasoning <= output else { return .failure(.incompleteUsage) }
        guard cached == 0 || price.cachedInput != nil else { return .failure(.missingPrice) }
        // A session's total only rules a longer prompt out; it cannot prove one occurred.
        if let limit = price.maxStandardInput, input > Double(limit) { return .failure(.inputTier) }
        return .success(((input - cached) * price.input + cached * (price.cachedInput ?? 0) + output * price.output) / 1_000_000)
    }

    static func singleRecordedModel(_ models: Set<String>) -> String? {
        guard models.count > 1 else { return models.first }
        let names = Set(models.map { modelKey(for: $0.lowercased()) ?? $0 })
        guard names.count == 1, let name = names.first, price(for: name) != nil else { return nil }
        return name
    }

    private static func modelKey(for id: String) -> String? {
        switch id {
        case "opencode-go/deepseek-v4.1-flash", "tokeplus-ds/deepseek/deepseek-v4.1-flash-1017":
            return "deepseek-v4.1-flash-1017"
        case "opencode-go/deepseek-v4-pro":
            return "deepseek-v4-pro"
        case "our-free-model/gemini/gemini-3.8-flash":
            return "gemini-3.8-flash"
        default:
            let path = id.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
            if path.count == 1 { return id }
            guard let prefix = providerPrefixes[path[0]], path[1].hasPrefix(prefix) else { return nil }
            return String(path[1])
        }
    }

    private static func price(for id: String) -> Price? {
        guard let name = modelKey(for: id) else { return nil }
        switch name {
        case "gpt-6-astra":
            return Price(input: 10, cachedInput: 1, output: 50, maxStandardInput: 272_000)
        case "gpt-6.1-sol":
            return Price(input: 2, cachedInput: 0.10, output: 10, maxStandardInput: 272_000)
        case "gpt-5.5", "gpt-5.5-2026-04-23":
            return Price(input: 5, cachedInput: 0.50, output: 30, maxStandardInput: 272_000)
        case "gpt-5.4", "gpt-5.4-2026-03-05":
            return Price(input: 2.50, cachedInput: 0.25, output: 15, maxStandardInput: 272_000)
        case "gpt-5.4-pro", "gpt-5.4-pro-2026-03-05":
            return Price(input: 30, cachedInput: nil, output: 180, maxStandardInput: 272_000)
        case "gpt-5.4-mini", "gpt-5.4-mini-2026-03-17":
            return Price(input: 0.75, cachedInput: 0.075, output: 4.50)
        case "gpt-5.4-nano", "gpt-5.4-nano-2026-03-17":
            return Price(input: 0.20, cachedInput: 0.02, output: 1.25)
        case "gpt-5.3-codex", "gpt-5.2-codex", "gpt-5.2", "gpt-5.2-2025-12-11":
            return Price(input: 1.75, cachedInput: 0.175, output: 14)
        case "gpt-5.2-pro", "gpt-5.2-pro-2025-12-11":
            return Price(input: 21, cachedInput: nil, output: 168)
        case "gpt-5.1", "gpt-5.1-2025-11-13", "gpt-5.1-codex", "gpt-5.1-codex-max",
             "gpt-5", "gpt-5-2025-08-07", "gpt-5-codex":
            return Price(input: 1.25, cachedInput: 0.125, output: 10)
        case "gpt-5-mini", "gpt-5-mini-2025-08-07", "gpt-5.1-codex-mini":
            return Price(input: 0.25, cachedInput: 0.025, output: 2)
        case "gpt-5-nano", "gpt-5-nano-2025-08-07":
            return Price(input: 0.05, cachedInput: 0.005, output: 0.40)
        case "gpt-4.1", "gpt-4.1-2025-04-14":
            return Price(input: 2, cachedInput: 0.50, output: 8)
        case "gpt-4.1-mini", "gpt-4.1-mini-2025-04-14":
            return Price(input: 0.40, cachedInput: 0.10, output: 1.60)
        case "gpt-4.1-nano", "gpt-4.1-nano-2025-04-14":
            return Price(input: 0.10, cachedInput: 0.025, output: 0.40)
        case "gpt-4o", "gpt-4o-2024-11-20", "gpt-4o-2024-08-06":
            return Price(input: 2.50, cachedInput: 1.25, output: 10)
        case "gpt-4o-2024-05-13":
            return Price(input: 5, cachedInput: nil, output: 15)
        case "gpt-4o-mini", "gpt-4o-mini-2024-07-18":
            return Price(input: 0.15, cachedInput: 0.075, output: 0.60)
        case "claude-opus-5-5", "claude-opus-5.5":
            return Price(input: 4, cachedInput: 0.20, output: 20)
        case "claude-opus-5", "claude-opus-4-8", "claude-opus-4-7", "claude-opus-4-6",
             "claude-opus-4-5", "claude-opus-4-5-20251101":
            return Price(input: 5, cachedInput: 0.50, output: 25)
        case "claude-opus-4-1", "claude-opus-4-1-20250805", "claude-opus-4-20250514":
            return Price(input: 15, cachedInput: 1.50, output: 75)
        case "claude-sonnet-5-5":
            return Price(input: 2, cachedInput: 0.10, output: 10)
        case "claude-sonnet-5":
            return Price(input: 2, cachedInput: 0.20, output: 10)
        case "claude-sonnet-4-6", "claude-sonnet-4-5", "claude-sonnet-4-5-20250929", "claude-sonnet-4-20250514":
            return Price(input: 3, cachedInput: 0.30, output: 15)
        case "claude-haiku-5-5":
            return Price(input: 0.10, cachedInput: 0.01, output: 0.50, maxStandardInput: 100_000)
        case "claude-haiku-4-5", "claude-haiku-4.5", "claude-haiku-4-5-20251001":
            return Price(input: 1, cachedInput: 0.10, output: 5)
        case "deepseek-flash", "deepseek-v4-flash", "deepseek-v4-flash-vision-exp", "deepseek-v4.1-flash-1017":
            return Price(input: 0.30, cachedInput: 0.006, output: 1.20)
        case "deepseek-v4-pro":
            return Price(input: 1.32, cachedInput: 0.044, output: 3.96)
        case "gemini-4-neon", "gemini-4-neon-high":
            return Price(input: 3, cachedInput: 0.15, output: 15)
        case "gemini-4-hydrogen", "gemini-4-hydrogen-high":
            return Price(input: 1.50, cachedInput: 0.075, output: 7.50)
        case "gemini-3.8-flash", "gemini-3.8-flash-medium":
            return Price(input: 0.75, cachedInput: 0.075, output: 3.75)
        case "grok-4.7", "grok-4.7-latest", "grok-4.6", "grok-4.6-latest":
            return Price(input: 2, cachedInput: 0.50, output: 6, maxStandardInput: 199_999)
        case "grok-4.5":
            return Price(input: 2, cachedInput: 0.30, output: 6, maxStandardInput: 199_999)
        case "grok-4.3", "grok-4.20-0309-reasoning", "grok-4.20-0309-non-reasoning", "grok-4.20-multi-agent-0309":
            return Price(input: 1.25, cachedInput: 0.20, output: 2.50, maxStandardInput: 199_999)
        default:
            return nil
        }
    }

    private static let providerPrefixes: [Substring: String] = [
        "openai": "gpt-", "anthropic": "claude-", "deepseek": "deepseek-",
        "gemini": "gemini-", "google": "gemini-", "models": "gemini-", "xai": "grok-",
    ]
}

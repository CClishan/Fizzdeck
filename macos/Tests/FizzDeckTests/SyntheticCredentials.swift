import Foundation

/// Synthetic credentials for redaction tests. None of these are real values.
enum SyntheticCredentials {
    static let openAI = ["sk", "proj", "fixture", String(repeating: "0", count: 16)].joined(separator: "-")
    static let anthropic = ["sk", "ant", "api03", "fixture", String(repeating: "1", count: 16)].joined(separator: "-")
    static let github = "ghp_" + "fixture" + String(repeating: "2", count: 20)
    static let aws = "AKIA" + "FIXTURE" + String(repeating: "3", count: 9)
    static let bearer = ["fixture", "bearer", String(repeating: "4", count: 20)].joined(separator: "-")
    static let plain = ["not", "a", "real", "credential"].joined(separator: "_")
}

import Foundation

enum EnvFileRole: Equatable, Sendable {
    case template
    case localPrivate
    case modeConfig
}

enum EnvFilePolicy {
    private static let templateSuffixes = [".example", ".sample", ".template", ".dist"]
    private static let sensitiveFragments = [
        "SECRET", "TOKEN", "PASSWORD", "PASSWD", "PRIVATE", "API_KEY", "ACCESS_KEY",
        "CREDENTIAL", "DSN", "APIKEY", "ACCESSKEY", "SIGNING_KEY", "ENCRYPTION_KEY",
        "MASTER_KEY", "APP_KEY", "JWT", "WEBHOOK", "CONNECTION_STRING", "CONN_STR",
    ]
    private static let publicAuthSuffixes = [
        "_URL", "_HOST", "_DOMAIN", "_ORIGIN", "_ENDPOINT", "_REDIRECT", "_CALLBACK_URL",
    ]

    private static let privateKeyRegex = try? NSRegularExpression(
        pattern: #"(?i)-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----"#
    )
    private static let sharedSecretRegex = try? NSRegularExpression(pattern: DoctorService.secretPattern)
    private static let credentialURIRegex = try? NSRegularExpression(
        pattern: #"(?i)[a-z][a-z0-9+.-]*://[^/\s:@'"?#]*?:[^/\s@'"?#]+?@"#
    )
    private static let highConfidenceTokenRegex = try? NSRegularExpression(
        pattern: #"(?:\b(?:sk_live_|rk_live_|whsec_|glpat-|npm_)[A-Za-z0-9_-]{8,}|\bSG\.[A-Za-z0-9_-]{16,}\.[A-Za-z0-9_-]{16,}|\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,})"#
    )

    static func role(forFileName fileName: String) -> EnvFileRole? {
        let name = URL(fileURLWithPath: fileName).lastPathComponent.lowercased()
        guard name == ".env" || name.hasPrefix(".env.") else { return nil }
        if templateSuffixes.contains(where: name.hasSuffix) {
            return .template
        }
        if name == ".env" || name == ".env.local" || name == ".env.keys" || name.hasSuffix(".local") {
            return .localPrivate
        }
        return .modeConfig
    }

    static func requiresProtection(fileName: String, in directory: URL) -> Bool {
        switch role(forFileName: fileName) {
        case nil, .template:
            return false
        case .localPrivate:
            return true
        case .modeConfig:
            guard let text = DoctorInputs.textIfReadable(
                directory.appendingPathComponent(fileName),
                limit: 64 * 1024
            ) else {
                return true
            }
            return containsSensitiveContent(text)
        }
    }

    static func containsSensitiveContent(_ text: String) -> Bool {
        if SecretRedactor.containsSecret(text) {
            return true
        }
        if matches(sharedSecretRegex, in: text) {
            return true
        }
        if matches(privateKeyRegex, in: text)
            || matches(credentialURIRegex, in: text)
            || matches(highConfidenceTokenRegex, in: text) {
            return true
        }

        for rawLine in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            var line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") {
                continue
            }

            if line.lowercased().hasPrefix("export") {
                let remainder = line.dropFirst("export".count)
                if let first = remainder.first, first.isWhitespace {
                    line = remainder.drop(while: { $0.isWhitespace }).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }

            guard let separator = line.firstIndex(of: "=") else { return true }
            let key = line[..<separator].trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard !key.isEmpty else { return true }

            let rawValue = line[line.index(after: separator)...]
            let trimmedRaw = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            var value = trimmedRaw
            if value.count >= 2,
               let first = value.first,
               let last = value.last,
               (first == "\"" || first == "'"),
               first == last {
                value.removeFirst()
                value.removeLast()
            } else if rawValue.first?.isWhitespace == true, trimmedRaw.hasPrefix("#") {
                value = ""
            } else if let range = value.range(of: #"[ \t]+#"#, options: .regularExpression) {
                value = value[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            }

            if isSensitiveKey(key), !value.isEmpty {
                return true
            }
        }
        return false
    }

    static func protectedEnvNames(in directory: URL) -> [String] {
        DoctorInputs.envNames(in: directory)
            .filter { name in
                FileTools.exists(directory.appendingPathComponent(name))
                    && requiresProtection(fileName: name, in: directory)
            }
            .sorted()
    }

    private static func isSensitiveKey(_ key: String) -> Bool {
        if sensitiveFragments.contains(where: key.contains) {
            return true
        }

        let segments = Set(key.split(separator: "_").map(String.init))
        if segments.contains("PWD") || segments.contains("PASS") {
            return true
        }
        return segments.contains("AUTH")
            && !publicAuthSuffixes.contains(where: key.hasSuffix)
    }

    private static func matches(_ regex: NSRegularExpression?, in text: String) -> Bool {
        guard let regex else { return false }
        return regex.firstMatch(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)) != nil
    }
}

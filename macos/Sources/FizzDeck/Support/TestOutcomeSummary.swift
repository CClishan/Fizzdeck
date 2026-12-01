import Foundation

struct TestOutcomeSummary: Equatable, Sendable {
    let passed: Int
    let failed: Int

    var label: String {
        FizzL10n.text("\(passed) 通过 · \(failed) 失败", "\(passed) passed · \(failed) failed")
    }

    static func parse(_ output: String) -> Self? {
        let text = String(output.suffix(32_000))

        // Vitest reports both file counts and test counts. Use only the test summary.
        if let line = text.split(whereSeparator: \.isNewline).last(where: {
            $0.range(of: #"^\s*Tests\s+\d"#, options: .regularExpression) != nil
        }) {
            return counts(in: String(line))
        }

        if let line = lastLine(in: text, matching: #"Tests run:\s*\d+[^\n]*Failures:\s*\d+"#),
           let counts = captures(in: line, pattern: #"Tests run:\s*(\d+)[^\n]*?Failures:\s*(\d+)"#), counts.count == 2 {
            return summary(total: counts[0], failed: counts[1],
                           errors: firstCapture(in: line, pattern: #"Errors:\s*(\d+)"#) ?? 0,
                           skipped: firstCapture(in: line, pattern: #"Skipped:\s*(\d+)"#) ?? 0)
        }

        if let line = lastLine(in: text, matching: #"Executed\s+\d+\s+tests?,[^\n]*\d+\s+failures?"#),
           let counts = captures(in: line, pattern: #"Executed\s+(\d+)\s+tests?,[^\n]*?\b(\d+)\s+failures?"#), counts.count == 2 {
            return summary(total: counts[0], failed: counts[1],
                           skipped: firstCapture(in: line, pattern: #"(\d+)\s+tests?\s+skipped"#) ?? 0)
        }

        if let counts = captures(
            in: text,
            pattern: #"(\d+)\s+passing(?:,|\s|$).*?(\d+)\s+failing"#
        ), counts.count == 2 {
            return TestOutcomeSummary(passed: counts[0], failed: counts[1])
        }

        if let passed = firstCapture(in: text, pattern: #"Test run with\s+(\d+)\s+tests?\s+passed"#) {
            return Self(passed: passed, failed: 0)
        }
        return nil
    }

    private static func counts(in line: String) -> Self? {
        let passed = firstCapture(in: line, pattern: #"(\d+)\s+passed\b"#)
        let failed = firstCapture(in: line, pattern: #"(\d+)\s+failed\b"#)
        guard passed != nil || failed != nil else { return nil }
        return Self(passed: passed ?? 0, failed: failed ?? 0)
    }

    private static func summary(total: Int, failed: Int, errors: Int = 0, skipped: Int = 0) -> TestOutcomeSummary? {
        guard failed <= total, errors <= total - failed, skipped <= total - failed - errors else { return nil }
        return TestOutcomeSummary(passed: total - failed - errors - skipped, failed: failed + errors)
    }

    private static func lastLine(in text: String, matching pattern: String) -> String? {
        text.split(whereSeparator: \.isNewline).last { $0.range(of: pattern, options: .regularExpression) != nil }.map(String.init)
    }

    private static func captures(in text: String, pattern: String) -> [Int]? {
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.caseInsensitive, .dotMatchesLineSeparators]
        ) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.matches(in: text, range: range).last else { return nil }
        return (1..<match.numberOfRanges).compactMap { index in
            guard let range = Range(match.range(at: index), in: text) else { return nil }
            return Int(text[range])
        }
    }

    private static func firstCapture(in text: String, pattern: String) -> Int? {
        captures(in: text, pattern: pattern)?.first
    }
}

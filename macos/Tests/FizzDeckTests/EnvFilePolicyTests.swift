import Foundation
import XCTest
@testable import FizzDeck

final class EnvFilePolicyTests: XCTestCase {
    private func makeTempDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("FizzDeckEnvPolicy-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func write(_ text: String, to directory: URL, name: String) throws {
        try text.write(to: directory.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }

    func testRoleClassificationUsesTemplateAndLocalPriority() {
        let cases: [(String, EnvFileRole?)] = [
            (".env.example", .template),
            (".env.sample", .template),
            (".env.template", .template),
            (".env.dist", .template),
            (".env.local.example", .template),
            (".env", .localPrivate),
            (".env.local", .localPrivate),
            (".env.keys", .localPrivate),
            (".env.development.local", .localPrivate),
            (".env.production.local", .localPrivate),
            (".env.test.local", .localPrivate),
            (".env.development", .modeConfig),
            (".env.production", .modeConfig),
            (".env.staging", .modeConfig),
            (".env.test", .modeConfig),
            ("config/.ENV.PRODUCTION", .modeConfig),
            (".envrc", nil),
            ("config.env", nil),
            ("environment", nil),
        ]

        for (name, expected) in cases {
            XCTAssertEqual(EnvFilePolicy.role(forFileName: name), expected, name)
        }
    }

    func testPublicModeConfigsAcrossFrameworksAreNotSensitive() {
        let fixtures: [(String, String)] = [
            ("vue-cli", """
            ENV='development'
            NODE_ENV=development
            VUE_APP_TITLE=Demo
            VUE_APP_API_BASE=https://api.example.com
            VUE_CLI_BABEL_TRANSPILE_MODULES=true
            """),
            ("vite", """
            VITE_TITLE=Demo
            VITE_API_BASE=https://api.example.com
            VITE_AUTH_URL=https://auth.example.com
            """),
            ("next", """
            NEXT_PUBLIC_SITE_URL=https://example.com
            NEXT_PUBLIC_ANALYTICS_ID=demo
            """),
            ("nuxt", """
            NUXT_PUBLIC_API_BASE=https://api.example.com
            NUXT_PUBLIC_SITE_NAME=Demo
            """),
            ("cra", """
            REACT_APP_API_URL=https://api.example.com
            PUBLIC_IMAGE_HOST=images.example.com
            """),
            ("plain-switches", """
            PORT=3000
            BASE_URL=https://example.com
            GENERATE_SOURCEMAP=false
            """),
            ("comments-export-crlf", """
            # Public build configuration
            export VITE_API_BASE=https://api.example.com
            export\tPORT=3000
            VITE_TITLE=Demo\r
            """),
            ("empty-sensitive-placeholders", """
            VUE_APP_SECRET_KEY=
            API_TOKEN=""
            PASSWORD=''
            API_SECRET= # set in CI
            """),
            ("sg-subdomain-url", "VITE_API_BASE=https://sg.production.mycompany.com\n"),
            ("port-url-with-query-email", "VITE_SUPPORT_URL=https://localhost:3000?email=help@example.com\n"),
        ]
        let publicAuthKeys = [
            "AUTH_URL", "AUTH_HOST", "AUTH_DOMAIN", "AUTH_ORIGIN",
            "AUTH_ENDPOINT", "AUTH_REDIRECT", "AUTH_CALLBACK_URL",
        ]
        var allFixtures = fixtures
        for key in publicAuthKeys {
            allFixtures.append((key, "\(key)=https://auth.example.com\n"))
        }

        for (name, text) in allFixtures {
            XCTAssertFalse(EnvFilePolicy.containsSensitiveContent(text), name)
        }
    }

    func testSensitiveModeConfigsAreDetectedByKeyValueOrTokenShape() {
        let privateKeyHeader = ["-----BEGIN", "RSA PRIVATE KEY-----"].joined(separator: " ")
        let synthetic = SyntheticCredentials.plain
        let jwt = "eyJ" + synthetic + ".eyJ" + synthetic + "." + synthetic
        let fixtures: [(String, String)] = [
            ("vite-secret", "VITE_SECRET_KEY=not_a_real_value\n"),
            ("vue-secret", "VUE_APP_SECRET_KEY=not_a_real_value\n"),
            ("pass", "DB_PWD=devpass\n"),
            ("hash-prefixed-secret", "DB_PWD=#1234\n"),
            ("auth", "BASIC_AUTH=abc\n"),
            ("database-uri", "DATABASE_URL=postgres://user:" + synthetic + "@example.com/app\n"),
            ("redis-uri", "REDIS_URL=redis://:" + synthetic + "@127.0.0.1:6379\n"),
            ("openai-token", "PUBLIC_BUILD_VALUE=\(SyntheticCredentials.openAI)\n"),
            ("github-token", "PUBLIC_BUILD_VALUE=\(SyntheticCredentials.github)\n"),
            ("bearer-token", "PUBLIC_BUILD_VALUE=Bearer \(SyntheticCredentials.bearer)\n"),
            ("private-key", "PUBLIC_BUILD_VALUE=\(privateKeyHeader)\n"),
            ("stripe", "PUBLIC_BUILD_VALUE=sk_live_" + synthetic + "\n"),
            ("stripe-restricted", "PUBLIC_BUILD_VALUE=rk_live_" + synthetic + "\n"),
            ("stripe-webhook", "PUBLIC_BUILD_VALUE=whsec_" + synthetic + "\n"),
            ("gitlab", "PUBLIC_BUILD_VALUE=glpat-" + synthetic + "\n"),
            ("npm", "PUBLIC_BUILD_VALUE=npm_" + synthetic + "\n"),
            ("sendgrid", "PUBLIC_BUILD_VALUE=SG." + synthetic + "." + synthetic + "\n"),
            ("jwt", "PUBLIC_BUILD_VALUE=\(jwt)\n"),
        ]
        let sensitiveKeys = [
            "SECRET", "TOKEN", "PASSWORD", "PASSWD", "PRIVATE", "API_KEY", "ACCESS_KEY",
            "CREDENTIAL", "DSN", "APIKEY", "ACCESSKEY", "SIGNING_KEY", "ENCRYPTION_KEY",
            "MASTER_KEY", "APP_KEY", "JWT", "WEBHOOK", "CONNECTION_STRING", "CONN_STR",
            "DB_PASS",
        ]
        var allFixtures = fixtures
        for key in sensitiveKeys {
            allFixtures.append((key, "\(key)=not_a_real_value\n"))
        }

        for (name, text) in allFixtures {
            XCTAssertTrue(EnvFilePolicy.containsSensitiveContent(text), name)
        }
    }

    func testMalformedAssignmentsFailClosed() {
        let fixtures = [
            "BROKEN_LINE",
            "=missing_key",
            "VALID=value\nBROKEN_LINE",
            "export",
            "export   ",
        ]
        for text in fixtures {
            XCTAssertTrue(EnvFilePolicy.containsSensitiveContent(text), text)
        }
    }

    func testRequiresProtectionUsesRolesAndContent() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        try write("PORT=3000\n", to: directory, name: ".env")
        try write("PORT=3000\n", to: directory, name: ".env.local")
        try write("PORT=3000\n", to: directory, name: ".env.keys")
        try write("VITE_API_BASE=http://localhost:3000\n", to: directory, name: ".env.development.local")
        try write("VITE_API_BASE=https://api.example.com\n", to: directory, name: ".env.production")
        try write("VITE_SECRET_KEY=not_a_real_value\n", to: directory, name: ".env.staging")
        try write("VITE_API_BASE=https://api.example.com\n", to: directory, name: ".env.example")

        let cases: [(String, Bool)] = [
            (".env", true),
            (".env.local", true),
            (".env.keys", true),
            (".env.development.local", true),
            (".env.production", false),
            (".env.staging", true),
            (".env.example", false),
            (".env.local.example", false),
            (".env.missing", true),
        ]

        for (name, expected) in cases {
            XCTAssertEqual(EnvFilePolicy.requiresProtection(fileName: name, in: directory), expected, name)
        }
    }

    func testRequiresProtectionFailsClosedForUnreadableInputs() throws {
        let directory = try makeTempDirectory()
        let outside = try makeTempDirectory()
        defer {
            try? FileManager.default.removeItem(at: directory)
            try? FileManager.default.removeItem(at: outside)
        }

        try write("PUBLIC_VALUE=benign\n", to: outside, name: "target.txt")
        try FileManager.default.createSymbolicLink(
            at: directory.appendingPathComponent(".env.production"),
            withDestinationURL: outside.appendingPathComponent("target.txt")
        )
        try write(String(repeating: "A", count: 64 * 1024 + 1), to: directory, name: ".env.staging")
        try Data([0xFF, 0xFE, 0x00]).write(to: directory.appendingPathComponent(".env.test"))

        XCTAssertTrue(EnvFilePolicy.requiresProtection(fileName: ".env.production", in: directory))
        XCTAssertTrue(EnvFilePolicy.requiresProtection(fileName: ".env.staging", in: directory))
        XCTAssertTrue(EnvFilePolicy.requiresProtection(fileName: ".env.test", in: directory))
        XCTAssertTrue(EnvFilePolicy.requiresProtection(fileName: ".env.missing", in: directory))
    }

    func testProtectedEnvNamesFiltersTemplatesAndPublicModeConfigs() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        try write("PORT=3000\n", to: directory, name: ".env")
        try write("PORT=3000\n", to: directory, name: ".env.local")
        try write("PORT=3000\n", to: directory, name: ".env.keys")
        try write("VITE_API_BASE=http://localhost:3000\n", to: directory, name: ".env.development.local")
        try write("VITE_API_BASE=https://api.example.com\n", to: directory, name: ".env.production")
        try write("VITE_SECRET_KEY=not_a_real_value\n", to: directory, name: ".env.staging")
        try write("VITE_API_BASE=https://api.example.com\n", to: directory, name: ".env.example")
        try write("VITE_API_BASE=https://api.example.com\n", to: directory, name: ".env.local.example")

        XCTAssertEqual(
            EnvFilePolicy.protectedEnvNames(in: directory),
            [".env", ".env.development.local", ".env.keys", ".env.local", ".env.staging"]
        )
    }
}

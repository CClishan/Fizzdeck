import XCTest
@testable import FizzDeck

final class StackDetectorTests: XCTestCase {
    func testOrganizesTwelveItemStackIntoFiveCapabilityGroupsInOrder() {
        let raw = [
            "TanStack Start", "TS", "Vite", "React",
            "Cloudflare", "D1", "R2", "Drizzle",
            "Stripe", "Auth", "Agent Skill", "GSAP",
        ]

        let groups = StackDetector.organize(items: raw)

        XCTAssertEqual(groups, [
            StackGroup(key: "framework", label: "框架与界面", items: ["TanStack Start", "React"]),
            StackGroup(key: "language", label: "语言与构建", items: ["TS", "Vite"]),
            StackGroup(key: "data", label: "数据与存储", items: ["D1", "R2", "Drizzle"]),
            StackGroup(key: "infra", label: "部署与运行", items: ["Cloudflare"]),
            StackGroup(key: "feature", label: "业务与能力", items: ["Stripe", "Auth", "Agent Skill", "GSAP"]),
        ])
        XCTAssertEqual(groups.first?.items.first, "TanStack Start")
    }

    func testReclassifiesLegacyGroupsRemovesDuplicatesAndNormalizesCase() {
        let legacy: [StackGroup] = [
            StackGroup(key: "framework", label: "框架", items: ["Next.js", "其他"]),
            StackGroup(key: "language", label: "语言", items: ["TS", "react", "Vite", "React", "tailwind css"]),
            StackGroup(key: "infra", label: "基础设施", items: ["Cloudflare", "D1", "Drizzle", "Stripe", "Auth"]),
            StackGroup(key: "feature", label: "能力", items: ["CustomSDK", "customsdk", "Other"]),
        ]

        let groups = StackDetector.organize(legacy)

        XCTAssertEqual(groups, [
            StackGroup(key: "framework", label: "框架与界面", items: ["Next.js", "React", "Tailwind CSS"]),
            StackGroup(key: "language", label: "语言与构建", items: ["TS", "Vite"]),
            StackGroup(key: "data", label: "数据与存储", items: ["D1", "Drizzle"]),
            StackGroup(key: "infra", label: "部署与运行", items: ["Cloudflare"]),
            StackGroup(key: "feature", label: "业务与能力", items: ["Stripe", "Auth", "CustomSDK"]),
        ])
        XCTAssertEqual(groups.first?.items.first, "Next.js")
    }

    func testOtherFallbackAndEmptyInputs() {
        XCTAssertEqual(StackDetector.organize(items: []), [])
        XCTAssertEqual(StackDetector.organize(items: ["", "   "]), [])

        let expectedOther = [StackGroup(key: "other", label: "其他", items: ["其他"])]
        XCTAssertEqual(StackDetector.organize(items: ["其他"]), expectedOther)
        XCTAssertEqual(StackDetector.organize(items: ["Other"]), expectedOther)
        XCTAssertEqual(StackDetector.organize(items: ["other", "其他"]), expectedOther)

        XCTAssertEqual(
            StackDetector.organize(items: ["其他", "React"]),
            [StackGroup(key: "framework", label: "框架与界面", items: ["React"])]
        )
        XCTAssertEqual(
            StackDetector.organize(items: ["Other", "CustomTool"]),
            [StackGroup(key: "feature", label: "业务与能力", items: ["CustomTool"])]
        )
    }

    func testStackGroupDisplayTitleInChineseAndEnglish() {
        let groups: [StackGroup] = [
            StackGroup(key: "framework", label: "框架", items: ["React"]),
            StackGroup(key: "language", label: "语言", items: ["TS"]),
            StackGroup(key: "data", label: "数据", items: ["D1"]),
            StackGroup(key: "infra", label: "基础设施", items: ["Cloudflare"]),
            StackGroup(key: "feature", label: "能力", items: ["Auth"]),
            StackGroup(key: "other", label: "其他", items: ["其他"]),
            StackGroup(key: "custom", label: "自定义分组", items: ["Custom"]),
        ]

        FizzL10n.$languageOverride.withValue(.chinese) {
            XCTAssertEqual(
                groups.map(\.displayTitle),
                ["框架与界面", "语言与构建", "数据与存储", "部署与运行", "业务与能力", "其他", "自定义分组"]
            )
            XCTAssertEqual(groups[5].displayItems, ["其他"])
        }

        FizzL10n.$languageOverride.withValue(.english) {
            XCTAssertEqual(
                groups.map(\.displayTitle),
                ["Frameworks", "Languages & Build", "Data & Storage", "Deploy & Infra", "Capabilities", "Other", "自定义分组"]
            )
            XCTAssertEqual(groups[5].displayItems, ["Other"])
        }
    }

    func testDetectsRealProjectDirectoriesAcrossEcosystems() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("FizzDeckStackDetectorTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        // 1. TanStack Start + Cloudflare + D1 + R2 + Drizzle + better-auth + Stripe + GSAP + Agent Skill
        let tanstackDir = try makeSubdir("tanstack-app", in: root)
        try write("{}", to: tanstackDir.appendingPathComponent("tsconfig.json"))
        try write("export default {}", to: tanstackDir.appendingPathComponent("vite.config.ts"))
        try write("name = \"app\"\n[[d1_databases]]\n[[r2_buckets]]\n", to: tanstackDir.appendingPathComponent("wrangler.toml"))
        try FileManager.default.createDirectory(
            at: tanstackDir.appendingPathComponent(".agents"),
            withIntermediateDirectories: true
        )
        try write(
            """
            {
              "dependencies": {
                "@tanstack/react-start": "1.0.0",
                "react": "19.0.0",
                "drizzle-orm": "0.40.0",
                "better-auth": "1.0.0",
                "stripe": "17.0.0",
                "gsap": "3.12.0"
              }
            }
            """,
            to: tanstackDir.appendingPathComponent("package.json")
        )

        let tanstackGroups = StackDetector.detect(tanstackDir)
        XCTAssertEqual(tanstackGroups, [
            StackGroup(key: "framework", label: "框架与界面", items: ["TanStack Start", "React"]),
            StackGroup(key: "language", label: "语言与构建", items: ["TS", "Vite"]),
            StackGroup(key: "data", label: "数据与存储", items: ["D1", "R2", "Drizzle"]),
            StackGroup(key: "infra", label: "部署与运行", items: ["Cloudflare"]),
            StackGroup(key: "feature", label: "业务与能力", items: ["Stripe", "Auth", "Agent Skill", "GSAP"]),
        ])
        XCTAssertEqual(tanstackGroups.first?.items.first, "TanStack Start")

        // 2. Swift Package
        let swiftDir = try makeSubdir("swift-pkg", in: root)
        try write("// swift-tools-version: 6.0\n", to: swiftDir.appendingPathComponent("Package.swift"))
        XCTAssertEqual(
            StackDetector.detect(swiftDir),
            [StackGroup(key: "language", label: "语言与构建", items: ["Swift", "SwiftPM"])]
        )

        // 3. Next.js + Tailwind + Prisma + PostgreSQL + Redis + Supabase + Vercel + MCP
        let nextDir = try makeSubdir("next-app", in: root)
        try write("{}", to: nextDir.appendingPathComponent("tsconfig.json"))
        try write("{}", to: nextDir.appendingPathComponent("vercel.json"))
        try write(
            """
            {
              "dependencies": {
                "next": "15.0.0",
                "react": "19.0.0",
                "@prisma/client": "6.0.0",
                "pg": "8.0.0",
                "ioredis": "5.0.0",
                "@supabase/supabase-js": "2.0.0",
                "@modelcontextprotocol/sdk": "1.0.0"
              },
              "devDependencies": {
                "@tailwindcss/vite": "4.0.0"
              }
            }
            """,
            to: nextDir.appendingPathComponent("package.json")
        )
        XCTAssertEqual(StackDetector.detect(nextDir), [
            StackGroup(key: "framework", label: "框架与界面", items: ["Next.js", "React", "Tailwind CSS"]),
            StackGroup(key: "language", label: "语言与构建", items: ["TS"]),
            StackGroup(key: "data", label: "数据与存储", items: ["Prisma", "PostgreSQL", "Redis", "Supabase"]),
            StackGroup(key: "infra", label: "部署与运行", items: ["Vercel"]),
            StackGroup(key: "feature", label: "业务与能力", items: ["MCP"]),
        ])

        // 4. Docker-only repo does not add spurious "其他"
        let dockerDir = try makeSubdir("docker-only", in: root)
        try write("FROM alpine:3.20\n", to: dockerDir.appendingPathComponent("Dockerfile"))
        XCTAssertEqual(
            StackDetector.detect(dockerDir),
            [StackGroup(key: "infra", label: "部署与运行", items: ["Docker"])]
        )

        // 5. Empty repo falls back to standalone "其他"
        let emptyDir = try makeSubdir("empty", in: root)
        XCTAssertEqual(
            StackDetector.detect(emptyDir),
            [StackGroup(key: "other", label: "其他", items: ["其他"])]
        )
    }

    private func makeSubdir(_ name: String, in root: URL) throws -> URL {
        let dir = root.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func write(_ content: String, to url: URL) throws {
        try content.write(to: url, atomically: true, encoding: .utf8)
    }
}

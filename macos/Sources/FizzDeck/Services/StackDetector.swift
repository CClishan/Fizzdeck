import Foundation

enum StackDetector {
    private enum CapabilityGroup: CaseIterable {
        case framework
        case language
        case data
        case infra
        case feature

        var key: String {
            switch self {
            case .framework: "framework"
            case .language: "language"
            case .data: "data"
            case .infra: "infra"
            case .feature: "feature"
            }
        }

        var label: String {
            switch self {
            case .framework: "框架与界面"
            case .language: "语言与构建"
            case .data: "数据与存储"
            case .infra: "部署与运行"
            case .feature: "业务与能力"
            }
        }
    }

    private static let frameworkKeys = [
        "Next.js", "TanStack Start", "SvelteKit", "Nuxt", "Astro",
        "React", "Vue", "Svelte", "React Native", "uni-app",
        "SwiftUI", "AppKit", "Flutter", "Spring Boot", "RuoYi",
        "Django", "Flask", "FastAPI", "Electron", "Tauri", "Tailwind CSS",
    ]
    private static let languageKeys = [
        "TS", "TypeScript", "JS", "JavaScript", "Swift",
        "Python", "Go", "Rust", "Java", "Kotlin",
        "Android", "Node", "Vite", "Gradle", "Cargo",
        "Go Module", "SwiftPM", "Webpack", "Turbopack", "SSG",
    ]
    private static let dataKeys = [
        "D1", "R2", "KV", "Drizzle", "Prisma",
        "PostgreSQL", "MySQL", "SQLite", "Redis", "MongoDB",
        "Supabase", "Firebase",
    ]
    private static let infraKeys = [
        "Cloudflare", "Docker", "Vercel", "Netlify", "Kubernetes", "MQTT",
    ]
    private static let featureKeys = [
        "Auth", "Stripe", "Agent Skill", "GSAP", "WebGL", "Three.js", "MCP",
    ]

    private static let classificationMap: [String: (group: CapabilityGroup, canonical: String)] = {
        let groups: [(CapabilityGroup, [String])] = [
            (.framework, frameworkKeys),
            (.language, languageKeys),
            (.data, dataKeys),
            (.infra, infraKeys),
            (.feature, featureKeys),
        ]
        var map: [String: (CapabilityGroup, String)] = [:]
        for (group, keys) in groups {
            for key in keys {
                map[key.lowercased()] = (group, key)
            }
        }
        return map
    }()

    static func organize(_ groups: [StackGroup]) -> [StackGroup] {
        organize(items: groups.flatMap(\.items))
    }

    static func organize(items: [String]) -> [StackGroup] {
        var buckets: [CapabilityGroup: [String]] = [:]
        var seen = Set<String>()
        var sawOther = false

        for rawItem in items {
            let trimmed = rawItem.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            let lowered = trimmed.lowercased()
            if trimmed == "其他" || lowered == "other" {
                sawOther = true
                continue
            }

            let entry = classificationMap[lowered]
            let canonical = entry?.canonical ?? trimmed
            guard seen.insert(canonical.lowercased()).inserted else { continue }

            let group = entry?.group ?? .feature
            buckets[group, default: []].append(canonical)
        }

        let organized = CapabilityGroup.allCases.compactMap { group -> StackGroup? in
            guard let items = buckets[group], !items.isEmpty else { return nil }
            return StackGroup(key: group.key, label: group.label, items: items)
        }
        if !organized.isEmpty {
            return organized
        }
        if sawOther {
            return [StackGroup(key: "other", label: "其他", items: ["其他"])]
        }
        return []
    }

    static func detect(_ directory: URL) -> [StackGroup] {
        func has(_ name: String) -> Bool {
            FileTools.exists(directory.appendingPathComponent(name))
        }

        var dependencies = Set<String>()
        if let package = FileTools.json(directory.appendingPathComponent("package.json")) {
            for key in ["dependencies", "devDependencies"] {
                if let values = package[key] as? [String: Any] {
                    dependencies.formUnion(values.keys)
                }
            }
        }
        func dependency(_ name: String) -> Bool { dependencies.contains(name) }

        let hasSvelteConfig = has("svelte.config.js")
        let hasPom = has("pom.xml")
        let hasGradle = has("build.gradle")
        let hasGoMod = has("go.mod")
        let hasCargo = has("Cargo.toml")
        let wranglerFiles = ["wrangler.toml", "wrangler.json", "wrangler.jsonc"]
        let hasWranglerFile = wranglerFiles.contains(where: has)

        var rawItems: [String] = []

        // Primary frameworks precede UI libraries and CSS utilities so stacks.first?.items.first stays accurate.
        if dependency("next") { rawItems.append("Next.js") }
        if dependency("@tanstack/react-start") { rawItems.append("TanStack Start") }
        if hasSvelteConfig { rawItems.append("SvelteKit") }
        if has("astro.config.mjs") || has("astro.config.ts") { rawItems.append("Astro") }
        if hasPom { rawItems.append("Spring Boot") }

        if dependency("react") { rawItems.append("React") }
        if dependency("vue") { rawItems.append("Vue") }
        if hasSvelteConfig || dependency("svelte") { rawItems.append("Svelte") }
        if has("manifest.json") && has("pages") { rawItems.append("uni-app") }
        if dependency("tailwindcss") || dependency("@tailwindcss/vite") { rawItems.append("Tailwind CSS") }

        // Languages & build tools
        if has("tsconfig.json") || has("next-env.d.ts") { rawItems.append("TS") }
        if has("jsconfig.json") { rawItems.append("JS") }
        if has("Package.swift") {
            rawItems.append("Swift")
            rawItems.append("SwiftPM")
        }
        if has("vite.config.js") || has("vite.config.ts") { rawItems.append("Vite") }
        if hasPom { rawItems.append("Java") }
        if hasGradle {
            rawItems.append("Android")
            rawItems.append("Gradle")
        }
        if hasGoMod {
            rawItems.append("Go")
            rawItems.append("Go Module")
        }
        if has("requirements.txt") || has("pyproject.toml") { rawItems.append("Python") }
        if hasCargo {
            rawItems.append("Rust")
            rawItems.append("Cargo")
        }
        if hasSvelteConfig,
           FileTools.readFileIfExists(directory.appendingPathComponent("svelte.config.js"))
            .range(of: "adapter-static", options: .regularExpression) != nil {
            rawItems.append("SSG")
        }
        let scanned = FileTools.readFileIfExists(directory.appendingPathComponent("build.mjs"))
            + FileTools.head(directory.appendingPathComponent("README.md"), bytes: 500)
        if scanned.range(of: #"node:|from 'node:|require\("#, options: .regularExpression) != nil {
            rawItems.append("Node")
        }

        // Data & storage
        if hasWranglerFile {
            let wrangler = wranglerFiles
                .map { FileTools.readFileIfExists(directory.appendingPathComponent($0), maxBytes: 64 * 1024) }
                .joined()
            if wrangler.range(of: "d1_databases", options: .regularExpression) != nil { rawItems.append("D1") }
            if wrangler.range(of: "r2_buckets", options: .regularExpression) != nil { rawItems.append("R2") }
            if wrangler.range(of: "kv_namespaces", options: .regularExpression) != nil { rawItems.append("KV") }
        }
        if dependency("drizzle-orm") { rawItems.append("Drizzle") }
        if dependency("prisma") || dependency("@prisma/client") { rawItems.append("Prisma") }
        if dependency("pg") || dependency("postgres") { rawItems.append("PostgreSQL") }
        if dependency("redis") || dependency("ioredis") { rawItems.append("Redis") }
        if dependency("@supabase/supabase-js") { rawItems.append("Supabase") }

        // Deploy & infra
        if dependency("@tanstack/react-start") || dependency("wrangler") || hasWranglerFile {
            rawItems.append("Cloudflare")
        }
        if has("Dockerfile") || has("docker-compose.yml") { rawItems.append("Docker") }
        if has("vercel.json") || dependency("vercel") { rawItems.append("Vercel") }

        // Capabilities
        if dependency("stripe") { rawItems.append("Stripe") }
        if dependency("better-auth") { rawItems.append("Auth") }
        if has("SKILL.md") || has(".agents") { rawItems.append("Agent Skill") }
        if dependency("gsap") { rawItems.append("GSAP") }
        if dependency("three") || has("src/lib/gl") { rawItems.append("WebGL") }
        if dependency("@modelcontextprotocol/sdk") { rawItems.append("MCP") }

        return organize(items: rawItems.isEmpty ? ["其他"] : rawItems)
    }
}

import SwiftUI

enum DoctorCheckCategory: CaseIterable, Identifiable {
    case runtime, configuration, ports, version

    var id: Self { self }

    init(_ kind: DoctorIssueKind) {
        self = switch kind {
        case .missingDependencies, .staleDependencies, .runtimeVersionMismatch: .runtime
        case .missingEnvFile, .unignoredEnvFile, .trackedSecrets: .configuration
        case .portConflict: .ports
        case .notAGitRepo, .cloudBehind: .version
        }
    }

    var title: String {
        switch self {
        case .runtime: FizzL10n.text("依赖与运行时", "Dependencies & runtime")
        case .configuration: FizzL10n.text("配置与密钥", "Configuration & secrets")
        case .ports: FizzL10n.text("端口冲突", "Port conflicts")
        case .version: FizzL10n.text("版本保护", "Version protection")
        }
    }

    var symbol: String {
        switch self {
        case .runtime: "shippingbox"
        case .configuration: "lock.shield"
        case .ports: "network"
        case .version: "clock.arrow.circlepath"
        }
    }
}

struct DoctorCheckGroup {
    struct Entry: Identifiable {
        let project: RepoProject
        let issues: [DoctorIssue]
        var idle = false

        var id: String { project.path }
        var severity: DoctorSeverity { issues.map(\.severity).min() ?? .healthy }
    }

    static func build(_ focus: FocusPartition, reports: [String: DoctorProjectReport]) -> [DoctorCheckCategory: [Entry]] {
        var result: [DoctorCheckCategory: [Entry]] = [:]
        for entry in focus.focused {
            guard let report = reports[entry.id] else { continue }
            for (category, issues) in Dictionary(grouping: report.issues, by: { DoctorCheckCategory($0.kind) }) {
                result[category, default: []].append(Entry(project: entry.project, issues: issues))
            }
        }
        for project in focus.idle {
            let risks = reports[project.path]?.issues.filter { $0.kind == .trackedSecrets || $0.kind == .unignoredEnvFile } ?? []
            if !risks.isEmpty {
                result[.configuration, default: []].append(Entry(project: project, issues: risks, idle: true))
            }
        }
        return result.mapValues { entries in
            entries.sorted { lhs, rhs in
                if lhs.severity != rhs.severity { return lhs.severity < rhs.severity }
                return lhs.project.displayName.localizedStandardCompare(rhs.project.displayName) == .orderedAscending
            }
        }
    }
}

enum DoctorCleanupCategory: String, CaseIterable, Identifiable, Sendable {
    case dependencies = "deps", builds = "build", temporary = "tmp", archives = "archive", other

    var id: Self { self }

    var title: String {
        switch self {
        case .dependencies: FizzL10n.text("项目依赖", "Project dependencies")
        case .builds: FizzL10n.text("构建缓存与产物", "Build caches & output")
        case .temporary: FizzL10n.text("临时文件", "Temporary files")
        case .archives: FizzL10n.text("历史归档", "Archives")
        case .other: FizzL10n.text("其他目录", "Other folders")
        }
    }

    var symbol: String {
        switch self {
        case .dependencies: "shippingbox"
        case .builds: "hammer"
        case .temporary: "clock"
        case .archives: "archivebox"
        case .other: "folder"
        }
    }

    var tint: Color {
        switch self {
        case .dependencies: ProjectAccentColor.blue
        case .builds: ProjectAccentColor.violet
        case .temporary: ProjectAccentColor.teal
        case .archives: ProjectAccentColor.amber
        case .other: FizzTheme.secondaryInk
        }
    }
}

struct DoctorCleanupGroup: Identifiable {
    struct Entry: Identifiable {
        let project: RepoProject
        let items: [CleanupItem]

        var id: String { project.path }
        var bytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
    }

    let id: DoctorCleanupCategory
    let projects: [Entry]
    var bytes: Int64 { projects.reduce(0) { $0 + $1.bytes } }

    static func build(_ projects: [RepoProject]) -> [Self] {
        var buckets: [DoctorCleanupCategory: [Entry]] = [:]
        for project in projects {
            let items = Dictionary(grouping: project.cleanup.items) { DoctorCleanupCategory(rawValue: $0.kind) ?? .other }
            for (category, items) in items {
                buckets[category, default: []].append(Entry(project: project, items: items))
            }
        }
        return DoctorCleanupCategory.allCases.compactMap { category in
            buckets[category].map { entries in
                Self(id: category, projects: entries.sorted { $0.bytes == $1.bytes ? $0.id < $1.id : $0.bytes > $1.bytes })
            }
        }
    }
}

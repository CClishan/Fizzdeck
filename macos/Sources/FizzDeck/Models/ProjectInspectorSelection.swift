import Foundation

enum ProjectServiceSelection: Hashable {
    case development
    case tests
    case script(ProjectScript)
    case scripts
    case trial
    case logs
    case check(String)
    case checkSettings

    var id: String {
        switch self {
        case .development:
            "development"
        case .tests:
            "tests"
        case .script(let script):
            "script:\(script.id)"
        case .scripts: "scripts"
        case .trial: "trial"
        case .logs: "logs"
        case .check(let id): "check:\(id)"
        case .checkSettings: "check-settings"
        }
    }
}

enum ProjectVersionSelection: String, Hashable {
    case status, save, changes, worktrees, protection
}

enum ProjectInspectorSelection: Identifiable, Hashable {
    case file(GitChange)
    case branch(BranchInfo)
    case commit(Commit)
    case session(SessionRecord)
    case mark(SessionMark, file: String? = nil)
    case document(DocFile)
    case service(ProjectServiceSelection)
    case version(ProjectVersionSelection)
    case handoff(HandoffCardScenario = .resume)

    var id: String {
        switch self {
        case .file(let change):
            "file:\(change.path)"
        case .branch(let branch):
            "branch:\(branch.name)"
        case .commit(let commit):
            "commit:\(commit.hash)"
        case .session(let session):
            "session:\(session.stableID)"
        case .mark(let mark, let file):
            "mark:\(mark.id):\(file ?? "")"
        case .document(let doc):
            "document:\(doc.file)"
        case .service(let service):
            "service:\(service.id)"
        case .version(let page):
            "version:\(page.rawValue)"
        case .handoff(let scenario):
            "handoff:\(scenario.storageKey)"
        }
    }

    func isSameSelection(as other: ProjectInspectorSelection) -> Bool {
        id == other.id
    }
}

enum ProjectInspectorLayoutPolicy {
    static let idealColumnWidth: CGFloat = 336
    static let handoffColumnWidth: CGFloat = 364

    static func columnWidth(for selection: ProjectInspectorSelection) -> CGFloat {
        if case .handoff = selection { handoffColumnWidth } else { idealColumnWidth }
    }

    static func mainContentWidth(windowWidth: CGFloat, sidebarWidth: CGFloat) -> CGFloat {
        max(0, windowWidth - sidebarWidth - idealColumnWidth)
    }
}

enum ProjectDetailLayoutPolicy {
    static let wideHeroMinimumWidth: CGFloat = 660
}

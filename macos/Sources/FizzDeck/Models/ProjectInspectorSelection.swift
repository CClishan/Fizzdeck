import Foundation

enum ProjectServiceSelection: Hashable {
    case development
    case tests
    case script(ProjectScript)

    var id: String {
        switch self {
        case .development:
            "development"
        case .tests:
            "tests"
        case .script(let script):
            "script:\(script.id)"
        }
    }
}

enum ProjectInspectorSelection: Identifiable, Hashable {
    case file(GitChange)
    case branch(BranchInfo)
    case commit(Commit)
    case session(SessionRecord)
    case mark(SessionMark, file: String? = nil)
    case document(DocFile)
    case service(ProjectServiceSelection)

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
        }
    }

    func isSameSelection(as other: ProjectInspectorSelection) -> Bool {
        id == other.id
    }
}

enum ProjectInspectorLayoutPolicy {
    static let minColumnWidth: CGFloat = 300
    static let idealColumnWidth: CGFloat = 336
    static let maxColumnWidth: CGFloat = 380

    static func mainContentWidth(
        windowWidth: CGFloat,
        sidebarWidth: CGFloat,
        columnWidth: CGFloat = idealColumnWidth
    ) -> CGFloat {
        max(0, windowWidth - sidebarWidth - columnWidth)
    }
}

enum ProjectDetailLayoutPolicy {
    static let wideHeroMinimumWidth: CGFloat = 660
}

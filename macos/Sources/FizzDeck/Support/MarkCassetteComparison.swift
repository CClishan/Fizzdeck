import Foundation

struct MarkCassetteComparison: Equatable, Sendable {
    let markedCount: Int
    let dirtyCount: Int
    let markedShare: Double
    let dirtyShare: Double
    let summary: String

    static func make(markedFiles: Int, dirtyCount: Int) -> MarkCassetteComparison {
        let marked = max(0, markedFiles)
        let dirty = max(0, dirtyCount)
        let total = marked + dirty
        return MarkCassetteComparison(
            markedCount: marked,
            dirtyCount: dirty,
            markedShare: total == 0 ? 0 : Double(marked) / Double(total),
            dirtyShare: total == 0 ? 0 : Double(dirty) / Double(total),
            summary: summary(marked: marked, dirty: dirty)
        )
    }

    private static func summary(marked: Int, dirty: Int) -> String {
        switch (marked, dirty) {
        case (0, 0):
            FizzL10n.text("当时和现在都没有未提交改动", "Nothing was changed then, and nothing is uncommitted now")
        case (_, 0):
            FizzL10n.text(
                "当时 \(marked) 个文件，当前没有未提交改动",
                "\(SessionSummaryText.englishCount(marked, "file")) then, nothing uncommitted now"
            )
        case (0, _):
            FizzL10n.text(
                "当时没有改动文件，当前 \(dirty) 个未提交",
                "No files then, \(SessionSummaryText.englishCount(dirty, "uncommitted file")) now"
            )
        default:
            FizzL10n.text(
                "当时 \(marked) 个文件，当前 \(dirty) 个未提交",
                "\(SessionSummaryText.englishCount(marked, "file")) then, \(SessionSummaryText.englishCount(dirty, "uncommitted file")) now"
            )
        }
    }
}

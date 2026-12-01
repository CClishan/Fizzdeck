import CoreGraphics
import Foundation

struct WorkbenchMascotGaze: Equatable, Sendable {
    var x: Double
    var y: Double

    static let rest = WorkbenchMascotGaze(x: 0, y: 0)

    static func tracking(leading: Bool, relativeY: CGFloat) -> Self {
        let y = min(0.55, max(-0.55, Double(relativeY)))
        return WorkbenchMascotGaze(x: leading ? -0.65 : 0.65, y: y)
    }

    static func trackingCard(machineMidY: CGFloat, cardMidY: CGFloat, span: CGFloat, leading: Bool) -> Self {
        let relative = span > 1 ? (machineMidY - cardMidY) / span : 0
        return tracking(leading: leading, relativeY: relative)
    }
}

enum WorkbenchMascotGreeting {
    static let visibleDuration: Duration = .milliseconds(2800)

    static func expression(activeAICount: Int, needsAttention: Bool) -> DiscoveryMascotExpression {
        if activeAICount > 0 { return .looking }
        if needsAttention { return .needsAttention }
        return .ready
    }

    static func script(activeAICount: Int, attentionCount: Int, hour: Int) -> [String] {
        let status: String
        if activeAICount > 0 {
            status = FizzL10n.text(
                "有 \(activeAICount) 个项目正在跑 AI 对话",
                "\(SessionSummaryText.englishCount(activeAICount, "project")) \(activeAICount == 1 ? "is" : "are") in an AI conversation"
            )
        } else if attentionCount > 0 {
            status = FizzL10n.text(
                "有 \(attentionCount) 项待处理，右边可以直接看",
                "\(SessionSummaryText.englishCount(attentionCount, "item")) to review, on the right"
            )
        } else {
            status = FizzL10n.text(
                "全部状态良好，今天先推哪个项目？",
                "Everything looks calm. Which project first?"
            )
        }
        let aside = if hour < 11 {
            FizzL10n.text("早。先看左边接着做的那一个？", "Morning. Start with the one on the left?")
        } else if hour >= 18 {
            FizzL10n.text("晚上了。收个尾，还是再推一小步？", "It's evening. Wrap up, or one more step?")
        } else {
            FizzL10n.text("我在。点我再换一句。", "I'm here. Tap again for another line.")
        }
        return [
            status,
            aside,
            FizzL10n.text("左边是接着做，右边是待处理。", "Continue on the left, attention on the right."),
        ]
    }
}

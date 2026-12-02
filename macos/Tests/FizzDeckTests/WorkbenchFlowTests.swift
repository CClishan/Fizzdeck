import CoreGraphics
import XCTest
@testable import FizzDeck

final class WorkbenchFlowTests: XCTestCase {
    func testWideWorkbenchKeepsSideColumnsCompactAndGivesTheCenterTheRest() {
        let width: CGFloat = 1280
        let columns = WorkbenchActionMapLayout.columns(for: width)
        XCTAssertEqual(columns.left, min(296, max(236, width * 0.27)), accuracy: 0.01)
        XCTAssertEqual(columns.right, min(372, max(280, width * 0.34)), accuracy: 0.01)
        XCTAssertTrue(columns.showsMac)
        XCTAssertGreaterThanOrEqual(columns.mac, 146)
        XCTAssertLessThanOrEqual(columns.mac, 220)
        XCTAssertGreaterThan(columns.gap, FizzSpacing.section * 2)
        XCTAssertEqual(columns.left + columns.right + columns.mac + columns.gap * 2, width, accuracy: 0.01)
        XCTAssertEqual(columns.left, 296, accuracy: 0.01)
        XCTAssertEqual(columns.right, 372, accuracy: 0.01)
    }

    func testNarrowWorkbenchStacksInsteadOfCrushingTheMachine() {
        let columns = WorkbenchActionMapLayout.columns(for: 640)
        XCTAssertFalse(columns.showsMac)
        XCTAssertEqual(columns.left, 640)
        XCTAssertEqual(columns.right, 640)
    }

    @MainActor
    func testHoverWritesStayOnTheSharedState() {
        let hover = WorkbenchHoverState()
        hover.track(.project("/repo"), isHovering: true)
        XCTAssertEqual(hover.hovered, .project("/repo"))
        XCTAssertEqual(hover.gaze, .rest)
        hover.track(.attention("later"), isHovering: true)
        XCTAssertEqual(hover.hovered, .attention("later"))
        hover.track(.project("/repo"), isHovering: false)
        XCTAssertEqual(hover.hovered, .attention("later"))
        hover.track(.attention("later"), isHovering: false)
        XCTAssertNil(hover.hovered)
    }

    func testAttentionQueueKeepsFourItemsAndDropsTheBentoSymbol() {
        XCTAssertEqual(AttentionQueueLayout.collapsedLimit, 4)
        XCTAssertEqual(AttentionQueueLayout.columnCount(width: 300, itemCount: 4), 2)
        XCTAssertEqual(AttentionQueueLayout.columnCount(width: 279, itemCount: 4), 1)
        XCTAssertEqual(AttentionQueueLayout.columnCount(width: 400, itemCount: 1), 1)
        XCTAssertNil(AttentionQueueLayout.titleSymbol(bento: true))
        XCTAssertEqual(AttentionQueueLayout.titleSymbol(bento: false), "checklist")
    }

    func testDiscoveryRootsStayInOneColumnWithChildrenToTheRight() {
        let nodes = DiscoveryFishboneLayout.nodes(
            scopeIDs: ["mac", "archive", "desk"],
            childCounts: ["mac": 5, "archive": 1, "desk": 0],
            compact: false
        )
        let roots = nodes.filter { $0.role == .root }
        XCTAssertEqual(roots.map(\.scopeID), ["mac", "archive", "desk"])
        XCTAssertEqual(Set(roots.map(\.column)), [0])
        XCTAssertEqual(Set(roots.map(\.frame.minX)).count, 1)
        XCTAssertEqual(DiscoveryFishboneLayout.rootSpacing(compact: false), 12)
        XCTAssertEqual(DiscoveryFishboneLayout.rootSpacing(compact: true), 10)
        XCTAssertEqual(roots[1].frame.minY - roots[0].frame.maxY, 12)

        let children = nodes.filter { $0.role == .child && $0.scopeID == "mac" }
        XCTAssertEqual(children.count, DiscoveryFishboneLayout.maxVisibleChildren)
        XCTAssertEqual(children.map(\.row), [0, 0, 0])
        XCTAssertTrue(children.allSatisfy { $0.frame.minX > roots[0].frame.maxX })
        XCTAssertTrue(nodes.filter { $0.scopeID == "desk" }.allSatisfy { $0.role == .root })

        let folder = CGRect(x: 0, y: 10, width: 40, height: 20)
        let sameRow = [
            CGRect(x: 52, y: 10, width: 30, height: 20),
            CGRect(x: 90, y: 10, width: 30, height: 20),
        ]
        let same = DiscoveryFishboneLayout.childTwigs(folder: folder, children: sameRow)
        XCTAssertEqual(same.count, 2)
        XCTAssertEqual(same[0].start.y, folder.midY)
        XCTAssertEqual(same[0].end, CGPoint(x: sameRow[0].minX, y: folder.midY))
        XCTAssertEqual(same[1].start.x, sameRow[0].maxX)
        XCTAssertEqual(same[1].end.x, sameRow[1].minX)
        XCTAssertEqual(same[1].start.y, same[1].end.y)

        let wrapped = DiscoveryFishboneLayout.childTwigs(folder: folder, children: [
            sameRow[0],
            CGRect(x: 52, y: 48, width: 30, height: 20),
        ])
        XCTAssertEqual(wrapped.count, 1)
        XCTAssertTrue(DiscoveryFishboneLayout.childTwigs(folder: folder, children: []).isEmpty)

        XCTAssertFalse(DiscoveryFishboneLayout.fanCurvesCross(
            scopeIDs: ["mac", "archive", "desk"],
            compact: false,
            mac: CGPoint(x: -120, y: roots[1].frame.midY)
        ))
    }

    @MainActor
    func testWorkbenchSnapshotMemoReusesMatchingFingerprints() {
        let memo = WorkbenchSnapshotMemo()
        let key = WorkbenchMemoKey(
            projectsFingerprint: 1,
            scannedAt: nil,
            sessionIndexRevision: 0,
            commitActivity: .empty,
            markObservationDate: Date(timeIntervalSince1970: 0),
            marksFingerprint: 0,
            copyMode: .plain,
            testRunsFingerprint: 0,
            doctorReports: [:],
            freeDiskBytes: nil,
            minuteBucket: 1,
            localSessionsLinked: true,
            activeAIFingerprint: 0,
            attentionFingerprint: 0,
            markAvailabilityFingerprint: 0
        )
        let emptyFocus = FocusPartition(focused: [], overflowActiveCount: 0, idle: [])
        let snapshot = WorkbenchSnapshot(
            focus: emptyFocus,
            attentionItems: [],
            attentionCount: 0,
            brokenCount: 0,
            weeklyRows: [],
            runningProjects: [],
            healthAlerts: [],
            markCheck: SessionMarkAvailabilityCheck(marks: [], scannedAt: nil)
        )
        _ = memo.snapshot(for: key) { snapshot }
        _ = memo.snapshot(for: key) { snapshot }
        XCTAssertEqual(memo.buildCount, 1)

        let updatedIssue = DoctorIssue(
            projectPath: "/tmp/a",
            kind: .missingDependencies,
            severity: .warning,
            title: "Missing",
            detail: "Run install",
            fixAction: nil
        )
        let updatedKey = WorkbenchMemoKey(
            projectsFingerprint: 1,
            scannedAt: nil,
            sessionIndexRevision: 0,
            commitActivity: .empty,
            markObservationDate: Date(timeIntervalSince1970: 0),
            marksFingerprint: 0,
            copyMode: .plain,
            testRunsFingerprint: 0,
            doctorReports: [
                "/tmp/a": DoctorProjectReport(
                    projectPath: "/tmp/a",
                    checkedAt: Date(timeIntervalSince1970: 10),
                    issues: [updatedIssue]
                ),
            ],
            freeDiskBytes: nil,
            minuteBucket: 1,
            localSessionsLinked: true,
            activeAIFingerprint: 0,
            attentionFingerprint: 0,
            markAvailabilityFingerprint: 0
        )
        _ = memo.snapshot(for: updatedKey) { snapshot }
        XCTAssertEqual(memo.buildCount, 2)

        let secondIssueKey = WorkbenchMemoKey(
            projectsFingerprint: 1,
            scannedAt: nil,
            sessionIndexRevision: 0,
            commitActivity: .empty,
            markObservationDate: Date(timeIntervalSince1970: 0),
            marksFingerprint: 0,
            copyMode: .plain,
            testRunsFingerprint: 0,
            doctorReports: [
                "/tmp/a": DoctorProjectReport(
                    projectPath: "/tmp/a",
                    checkedAt: Date(timeIntervalSince1970: 20),
                    issues: []
                ),
            ],
            freeDiskBytes: nil,
            minuteBucket: 1,
            localSessionsLinked: true,
            activeAIFingerprint: 0,
            attentionFingerprint: 0,
            markAvailabilityFingerprint: 0
        )
        _ = memo.snapshot(for: secondIssueKey) { snapshot }
        XCTAssertEqual(memo.buildCount, 3)
    }

    func testWorkbenchGazeQuantizationSkipsSubStepChanges() {
        let gaze = WorkbenchMascotGaze(x: 0.65, y: 0.1234)
        let quantized = WorkbenchGazeQuantization.quantize(gaze)
        XCTAssertEqual(quantized.x, 0.6666666667, accuracy: 0.0001)
        XCTAssertEqual(quantized.y, 0.0833333333, accuracy: 0.0001)
        XCTAssertEqual(WorkbenchGazeQuantization.quantize(quantized), quantized)
    }
}

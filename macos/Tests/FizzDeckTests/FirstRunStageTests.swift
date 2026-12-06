import XCTest
import SceneKit
@testable import FizzDeck

final class FirstRunStageTests: XCTestCase {
    func testMascotExpressionResolutionCoversAllStages() {
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: true, isScanning: false, isPermissions: false,
                discoveredCount: 0, selectedCount: 0, hasIssues: false, delighted: false
            ),
            .ready
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: true, isPermissions: false, isScanLaunchWindow: true,
                discoveredCount: 0, selectedCount: 0, hasIssues: false, delighted: false
            ),
            .scanStart
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: true, isPermissions: false, isScanLaunchWindow: false,
                discoveredCount: 2, selectedCount: 2, hasIssues: false, delighted: false
            ),
            .looking
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: false, isPermissions: false,
                discoveredCount: 8, selectedCount: 8, hasIssues: false, delighted: false
            ),
            .found
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: false, isPermissions: false, isIngesting: true,
                discoveredCount: 8, selectedCount: 8, hasIssues: false, delighted: true
            ),
            .ingesting
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: false, isPermissions: false,
                discoveredCount: 8, selectedCount: 0, hasIssues: false, delighted: false
            ),
            .empty
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: false, isPermissions: false,
                discoveredCount: 0, selectedCount: 0, hasIssues: true, delighted: false
            ),
            .needsAttention
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: false, isPermissions: true,
                discoveredCount: 8, selectedCount: 8, hasIssues: false, delighted: true
            ),
            .delighted
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: false, isPermissions: true,
                discoveredCount: 8, selectedCount: 8, hasIssues: false, delighted: true,
                isCelebrating: true
            ),
            .celebrating
        )
        XCTAssertEqual(
            FirstRunStageMath.resolveExpression(
                isPlaces: false, isScanning: false, isPermissions: true, isIngesting: true,
                discoveredCount: 8, selectedCount: 8, hasIssues: false, delighted: false,
                isCelebrating: true
            ),
            .ingesting
        )
    }

    func testMascotEyesUseTallCapsuleBarsAndSquashWhenBlinking() {
        func assertEyes(
            _ expression: DiscoveryMascotExpression,
            happyEyes: Bool = false,
            blinking: Bool = false,
            width: CGFloat,
            height: CGFloat,
            cornerRadius: CGFloat,
            spacing: CGFloat,
            rightHeight: CGFloat? = nil
        ) {
            let spec = MascotEyeSpecification.spec(
                expression: expression,
                happyEyes: happyEyes,
                blinking: blinking
            )
            XCTAssertEqual(spec.width, width, accuracy: 0.001, "\(expression)")
            XCTAssertEqual(spec.height, height, accuracy: 0.001, "\(expression)")
            XCTAssertEqual(spec.cornerRadius, cornerRadius, accuracy: 0.001, "\(expression)")
            XCTAssertEqual(spec.spacing, spacing, accuracy: 0.001, "\(expression)")
            XCTAssertEqual(spec.rightHeight, rightHeight ?? height, accuracy: 0.001, "\(expression)")
            XCTAssertEqual(spec.lift, 0, accuracy: 0.001, "\(expression)")
        }

        assertEyes(.ready, width: 42, height: 108, cornerRadius: 21, spacing: 92)
        assertEyes(.looking, width: 42, height: 108, cornerRadius: 21, spacing: 92)
        assertEyes(.ready, happyEyes: true, width: 44, height: 114, cornerRadius: 22, spacing: 88)
        for expression in [DiscoveryMascotExpression.found, .delighted, .celebrating, .ingesting] {
            assertEyes(expression, width: 44, height: 114, cornerRadius: 22, spacing: 88)
        }
        assertEyes(.scanStart, width: 42, height: 112, cornerRadius: 21, spacing: 92)
        assertEyes(.empty, width: 38, height: 90, cornerRadius: 19, spacing: 96)
        assertEyes(
            .needsAttention, width: 42, height: 106,
            cornerRadius: 21, spacing: 92, rightHeight: 76
        )
        assertEyes(
            .ready, blinking: true, width: 44, height: 12,
            cornerRadius: 6, spacing: 92
        )
    }

    func testMascotPosesMapAllNineExpressionsToRestrainedArmLanguage() {
        func pose(_ expression: DiscoveryMascotExpression, happyEyes: Bool = false) -> MascotLimbPose {
            MascotPoseSpecification.pose(
                expression: expression, gazeX: 0, gazeY: 0,
                happyEyes: happyEyes, reduceMotion: false
            )
        }
        func degrees(_ radians: CGFloat) -> CGFloat { radians * 180 / .pi }

        let ready = pose(.ready)
        XCTAssertEqual(degrees(-ready.leftArmZ), 22, accuracy: 0.001)
        XCTAssertEqual(degrees(ready.rightArmZ), 22, accuracy: 0.001)
        XCTAssertEqual(ready.leftArmX, 0, accuracy: 0.001)
        XCTAssertEqual(ready.rightArmX, 0, accuracy: 0.001)
        XCTAssertEqual(ready.headRoll, 0, accuracy: 0.001)
        XCTAssertEqual(ready.headLean, 0, accuracy: 0.001)

        let happyReady = pose(.ready, happyEyes: true)
        XCTAssertEqual(degrees(-happyReady.leftArmZ), 30, accuracy: 0.001)
        XCTAssertEqual(degrees(happyReady.rightArmZ), 30, accuracy: 0.001)

        let scanStart = pose(.scanStart)
        XCTAssertEqual(scanStart.headLean, 0.04, accuracy: 0.001)
        XCTAssertEqual(degrees(-scanStart.leftArmZ), 30, accuracy: 0.001)

        let found = pose(.found)
        XCTAssertEqual(degrees(-found.leftArmZ), 38, accuracy: 0.001)
        XCTAssertEqual(degrees(found.rightArmZ), 38, accuracy: 0.001)

        let ingesting = pose(.ingesting)
        XCTAssertLessThan(ingesting.leftArmX, 0)
        XCTAssertLessThan(ingesting.rightArmX, 0)
        XCTAssertLessThan(degrees(-ingesting.leftArmZ), 22, "holding should tuck inward")
        XCTAssertLessThan(degrees(ingesting.rightArmZ), 22, "holding should tuck inward")
        XCTAssertEqual(ingesting.headLean, 0.11, accuracy: 0.001)

        let delighted = pose(.delighted)
        XCTAssertEqual(degrees(-delighted.leftArmZ), 48, accuracy: 0.001)
        XCTAssertGreaterThan(delighted.headRoll, 0)

        let celebrating = pose(.celebrating)
        XCTAssertEqual(degrees(-celebrating.leftArmZ), 60, accuracy: 0.001)
        XCTAssertEqual(degrees(celebrating.rightArmZ), 60, accuracy: 0.001)
        XCTAssertGreaterThan(degrees(-celebrating.leftArmZ), degrees(-delighted.leftArmZ))

        let empty = pose(.empty)
        XCTAssertEqual(degrees(-empty.leftArmZ), 15, accuracy: 0.001)
        XCTAssertEqual(degrees(empty.rightArmZ), 15, accuracy: 0.001)
        XCTAssertEqual(empty.headRoll, 0.055, accuracy: 0.001)

        let attention = pose(.needsAttention)
        XCTAssertEqual(attention.headRoll, 0.065, accuracy: 0.001)
        XCTAssertGreaterThan(degrees(attention.rightArmZ), degrees(-attention.leftArmZ))
        XCTAssertEqual(degrees(attention.rightArmZ), 34, accuracy: 0.001)
    }

    func testLookingPoseRespondsSymmetricallyToGazeDirection() {
        func pose(_ gazeX: Double) -> MascotLimbPose {
            MascotPoseSpecification.pose(
                expression: .looking, gazeX: gazeX, gazeY: 0,
                happyEyes: false, reduceMotion: false
            )
        }

        let right = pose(0.9)
        XCTAssertGreaterThan(abs(right.rightArmZ), abs(right.leftArmZ))
        XCTAssertLessThan(right.headRoll, 0)

        let left = pose(-0.9)
        XCTAssertGreaterThan(abs(left.leftArmZ), abs(left.rightArmZ))
        XCTAssertGreaterThan(left.headRoll, 0)
        XCTAssertEqual(left.leftArmZ, -right.rightArmZ, accuracy: 0.0001)
        XCTAssertEqual(left.rightArmZ, -right.leftArmZ, accuracy: 0.0001)
        XCTAssertEqual(left.headRoll, -right.headRoll, accuracy: 0.0001)
    }

    func testReducedMotionReturnsEveryExpressionToTheRestPose() {
        let rest = MascotPoseSpecification.pose(
            expression: .ready, gazeX: 0, gazeY: 0,
            happyEyes: false, reduceMotion: true
        )
        for expression in [
            DiscoveryMascotExpression.ready, .scanStart, .looking, .found, .ingesting,
            .delighted, .celebrating, .empty, .needsAttention,
        ] {
            let pose = MascotPoseSpecification.pose(
                expression: expression, gazeX: 0.8, gazeY: -0.6,
                happyEyes: true, reduceMotion: true
            )
            XCTAssertEqual(pose, rest, "\(expression)")
            XCTAssertEqual(pose.leftArmX, 0, accuracy: 0.0001)
            XCTAssertEqual(pose.rightArmX, 0, accuracy: 0.0001)
            XCTAssertEqual(pose.headRoll, 0, accuracy: 0.0001)
            XCTAssertEqual(pose.headLean, 0, accuracy: 0.0001)
        }
    }

    func testMacTopDockUsesCalibratedFootprintAndGroundedShadow() {
        XCTAssertTrue(MascotStageLayout.frameFill.contains(MascotStageLayout.calibratedFrameFill))
        XCTAssertEqual(MascotDockLayout.footprint(in: 100), 81, accuracy: 0.001)
        XCTAssertEqual(MascotDockLayout.footprintRatio, MascotStageLayout.contactY, accuracy: 0.0001)
        XCTAssertLessThanOrEqual(
            abs(MascotDockLayout.footprintRatio - MascotStageLayout.contactY),
            MascotDockLayout.footContactTolerance
        )
        let verticalSpan = 2 * MascotStageLayout.cameraPosition.z
            * tan(MascotStageLayout.cameraFieldOfView * .pi / 360)
        let projectedJump = MascotStageLayout.jumpHeight / verticalSpan
        XCTAssertGreaterThan(
            MascotStageLayout.contactY - MascotStageLayout.calibratedFrameFill,
            projectedJump + 0.03
        )
        XCTAssertEqual(MascotDockLayout.outerShadowWidthRatio, 0.42, accuracy: 0.001)
        XCTAssertLessThanOrEqual(
            abs(MascotDockLayout.outerShadowWidthRatio - MascotDockLayout.projectedFootSpanRatio),
            MascotDockLayout.footContactTolerance
        )
        XCTAssertGreaterThan(
            MascotDockLayout.outerShadowWidthRatio,
            MascotDockLayout.innerShadowWidthRatio
        )
        XCTAssertEqual(
            MascotDockLayout.dockOffset(renderedHeight: 146, mascotSize: 105, desktop: true),
            146 * 0.21 - 105 * 0.81,
            accuracy: 0.001
        )
        XCTAssertLessThan(
            MascotDockLayout.dockOffset(renderedHeight: 146, mascotSize: 105, desktop: false),
            MascotDockLayout.dockOffset(renderedHeight: 146, mascotSize: 105, desktop: true)
        )
    }

    func testCelebrationDotsTravelOutAndFade() {
        let start = FirstRunCelebration.dots(elapsed: 0)
        XCTAssertEqual(start.count, FirstRunCelebration.count)
        XCTAssertTrue(start.allSatisfy { $0.opacity == 0 && $0.x == 0 && $0.y == 0 })
        let mid = FirstRunCelebration.dots(elapsed: 0.45)
        XCTAssertGreaterThan(mid.map { hypot($0.x, $0.y) }.max() ?? 0, 16)
        XCTAssertTrue(mid.contains { $0.star })
        XCTAssertTrue(mid.contains { !$0.star })
        let end = FirstRunCelebration.dots(elapsed: FirstRunCelebration.duration)
        XCTAssertTrue(end.allSatisfy { $0.opacity == 0 })
    }

    func testOrbitHasClearanceAndKeepsEarlierArrivalsStable() {
        let paths = (0..<300).map { "/Projects/studio-\($0)" }
        for (size, compact, expectedRange) in [
            (CGSize(width: 928, height: 740), false, 12...12),
            (CGSize(width: 648, height: 556), false, 8...12),
            (CGSize(width: 488, height: 520), false, 8...12),
            (CGSize(width: 700, height: 120), true, 4...4),
        ] {
            let scene = FirstRunStageMath.layout(in: size, paths: paths, compact: compact)
            XCTAssertTrue(expectedRange.contains(scene.folders.count), "\(size) shows \(scene.folders.count)")
            XCTAssertEqual(scene.folders.map(\.id), Array(paths.prefix(scene.folders.count)))
            XCTAssertEqual(Set(scene.folders.map(\.depthTier)), [.distant, .middle, .foreground])
            let early = FirstRunStageMath.layout(in: size, paths: Array(paths.prefix(2)), compact: compact)
            XCTAssertEqual(early.folders, Array(scene.folders.prefix(2)))
            for (i, folder) in scene.folders.enumerated() {
                XCTAssertTrue(CGRect(origin: .zero, size: size).contains(folder.clearance))
                XCTAssertFalse(scene.machineClearance.intersects(folder.clearance))
                XCTAssertFalse(scene.folders.prefix(i).contains { $0.clearance.intersects(folder.clearance) })
                XCTAssertTrue(folder.clearance.contains(folder.lifted.rect))
                XCTAssertLessThanOrEqual(abs(folder.tilt), 2.5)
                let sizeBand: ClosedRange<CGFloat> = switch folder.depthTier {
                case .distant: 0.78...0.86
                case .middle: 0.94...1.02
                case .foreground: 1.08...1.14
                }
                XCTAssertTrue(sizeBand.contains(folder.scale))
            }
        }
    }

    func testEmptyPlacesLayoutKeepsMachineAndMascotWithoutFolderTiles() {
        for (size, compact) in [
            (CGSize(width: 928, height: 740), false),
            (CGSize(width: 700, height: 144), true),
        ] {
            let scene = FirstRunStageMath.layout(in: size, paths: [], compact: compact)
            XCTAssertTrue(scene.folders.isEmpty)
            XCTAssertTrue(CGRect(origin: .zero, size: size).contains(scene.machineClearance))
            XCTAssertGreaterThan(scene.machine.width, 0)
            XCTAssertGreaterThan(scene.machine.height, 0)
            XCTAssertGreaterThan(scene.mascotSize, 0)
            XCTAssertFalse(scene.machine.isEmpty)
        }
    }

    func testGazeCanTrackAllQuadrantsAndClampsEachAxis() {
        let space = CGSize(width: 800, height: 500)
        let origin = CGPoint(x: 480, y: 240)
        for (target, expected) in [
            (origin, CGPoint.zero), (CGPoint(x: 960, y: -40), CGPoint(x: 1, y: -1)),
            (CGPoint(x: -50, y: 600), CGPoint(x: -1, y: 1)),
            (CGPoint(x: 320, y: 370), CGPoint(x: -1.0 / 3, y: 0.5)),
            (CGPoint(x: 640, y: 120), CGPoint(x: 0.5, y: -0.5)),
        ] {
            let gaze = FirstRunStageMath.normalizedGaze(toward: target, from: origin, in: space)
            XCTAssertEqual(gaze.x, expected.x, accuracy: 0.001)
            XCTAssertEqual(gaze.y, expected.y, accuracy: 0.001)
        }
    }

    func testCablesUseAllFourEdgesAndSpreadSideNeighborsInOrder() throws {
        let machine = CGRect(x: 200, y: 200, width: 120, height: 90)
        let centers: [(String, CGPoint)] = [
            ("left1", CGPoint(x: 80, y: 210)), ("left2", CGPoint(x: 88, y: 278)),
            ("right", CGPoint(x: 410, y: 260)), ("top", CGPoint(x: 260, y: 65)), ("bottom", CGPoint(x: 260, y: 420)),
        ]
        let folders = centers.map { id, p in
            FirstRunStageMath.Folder(id: id, rect: CGRect(x: p.x - 36, y: p.y - 28, width: 72, height: 56),
                                     tilt: 0, scale: 1, depthTier: .middle)
        }
        let edges = FirstRunPortBus.cables(from: machine, to: folders)
        let left = try XCTUnwrap(edges["left1"])
        XCTAssertLessThan(left.start.y, try XCTUnwrap(edges["left2"]).start.y)
        XCTAssertEqual(left.start.x, machine.minX)
        XCTAssertEqual(left.end.x, folders[0].rect.maxX)
        XCTAssertEqual(edges["right"]?.start.x, machine.maxX)
        XCTAssertEqual(edges["top"]?.start.y, machine.minY)
        XCTAssertEqual(edges["top"]?.end.y, folders[3].rect.maxY)
        XCTAssertEqual(edges["bottom"]?.start.y, machine.maxY)
        XCTAssertEqual(edges["bottom"]?.end.y, folders[4].rect.minY)
    }

    func testPartialCurveEndsAtTheCometTip() {
        let cable = FirstRunPortBus.Cable(start: .zero, control1: CGPoint(x: 50, y: 0),
                                          control2: CGPoint(x: 50, y: 100), end: CGPoint(x: 100, y: 100))
        XCTAssertEqual(cable.prefix(0).end, cable.start)
        XCTAssertEqual(cable.prefix(1), cable)
        XCTAssertEqual(cable.prefix(0.5).end, CGPoint(x: 50, y: 50))
    }

    func testIngestionStartsOnlyForSavedFirstRunProjectsWithMotionEnabled() {
        let saved: Set<String> = ["/studio/A", "/studio/B"]
        XCTAssertNil(FirstRunIngestion(savedPaths: [], isInitialDiscovery: true, reduceMotion: false))
        XCTAssertNil(FirstRunIngestion(savedPaths: saved, isInitialDiscovery: false, reduceMotion: false))
        XCTAssertNil(FirstRunIngestion(savedPaths: saved, isInitialDiscovery: true, reduceMotion: true))
        XCTAssertEqual(FirstRunIngestion(savedPaths: saved, isInitialDiscovery: true, reduceMotion: false)?.savedPaths, saved)
    }

    func testIngestionFadesDiscardedFoldersAndPullsSavedFoldersAlongTheirWireBeforeThePulse() throws {
        let layout = FirstRunStageMath.layout(in: CGSize(width: 928, height: 740), paths: ["/studio/A"], compact: false)
        let folder = try XCTUnwrap(layout.folders.first)
        let cable = try XCTUnwrap(FirstRunPortBus.cables(from: layout.machine, to: [folder])[folder.id])
        let center = CGPoint(x: layout.machine.midX, y: layout.machine.midY)
        let origin = FirstRunIngestion.sample(elapsed: 0, index: 0, count: 12)
        XCTAssertEqual(origin.position(of: folder, along: cable, into: center), folder.center)
        let early = FirstRunIngestion.sample(elapsed: 0.10, index: 0, count: 12)
        let staggered = FirstRunIngestion.sample(elapsed: 0.10, index: 1, count: 12)
        XCTAssertGreaterThan(early.progress, staggered.progress)
        XCTAssertLessThan(early.wireLength, 1)
        XCTAssertEqual(FirstRunIngestion.sample(elapsed: 0.18, index: nil, count: 12).opacity, 0)
        let done = FirstRunIngestion.sample(elapsed: 0.735, index: 11, count: 12)
        XCTAssertEqual(done.position(of: folder, along: cable, into: center).x, center.x, accuracy: 0.001)
        XCTAssertEqual(done.position(of: folder, along: cable, into: center).y, center.y, accuracy: 0.001)
        XCTAssertEqual(done.scale, 0.22, accuracy: 0.001)
        XCTAssertEqual(done.wireLength, 0)
        XCTAssertEqual(done.opacity, 0, accuracy: 0.001)
    }

    func testPathHierarchyKeepsParentsFirstAndUsesStrictSlashBoundaries() {
        let home = "/Users/dev", project = home + "/Projects"
        let rows = FirstRunStageMath.pathHierarchy([project, home + "/Documents", home, project + "-copy/other", project + "/apps/Editor"])
        XCTAssertEqual(rows.map(\.id), [home, project, project + "/apps/Editor", home + "/Documents", project + "-copy/other"])
        XCTAssertEqual(rows.map(\.depth), [0, 1, 3, 1, 2])
        XCTAssertNil(FirstRunStageMath.relativeDepth(of: "/a/proj2/child", under: "/a/proj"))
        XCTAssertEqual(FirstRunStageMath.relativeDepth(of: "/a/proj/child", under: "/a/proj/"), 1)
        XCTAssertEqual(FirstRunStageMath.relativeDepth(of: "/a/proj", under: "/"), 2)
    }

    func testProjectDepthUsesItsScanRootAndCapsIndentation() {
        let root = "/a/proj", direct = root + "/child", deep = direct + "/docs/apps/site", unrelated = root + "2/example"
        let rows = FirstRunStageMath.pathHierarchy([direct, deep, unrelated], scanRoots: [direct: root, deep: root, unrelated: root])
        XCTAssertEqual(rows.map(\.depth), [1, 3, 0])
    }

    @MainActor func testBundledMascotKeepsItsContactPivotAndNamedMaterialSurfaces() throws {
        let scene = try SCNScene(url: XCTUnwrap(FizzAsset.discoveryMascotURL()), options: nil)
        let head = try XCTUnwrap(scene.rootNode.childNode(withName: "HeadRoot", recursively: true))
        XCTAssertEqual(head.boundingBox.min.y, 0, accuracy: 0.001)
        XCTAssertEqual(head.position.y, 0, accuracy: 0.001)
        XCTAssertEqual(head.scale.x, 1, accuracy: 0.001)
        XCTAssertEqual(head.scale.y, 1, accuracy: 0.001)
        XCTAssertEqual(head.scale.z, 1, accuracy: 0.001)
        XCTAssertEqual(head.boundingBox.max.y, 1.70, accuracy: 0.01)
        for name in [
            "Chassis", "VisorBezel", "VisorScreen", "AntennaOrb", "AntennaCollar", "AntennaStem",
            "LeftArm", "RightArm", "LeftFoot", "RightFoot",
        ] {
            XCTAssertNotNil(head.childNode(withName: name, recursively: true)?.geometry?.firstMaterial)
        }
        let chassis = try XCTUnwrap(head.childNode(withName: "Chassis", recursively: true))
        let box = chassis.boundingBox
        XCTAssertEqual(box.max.x - box.min.x, 1.32, accuracy: 0.01)
        XCTAssertEqual(box.max.y - box.min.y, 1.02, accuracy: 0.01)
        XCTAssertEqual(box.max.z - box.min.z, 0.78, accuracy: 0.01)
        XCTAssertEqual(chassis.position.y + box.min.y, 0.12, accuracy: 0.01)
        let screen = try XCTUnwrap(head.childNode(withName: "VisorScreen", recursively: true))
        XCTAssertEqual(screen.boundingBox.max.x - screen.boundingBox.min.x, 0.90, accuracy: 0.001)
        XCTAssertEqual(screen.boundingBox.max.y - screen.boundingBox.min.y, 0.62, accuracy: 0.001)
        XCTAssertEqual(screen.boundingBox.max.z - screen.boundingBox.min.z, 0.12, accuracy: 0.001)
        XCTAssertEqual((screen.boundingBox.min.x + screen.boundingBox.max.x) / 2, 0, accuracy: 0.001)
        XCTAssertEqual((screen.boundingBox.min.y + screen.boundingBox.max.y) / 2, 0, accuracy: 0.001)
        XCTAssertEqual(screen.position.y, 0.65, accuracy: 0.001)
        XCTAssertEqual(screen.position.z + screen.boundingBox.max.z, 0.415, accuracy: 0.001)

        let bezel = try XCTUnwrap(head.childNode(withName: "VisorBezel", recursively: true))
        XCTAssertEqual(bezel.boundingBox.max.x - bezel.boundingBox.min.x, 0.93, accuracy: 0.001)
        XCTAssertEqual(bezel.boundingBox.max.y - bezel.boundingBox.min.y, 0.65, accuracy: 0.001)
        XCTAssertEqual(bezel.boundingBox.max.z - bezel.boundingBox.min.z, 0.06, accuracy: 0.001)
        XCTAssertEqual(bezel.position.z, 0.335, accuracy: 0.001)

        let collar = try XCTUnwrap(head.childNode(withName: "AntennaCollar", recursively: true))
        XCTAssertEqual(collar.boundingBox.max.x - collar.boundingBox.min.x, 0.35, accuracy: 0.001)
        XCTAssertEqual(collar.boundingBox.max.y - collar.boundingBox.min.y, 0.35, accuracy: 0.001)
        XCTAssertEqual(collar.boundingBox.max.z - collar.boundingBox.min.z, 0.088, accuracy: 0.001)

        for name in ["LeftArm", "RightArm"] {
            let arm = try XCTUnwrap(head.childNode(withName: name, recursively: true))
            XCTAssertEqual(arm.scale.x, 0.145, accuracy: 0.001)
            XCTAssertEqual(arm.scale.y, 0.205, accuracy: 0.001)
            XCTAssertEqual(arm.scale.z, 0.140, accuracy: 0.001)
        }
        for (name, x) in [("LeftFoot", CGFloat(-0.32)), ("RightFoot", CGFloat(0.32))] {
            let foot = try XCTUnwrap(head.childNode(withName: name, recursively: true))
            XCTAssertEqual(foot.boundingBox.max.x - foot.boundingBox.min.x, 0.36, accuracy: 0.001)
            XCTAssertEqual(foot.boundingBox.max.y - foot.boundingBox.min.y, 0.16, accuracy: 0.001)
            XCTAssertEqual(foot.boundingBox.max.z - foot.boundingBox.min.z, 0.29, accuracy: 0.001)
            XCTAssertEqual(foot.position.x, x, accuracy: 0.001)
            XCTAssertEqual(foot.position.y, 0.08, accuracy: 0.001)
            XCTAssertEqual(foot.position.z, 0.025, accuracy: 0.001)
        }
    }

    func testMascotUsesFizzmallowLockedPalette() throws {
        let light = try XCTUnwrap(FizzMaterial.mascotShell(for: .light).usingColorSpace(.sRGB))
        let dark = try XCTUnwrap(FizzMaterial.mascotShell(for: .dark).usingColorSpace(.sRGB))
        XCTAssertNotEqual(light, dark)
        for color in [light, dark] {
            XCTAssertLessThan(color.redComponent, 0.28)
            XCTAssertLessThan(color.greenComponent, 0.28)
            XCTAssertLessThan(color.blueComponent, 0.28)
            XCTAssertLessThan(abs(color.redComponent - color.greenComponent), 0.04)
            XCTAssertLessThan(abs(color.greenComponent - color.blueComponent), 0.04)
        }
        XCTAssertEqual(light.redComponent, CGFloat(0x16) / 255, accuracy: 0.001)
        XCTAssertEqual(light.greenComponent, CGFloat(0x17) / 255, accuracy: 0.001)
        XCTAssertEqual(light.blueComponent, CGFloat(0x1A) / 255, accuracy: 0.001)
        XCTAssertEqual(dark.redComponent, CGFloat(0x1B) / 255, accuracy: 0.001)
        XCTAssertEqual(dark.greenComponent, CGFloat(0x1C) / 255, accuracy: 0.001)
        XCTAssertEqual(dark.blueComponent, CGFloat(0x20) / 255, accuracy: 0.001)

        let lightScreen = try XCTUnwrap(FizzMaterial.mascotScreen(for: .light).usingColorSpace(.sRGB))
        let darkScreen = try XCTUnwrap(FizzMaterial.mascotScreen(for: .dark).usingColorSpace(.sRGB))
        XCTAssertEqual(lightScreen.redComponent, CGFloat(0xFC) / 255, accuracy: 0.001)
        XCTAssertEqual(lightScreen.greenComponent, CGFloat(0xEF) / 255, accuracy: 0.001)
        XCTAssertEqual(lightScreen.blueComponent, CGFloat(0xD9) / 255, accuracy: 0.001)
        XCTAssertEqual(darkScreen.redComponent, CGFloat(0xEF) / 255, accuracy: 0.001)
        XCTAssertEqual(darkScreen.greenComponent, CGFloat(0xE1) / 255, accuracy: 0.001)
        XCTAssertEqual(darkScreen.blueComponent, CGFloat(0xCA) / 255, accuracy: 0.001)
        XCTAssertGreaterThan(lightScreen.redComponent, darkScreen.redComponent)
        XCTAssertGreaterThan(lightScreen.redComponent, darkScreen.redComponent + 0.04)
        for screen in [lightScreen, darkScreen] {
            XCTAssertGreaterThan(screen.redComponent, screen.blueComponent)
            XCTAssertGreaterThan(screen.greenComponent, screen.blueComponent)
            XCTAssertGreaterThan(screen.redComponent, 0.90)
        }

        let ink = try XCTUnwrap(FizzMaterial.mascotInk.usingColorSpace(.sRGB))
        XCTAssertEqual(ink.redComponent, CGFloat(0x14) / 255, accuracy: 0.001)
        XCTAssertEqual(ink.greenComponent, CGFloat(0x15) / 255, accuracy: 0.001)
        XCTAssertEqual(ink.blueComponent, CGFloat(0x18) / 255, accuracy: 0.001)
        XCTAssertLessThan(ink.redComponent, 0.12)
        XCTAssertGreaterThan(lightScreen.redComponent, ink.redComponent + 0.60)
        XCTAssertGreaterThan(darkScreen.redComponent, ink.redComponent + 0.55)

        let collar = try XCTUnwrap(FizzMaterial.mascotAntennaCollar.usingColorSpace(.sRGB))
        XCTAssertEqual(collar.redComponent, CGFloat(0x64) / 255, accuracy: 0.001)
        XCTAssertEqual(collar.greenComponent, CGFloat(0x38) / 255, accuracy: 0.001)
        XCTAssertEqual(collar.blueComponent, CGFloat(0xFF) / 255, accuracy: 0.001)
        XCTAssertGreaterThan(collar.blueComponent, 0.95)
        XCTAssertGreaterThan(collar.blueComponent, collar.redComponent + 0.50)
    }

    func testBundledMascot2DArtworksLoadWithExpectedBudgetAndAlpha() throws {
        for artwork in FizzAsset.MascotArtwork.allCases {
            let url = try XCTUnwrap(FizzAsset.mascotArtworkURL(artwork))
            let byteCount = try Data(contentsOf: url).count
            XCTAssertLessThan(byteCount, 200 * 1024, artwork.rawValue)

            let image = try XCTUnwrap(FizzAsset.mascotArtwork(artwork))
            XCTAssertGreaterThanOrEqual(max(image.size.width, image.size.height), 256, artwork.rawValue)
        }

        let companion = try XCTUnwrap(FizzAsset.mascotArtwork(.companion))
        var proposedRect = CGRect(origin: .zero, size: companion.size)
        let cgImage = try XCTUnwrap(
            companion.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil)
        )
        switch cgImage.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast:
            XCTFail("Companion artwork must retain an alpha channel")
        default:
            break
        }
    }

    @MainActor func testPresentWelcomeExperienceShowsWelcomeWithoutMutatingInitialDiscovery() {
        let store = RepositoryStore()
        XCTAssertFalse(store.isInitialDiscovery)
        XCTAssertFalse(store.showsWelcomeExperience)

        store.presentWelcomeExperience()
        XCTAssertTrue(store.isFirstRunPresented)
        XCTAssertTrue(store.isWelcomeTourPresented)
        XCTAssertTrue(store.showsWelcomeExperience)
        XCTAssertFalse(store.isInitialDiscovery)

        store.finishDiscovery()
        XCTAssertFalse(store.isFirstRunPresented)
        XCTAssertFalse(store.isWelcomeTourPresented)
        XCTAssertFalse(store.showsWelcomeExperience)
    }
}

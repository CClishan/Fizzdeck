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

    func testMascotEyesUseTallLogoBarsAndSquashWhenBlinking() {
        for expression in [DiscoveryMascotExpression.ready, .found, .delighted, .celebrating] {
            let spec = MascotEyeSpecification.spec(expression: expression, happyEyes: false, blinking: false)
            XCTAssertGreaterThan(spec.height, spec.width * 1.8, "\(expression)")
            XCTAssertEqual(spec.cornerRadius, 8.5, accuracy: 0.001)
        }
        let blink = MascotEyeSpecification.spec(expression: .ready, happyEyes: false, blinking: true)
        XCTAssertLessThan(blink.height, blink.width * 0.35)
        XCTAssertEqual(blink.cornerRadius, 4, accuracy: 0.001)

        let attention = MascotEyeSpecification.spec(expression: .needsAttention, happyEyes: false, blinking: false)
        XCTAssertEqual(attention.height, 58, accuracy: 0.001)
        XCTAssertEqual(attention.width, 28, accuracy: 0.001)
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
        for name in ["Chassis", "VisorBezel", "VisorScreen", "AntennaOrb", "AntennaCollar", "AntennaStem"] {
            XCTAssertNotNil(head.childNode(withName: name, recursively: true)?.geometry?.firstMaterial)
        }
    }

    func testMascotShellUsesFrostedFolderColors() throws {
        let light = try XCTUnwrap(FizzTheme.mascotShell(for: .light).usingColorSpace(.sRGB))
        let dark = try XCTUnwrap(FizzTheme.mascotShell(for: .dark).usingColorSpace(.sRGB))
        XCTAssertNotEqual(light, dark)
        for color in [light, dark] {
            XCTAssertLessThan(color.redComponent, 0.28)
            XCTAssertLessThan(color.greenComponent, 0.28)
            XCTAssertLessThan(color.blueComponent, 0.28)
            XCTAssertLessThan(abs(color.redComponent - color.greenComponent), 0.04)
            XCTAssertLessThan(abs(color.greenComponent - color.blueComponent), 0.04)
        }
        XCTAssertGreaterThan(light.redComponent, dark.redComponent)
        XCTAssertEqual(light.redComponent, CGFloat(0x33) / 255, accuracy: 0.001)
        XCTAssertEqual(light.blueComponent, CGFloat(0x35) / 255, accuracy: 0.001)
        XCTAssertEqual(dark.redComponent, CGFloat(0x2C) / 255, accuracy: 0.001)
        XCTAssertEqual(dark.blueComponent, CGFloat(0x30) / 255, accuracy: 0.001)

        let lightScreen = try XCTUnwrap(FizzTheme.mascotScreen(for: .light).usingColorSpace(.sRGB))
        let darkScreen = try XCTUnwrap(FizzTheme.mascotScreen(for: .dark).usingColorSpace(.sRGB))
        XCTAssertEqual(lightScreen.redComponent, CGFloat(0xD8) / 255, accuracy: 0.001)
        XCTAssertEqual(lightScreen.blueComponent, CGFloat(0xDF) / 255, accuracy: 0.001)
        XCTAssertEqual(darkScreen.redComponent, CGFloat(0xC2) / 255, accuracy: 0.001)
        XCTAssertEqual(darkScreen.blueComponent, CGFloat(0xCC) / 255, accuracy: 0.001)
        XCTAssertGreaterThan(lightScreen.redComponent, darkScreen.redComponent)
        XCTAssertLessThan(lightScreen.redComponent, 0.90)
        XCTAssertGreaterThan(darkScreen.redComponent, 0.70)

        let lightInk = try XCTUnwrap(FizzTheme.mascotInk(for: .light).usingColorSpace(.sRGB))
        let darkInk = try XCTUnwrap(FizzTheme.mascotInk(for: .dark).usingColorSpace(.sRGB))
        for ink in [lightInk, darkInk] {
            XCTAssertEqual(ink.redComponent, CGFloat(0x26) / 255, accuracy: 0.001)
            XCTAssertEqual(ink.blueComponent, CGFloat(0x2C) / 255, accuracy: 0.001)
            XCTAssertLessThan(ink.redComponent, 0.20)
        }
        XCTAssertGreaterThan(lightScreen.redComponent, lightInk.redComponent + 0.60)
        XCTAssertGreaterThan(darkScreen.redComponent, darkInk.redComponent + 0.55)

        let antenna = try XCTUnwrap(FizzTheme.mascotAntenna.usingColorSpace(.sRGB))
        XCTAssertEqual(antenna.redComponent, CGFloat(0xD9) / 255, accuracy: 0.001)
        XCTAssertEqual(antenna.greenComponent, CGFloat(0x36) / 255, accuracy: 0.001)
        XCTAssertEqual(antenna.blueComponent, CGFloat(0x3E) / 255, accuracy: 0.001)
        XCTAssertGreaterThan(antenna.redComponent, 0.80)
        XCTAssertLessThan(antenna.greenComponent, 0.30)
        XCTAssertGreaterThan(antenna.redComponent, antenna.greenComponent + 0.50)
    }
}

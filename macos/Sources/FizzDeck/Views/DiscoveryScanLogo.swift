import AppKit
import SceneKit
import SwiftUI

struct DiscoveryScanLogo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlActiveState) private var controlActiveState
    @State private var blinking = false
    @State private var foundBeat = false
    @State private var delighted = false
    @State private var tapSequence = 0

    let size: CGFloat
    let expression: DiscoveryMascotExpression
    let scanPulseID: UUID?
    let foundAt: ContinuousClock.Instant?
    let gazeX: Double
    let gazeY: Double
    var celebrating: Bool = false
    var onTap: (() -> Void)? = nil

    var body: some View {
        Button(action: tap) {
            ZStack {
                MascotSceneRepresentable(
                    expression: expression == .ingesting ? .ingesting : celebrating ? .celebrating : delighted ? .delighted : expression,
                    gazeX: gazeX, gazeY: gazeY, blinking: blinking, foundBeat: foundBeat,
                    colorScheme: colorScheme, reduceMotion: reduceMotion, scanPulseID: scanPulseID, tapSequence: tapSequence
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .frame(width: size, height: size)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: tap)
        .fizzQuietFocus(radius: FizzRadius.card)
        .accessibilityLabel("Fizz")
        .accessibilityValue(expression == .ingesting ? FizzL10n.text("正在收纳项目", "Receiving projects")
                            : celebrating || delighted ? FizzL10n.text("开心", "Delighted") : "")
        .help(FizzL10n.text("点一下 Fizz 看看", "Click Fizz"))
        .task(id: reduceMotion || controlActiveState == .inactive) {
            blinking = false
            guard !reduceMotion, controlActiveState != .inactive else { return }
            do {
                while !Task.isCancelled {
                    try await Task.sleep(for: .milliseconds(2400))
                    blinking = true
                    try await Task.sleep(for: .milliseconds(110))
                    blinking = false
                }
            } catch { return }
        }
        .task(id: reduceMotion ? nil : foundAt) {
            foundBeat = false
            guard !reduceMotion, let foundAt, ContinuousClock.now < foundAt + .milliseconds(440) else { return }
            do {
                try await Task.sleep(until: foundAt + .milliseconds(220), clock: .continuous)
                guard !Task.isCancelled else { return }
                foundBeat = true
                try await Task.sleep(for: .milliseconds(360))
                guard !Task.isCancelled else { return }
                foundBeat = false
            } catch { return }
        }
        .task(id: tapSequence) {
            guard tapSequence > 0 else { return }
            delighted = true
            do { try await Task.sleep(for: .milliseconds(1100)) }
            catch { return }
            if !Task.isCancelled { delighted = false }
        }
    }

    private func tap() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        tapSequence &+= 1
        onTap?()
    }
}

enum DiscoveryMascotPlayback {
    static let gazeWindow: TimeInterval = 0.30
    static let beatWindow: TimeInterval = 0.55
    static let celebrateWindow: TimeInterval = 0.95

    static func needsContinuousPlayback(
        expression: DiscoveryMascotExpression,
        colorScheme: ColorScheme,
        reduceMotion: Bool
    ) -> Bool {
        !reduceMotion && colorScheme == .dark
            && (expression == .scanStart || expression == .looking || expression == .ingesting)
    }
}

/// Stage geometry shared by the SceneKit camera and the Mac-top contact shadow.
enum MascotStageLayout {
    static let modelHeight: CGFloat = 1.70
    static let cameraFieldOfView: CGFloat = 30
    static let cameraPosition = (x: CGFloat(-0.78), y: CGFloat(0.48), z: CGFloat(4.60))
    static let cameraTarget = (x: CGFloat(0), y: CGFloat(0.38), z: CGFloat(0))
    static let mountY: CGFloat = -0.40
    static let basePitch: CGFloat = 0.09
    static let baseYaw: CGFloat = -0.30

    /// Screen-space contact point, measured from the top of the square SCNView.
    static let contactY: CGFloat = 0.81
    static let frameFill: ClosedRange<CGFloat> = 0.68...0.74
    /// Measured from the shipped USDZ at the calibrated camera above.
    static let calibratedFrameFill: CGFloat = 0.707
    static let jumpHeight: CGFloat = 0.14
}

/// Signed SceneKit Euler angles for the two shoulder pivots and the body.
struct MascotLimbPose: Equatable, Sendable {
    let leftArmZ: CGFloat
    let rightArmZ: CGFloat
    /// Negative X swings an arm toward the visor; positive X swings it backward.
    let leftArmX: CGFloat
    let rightArmX: CGFloat
    let headRoll: CGFloat
    let headLean: CGFloat
}

enum MascotPoseSpecification {
    private static let restArmZ = CGFloat(22) * .pi / 180

    static func pose(
        expression: DiscoveryMascotExpression,
        gazeX: Double,
        gazeY: Double,
        happyEyes: Bool,
        reduceMotion: Bool
    ) -> MascotLimbPose {
        if reduceMotion {
            return MascotLimbPose(
                leftArmZ: -restArmZ,
                rightArmZ: restArmZ,
                leftArmX: 0,
                rightArmX: 0,
                headRoll: 0,
                headLean: 0
            )
        }

        func radians(_ degrees: CGFloat) -> CGFloat { degrees * .pi / 180 }
        func arms(outward degrees: CGFloat, x: CGFloat = 0) -> MascotLimbPose {
            MascotLimbPose(
                leftArmZ: -(restArmZ + radians(degrees)),
                rightArmZ: restArmZ + radians(degrees),
                leftArmX: x,
                rightArmX: x,
                headRoll: 0,
                headLean: 0
            )
        }

        switch expression {
        case .ready:
            return arms(outward: happyEyes ? 8 : 0)
        case .scanStart:
            let pose = arms(outward: 8, x: radians(-2))
            return MascotLimbPose(
                leftArmZ: pose.leftArmZ, rightArmZ: pose.rightArmZ,
                leftArmX: pose.leftArmX, rightArmX: pose.rightArmX,
                headRoll: 0, headLean: 0.04
            )
        case .looking:
            let gaze = min(1, max(-1, CGFloat(gazeX)))
            let watchedLift = 6 + 2 * abs(gaze)
            let leftLift = gaze < 0 ? watchedLift : 2
            let rightLift = gaze > 0 ? watchedLift : 2
            let probe = radians(-1.8)
            return MascotLimbPose(
                leftArmZ: -(restArmZ + radians(leftLift)),
                rightArmZ: restArmZ + radians(rightLift),
                leftArmX: probe,
                rightArmX: probe,
                headRoll: -0.012 * gaze,
                headLean: 0.012 * min(1, max(-1, CGFloat(gazeY)))
            )
        case .found:
            return arms(outward: 16)
        case .ingesting:
            return MascotLimbPose(
                leftArmZ: -(restArmZ - radians(5)),
                rightArmZ: restArmZ - radians(5),
                leftArmX: radians(-17),
                rightArmX: radians(-17),
                headRoll: 0,
                headLean: 0.11
            )
        case .delighted:
            return MascotLimbPose(
                leftArmZ: -(restArmZ + radians(26)),
                rightArmZ: restArmZ + radians(26),
                leftArmX: radians(-2),
                rightArmX: radians(-2),
                headRoll: 0.035,
                headLean: 0.02
            )
        case .celebrating:
            return MascotLimbPose(
                leftArmZ: -(restArmZ + radians(38)),
                rightArmZ: restArmZ + radians(38),
                leftArmX: 0,
                rightArmX: 0,
                headRoll: 0.045,
                headLean: 0.015
            )
        case .empty:
            return MascotLimbPose(
                leftArmZ: -(restArmZ - radians(7)),
                rightArmZ: restArmZ - radians(7),
                leftArmX: 0,
                rightArmX: 0,
                headRoll: 0.055,
                headLean: 0.01
            )
        case .needsAttention:
            return MascotLimbPose(
                leftArmZ: -(restArmZ - radians(2)),
                rightArmZ: restArmZ + radians(12),
                leftArmX: 0,
                rightArmX: radians(-3),
                headRoll: 0.065,
                headLean: 0.025
            )
        }
    }
}

private struct MascotSceneRepresentable: NSViewRepresentable {
    let expression: DiscoveryMascotExpression
    let gazeX: Double
    let gazeY: Double
    let blinking: Bool
    let foundBeat: Bool
    let colorScheme: ColorScheme
    let reduceMotion: Bool
    let scanPulseID: UUID?
    let tapSequence: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.wantsLayer = true
        view.layer?.isOpaque = false
        view.antialiasingMode = .multisampling2X
        view.autoenablesDefaultLighting = false
        view.rendersContinuously = false
        view.isPlaying = false
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.cameraNode
        context.coordinator.attach(view)
        return view
    }

    func updateNSView(_ view: SCNView, context: Context) {
        context.coordinator.update(self, view: view)
    }

    @MainActor
    final class Coordinator {
        let scene = SCNScene()
        let cameraNode = SCNNode()
        private let bounce = SCNNode()
        private let headPivot = SCNNode()
        private let shell = SCNMaterial()
        private let bezel = SCNMaterial()
        private let glass = SCNMaterial()
        private let face = SCNMaterial()
        private let collar = SCNMaterial()
        private let rimLight = SCNLight()
        private var leftArmPivot: SCNNode?
        private var rightArmPivot: SCNNode?
        private var appliedLimbPose: MascotLimbPose?
        private var lastPose: Pose?
        private var lastScan: UUID?
        private var lastTap = 0
        private var lastFoundBeat = false
        private var lastColorScheme: ColorScheme?
        private var wasReducingMotion = false
        private var playbackToken = 0
        private var continuousPlayback = false
        private var playbackUntil: Date?

        private struct Pose: Equatable {
            let expression: DiscoveryMascotExpression
            let x: Int
            let y: Int
            let blinking: Bool
            let happyEyes: Bool
        }

        init() {
            let camera = SCNCamera()
            camera.fieldOfView = MascotStageLayout.cameraFieldOfView
            camera.zNear = 0.5
            camera.zFar = 20
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(
                MascotStageLayout.cameraPosition.x,
                MascotStageLayout.cameraPosition.y,
                MascotStageLayout.cameraPosition.z
            )
            cameraNode.look(at: SCNVector3(
                MascotStageLayout.cameraTarget.x,
                MascotStageLayout.cameraTarget.y,
                MascotStageLayout.cameraTarget.z
            ))
            scene.rootNode.addChildNode(cameraNode)

            scene.lightingEnvironment.contents = MascotStudioLighting.softboxImage()
            scene.lightingEnvironment.intensity = 0.10
            let lamp = FizzMaterial.mascotRim
            light(.omni, lamp, 90, at: SCNVector3(-2.8, 3.2, 4.2))
            light(.omni, lamp, 36, at: SCNVector3(3.2, 1.4, 2.8))
            rimLight.type = .omni
            rimLight.color = lamp
            rimLight.intensity = 115
            let rimNode = SCNNode()
            rimNode.light = rimLight
            rimNode.position = SCNVector3(0.5, 3.0, -3.2)
            scene.rootNode.addChildNode(rimNode)
            light(.omni, lamp, 24, at: SCNVector3(0.4, 4.4, -0.4))
            light(.ambient, lamp, 26, at: SCNVector3Zero)

            applyMascotAppearance(.dark)
            face.lightingModel = .constant
            face.transparencyMode = .aOne
            face.readsFromDepthBuffer = false
            face.writesToDepthBuffer = false

            scene.rootNode.addChildNode(bounce)
            bounce.addChildNode(headPivot)
            let loaded = loadModel()
            let head = loaded ?? fallbackModel()
            var mount = headPivot.position
            mount.y = MascotStageLayout.mountY - head.boundingBox.min.y * head.scale.y
            headPivot.position = mount
            headPivot.eulerAngles = SCNVector3(MascotStageLayout.basePitch, MascotStageLayout.baseYaw, 0)
            headPivot.addChildNode(head)
            leftArmPivot = head.childNode(withName: "LeftArmPivot", recursively: true)
            rightArmPivot = head.childNode(withName: "RightArmPivot", recursively: true)
            if let screen = head.childNode(withName: "VisorScreen", recursively: true) {
                mountFace(on: screen)
            }
        }

        func attach(_ view: SCNView) {
            view.isPlaying = false
            view.rendersContinuously = false
            view.needsDisplay = true
        }

        private func mountFace(on screen: SCNNode) {
            // Draw the expression on its own plane so the frosted screen can stay matte.
            let bounds = screen.boundingBox
            let plane = SCNPlane(width: bounds.max.x - bounds.min.x, height: bounds.max.y - bounds.min.y)
            plane.materials = [face]
            let overlay = SCNNode(geometry: plane)
            overlay.position = SCNVector3((bounds.min.x + bounds.max.x) / 2, (bounds.min.y + bounds.max.y) / 2, bounds.max.z + 0.004)
            overlay.renderingOrder = 2
            screen.addChildNode(overlay)
        }

        private func loadModel() -> SCNNode? {
            guard let url = FizzAsset.discoveryMascotURL(),
                  let asset = try? SCNScene(url: url, options: nil),
                  let head = asset.rootNode.childNode(withName: "HeadRoot", recursively: true) else { return nil }
            let surfaces = [
                ("Chassis", shell), ("VisorBezel", bezel), ("VisorScreen", glass),
                ("AntennaCollar", collar), ("AntennaStem", shell), ("AntennaOrb", shell),
                ("LeftArm", shell), ("RightArm", shell), ("LeftFoot", shell), ("RightFoot", shell),
            ]
            for (name, material) in surfaces {
                guard let mesh = head.childNode(withName: name, recursively: true)?.geometry else { return nil }
                mesh.materials = [material]
            }
            return head
        }

        private func fallbackModel() -> SCNNode {
            let head = SCNNode()
            head.name = "HeadRoot"
            func add(_ geometry: SCNGeometry, _ material: SCNMaterial, at p: SCNVector3, name: String? = nil) {
                geometry.materials = [material]
                let node = SCNNode(geometry: geometry)
                node.name = name
                node.position = p
                head.addChildNode(node)
            }
            let chassis = SCNBox(width: 1.32, height: 1.02, length: 0.76, chamferRadius: 0.30)
            chassis.chamferSegmentCount = 12
            add(chassis, shell, at: SCNVector3(0, 0.63, -0.02), name: "Chassis")
            add(
                SCNBox(width: 0.93, height: 0.65, length: 0.06, chamferRadius: 0.04),
                bezel, at: SCNVector3(0, 0.65, 0.335), name: "VisorBezel"
            )
            add(
                SCNBox(width: 0.90, height: 0.62, length: 0.12, chamferRadius: 0.055),
                glass, at: SCNVector3(0, 0.65, 0.355), name: "VisorScreen"
            )

            let antennaRoot = SCNNode()
            antennaRoot.name = "AntennaRoot"
            antennaRoot.position = SCNVector3(0, 1.125, 0)
            head.addChildNode(antennaRoot)

            let collarGeometry = SCNCylinder(radius: 0.175, height: 0.088)
            collarGeometry.radialSegmentCount = 72
            collarGeometry.materials = [collar]
            let collarNode = SCNNode(geometry: collarGeometry)
            collarNode.name = "AntennaCollar"
            collarNode.position = SCNVector3(0, 0.044, 0)
            antennaRoot.addChildNode(collarNode)

            let stemGeometry = SCNCylinder(radius: 0.078, height: 0.19)
            stemGeometry.radialSegmentCount = 48
            stemGeometry.materials = [shell]
            let stemNode = SCNNode(geometry: stemGeometry)
            stemNode.name = "AntennaStem"
            stemNode.position = SCNVector3(0, 0.11, 0)
            antennaRoot.addChildNode(stemNode)

            let orbGeometry = SCNSphere(radius: 0.225)
            orbGeometry.segmentCount = 56
            orbGeometry.materials = [shell]
            let orbNode = SCNNode(geometry: orbGeometry)
            orbNode.name = "AntennaOrb"
            orbNode.position = SCNVector3(0, 0.35, 0)
            antennaRoot.addChildNode(orbNode)

            for (side, armName, pivotName) in [
                (CGFloat(-1), "LeftArm", "LeftArmPivot"),
                (CGFloat(1), "RightArm", "RightArmPivot"),
            ] {
                let pivot = SCNNode()
                pivot.name = pivotName
                pivot.position = SCNVector3(0.605 * side, 0.49, 0.015)
                pivot.eulerAngles.z = 22 * .pi / 180 * side
                let arm = SCNSphere(radius: 1)
                arm.segmentCount = 40
                arm.materials = [shell]
                let armNode = SCNNode(geometry: arm)
                armNode.name = armName
                armNode.position = SCNVector3(0, -0.12, 0)
                armNode.scale = SCNVector3(0.145, 0.205, 0.140)
                pivot.addChildNode(armNode)
                head.addChildNode(pivot)
            }

            for (name, x) in [("LeftFoot", CGFloat(-0.32)), ("RightFoot", CGFloat(0.32))] {
                let foot = SCNBox(width: 0.36, height: 0.16, length: 0.29, chamferRadius: 0.075)
                foot.chamferSegmentCount = 18
                add(foot, shell, at: SCNVector3(x, 0.08, 0.025), name: name)
            }
            return head
        }

        private func material(_ material: SCNMaterial, _ color: NSColor, roughness: Double, metalness: Double, coat: Double) {
            material.lightingModel = .physicallyBased
            material.diffuse.contents = color
            material.roughness.contents = NSNumber(value: roughness)
            material.metalness.contents = NSNumber(value: metalness)
            material.clearCoat.contents = NSNumber(value: coat)
        }

        private func light(_ kind: SCNLight.LightType, _ color: NSColor, _ intensity: CGFloat, at position: SCNVector3) {
            let light = SCNLight()
            light.type = kind
            light.color = color
            light.intensity = intensity
            let node = SCNNode()
            node.light = light
            node.position = position
            scene.rootNode.addChildNode(node)
        }

        func update(_ state: MascotSceneRepresentable, view: SCNView) {
            if state.colorScheme != lastColorScheme {
                applyMascotAppearance(state.colorScheme)
                lastColorScheme = state.colorScheme
                lastPose = nil
            }
            let still = state.reduceMotion
            let x = still ? 0 : Int((state.gazeX * 6).rounded())
            let y = still ? 0 : Int((state.gazeY * 6).rounded())
            let pose = Pose(expression: state.expression, x: x, y: y,
                            blinking: !still && state.blinking && state.expression != .ingesting,
                            happyEyes: !still && state.foundBeat)
            let changedExpression = pose.expression != lastPose?.expression
            let animatedHead = !still && lastPose != nil && (
                changedExpression || pose.x != lastPose?.x || pose.y != lastPose?.y
            )
            let poseChanged = pose != lastPose
            let motionChanged = still != wasReducingMotion
            var playbackWindow: TimeInterval?
            if poseChanged {
                let gazeX = Double(x) / 6, gazeY = Double(y) / 6
                if let texture = MascotOLEDVisorRenderer.render(expression: pose.expression, gazeX: gazeX, gazeY: gazeY,
                                                               blinking: pose.blinking, happyEyes: pose.happyEyes,
                                                               colorScheme: state.colorScheme) {
                    face.diffuse.contents = texture
                }
            }
            if poseChanged || motionChanged {
                let limb = MascotPoseSpecification.pose(
                    expression: pose.expression,
                    gazeX: Double(pose.x) / 6,
                    gazeY: Double(pose.y) / 6,
                    happyEyes: pose.happyEyes,
                    reduceMotion: still
                )
                leftArmPivot?.removeAction(forKey: "gesture")
                rightArmPivot?.removeAction(forKey: "gesture")
                SCNTransaction.begin()
                SCNTransaction.animationDuration = still || lastPose == nil ? 0 : 0.24
                SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
                let pitch = MascotStageLayout.basePitch
                    + (still ? 0 : limb.headLean + CGFloat(pose.y) / 6 * 0.17)
                let yaw = MascotStageLayout.baseYaw + (still ? 0 : CGFloat(pose.x) / 6 * 0.38)
                headPivot.eulerAngles = SCNVector3(pitch, yaw, still ? 0 : limb.headRoll)
                leftArmPivot?.eulerAngles = SCNVector3(limb.leftArmX, 0, limb.leftArmZ)
                rightArmPivot?.eulerAngles = SCNVector3(limb.rightArmX, 0, limb.rightArmZ)
                appliedLimbPose = limb
                SCNTransaction.commit()
                lastPose = pose
                if animatedHead { playbackWindow = DiscoveryMascotPlayback.gazeWindow }
            }
            if changedExpression || still != wasReducingMotion { updateGlow(for: pose.expression, animated: !still) }

            if still && !wasReducingMotion {
                bounce.removeAllActions()
                bounce.position = SCNVector3Zero
                bounce.eulerAngles = SCNVector3Zero
                collar.removeAnimation(forKey: "pulse")
            } else if !still {
                if pose.expression == .celebrating {
                    if changedExpression {
                        celebrate()
                        playbackWindow = DiscoveryMascotPlayback.celebrateWindow
                    }
                } else if pose.expression == .ingesting {
                    if changedExpression {
                        bounce.removeAction(forKey: "beat")
                        bounce.runAction(.sequence([.wait(duration: 0.33), hop(height: 0.048, duration: 0.19),
                                                    .wait(duration: 0.06), hop(height: 0.034, duration: 0.17)]), forKey: "beat")
                        playbackWindow = DiscoveryMascotPlayback.celebrateWindow
                    }
                } else if lastTap != state.tapSequence {
                    beat(height: 0.14, yaw: 0.23)
                    playbackWindow = DiscoveryMascotPlayback.beatWindow
                } else if state.foundBeat && !lastFoundBeat {
                    beat(height: 0.09)
                    playbackWindow = DiscoveryMascotPlayback.beatWindow
                } else if state.scanPulseID != nil && state.scanPulseID != lastScan {
                    beat(height: 0.045)
                    playbackWindow = DiscoveryMascotPlayback.beatWindow
                }
            }
            lastTap = state.tapSequence
            lastFoundBeat = state.foundBeat
            lastScan = state.scanPulseID
            wasReducingMotion = still

            let continuous = DiscoveryMascotPlayback.needsContinuousPlayback(
                expression: pose.expression,
                colorScheme: state.colorScheme,
                reduceMotion: still
            )
            updatePlayback(continuous: continuous, window: playbackWindow, view: view)
        }

        private func updatePlayback(continuous: Bool, window: TimeInterval?, view: SCNView) {
            if continuous {
                continuousPlayback = true
                playbackUntil = nil
                playbackToken &+= 1
                view.isPlaying = true
                return
            }

            continuousPlayback = false
            if let window {
                playbackToken &+= 1
                let token = playbackToken
                playbackUntil = Date().addingTimeInterval(window)
                view.isPlaying = true
                DispatchQueue.main.asyncAfter(deadline: .now() + window) { [weak self, weak view] in
                    guard let self, let view, self.playbackToken == token, !self.continuousPlayback else { return }
                    self.playbackUntil = nil
                    view.isPlaying = false
                    view.needsDisplay = true
                }
                return
            }

            if let playbackUntil, playbackUntil > Date() {
                view.isPlaying = true
                return
            }

            playbackUntil = nil
            playbackToken &+= 1
            view.isPlaying = false
            view.needsDisplay = true
        }

        private func updateGlow(for expression: DiscoveryMascotExpression, animated: Bool) {
            let isDark = lastColorScheme == .dark
            glass.emission.contents = FizzMaterial.mascotScreen(for: isDark ? .dark : .light)
            glass.emission.intensity = isDark ? 0.20 : 0.14
            glass.removeAnimation(forKey: "breathe")
            collar.removeAnimation(forKey: "breathe")
            collar.emission.contents = FizzMaterial.mascotAntennaCollar
            collar.emission.intensity = isDark ? 0.22 : 0.16
            let active = isDark && (expression == .scanStart || expression == .looking || expression == .ingesting)
            guard animated, active else { return }

            func breathe(_ material: SCNMaterial, low: Double, high: Double) {
                let pulse = CAKeyframeAnimation(keyPath: "emission.intensity")
                pulse.values = [low, high, low]
                pulse.keyTimes = [0, 0.5, 1]
                pulse.timingFunctions = [.init(name: .easeInEaseOut), .init(name: .easeInEaseOut)]
                pulse.duration = expression == .ingesting ? 0.86 : 1.20
                pulse.repeatCount = .infinity
                material.addAnimation(pulse, forKey: "breathe")
            }
            breathe(collar, low: 0.18, high: 0.30)
        }

        private func beat(height: CGFloat, yaw: CGFloat = 0) {
            bounce.removeAction(forKey: "beat")
            bounce.runAction(hop(height: height, yaw: yaw, duration: 0.35), forKey: "beat")
            pulseArms(outward: 0.065, duration: 0.35)

            let pulse = CAKeyframeAnimation(keyPath: "emission.intensity")
            pulse.values = [0.18, 0.30, 0.18]
            pulse.keyTimes = [0, 0.24, 1]
            pulse.duration = 0.48
            collar.addAnimation(pulse, forKey: "pulse")
        }

        private func celebrate() {
            bounce.removeAction(forKey: "beat")
            bounce.runAction(.sequence([
                hop(height: 0.12, yaw: 0.22, duration: 0.32),
                hop(height: 0.10, yaw: -0.22, duration: 0.32),
            ]), forKey: "beat")
            pulseArms(outward: 0.10, duration: 0.64)
            let pulse = CAKeyframeAnimation(keyPath: "emission.intensity")
            pulse.values = [0.18, 0.30, 0.18, 0.30, 0.18]
            pulse.keyTimes = [0, 0.18, 0.40, 0.62, 1]
            pulse.duration = 0.9
            collar.addAnimation(pulse, forKey: "pulse")
        }

        private func pulseArms(outward: CGFloat, duration: TimeInterval) {
            guard let base = appliedLimbPose else { return }
            for (pivot, sign, baseX, baseZ) in [
                (leftArmPivot, CGFloat(-1), base.leftArmX, base.leftArmZ),
                (rightArmPivot, CGFloat(1), base.rightArmX, base.rightArmZ),
            ] {
                guard let pivot else { continue }
                let rise = SCNAction.rotateTo(
                    x: baseX, y: 0, z: baseZ + sign * outward,
                    duration: duration * 0.32, usesShortestUnitArc: true
                )
                rise.timingMode = .easeOut
                let settle = SCNAction.rotateTo(
                    x: baseX, y: 0, z: baseZ,
                    duration: duration * 0.68, usesShortestUnitArc: true
                )
                settle.timingMode = .easeInEaseOut
                pivot.runAction(.sequence([rise, settle]), forKey: "gesture")
            }
        }

        private func applyMascotAppearance(_ colorScheme: ColorScheme) {
            rimLight.intensity = colorScheme == .dark ? 115 : 80
            material(shell, FizzMaterial.mascotShell(for: colorScheme), roughness: 0.98, metalness: 0, coat: 0)
            shell.clearCoatRoughness.contents = NSNumber(value: 1)
            shell.transparency = 1
            shell.transparencyMode = .aOne

            material(bezel, FizzMaterial.mascotShell(for: colorScheme), roughness: 0.98, metalness: 0, coat: 0)
            bezel.clearCoatRoughness.contents = NSNumber(value: 1)
            bezel.transparency = 1
            bezel.transparencyMode = .aOne

            material(glass, FizzMaterial.mascotScreen(for: colorScheme), roughness: 0.86, metalness: 0, coat: 0)
            glass.lightingModel = .physicallyBased
            glass.transparency = 1
            glass.transparencyMode = .aOne
            glass.clearCoatRoughness.contents = NSNumber(value: 1)
            glass.emission.contents = FizzMaterial.mascotScreen(for: colorScheme)
            glass.emission.intensity = colorScheme == .dark ? 0.20 : 0.14

            material(collar, FizzMaterial.mascotAntennaCollar, roughness: 0.72, metalness: 0, coat: 0)
            collar.clearCoatRoughness.contents = NSNumber(value: 1)
            collar.transparency = 1
            collar.transparencyMode = .aOne
            collar.emission.contents = FizzMaterial.mascotAntennaCollar
            collar.emission.intensity = colorScheme == .dark ? 0.22 : 0.16
        }

        private func hop(height: CGFloat, yaw: CGFloat = 0, duration: TimeInterval) -> SCNAction {
            let up = duration * 0.37, down = duration - up
            let rise = SCNAction.group([.move(to: SCNVector3(0, height, 0), duration: up),
                                        .rotateTo(x: 0, y: yaw, z: 0, duration: up)])
            rise.timingMode = .easeOut
            let land = SCNAction.group([.move(to: SCNVector3Zero, duration: down),
                                        .rotateTo(x: 0, y: 0, z: 0, duration: down)])
            land.timingMode = .easeInEaseOut
            return .sequence([rise, land])
        }
    }
}

private enum MascotStudioLighting {
    static func softboxImage() -> CGImage? {
        let width = 128, height = 64
        let space = CGColorSpaceCreateDeviceRGB()
        let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                  space: space, bitmapInfo: flags) else { return nil }
        ctx.setFillColor(FizzMaterial.mascotStudio.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let lift = FizzMaterial.mascotStudioLift
        let stops = [lift.withAlphaComponent(0.28).cgColor, lift.withAlphaComponent(0.08).cgColor,
                     lift.withAlphaComponent(0).cgColor]
        if let gradient = CGGradient(colorsSpace: space, colors: stops as CFArray, locations: [0, 0.43, 1]) {
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 28, y: height), end: CGPoint(x: 65, y: 11), options: [])
        }
        return ctx.makeImage()
    }
}

struct MascotEyeSpec: Equatable, Sendable {
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    let lift: CGFloat
    let spacing: CGFloat
    let rightHeight: CGFloat

    var aspectRatio: CGFloat { height / max(width, 1) }
}

enum MascotEyeSpecification {
    static func spec(
        expression: DiscoveryMascotExpression,
        happyEyes: Bool,
        blinking: Bool
    ) -> MascotEyeSpec {
        if blinking {
            return MascotEyeSpec(width: 44, height: 12, cornerRadius: 6, lift: 0, spacing: 92, rightHeight: 12)
        }
        func eye(_ width: CGFloat, _ height: CGFloat, spacing: CGFloat, rightHeight: CGFloat? = nil) -> MascotEyeSpec {
            MascotEyeSpec(
                width: width,
                height: height,
                cornerRadius: width / 2,
                lift: 0,
                spacing: spacing,
                rightHeight: rightHeight ?? height
            )
        }
        if happyEyes {
            return eye(44, 114, spacing: 88)
        }
        switch expression {
        case .found, .delighted, .celebrating, .ingesting:
            return eye(44, 114, spacing: 88)
        case .scanStart:
            return eye(42, 112, spacing: 92)
        case .empty:
            return eye(38, 90, spacing: 96)
        case .needsAttention:
            return eye(42, 106, spacing: 92, rightHeight: 76)
        case .ready, .looking:
            return eye(42, 108, spacing: 92)
        }
    }
}

private enum MascotOLEDVisorRenderer {
    private final class Texture: NSObject {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    /// Reuses visor bitmaps while the head turns and blinks, instead of allocating a context each frame.
    private static let cache: NSCache<NSString, Texture> = {
        let cache = NSCache<NSString, Texture>()
        cache.countLimit = 36
        return cache
    }()

    static func render(expression: DiscoveryMascotExpression, gazeX: Double, gazeY: Double,
                       blinking: Bool, happyEyes: Bool, colorScheme: ColorScheme) -> CGImage? {
        let stepX = Int((gazeX * 16).rounded())
        let stepY = Int((gazeY * 16).rounded())
        let scheme = colorScheme == .dark ? "dark" : "light"
        let cacheKey = "\(expression)/\(stepX)/\(stepY)/\(blinking)/\(happyEyes)/\(scheme)" as NSString
        if let cached = cache.object(forKey: cacheKey) { return cached.image }

        let width = 280, height = 196
        let space = CGColorSpaceCreateDeviceRGB()
        let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                  space: space, bitmapInfo: flags) else { return nil }

        let inkColor = FizzMaterial.mascotInk
        let offsetX = CGFloat(stepX) * 8 / 16
        let offsetY = CGFloat(-stepY) * 7 / 16
        let spec = MascotEyeSpecification.spec(expression: expression, happyEyes: happyEyes, blinking: blinking)
        let centerX = CGFloat(width) / 2 + offsetX
        let left = CGPoint(x: centerX - spec.spacing / 2, y: CGFloat(height) / 2 + offsetY)
        let right = CGPoint(x: centerX + spec.spacing / 2, y: CGFloat(height) / 2 + offsetY)
        let ink = inkColor.cgColor
        ctx.setFillColor(ink)
        ctx.setStrokeColor(ink)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        drawLogoEye(center: left, width: spec.width, height: spec.height, cornerRadius: spec.cornerRadius, in: ctx)
        drawLogoEye(center: right, width: spec.width, height: spec.rightHeight, cornerRadius: spec.cornerRadius, in: ctx)
        guard let image = ctx.makeImage() else { return nil }
        cache.setObject(Texture(image), forKey: cacheKey)
        return image
    }

    private static func drawLogoEye(
        center: CGPoint,
        width: CGFloat,
        height: CGFloat,
        cornerRadius: CGFloat,
        in ctx: CGContext
    ) {
        let rect = CGRect(x: center.x - width * 0.5, y: center.y - height * 0.5, width: width, height: height)
        let radius = min(cornerRadius, min(width, height) * 0.5)
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.addPath(path)
        ctx.fillPath()
    }
}

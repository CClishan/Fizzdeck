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
        private let orb = SCNMaterial()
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
            camera.fieldOfView = 30
            camera.zNear = 0.5
            camera.zFar = 20
            cameraNode.camera = camera
            cameraNode.position = SCNVector3(-0.78, 0.48, 5.55)
            cameraNode.look(at: SCNVector3(0, 0.08, 0))
            scene.rootNode.addChildNode(cameraNode)

            scene.lightingEnvironment.contents = MascotStudioLighting.softboxImage()
            scene.lightingEnvironment.intensity = 0.27
            let lamp = FizzMaterial.mascotRim
            light(.omni, lamp, 110, at: SCNVector3(-1.6, 2.6, 3.6))
            light(.omni, lamp, 65, at: SCNVector3(1.6, 0.2, 2.8))
            light(.omni, lamp, 45, at: SCNVector3(0.4, 2.4, -1.6))
            light(.ambient, lamp, 125, at: SCNVector3Zero)

            applyFrostedAppearance(.dark)
            face.lightingModel = .constant
            face.transparencyMode = .aOne
            face.readsFromDepthBuffer = false
            face.writesToDepthBuffer = false

            scene.rootNode.addChildNode(bounce)
            bounce.addChildNode(headPivot)
            // HeadRoot keeps a Y=0 contact. Scale the shipped mesh into a thicker cube,
            // then shift the mount so that contact still meets the Mac mini.
            let loaded = loadModel()
            let head = loaded ?? fallbackModel()
            if loaded != nil {
                head.scale = SCNVector3(0.88, 1.04, 1.56)
            }
            var mount = headPivot.position
            mount.y = -0.61 - head.boundingBox.min.y * head.scale.y
            headPivot.position = mount
            headPivot.eulerAngles = SCNVector3(basePitch, baseYaw, 0)
            headPivot.addChildNode(head)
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
            let surfaces = [("Chassis", shell), ("VisorScreen", glass), ("VisorBezel", bezel),
                            ("AntennaOrb", orb), ("AntennaCollar", shell), ("AntennaStem", shell)]
            for (name, material) in surfaces {
                guard let mesh = head.childNode(withName: name, recursively: true)?.geometry else { return nil }
                mesh.materials = [material]
            }
            return head
        }

        private func fallbackModel() -> SCNNode {
            let head = SCNNode()
            func add(_ geometry: SCNGeometry, _ material: SCNMaterial, at p: SCNVector3, name: String? = nil) {
                geometry.materials = [material]
                let node = SCNNode(geometry: geometry)
                node.name = name
                node.position = p
                head.addChildNode(node)
            }
            let chassis = SCNBox(width: 1.28, height: 1.24, length: 1.24, chamferRadius: 0.30)
            chassis.chamferSegmentCount = 12
            add(chassis, shell, at: SCNVector3(0, 0.62, 0))
            add(SCNBox(width: 1.02, height: 0.88, length: 0.10, chamferRadius: 0.18), bezel, at: SCNVector3(0, 0.60, 0.575))
            let screen = SCNPlane(width: 0.92, height: 0.78)
            screen.cornerRadius = 0.16
            add(screen, glass, at: SCNVector3(0, 0.60, 0.638), name: "VisorScreen")
            add(SCNTorus(ringRadius: 0.10, pipeRadius: 0.028), shell, at: SCNVector3(0, 1.24, 0))
            add(SCNCylinder(radius: 0.042, height: 0.20), shell, at: SCNVector3(0, 1.36, 0))
            add(SCNSphere(radius: 0.12), orb, at: SCNVector3(0, 1.54, 0))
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
                applyFrostedAppearance(state.colorScheme)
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
            var playbackWindow: TimeInterval?
            if pose != lastPose {
                let gazeX = Double(x) / 6, gazeY = Double(y) / 6
                if let texture = MascotOLEDVisorRenderer.render(expression: pose.expression, gazeX: gazeX, gazeY: gazeY,
                                                               blinking: pose.blinking, happyEyes: pose.happyEyes,
                                                               colorScheme: state.colorScheme) {
                    face.diffuse.contents = texture
                }
                let roll: CGFloat = pose.expression == .empty || pose.expression == .needsAttention ? 0.065 : 0
                let lean: CGFloat = pose.expression == .ingesting ? 0.14 : 0
                SCNTransaction.begin()
                SCNTransaction.animationDuration = still || lastPose == nil ? 0 : 0.24
                SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
                let pitch = basePitch + (still ? 0 : lean + gazeY * 0.17)
                let yaw = baseYaw + (still ? 0 : gazeX * 0.38)
                headPivot.eulerAngles = SCNVector3(pitch, yaw, still ? 0 : roll)
                SCNTransaction.commit()
                lastPose = pose
                if animatedHead { playbackWindow = DiscoveryMascotPlayback.gazeWindow }
            }
            if changedExpression || still != wasReducingMotion { updateGlow(for: pose.expression, animated: !still) }

            if still && !wasReducingMotion {
                bounce.removeAllActions()
                bounce.position = SCNVector3Zero
                bounce.eulerAngles = SCNVector3Zero
                orb.removeAnimation(forKey: "pulse")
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

        private let basePitch: CGFloat = 0.06
        private let baseYaw: CGFloat = -0.22

        private func updateGlow(for expression: DiscoveryMascotExpression, animated: Bool) {
            let isDark = lastColorScheme == .dark
            glass.emission.contents = FizzMaterial.mascotScreen(for: isDark ? .dark : .light)
            glass.emission.intensity = 0.02
            glass.removeAnimation(forKey: "breathe")
            orb.removeAnimation(forKey: "breathe")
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
            breathe(glass, low: 0.015, high: 0.03)
            breathe(orb, low: 0.02, high: 0.05)
        }

        private func beat(height: CGFloat, yaw: CGFloat = 0) {
            bounce.removeAction(forKey: "beat")
            bounce.runAction(hop(height: height, yaw: yaw, duration: 0.35), forKey: "beat")

            let pulse = CAKeyframeAnimation(keyPath: "emission.intensity")
            pulse.values = [0.02, 0.06, 0.02]
            pulse.keyTimes = [0, 0.24, 1]
            pulse.duration = 0.48
            orb.addAnimation(pulse, forKey: "pulse")
        }

        private func celebrate() {
            bounce.removeAction(forKey: "beat")
            bounce.runAction(.sequence([
                hop(height: 0.12, yaw: 0.22, duration: 0.32),
                hop(height: 0.10, yaw: -0.22, duration: 0.32),
            ]), forKey: "beat")
            let pulse = CAKeyframeAnimation(keyPath: "emission.intensity")
            pulse.values = [0.02, 0.08, 0.02, 0.08, 0.02]
            pulse.keyTimes = [0, 0.18, 0.40, 0.62, 1]
            pulse.duration = 0.9
            orb.addAnimation(pulse, forKey: "pulse")
        }

        private func applyFrostedAppearance(_ colorScheme: ColorScheme) {
            material(shell, FizzMaterial.mascotShell(for: colorScheme), roughness: 0.86, metalness: 0, coat: 0)
            shell.clearCoatRoughness.contents = NSNumber(value: 1)
            shell.transparency = 0.88
            shell.transparencyMode = .aOne

            material(bezel, FizzMaterial.mascotShell, roughness: 0.88, metalness: 0, coat: 0)
            bezel.clearCoatRoughness.contents = NSNumber(value: 1)

            material(glass, FizzMaterial.mascotScreen(for: colorScheme), roughness: 0.84, metalness: 0, coat: 0)
            glass.transparency = 0.90
            glass.transparencyMode = .aOne
            glass.clearCoatRoughness.contents = NSNumber(value: 1)
            glass.emission.contents = FizzMaterial.mascotScreen(for: colorScheme)
            glass.emission.intensity = 0.02

            material(orb, FizzMaterial.mascotAntenna, roughness: 0.80, metalness: 0, coat: 0)
            orb.clearCoatRoughness.contents = NSNumber(value: 1)
            orb.emission.contents = FizzMaterial.mascotAntenna
            orb.emission.intensity = 0.02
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

    var aspectRatio: CGFloat { height / max(width, 1) }
}

enum MascotEyeSpecification {
    static func spec(
        expression: DiscoveryMascotExpression,
        happyEyes: Bool,
        blinking: Bool
    ) -> MascotEyeSpec {
        if blinking {
            return MascotEyeSpec(width: 30, height: 8, cornerRadius: 4, lift: 0)
        }
        switch expression {
        case .found, .delighted, .celebrating, .ingesting:
            return MascotEyeSpec(width: 29, height: 64, cornerRadius: 8.5, lift: 3)
        case .scanStart:
            return MascotEyeSpec(width: 29, height: 66, cornerRadius: 8.5, lift: 0)
        case .empty:
            return MascotEyeSpec(width: 27, height: 52, cornerRadius: 8.5, lift: 0)
        case .needsAttention:
            return MascotEyeSpec(width: 28, height: 58, cornerRadius: 8.5, lift: 0)
        case .ready, .looking:
            return happyEyes
                ? MascotEyeSpec(width: 29, height: 64, cornerRadius: 8.5, lift: 3)
                : MascotEyeSpec(width: 28, height: 62, cornerRadius: 8.5, lift: 0)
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
        let offsetX = CGFloat(stepX) * 12 / 16
        let offsetY = CGFloat(-stepY) * 11 / 16
        let left = CGPoint(x: 86 + offsetX, y: 114 + offsetY)
        let right = CGPoint(x: 194 + offsetX, y: 114 + offsetY)
        let ink = inkColor.cgColor
        ctx.setFillColor(ink)
        ctx.setStrokeColor(ink)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let spec = MascotEyeSpecification.spec(expression: expression, happyEyes: happyEyes, blinking: blinking)
        if expression == .needsAttention && !blinking {
            drawLogoEye(center: CGPoint(x: left.x, y: left.y + spec.lift), width: spec.width, height: spec.height,
                        cornerRadius: spec.cornerRadius, in: ctx)
            drawLogoEye(center: CGPoint(x: right.x, y: right.y + spec.lift), width: spec.width, height: 42,
                        cornerRadius: spec.cornerRadius, in: ctx)
        } else {
            drawLogoEye(center: CGPoint(x: left.x, y: left.y + spec.lift), width: spec.width, height: spec.height,
                        cornerRadius: spec.cornerRadius, in: ctx)
            drawLogoEye(center: CGPoint(x: right.x, y: right.y + spec.lift), width: spec.width, height: spec.height,
                        cornerRadius: spec.cornerRadius, in: ctx)
        }

        let mouth = CGPoint(x: 140, y: 50 + offsetY * 0.28)
        ctx.saveGState()
        ctx.translateBy(x: mouth.x, y: mouth.y)
        ctx.scaleBy(x: 0.86, y: 0.86)
        ctx.translateBy(x: -mouth.x, y: -mouth.y)
        drawMouth(expression: expression, happyEyes: happyEyes, center: mouth, in: ctx)
        ctx.restoreGState()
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

    private static func drawMouth(
        expression: DiscoveryMascotExpression,
        happyEyes: Bool,
        center: CGPoint,
        in ctx: CGContext
    ) {
        ctx.setLineWidth(6.5)
        switch expression {
        case .ingesting:
            ctx.move(to: CGPoint(x: center.x - 19, y: center.y + 5))
            ctx.addLine(to: CGPoint(x: center.x + 19, y: center.y + 5))
            ctx.addQuadCurve(to: CGPoint(x: center.x - 19, y: center.y + 5), control: CGPoint(x: center.x, y: center.y - 23))
            ctx.fillPath()
        case .delighted:
            ctx.move(to: CGPoint(x: center.x - 20, y: center.y + 6))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + 20, y: center.y + 6),
                control: CGPoint(x: center.x, y: center.y - 19)
            )
            ctx.strokePath()
        case .celebrating:
            ctx.move(to: CGPoint(x: center.x - 24, y: center.y + 8))
            ctx.addLine(to: CGPoint(x: center.x + 24, y: center.y + 8))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x - 24, y: center.y + 8),
                control: CGPoint(x: center.x, y: center.y - 28)
            )
            ctx.fillPath()
        case .found:
            let depth: CGFloat = happyEyes ? 16 : 12
            ctx.move(to: CGPoint(x: center.x - 18, y: center.y + 4))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + 18, y: center.y + 4),
                control: CGPoint(x: center.x, y: center.y - depth)
            )
            ctx.strokePath()
        case .ready:
            ctx.move(to: CGPoint(x: center.x - 14, y: center.y + 2))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + 14, y: center.y + 2),
                control: CGPoint(x: center.x, y: center.y - 8)
            )
            ctx.strokePath()
        case .scanStart:
            let rect = CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)
            ctx.setLineWidth(5.5)
            ctx.strokeEllipse(in: rect)
        case .looking:
            ctx.move(to: CGPoint(x: center.x - 11, y: center.y))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + 11, y: center.y),
                control: CGPoint(x: center.x, y: center.y - 3)
            )
            ctx.strokePath()
        case .empty:
            ctx.move(to: CGPoint(x: center.x - 11, y: center.y - 2))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + 11, y: center.y - 2),
                control: CGPoint(x: center.x, y: center.y + 8)
            )
            ctx.strokePath()
        case .needsAttention:
            ctx.move(to: CGPoint(x: center.x - 12, y: center.y))
            ctx.addCurve(
                to: CGPoint(x: center.x + 12, y: center.y),
                control1: CGPoint(x: center.x - 4, y: center.y + 7),
                control2: CGPoint(x: center.x + 4, y: center.y - 7)
            )
            ctx.strokePath()
        }
    }
}

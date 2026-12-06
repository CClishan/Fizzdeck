#!/usr/bin/env swift

import AppKit
import Foundation
import Metal
import SceneKit

private enum Palette {
    static let shellDark: UInt32 = 0x1B1C20
    static let shellLight: UInt32 = 0x16171A
    static let screenDark: UInt32 = 0xEFE1CA
    static let screenLight: UInt32 = 0xFCEFD9
    static let ink: UInt32 = 0x141518
    static let collar: UInt32 = 0x6438FF
    static let lightBackground: UInt32 = 0xFAF7F2
    static let lightCanvas: UInt32 = 0xF5F5F7
    static let darkBackground: UInt32 = 0x1E1F22
    static let warmWhite: UInt32 = 0xFFFCF8
    static let darkCard: UInt32 = 0x27282C
    static let amber: UInt32 = 0xD58A25
    static let lamp: UInt32 = 0xF4EDE2
}

private enum MascotExpression: String, CaseIterable {
    case ready
    case scanStart
    case looking
    case found
    case ingesting
    case delighted
    case celebrating
    case empty
    case needsAttention

    var title: String {
        switch self {
        case .ready: "ready"
        case .scanStart: "scanStart"
        case .looking: "looking"
        case .found: "found"
        case .ingesting: "ingesting"
        case .delighted: "delighted"
        case .celebrating: "celebrating"
        case .empty: "empty"
        case .needsAttention: "needsAttention"
        }
    }

    var detail: String {
        switch self {
        case .ready: "安静待命"
        case .scanStart: "警觉准备"
        case .looking: "视线追随"
        case .found: "发现项目"
        case .ingesting: "收纳入怀"
        case .delighted: "点击回应"
        case .celebrating: "完成庆祝"
        case .empty: "空状态"
        case .needsAttention: "待处理提醒"
        }
    }

    var gaze: (x: Double, y: Double) {
        switch self {
        case .looking: (0.70, -0.18)
        case .needsAttention: (0.48, -0.05)
        default: (0, 0)
        }
    }
}

private struct EyeSpec {
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    let spacing: CGFloat
    let rightHeight: CGFloat
}

private enum EyeSpecification {
    static func spec(expression: MascotExpression, happyEyes: Bool, blinking: Bool) -> EyeSpec {
        if blinking {
            return EyeSpec(width: 44, height: 12, cornerRadius: 6, spacing: 92, rightHeight: 12)
        }
        func eye(_ width: CGFloat, _ height: CGFloat, spacing: CGFloat, rightHeight: CGFloat? = nil) -> EyeSpec {
            EyeSpec(width: width, height: height, cornerRadius: width / 2, spacing: spacing,
                    rightHeight: rightHeight ?? height)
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

private struct LimbPose {
    let leftArmZ: CGFloat
    let rightArmZ: CGFloat
    let leftArmX: CGFloat
    let rightArmX: CGFloat
    let headRoll: CGFloat
    let headLean: CGFloat
}

private enum PoseSpecification {
    static let restArmZ = CGFloat(22) * .pi / 180

    static func pose(_ expression: MascotExpression, gazeX: Double, gazeY: Double, happyEyes: Bool) -> LimbPose {
        func radians(_ degrees: CGFloat) -> CGFloat { degrees * .pi / 180 }
        func arms(outward degrees: CGFloat, x: CGFloat = 0) -> LimbPose {
            LimbPose(leftArmZ: -(restArmZ + radians(degrees)), rightArmZ: restArmZ + radians(degrees),
                     leftArmX: x, rightArmX: x, headRoll: 0, headLean: 0)
        }
        switch expression {
        case .ready:
            return arms(outward: happyEyes ? 8 : 0)
        case .scanStart:
            return LimbPose(leftArmZ: -(restArmZ + radians(8)), rightArmZ: restArmZ + radians(8),
                            leftArmX: radians(-2), rightArmX: radians(-2), headRoll: 0, headLean: 0.04)
        case .looking:
            let gaze = min(1, max(-1, CGFloat(gazeX)))
            let watchedLift = 6 + 2 * abs(gaze)
            let leftLift = gaze < 0 ? watchedLift : 2
            let rightLift = gaze > 0 ? watchedLift : 2
            return LimbPose(
                leftArmZ: -(restArmZ + radians(leftLift)),
                rightArmZ: restArmZ + radians(rightLift),
                leftArmX: radians(-1.8), rightArmX: radians(-1.8),
                headRoll: -0.012 * gaze,
                headLean: 0.012 * min(1, max(-1, CGFloat(gazeY)))
            )
        case .found:
            return arms(outward: 16)
        case .ingesting:
            return LimbPose(leftArmZ: -(restArmZ - radians(5)), rightArmZ: restArmZ - radians(5),
                            leftArmX: radians(-17), rightArmX: radians(-17), headRoll: 0, headLean: 0.11)
        case .delighted:
            return LimbPose(leftArmZ: -(restArmZ + radians(26)), rightArmZ: restArmZ + radians(26),
                            leftArmX: radians(-2), rightArmX: radians(-2), headRoll: 0.035, headLean: 0.02)
        case .celebrating:
            return LimbPose(leftArmZ: -(restArmZ + radians(38)), rightArmZ: restArmZ + radians(38),
                            leftArmX: 0, rightArmX: 0, headRoll: 0.045, headLean: 0.015)
        case .empty:
            return LimbPose(leftArmZ: -(restArmZ - radians(7)), rightArmZ: restArmZ - radians(7),
                            leftArmX: 0, rightArmX: 0, headRoll: 0.055, headLean: 0.01)
        case .needsAttention:
            return LimbPose(leftArmZ: -(restArmZ - radians(2)), rightArmZ: restArmZ + radians(12),
                            leftArmX: 0, rightArmX: radians(-3), headRoll: 0.065, headLean: 0.025)
        }
    }
}

private enum Stage {
    static let fieldOfView: CGFloat = 30
    static let cameraPosition = SCNVector3(-0.78, 0.48, 4.60)
    static let cameraTarget = SCNVector3(0, 0.38, 0)
    static let mountY: CGFloat = -0.40
    static let basePitch: CGFloat = 0.09
    static let baseYaw: CGFloat = -0.30
    static let contactY: CGFloat = 0.81
    static let outerShadowWidth: CGFloat = 0.42
    static let innerShadowWidth: CGFloat = 0.30
    static let outerShadowHeight: CGFloat = 0.055
    static let innerShadowHeight: CGFloat = 0.025
}

private struct RenderedMascot {
    let expression: MascotExpression
    let image: NSImage
    let pose: LimbPose
    let fill: CGFloat
}

private func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

private func matte(_ hex: UInt32, roughness: CGFloat) -> SCNMaterial {
    let material = SCNMaterial()
    material.lightingModel = .physicallyBased
    material.diffuse.contents = color(hex)
    material.roughness.contents = NSNumber(value: Double(roughness))
    material.metalness.contents = NSNumber(value: 0)
    material.clearCoat.contents = NSNumber(value: 0)
    material.transparency = 1
    return material
}

private func eyeTexture(expression: MascotExpression, gazeX: Double, gazeY: Double,
                        happyEyes: Bool, blinking: Bool) -> CGImage? {
    let width = 280, height = 196
    let stepX = Int((gazeX * 16).rounded())
    let stepY = Int((gazeY * 16).rounded())
    let space = CGColorSpaceCreateDeviceRGB()
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: width * 4, space: space, bitmapInfo: flags) else { return nil }
    context.clear(CGRect(x: 0, y: 0, width: width, height: height))
    let spec = EyeSpecification.spec(expression: expression, happyEyes: happyEyes, blinking: blinking)
    let offsetX = CGFloat(stepX) * 8 / 16
    let offsetY = CGFloat(-stepY) * 7 / 16
    let centerX = CGFloat(width) / 2 + offsetX
    let centerY = CGFloat(height) / 2 + offsetY
    context.setFillColor(color(Palette.ink).cgColor)
    for (x, eyeHeight) in [
        (centerX - spec.spacing / 2, spec.height),
        (centerX + spec.spacing / 2, spec.rightHeight),
    ] {
        let rect = CGRect(x: x - spec.width / 2, y: centerY - eyeHeight / 2,
                          width: spec.width, height: eyeHeight)
        let radius = min(spec.cornerRadius, min(spec.width, eyeHeight) / 2)
        context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.fillPath()
    }
    return context.makeImage()
}

private func environmentImage() -> CGImage? {
    let width = 256, height = 128
    let space = CGColorSpaceCreateDeviceRGB()
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: width * 4, space: space, bitmapInfo: flags) else { return nil }
    context.setFillColor(color(0x303135).cgColor)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let stops = [
        color(0xF5EDE1, alpha: 0.72).cgColor,
        color(0xA8A39A, alpha: 0.20).cgColor,
        color(0x303135, alpha: 0).cgColor,
    ]
    if let gradient = CGGradient(colorsSpace: space, colors: stops as CFArray, locations: [0, 0.38, 1]) {
        context.drawLinearGradient(gradient, start: CGPoint(x: 58, y: 128),
                                   end: CGPoint(x: 146, y: 18), options: [])
    }
    return context.makeImage()
}

private func applyMaterials(to head: SCNNode, dark: Bool, expression: MascotExpression,
                            gaze: (x: Double, y: Double)) {
    let shell = matte(dark ? Palette.shellDark : Palette.shellLight, roughness: 0.98)
    let bezel = matte(dark ? Palette.shellDark : Palette.shellLight, roughness: 0.98)
    let screen = matte(dark ? Palette.screenDark : Palette.screenLight, roughness: 0.86)
    screen.emission.contents = color(dark ? Palette.screenDark : Palette.screenLight)
    screen.emission.intensity = dark ? 0.20 : 0.14
    let collar = matte(Palette.collar, roughness: 0.72)
    collar.emission.contents = color(Palette.collar)
    collar.emission.intensity = dark ? 0.22 : 0.16

    let materials: [String: SCNMaterial] = [
        "Chassis": shell, "VisorBezel": bezel, "VisorScreen": screen,
        "AntennaCollar": collar, "AntennaStem": shell, "AntennaOrb": shell,
        "LeftArm": shell, "RightArm": shell, "LeftFoot": shell, "RightFoot": shell,
    ]
    for (name, material) in materials {
        head.childNode(withName: name, recursively: true)?.geometry?.materials = [material]
    }

    guard let screenNode = head.childNode(withName: "VisorScreen", recursively: true),
          let eyes = eyeTexture(expression: expression, gazeX: gaze.x, gazeY: gaze.y,
                                happyEyes: false, blinking: false) else { return }
    let bounds = screenNode.boundingBox
    let plane = SCNPlane(width: bounds.max.x - bounds.min.x, height: bounds.max.y - bounds.min.y)
    let face = SCNMaterial()
    face.lightingModel = .constant
    face.diffuse.contents = eyes
    face.transparencyMode = .aOne
    face.transparency = 1
    face.readsFromDepthBuffer = false
    face.writesToDepthBuffer = false
    plane.materials = [face]
    let overlay = SCNNode(geometry: plane)
    overlay.position = SCNVector3(
        (bounds.min.x + bounds.max.x) / 2,
        (bounds.min.y + bounds.max.y) / 2,
        bounds.max.z + 0.004
    )
    overlay.renderingOrder = 2
    screenNode.addChildNode(overlay)
}

private func addLights(to scene: SCNScene, dark: Bool) {
    func light(_ type: SCNLight.LightType, intensity: CGFloat, at position: SCNVector3) {
        let node = SCNNode()
        let source = SCNLight()
        source.type = type
        source.color = color(Palette.lamp)
        source.intensity = intensity
        node.light = source
        node.position = position
        scene.rootNode.addChildNode(node)
    }
    light(.omni, intensity: 90, at: SCNVector3(-2.8, 3.2, 4.2))
    light(.omni, intensity: 36, at: SCNVector3(3.2, 1.4, 2.8))
    light(.omni, intensity: dark ? 115 : 80, at: SCNVector3(0.5, 3.0, -3.2))
    light(.omni, intensity: 24, at: SCNVector3(0.4, 4.4, -0.4))
    light(.ambient, intensity: 26, at: SCNVector3Zero)
}

private func alphaBounds(_ image: NSImage) -> CGRect? {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let source = rep.cgImage else { return nil }
    let width = source.width, height = source.height
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: flags),
          let raw = context.data else { return nil }
    context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
    let pixels = raw.assumingMemoryBound(to: UInt8.self)
    var left = width, right = -1, top = height, bottom = -1
    for y in 0..<height {
        for x in 0..<width where pixels[y * context.bytesPerRow + x * 4 + 3] > 8 {
            left = min(left, x)
            right = max(right, x)
            top = min(top, y)
            bottom = max(bottom, y)
        }
    }
    guard left <= right, top <= bottom else { return nil }
    return CGRect(x: CGFloat(left) / CGFloat(width), y: CGFloat(top) / CGFloat(height),
                  width: CGFloat(right - left + 1) / CGFloat(width),
                  height: CGFloat(bottom - top + 1) / CGFloat(height))
}

private func renderMascot(template: SCNNode, expression: MascotExpression, dark: Bool) -> RenderedMascot {
    let gaze = expression.gaze
    let pose = PoseSpecification.pose(expression, gazeX: gaze.x, gazeY: gaze.y, happyEyes: false)
    let scene = SCNScene()
    scene.background.contents = NSColor.clear
    scene.lightingEnvironment.contents = environmentImage()
    scene.lightingEnvironment.intensity = 0.10
    addLights(to: scene, dark: dark)

    let head = template.clone()
    applyMaterials(to: head, dark: dark, expression: expression, gaze: gaze)
    let bounce = SCNNode()
    bounce.position.y = expression == .celebrating ? 0.07 : 0
    scene.rootNode.addChildNode(bounce)
    let pivot = SCNNode()
    pivot.position = SCNVector3(0, Stage.mountY, 0)
    pivot.eulerAngles = SCNVector3(
        Stage.basePitch + pose.headLean + CGFloat(gaze.y) * 0.17,
        Stage.baseYaw + CGFloat(gaze.x) * 0.38,
        pose.headRoll
    )
    bounce.addChildNode(pivot)
    pivot.addChildNode(head)
    head.childNode(withName: "LeftArmPivot", recursively: true)?.eulerAngles =
        SCNVector3(pose.leftArmX, 0, pose.leftArmZ)
    head.childNode(withName: "RightArmPivot", recursively: true)?.eulerAngles =
        SCNVector3(pose.rightArmX, 0, pose.rightArmZ)

    let cameraNode = SCNNode()
    let camera = SCNCamera()
    camera.fieldOfView = Stage.fieldOfView
    camera.zNear = 0.1
    camera.zFar = 30
    cameraNode.camera = camera
    cameraNode.position = Stage.cameraPosition
    cameraNode.look(at: Stage.cameraTarget)
    scene.rootNode.addChildNode(cameraNode)

    guard let device = MTLCreateSystemDefaultDevice() else { fatalError("Metal is unavailable") }
    let renderer = SCNRenderer(device: device, options: nil)
    renderer.scene = scene
    renderer.pointOfView = cameraNode
    let image = renderer.snapshot(atTime: 0, with: CGSize(width: 768, height: 768),
                                  antialiasingMode: .multisampling4X)
    let bounds = alphaBounds(image)
    return RenderedMascot(expression: expression, image: image, pose: pose,
                          fill: bounds?.height ?? Stage.contactY)
}

private func pngData(_ image: NSImage) -> Data? {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff) else { return nil }
    return rep.representation(using: .png, properties: [:])
}

private func makeBitmapCanvas(size: NSSize) -> NSBitmapImageRep {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(size.width),
        pixelsHigh: Int(size.height),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        fatalError("Could not create bitmap canvas")
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    return bitmap
}

private func pngData(_ bitmap: NSBitmapImageRep) -> Data? {
    bitmap.representation(using: .png, properties: [:])
}

private func drawText(_ text: String, x: CGFloat, top: CGFloat, width: CGFloat, canvasHeight: CGFloat,
                      font: NSFont, color: NSColor, alignment: NSTextAlignment = .left) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = alignment
    paragraph.lineBreakMode = .byWordWrapping
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: paragraph,
    ]
    let height = (text as NSString).boundingRect(
        with: CGSize(width: width, height: 1000),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attributes
    ).height
    (text as NSString).draw(
        with: NSRect(x: x, y: canvasHeight - top - height, width: width, height: height),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attributes
    )
}

private func fillRounded(_ rect: NSRect, radius: CGFloat, color: NSColor) {
    color.setFill()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
}

private func strokeRounded(_ rect: NSRect, radius: CGFloat, color: NSColor, width: CGFloat = 1) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    path.lineWidth = width
    color.setStroke()
    path.stroke()
}

private func drawShadow(at center: CGPoint, size: CGSize, canvasHeight: CGFloat, dark: Bool) {
    let centerY = canvasHeight - center.y
    for (width, height, opacity, blur) in [
        (size.width * Stage.outerShadowWidth, size.height * Stage.outerShadowHeight, dark ? 0.34 : 0.16, CGFloat(5)),
        (size.width * Stage.innerShadowWidth, size.height * Stage.innerShadowHeight, dark ? 0.42 : 0.28, CGFloat(2)),
    ] {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(opacity * 0.45)
        shadow.shadowBlurRadius = blur
        shadow.set()
        NSColor.black.withAlphaComponent(opacity * 0.55).setFill()
        NSBezierPath(ovalIn: NSRect(
            x: center.x - width / 2,
            y: centerY - height / 2,
            width: width,
            height: height
        )).fill()
        NSGraphicsContext.restoreGraphicsState()
    }
}

private func drawLabeledExpression(_ render: RenderedMascot, dark: Bool, output: URL) {
    let canvas = NSSize(width: 760, height: 860)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current?.imageInterpolation = .high
    let ink = dark ? color(0xF3EEE7) : color(0x17181B)
    let muted = dark ? color(0xA8A4A0) : color(0x686B73)
    fillRounded(NSRect(origin: .zero, size: canvas), radius: 30,
                color: color(dark ? Palette.darkBackground : Palette.lightCanvas))

    drawText(render.expression.title, x: 32, top: 28, width: 420, canvasHeight: canvas.height,
             font: NSFont.monospacedSystemFont(ofSize: 27, weight: .semibold), color: ink)
    drawText(render.expression.detail, x: 32, top: 66, width: 420, canvasHeight: canvas.height,
             font: NSFont.systemFont(ofSize: 14, weight: .medium), color: muted)
    let left = render.pose.leftArmZ * 180 / .pi
    let right = render.pose.rightArmZ * 180 / .pi
    let angles = String(format: "L %+.1f°   R %+.1f°", left, right)
    drawText(angles, x: 390, top: 38, width: 338, canvasHeight: canvas.height,
             font: NSFont.monospacedSystemFont(ofSize: 18, weight: .semibold),
             color: color(Palette.collar), alignment: .right)

    let square = NSRect(x: 30, y: 50, width: 700, height: 700)
    drawShadow(at: CGPoint(x: square.midX, y: 110 + square.height * Stage.contactY),
               size: square.size, canvasHeight: canvas.height, dark: dark)
    render.image.draw(in: square, from: .zero, operation: .sourceOver, fraction: 1)

    let note = String(format: "NO MOUTH · STATIC EYES · ARM Z signed · fill %.1f%% · contact %.3f",
                      render.fill * 100, Stage.contactY)
    drawText(note, x: 34, top: 812, width: 692, canvasHeight: canvas.height,
             font: NSFont.monospacedSystemFont(ofSize: 11, weight: .medium), color: muted)
    guard let data = pngData(bitmap) else { fatalError("Could not encode \(output.lastPathComponent)") }
    try! data.write(to: output)
}

private func loadCroppedIcon(names: [String]) -> (image: NSImage, name: String)? {
    let contents = URL(fileURLWithPath: "/System/Library/CoreServices/CoreTypes.bundle/Contents", isDirectory: true)
    let bundles = (try? FileManager.default.contentsOfDirectory(
        at: contents.appendingPathComponent("Library"),
        includingPropertiesForKeys: nil
    )) ?? []
    let roots = [contents.appendingPathComponent("Resources")] + bundles
        .filter { $0.pathExtension == "bundle" }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
        .map { $0.appendingPathComponent("Contents/Resources") }
    for name in names {
        for root in roots {
            let url = root.appendingPathComponent(name).appendingPathExtension("icns")
            if let image = NSImage(contentsOf: url), let cropped = cropIcon(image) {
                return (cropped, name)
            }
        }
    }
    return nil
}

private func cropIcon(_ image: NSImage) -> NSImage? {
    var rect = CGRect(x: 0, y: 0, width: 384, height: 384)
    guard let source = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return nil }
    let scale = 384.0 / CGFloat(max(source.width, source.height))
    let width = max(1, Int(CGFloat(source.width) * scale))
    let height = max(1, Int(CGFloat(source.height) * scale))
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: flags),
          let data = context.data else { return nil }
    let frame = CGRect(x: 0, y: 0, width: width, height: height)
    context.interpolationQuality = .high
    context.draw(source, in: frame)
    let pixels = data.assumingMemoryBound(to: UInt8.self)
    var left = width, right = -1, top = height, bottom = -1
    for y in 0..<height {
        for x in 0..<width where pixels[y * context.bytesPerRow + x * 4 + 3] > 14 {
            left = min(left, x)
            right = max(right, x)
            top = min(top, y)
            bottom = max(bottom, y)
        }
    }
    guard left <= right, top <= bottom else { return nil }
    let bounds = CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
        .insetBy(dx: -2, dy: -2).intersection(frame)
    guard let result = context.makeImage()?.cropping(to: bounds) else { return nil }
    return NSImage(cgImage: result, size: bounds.size)
}

private func aspectFit(_ image: NSImage, in rect: NSRect) -> NSRect {
    let scale = min(rect.width / max(1, image.size.width), rect.height / max(1, image.size.height))
    let width = image.size.width * scale
    let height = image.size.height * scale
    return NSRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height)
}

private func drawDockedMascot(_ render: RenderedMascot, centerX: CGFloat, contactTop: CGFloat,
                              size: CGFloat, canvasHeight: CGFloat, dark: Bool) {
    drawShadow(at: CGPoint(x: centerX, y: contactTop), size: CGSize(width: size, height: size),
               canvasHeight: canvasHeight, dark: dark)
    let bottom = canvasHeight - contactTop - (1 - Stage.contactY) * size
    render.image.draw(in: NSRect(x: centerX - size / 2, y: bottom, width: size, height: size),
                      from: .zero, operation: .sourceOver, fraction: 1)
}

private func makeDockBoard(dark: Bool, mini: RenderedMascot, book: RenderedMascot,
                           miniIcon: NSImage, bookIcon: NSImage, output: URL) {
    let canvas = NSSize(width: 1440, height: 800)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current?.imageInterpolation = .high
    let ink = dark ? color(0xF3EEE7) : color(0x17181B)
    let muted = dark ? color(0xA8A4A0) : color(0x686B73)
    fillRounded(NSRect(origin: .zero, size: canvas), radius: 0,
                color: color(dark ? Palette.darkBackground : Palette.lightCanvas))
    drawText("MAC TOP CONTACT · \(dark ? "DARK" : "LIGHT")", x: 40, top: 28, width: 700,
             canvasHeight: canvas.height,
             font: NSFont.monospacedSystemFont(ofSize: 16, weight: .semibold), color: color(Palette.collar))
    drawText("真实系统硬件图标 + 真实 USDZ 帧 · 与 FizzMacNode 同一接触公式",
             x: 40, top: 56, width: 900, canvasHeight: canvas.height,
             font: NSFont.systemFont(ofSize: 14, weight: .medium), color: muted)

    let panels = [
        NSRect(x: 32, y: 108, width: 676, height: 650),
        NSRect(x: 732, y: 108, width: 676, height: 650),
    ]
    for (index, panel) in panels.enumerated() {
        fillRounded(panel, radius: 24,
                    color: dark ? color(0x25262A) : NSColor.white.withAlphaComponent(0.72))
        strokeRounded(panel, radius: 24, color: dark ? color(0x3B3D42) : color(0xE2E3E7))
        let title = index == 0 ? "Mac mini · desktop dock" : "MacBook · laptop dock"
        drawText(title, x: panel.minX + 28, top: 136, width: panel.width - 56, canvasHeight: canvas.height,
                 font: NSFont.systemFont(ofSize: 16, weight: .semibold), color: ink)

        let icon = index == 0 ? miniIcon : bookIcon
        let render = index == 0 ? mini : book
        let hardwareBox = NSRect(x: panel.minX + 68, y: 210, width: panel.width - 136, height: 330)
        let hardware = aspectFit(icon, in: hardwareBox)
        icon.draw(in: hardware, from: .zero, operation: .sourceOver, fraction: 1)
        let desktop = index == 0
        let contactTop = (canvas.height - hardware.maxY) + hardware.height * (desktop ? 0.21 : 0.03)
        let mascotSize: CGFloat = desktop ? 236 : 218
        let centerX = hardware.midX + (desktop ? hardware.width * 0.13 : 0)
        drawDockedMascot(render, centerX: centerX, contactTop: contactTop,
                         size: mascotSize, canvasHeight: canvas.height, dark: dark)

        let contactLineY = canvas.height - contactTop
        let line = NSBezierPath()
        line.move(to: NSPoint(x: centerX - mascotSize * 0.29, y: contactLineY))
        line.line(to: NSPoint(x: centerX + mascotSize * 0.29, y: contactLineY))
        line.lineWidth = 1
        line.setLineDash([5, 4], count: 2, phase: 0)
        color(Palette.collar, alpha: 0.58).setStroke()
        line.stroke()

        let detail = desktop
            ? String(format: "contact %.3f · anchor 0.21H · shadow %.0f%%", Stage.contactY, Stage.outerShadowWidth * 100)
            : String(format: "contact %.3f · anchor 0.03H · shadow %.0f%%", Stage.contactY, Stage.outerShadowWidth * 100)
        drawText(detail, x: panel.minX + 28, top: 700, width: panel.width - 56,
                 canvasHeight: canvas.height,
                 font: NSFont.monospacedSystemFont(ofSize: 11, weight: .medium), color: muted)
        drawText("跳高 0.14 · 顶部余量仍可容纳天线球", x: panel.minX + 28, top: 720,
                 width: panel.width - 56, canvasHeight: canvas.height,
                 font: NSFont.systemFont(ofSize: 12, weight: .regular), color: muted)
    }
    drawText("LIGHT #F5F5F7  /  DARK #1E1F22   ·   feet Y=0 aligned to footprint 0.81 ±<0.02",
             x: 40, top: 774, width: 1360, canvasHeight: canvas.height,
             font: NSFont.monospacedSystemFont(ofSize: 11, weight: .medium), color: muted)
    guard let data = pngData(bitmap) else { fatalError("Could not encode \(output.lastPathComponent)") }
    try! data.write(to: output)
}

private func drawFolderCard(_ rect: NSRect, title: String, canvasHeight: CGFloat, dark: Bool,
                            highlighted: Bool = false) {
    let card = dark ? color(0x2A2B30, alpha: highlighted ? 0.96 : 0.84)
        : NSColor.white.withAlphaComponent(highlighted ? 0.96 : 0.84)
    let border = highlighted ? color(Palette.collar, alpha: 0.62) : (dark ? color(0x3A3B40) : color(0xE0E1E5))
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.24 : 0.09)
    shadow.shadowBlurRadius = 12
    shadow.shadowOffset = NSSize(width: 0, height: -6)
    shadow.set()
    fillRounded(rect, radius: 14, color: card)
    NSGraphicsContext.restoreGraphicsState()
    strokeRounded(rect, radius: 14, color: border, width: highlighted ? 1.3 : 1)

    let tab = NSRect(x: rect.minX + 12, y: rect.maxY - 11, width: min(54, rect.width * 0.46), height: 8)
    fillRounded(tab, radius: 4, color: color(Palette.collar, alpha: highlighted ? 0.86 : 0.32))
    drawText(title, x: rect.minX + 14, top: canvasHeight - rect.maxY + 18,
             width: rect.width - 28, canvasHeight: canvasHeight,
             font: NSFont.systemFont(ofSize: 12, weight: .medium),
             color: dark ? color(0xECE9E4) : color(0x23252A))
    let count = rect.width > 100 ? "\(Int(rect.width / 11)) files" : "folder"
    drawText(count, x: rect.minX + 14, top: canvasHeight - rect.maxY + rect.height - 24,
             width: rect.width - 28, canvasHeight: canvasHeight,
             font: NSFont.monospacedSystemFont(ofSize: 9, weight: .regular),
             color: dark ? color(0x8D8B88) : color(0x858790))
}

private func drawWindowChrome(canvas: NSSize, dark: Bool) {
    let ink = dark ? color(0xECEAE6) : color(0x1B1D21)
    for (index, tint) in [color(0xFF5F57), color(0xFEBC2E), color(0x28C840)].enumerated() {
        tint.setFill()
        NSBezierPath(ovalIn: NSRect(x: 22 + CGFloat(index) * 20, y: canvas.height - 30,
                                    width: 11, height: 11)).fill()
    }
    drawText("FizzDeck", x: 84, top: 15, width: 180, canvasHeight: canvas.height,
             font: NSFont.systemFont(ofSize: 15, weight: .semibold), color: ink)
    drawText("总览", x: 690, top: 16, width: 60, canvasHeight: canvas.height,
             font: NSFont.systemFont(ofSize: 12, weight: .semibold), color: ink, alignment: .center)
}

private func makeStartPreview(dark: Bool, mascot: RenderedMascot, icon: NSImage, output: URL) {
    let canvas = NSSize(width: 1440, height: 900)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current?.imageInterpolation = .high
    let ink = dark ? color(0xF2EEE8) : color(0x17191D)
    let muted = dark ? color(0xA5A19C) : color(0x737680)
    fillRounded(NSRect(origin: .zero, size: canvas), radius: 0,
                color: color(dark ? Palette.darkBackground : Palette.lightCanvas))
    drawWindowChrome(canvas: canvas, dark: dark)

    let content = NSRect(x: 54, y: 74, width: 1332, height: 790)
    fillRounded(content, radius: 26, color: dark ? color(0x222326) : color(0xFBFAF8))
    strokeRounded(content, radius: 26, color: dark ? color(0x37383D) : color(0xE7E6E2))
    drawText("发现你的工作", x: 92, top: 106, width: 420, canvasHeight: canvas.height,
             font: NSFont.systemFont(ofSize: 25, weight: .semibold), color: ink)
    drawText(dark ? "正在整理本机项目 · 3 个需要关注" : "正在整理本机项目 · 8 个已选中",
             x: 92, top: 142, width: 520,
             canvasHeight: canvas.height, font: NSFont.systemFont(ofSize: 13, weight: .regular), color: muted)
    let pill = NSRect(x: 1200, y: canvas.height - 110 - 30, width: 150, height: 30)
    fillRounded(pill, radius: 15, color: dark ? color(0x2D2E33) : color(0xF0F0F2))
    let dot = NSRect(x: 1214, y: canvas.height - 121 - 7, width: 7, height: 7)
    (dark ? color(Palette.amber) : color(0x31A85B)).setFill()
    NSBezierPath(ovalIn: dot).fill()
    drawText(dark ? "待处理 3 个" : "已发现 8 个",
             x: 1230, top: 118, width: 108, canvasHeight: canvas.height,
             font: NSFont.systemFont(ofSize: 11, weight: .medium), color: muted)

    let machineTop: CGFloat = 512
    let machineWidth: CGFloat = 216, machineHeight: CGFloat = 128
    let machineX = (canvas.width - machineWidth) / 2
    let folders: [(String, CGFloat, CGFloat, CGFloat)] = [
        ("studio-web", 278, 250, 118), ("local-api", 1050, 238, 124),
        ("design-system", 176, 485, 112), ("client-app", 1135, 478, 126),
        ("notes-archive", 390, 710, 108), ("launch-plan", 905, 720, 120),
        ("research", 540, 175, 102), ("tools", 830, 170, 104),
    ]
    let machineCenter = NSPoint(x: machineX + machineWidth / 2,
                               y: canvas.height - (machineTop + machineHeight / 2))
    for (_, x, top, width) in folders {
        let rect = NSRect(x: x, y: canvas.height - top - width * 0.72, width: width, height: width * 0.72)
        let end = NSPoint(x: rect.midX, y: rect.midY)
        let path = NSBezierPath()
        path.move(to: machineCenter)
        let control = min(90, abs(end.x - machineCenter.x) * 0.45)
        path.curve(to: end,
                   controlPoint1: NSPoint(x: machineCenter.x + (end.x > machineCenter.x ? control : -control),
                                          y: machineCenter.y),
                   controlPoint2: NSPoint(x: end.x - (end.x > machineCenter.x ? control : -control),
                                          y: end.y))
        path.lineWidth = 1
        color(dark ? 0xCAC6C0 : 0x545B66, alpha: dark ? 0.25 : 0.27).setStroke()
        path.stroke()
    }
    for (title, x, top, width) in folders {
        let rect = NSRect(x: x, y: canvas.height - top - width * 0.72, width: width, height: width * 0.72)
        drawFolderCard(rect, title: title, canvasHeight: canvas.height, dark: dark,
                       highlighted: dark && title == "client-app")
    }

    let hardwareRect = NSRect(x: machineX, y: canvas.height - machineTop - machineHeight,
                              width: machineWidth, height: machineHeight)
    icon.draw(in: aspectFit(icon, in: hardwareRect), from: .zero, operation: .sourceOver, fraction: 1)
    let mascotSize: CGFloat = 104
    let contact = machineTop + machineHeight * 0.21
    let centerX = machineX + machineWidth / 2 + machineWidth * 0.13
    drawDockedMascot(mascot, centerX: centerX, contactTop: contact,
                     size: mascotSize, canvasHeight: canvas.height, dark: dark)
    drawText("中心 Mac + Fizzmallow + 环绕项目拓扑", x: 92, top: 838, width: 560,
             canvasHeight: canvas.height, font: NSFont.systemFont(ofSize: 11, weight: .regular), color: muted)
    guard let data = pngData(bitmap) else { fatalError("Could not encode \(output.lastPathComponent)") }
    try! data.write(to: output)
}

private func drawWorkbenchCard(_ rect: NSRect, title: String, rows: [String], dark: Bool,
                               attention: Bool, canvasHeight: CGFloat) {
    fillRounded(rect, radius: 18, color: dark ? color(0x28292D, alpha: 0.92) : NSColor.white.withAlphaComponent(0.92))
    strokeRounded(rect, radius: 18, color: dark ? color(0x3A3B40) : color(0xE3E3E6))
    drawText(title, x: rect.minX + 18, top: canvasHeight - rect.maxY + 18, width: rect.width - 36,
             canvasHeight: canvasHeight, font: NSFont.systemFont(ofSize: 13, weight: .semibold),
             color: dark ? color(0xF0ECE7) : color(0x202228))
    for (index, row) in rows.enumerated() {
        let rowTop = canvasHeight - rect.maxY + 52 + CGFloat(index) * 56
        let rowRect = NSRect(x: rect.minX + 14, y: canvasHeight - rowTop - 44, width: rect.width - 28, height: 44)
        fillRounded(rowRect, radius: 11,
                    color: attention && index == 0
                        ? color(Palette.amber, alpha: dark ? 0.16 : 0.10)
                        : (dark ? color(0x303136) : color(0xF5F5F7)))
        drawText(row, x: rowRect.minX + 12, top: rowTop + 9,
                 width: rowRect.width - 24, canvasHeight: canvasHeight,
                 font: NSFont.systemFont(ofSize: 11, weight: .medium),
                 color: dark ? color(0xE6E2DD) : color(0x2B2D32))
    }
}

private func makeWorkbenchPreview(dark: Bool, mascot: RenderedMascot, icon: NSImage, output: URL) {
    let canvas = NSSize(width: 1440, height: 900)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current?.imageInterpolation = .high
    let ink = dark ? color(0xF2EEE8) : color(0x17191D)
    let muted = dark ? color(0xA5A19C) : color(0x737680)
    fillRounded(NSRect(origin: .zero, size: canvas), radius: 0,
                color: color(dark ? Palette.darkBackground : Palette.lightCanvas))
    drawWindowChrome(canvas: canvas, dark: dark)
    let content = NSRect(x: 54, y: 74, width: 1332, height: 790)
    fillRounded(content, radius: 26, color: dark ? color(0x202124) : color(0xFCFBF9))
    strokeRounded(content, radius: 26, color: dark ? color(0x36373C) : color(0xE8E7E3))
    drawText("工作台", x: 92, top: 104, width: 300, canvasHeight: canvas.height,
             font: NSFont.systemFont(ofSize: 24, weight: .semibold), color: ink)
    drawText("接着做左边 · 需要你的在右边", x: 92, top: 139, width: 520,
             canvasHeight: canvas.height, font: NSFont.systemFont(ofSize: 13), color: muted)

    let left = NSRect(x: 78, y: 180, width: 340, height: 508)
    let centerWidth: CGFloat = 220
    let rightWidth: CGFloat = 372
    let centerX: CGFloat = 78 + 340 + 180
    let rightX = centerX + centerWidth + 180
    let right = NSRect(x: rightX, y: 180, width: rightWidth, height: 508)
    drawWorkbenchCard(left, title: "继续工作", rows: ["design-system  ·  刚刚", "studio-web  ·  2 小时前", "local-api  ·  昨天"],
                      dark: dark, attention: false, canvasHeight: canvas.height)
    drawWorkbenchCard(right, title: "待处理", rows: ["client-app  ·  测试未通过", "launch-plan  ·  依赖缺失", "notes-archive  ·  待确认"],
                      dark: dark, attention: dark, canvasHeight: canvas.height)

    let columnTop: CGFloat = 250
    let bubbleTop = canvas.height - columnTop - 46
    let bubble = NSRect(x: centerX - 8, y: bubbleTop, width: centerWidth + 16, height: 46)
    fillRounded(bubble, radius: 20, color: dark ? color(0x303136) : NSColor.white.withAlphaComponent(0.96))
    strokeRounded(bubble, radius: 20, color: dark ? color(0x47484E) : color(0xE1E1E4))
    let bubbleText = dark
        ? "有 2 项待处理，右边可以直接看"
        : "全部状态良好，今天先推哪个项目？"
    drawText(bubbleText, x: bubble.minX + 10, top: columnTop + 14,
             width: bubble.width - 20, canvasHeight: canvas.height,
             font: NSFont.systemFont(ofSize: 11, weight: .medium), color: ink, alignment: .center)

    let mascotSize: CGFloat = 105
    let hardwareTop = columnTop + mascotSize * 1.14 + 10
    let hardwareHeight: CGFloat = 146
    let hardwareWidth = hardwareHeight * 100 / 82
    let hardwareX = centerX + centerWidth / 2 - hardwareWidth / 2
    let hardwareY = canvas.height - hardwareTop - hardwareHeight
    let hardware = NSRect(x: hardwareX, y: hardwareY, width: hardwareWidth, height: hardwareHeight)
    icon.draw(in: aspectFit(icon, in: hardware), from: .zero, operation: .sourceOver, fraction: 1)
    let contact = hardwareTop + hardwareHeight * 0.21
    let mascotCenter = hardware.midX + hardwareWidth * 0.13
    drawDockedMascot(mascot, centerX: mascotCenter, contactTop: contact,
                     size: mascotSize, canvasHeight: canvas.height, dark: dark)

    drawText("LIGHT 常态  /  DARK needsAttention", x: 78, top: 718, width: 500,
             canvasHeight: canvas.height, font: NSFont.monospacedSystemFont(ofSize: 10, weight: .medium),
             color: muted)
    drawText("气泡底边与天线球之间保留 8pt 以上净空", x: 78, top: 737, width: 500,
             canvasHeight: canvas.height, font: NSFont.systemFont(ofSize: 11), color: muted)
    guard let data = pngData(bitmap) else { fatalError("Could not encode \(output.lastPathComponent)") }
    try! data.write(to: output)
}

private func html(metrics: [String: String], outputDirectory: URL) -> String {
    func src(_ name: String) -> String {
        outputDirectory.appendingPathComponent(name).path
    }
    let lightNine = MascotExpression.allCases.map { expression in
        """
        <figure class="card">
          <img src="\(src("phase2-expression-\(expression.rawValue)-light.png"))" alt="\(expression.title) light">
          <figcaption><b>\(expression.title)</b><span>\(expression.detail)</span></figcaption>
        </figure>
        """
    }.joined(separator: "\n")
    let darkFocus = [MascotExpression.ingesting, .celebrating, .empty, .needsAttention].map { expression in
        """
        <figure class="card dark">
          <img src="\(src("phase2-expression-\(expression.rawValue)-dark.png"))" alt="\(expression.title) dark">
          <figcaption><b>\(expression.title)</b><span>dark validation</span></figcaption>
        </figure>
        """
    }.joined(separator: "\n")
    let chips = [
        ("fill", metrics["fill"] ?? "—"),
        ("contact", metrics["contact"] ?? "0.810"),
        ("mount", "y −0.40"),
        ("camera", "fov 30 · z 4.60"),
        ("shoulders", "L −22° / R +22°"),
        ("shadow", "0.42W · 0.055H"),
    ].map { "<span class=\"chip\"><strong>\($0.0)</strong> \($0.1)</span>" }.joined(separator: "\n")
    return """
    <!doctype html>
    <html lang="zh-CN">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <title>Fizzmallow · Phase 2 Alignment</title>
      <style>
        :root { color-scheme: dark; --ink:#f4efe8; --muted:#a9a4a0; --line:#343438; --violet:#6438ff; }
        * { box-sizing: border-box; }
        body { margin:0; padding:46px; background:#121214; color:var(--ink);
          font-family:-apple-system,BlinkMacSystemFont,"SF Pro Display","PingFang SC",sans-serif; }
        header, main, footer { max-width:1440px; margin-left:auto; margin-right:auto; }
        header { margin-bottom:38px; }
        .eyebrow { color:var(--violet); font-size:12px; font-weight:700; letter-spacing:.18em; text-transform:uppercase; }
        h1 { margin:12px 0 10px; font-size:clamp(28px,4vw,54px); letter-spacing:-.04em; line-height:1.02; }
        .lede { max-width:900px; margin:0; color:var(--muted); font-size:15px; line-height:1.7; }
        .spec { display:flex; flex-wrap:wrap; gap:9px; margin-top:22px; }
        .chip { padding:7px 11px; border:1px solid var(--line); border-radius:999px; color:#d9d4ce; font-size:12px; }
        .chip strong { color:#fff; font-weight:600; margin-right:4px; }
        main { display:grid; gap:48px; }
        section { display:grid; gap:16px; }
        .section-head { display:flex; align-items:baseline; justify-content:space-between; gap:20px;
          border-bottom:1px solid var(--line); padding-bottom:12px; }
        h2 { margin:0; font-size:16px; letter-spacing:.02em; }
        .section-head p { margin:0; color:var(--muted); font-size:12px; }
        .grid { display:grid; grid-template-columns:repeat(3,minmax(0,1fr)); gap:14px; }
        .four { display:grid; grid-template-columns:repeat(4,minmax(0,1fr)); gap:14px; }
        .two { display:grid; grid-template-columns:repeat(2,minmax(0,1fr)); gap:14px; }
        .card { margin:0; overflow:hidden; border:1px solid var(--line); border-radius:18px; background:#1d1d20; }
        .card img { display:block; width:100%; height:auto; }
        .card figcaption { display:flex; align-items:baseline; justify-content:space-between; gap:10px;
          padding:10px 14px 12px; color:var(--muted); font-size:11px; }
        .card figcaption b { color:var(--ink); font-family:ui-monospace,SFMono-Regular,Menlo,monospace; }
        .dark { background:#1b1c1f; }
        footer { margin-top:46px; padding-top:18px; border-top:1px solid var(--line);
          color:var(--muted); font-size:11px; line-height:1.7; }
        @media (max-width:980px) { .grid, .four { grid-template-columns:repeat(2,minmax(0,1fr)); } body { padding:28px 18px; } }
        @media (max-width:620px) { .grid, .four, .two { grid-template-columns:1fr; } }
      </style>
    </head>
    <body>
      <header>
        <div class="eyebrow">FizzDeck · Phase 2</div>
        <h1>9 种无嘴表情、短臂微动效与 Mac 机顶落位</h1>
        <p class="lede">真实 <code>DiscoveryScanLogo.usdz</code> 经 SceneKit 离屏渲染，相机、PBR 材质、灯光和眼部规格与 App 一致。短臂在肩部 <code>LeftArmPivot</code> / <code>RightArmPivot</code> 上驱动；所有图都保留无嘴身份。</p>
        <div class="spec">\(chips)</div>
      </header>
      <main>
        <section>
          <div class="section-head"><h2>区域 01 · 九态 + 短臂姿态</h2><p>light · 真实 USDZ · 角度为 SceneKit Z 轴</p></div>
          <div class="grid">\(lightNine)</div>
          <div class="section-head"><h2>区域 01b · 暗色重点验证</h2><p>ingesting / celebrating / empty / needsAttention</p></div>
          <div class="four">\(darkFocus)</div>
        </section>
        <section>
          <div class="section-head"><h2>区域 02 · Mac 机顶落位与接地阴影</h2><p>真实系统图标 · 同一 footprint / dockOffset</p></div>
          <div class="two">
            <figure class="card"><img src="\(src("phase2-mac-dock-light.png"))" alt="Mac dock light"><figcaption><b>light</b><span>#F5F5F7 · Mac mini + MacBook</span></figcaption></figure>
            <figure class="card dark"><img src="\(src("phase2-mac-dock-dark.png"))" alt="Mac dock dark"><figcaption><b>dark</b><span>#1E1F22 · Mac mini + MacBook</span></figcaption></figure>
          </div>
        </section>
        <section>
          <div class="section-head"><h2>区域 03 · 开始页与工作台语境</h2><p>light 常态 / dark 提醒态 · 80–110pt 实际尺寸</p></div>
          <div class="two">
            <figure class="card"><img src="\(src("phase2-start-light.png"))" alt="First run light"><figcaption><b>开始页 · light</b><span>中心 Mac + 拓扑</span></figcaption></figure>
            <figure class="card dark"><img src="\(src("phase2-start-dark.png"))" alt="First run dark"><figcaption><b>开始页 · dark</b><span>needsAttention / 待处理</span></figcaption></figure>
            <figure class="card"><img src="\(src("phase2-workbench-light.png"))" alt="Workbench light"><figcaption><b>工作台 · light</b><span>ready 常态</span></figcaption></figure>
            <figure class="card dark"><img src="\(src("phase2-workbench-dark.png"))" alt="Workbench dark"><figcaption><b>工作台 · dark</b><span>needsAttention / 右侧关注</span></figcaption></figure>
          </div>
        </section>
      </main>
      <footer>Identity contract: no mouth · two vertical capsule eyes · one antenna orb · violet collar only · two short paddle arms · two feet · HeadRoot Y=0 contact. Reduced motion returns both shoulders to ±22° with no roll or lean.</footer>
    </body>
    </html>
    """
}

let arguments = CommandLine.arguments
let outputDirectory = URL(
    fileURLWithPath: arguments.count > 1 ? arguments[1] : "/tmp/fizzmallow-phase2",
    isDirectory: true
)
let workspace = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let modelURL = workspace.appendingPathComponent("macos/Resources/DiscoveryScanLogo.usdz")
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

let modelScene = try SCNScene(url: modelURL, options: nil)
guard let template = modelScene.rootNode.childNode(withName: "HeadRoot", recursively: true) else {
    fatalError("Missing HeadRoot in \(modelURL.path)")
}

private var light: [String: RenderedMascot] = [:]
private var dark: [String: RenderedMascot] = [:]
for expression in MascotExpression.allCases {
    light[expression.rawValue] = renderMascot(template: template, expression: expression, dark: false)
    dark[expression.rawValue] = renderMascot(template: template, expression: expression, dark: true)
    print("rendered \(expression.rawValue) light/dark")
}

for expression in MascotExpression.allCases {
    drawLabeledExpression(
        light[expression.rawValue]!,
        dark: false,
        output: outputDirectory.appendingPathComponent("phase2-expression-\(expression.rawValue)-light.png")
    )
    drawLabeledExpression(
        dark[expression.rawValue]!,
        dark: true,
        output: outputDirectory.appendingPathComponent("phase2-expression-\(expression.rawValue)-dark.png")
    )
}

guard let mini = loadCroppedIcon(names: ["com.apple.macmini-2024", "com.apple.macmini-2020", "com.apple.macmini"]),
      let book = loadCroppedIcon(names: ["com.apple.macbookpro-14-2021-silver", "com.apple.macbookair-13-2022-silver"]) else {
    fatalError("Could not load Mac hardware icons from CoreTypes.bundle")
}
print("hardware icons:", mini.name, book.name)

makeDockBoard(dark: false, mini: light["ready"]!, book: light["ready"]!,
              miniIcon: mini.image, bookIcon: book.image,
              output: outputDirectory.appendingPathComponent("phase2-mac-dock-light.png"))
makeDockBoard(dark: true, mini: dark["ready"]!, book: dark["ready"]!,
              miniIcon: mini.image, bookIcon: book.image,
              output: outputDirectory.appendingPathComponent("phase2-mac-dock-dark.png"))
makeStartPreview(dark: false, mascot: light["ready"]!, icon: mini.image,
                 output: outputDirectory.appendingPathComponent("phase2-start-light.png"))
makeStartPreview(dark: true, mascot: dark["needsAttention"]!, icon: mini.image,
                 output: outputDirectory.appendingPathComponent("phase2-start-dark.png"))
makeWorkbenchPreview(dark: false, mascot: light["ready"]!, icon: mini.image,
                     output: outputDirectory.appendingPathComponent("phase2-workbench-light.png"))
makeWorkbenchPreview(dark: true, mascot: dark["needsAttention"]!, icon: mini.image,
                     output: outputDirectory.appendingPathComponent("phase2-workbench-dark.png"))

let fill = light["ready"]!.fill
let metrics = [
    "fill": String(format: "%.1f%%", fill * 100),
    "contact": String(format: "%.3f", Stage.contactY),
    "leftArm": String(format: "%+.1f°", light["ready"]!.pose.leftArmZ * 180 / .pi),
    "rightArm": String(format: "%+.1f°", light["ready"]!.pose.rightArmZ * 180 / .pi),
]
let htmlURL = outputDirectory.appendingPathComponent("phase2-alignment.html")
let document = html(metrics: metrics, outputDirectory: outputDirectory)
try document.write(to: htmlURL, atomically: true, encoding: .utf8)
guard !document.contains("file://") else { fatalError("Alignment HTML must use bare absolute paths") }

let files = try FileManager.default.contentsOfDirectory(at: outputDirectory, includingPropertiesForKeys: nil)
    .filter { $0.pathExtension == "png" || $0.pathExtension == "html" }
    .sorted { $0.lastPathComponent < $1.lastPathComponent }
for file in files {
    let size = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.intValue ?? 0
    guard size > 0 else { fatalError("Empty output: \(file.path)") }
    print("\(file.lastPathComponent): \(size) bytes")
}
print(String(format: "MEASURED fill=%.3f contact=%.3f", fill, Stage.contactY))
print("HTML: \(htmlURL.path)")

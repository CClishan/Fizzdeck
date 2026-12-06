#!/usr/bin/env swift

import AppKit
import Foundation
import Metal
import SceneKit

private enum Palette {
    static let shell: UInt32 = 0x16171A
    static let screen: UInt32 = 0xFCEFD9
    static let ink: UInt32 = 0x141518
    static let collar: UInt32 = 0x6438FF
    static let lightPage: UInt32 = 0xF5F5F7
    static let lightWindow: UInt32 = 0xFBFAF8
    static let lightSidebar: UInt32 = 0xF1F0ED
    static let darkPage: UInt32 = 0x1E1F22
    static let darkWindow: UInt32 = 0x202124
    static let darkSidebar: UInt32 = 0x1B1C1F
    static let darkCard: UInt32 = 0x28292D
    static let darkElevated: UInt32 = 0x303136
    static let amber: UInt32 = 0xD58A25
    static let warmLamp: UInt32 = 0xF4EDE2
    static let board: UInt32 = 0x121214
}

private struct AssetInfo {
    let url: URL
    let image: NSImage

    var pixelWidth: Int { Int(image.size.width.rounded()) }
    var pixelHeight: Int { Int(image.size.height.rounded()) }
    var byteCount: Int {
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
    }
    var dimensions: String { "\(pixelWidth)×\(pixelHeight)" }
    var sizeText: String { String(format: "%.1f KB", Double(byteCount) / 1024) }
}

private struct CanvasTheme {
    let dark: Bool

    var page: NSColor { color(dark ? Palette.darkPage : Palette.lightPage) }
    var window: NSColor { color(dark ? Palette.darkWindow : Palette.lightWindow) }
    var sidebar: NSColor { color(dark ? Palette.darkSidebar : Palette.lightSidebar) }
    var card: NSColor { color(dark ? Palette.darkCard : 0xFFFFFF) }
    var elevated: NSColor { color(dark ? Palette.darkElevated : 0xF5F5F7) }
    var stroke: NSColor { color(dark ? 0x3A3B40 : 0xE2E3E7) }
    var ink: NSColor { color(dark ? 0xF2EEE8 : 0x17191D) }
    var secondary: NSColor { color(dark ? 0xB7B2AB : 0x62656D) }
    var tertiary: NSColor { color(dark ? 0x8E8A85 : 0x878A92) }
    var accent: NSColor { color(Palette.collar) }
    var accentInk: NSColor { .white }
}

private func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

private func frame(_ x: CGFloat, _ top: CGFloat, _ width: CGFloat, _ height: CGFloat,
                   canvasHeight: CGFloat) -> NSRect {
    NSRect(x: x, y: canvasHeight - top - height, width: width, height: height)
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
    context.imageInterpolation = .high
    return bitmap
}

private func pngData(_ bitmap: NSBitmapImageRep) -> Data? {
    bitmap.representation(using: .png, properties: [:])
}

private func save(_ bitmap: NSBitmapImageRep, to output: URL) {
    guard let data = pngData(bitmap), !data.isEmpty else {
        fatalError("Could not encode \(output.lastPathComponent)")
    }
    try! data.write(to: output)
}

private func fill(_ rect: NSRect, color: NSColor) {
    color.setFill()
    NSBezierPath(rect: rect).fill()
}

private func fillRounded(_ rect: NSRect, radius: CGFloat, color fillColor: NSColor) {
    fillColor.setFill()
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
}

private func strokeRounded(_ rect: NSRect, radius: CGFloat, color strokeColor: NSColor,
                           width: CGFloat = 1) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    path.lineWidth = width
    strokeColor.setStroke()
    path.stroke()
}

private func drawLine(from start: CGPoint, to end: CGPoint, color lineColor: NSColor,
                      width: CGFloat = 1) {
    let path = NSBezierPath()
    path.move(to: start)
    path.line(to: end)
    path.lineWidth = width
    lineColor.setStroke()
    path.stroke()
}

@discardableResult
private func drawText(_ text: String, x: CGFloat, top: CGFloat, width: CGFloat,
                      canvasHeight: CGFloat, font: NSFont, color textColor: NSColor,
                      alignment: NSTextAlignment = .left, lineSpacing: CGFloat = 0) -> CGFloat {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = alignment
    paragraph.lineBreakMode = .byWordWrapping
    paragraph.lineSpacing = lineSpacing
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor,
        .paragraphStyle: paragraph,
    ]
    let height = (text as NSString).boundingRect(
        with: CGSize(width: width, height: 2000),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attributes
    ).height
    (text as NSString).draw(
        with: NSRect(x: x, y: canvasHeight - top - height, width: width, height: height),
        options: [.usesLineFragmentOrigin, .usesFontLeading],
        attributes: attributes
    )
    return height
}

private func font(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
    NSFont.systemFont(ofSize: size, weight: weight)
}

private func mono(_ size: CGFloat, weight: NSFont.Weight = .medium) -> NSFont {
    NSFont.monospacedSystemFont(ofSize: size, weight: weight)
}

private func aspectFit(_ image: NSImage, in rect: NSRect) -> NSRect {
    let scale = min(rect.width / max(1, image.size.width), rect.height / max(1, image.size.height))
    let width = image.size.width * scale
    let height = image.size.height * scale
    return NSRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height)
}

private func loadAsset(_ relativePath: String, workspace: URL) -> AssetInfo {
    let url = workspace.appendingPathComponent(relativePath)
    guard let image = NSImage(contentsOf: url) else {
        fatalError("Could not load \(url.path)")
    }
    return AssetInfo(url: url, image: image)
}

private func drawRadialGlow(in rect: NSRect, dark: Bool) {
    guard dark else { return }
    let colors = [
        color(0xF4EDE2, alpha: 0.12),
        color(0xD9D4CC, alpha: 0.035),
        NSColor.clear,
    ]
    guard let gradient = NSGradient(colors: colors) else { return }
    gradient.draw(in: NSBezierPath(ovalIn: rect), relativeCenterPosition: .zero)
}

private func drawContactShadow(in rect: NSRect, amount: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(amount * 0.55)
    shadow.shadowBlurRadius = max(3, rect.height)
    shadow.shadowOffset = NSSize(width: 0, height: -1)
    shadow.set()
    NSColor.black.withAlphaComponent(amount).setFill()
    NSBezierPath(ovalIn: rect).fill()
    NSGraphicsContext.restoreGraphicsState()
}

private func drawCompanion(_ image: NSImage, in rect: NSRect, dark: Bool) {
    drawRadialGlow(
        in: rect.insetBy(dx: -rect.width * 0.12, dy: -rect.height * 0.04),
        dark: dark
    )
    drawContactShadow(
        in: NSRect(
            x: rect.midX - rect.width * 0.25,
            y: rect.minY + rect.height * 0.035,
            width: rect.width * 0.50,
            height: max(2, rect.height * 0.035)
        ),
        amount: dark ? 0.22 : 0.10
    )
    image.draw(in: aspectFit(image, in: rect), from: .zero, operation: .sourceOver, fraction: 1)
}

private func drawRewindCard(_ image: NSImage, in rect: NSRect, dark: Bool) {
    NSGraphicsContext.saveGraphicsState()
    let clip = NSBezierPath(
        roundedRect: rect,
        xRadius: FizzCorner.card,
        yRadius: FizzCorner.card
    )
    clip.addClip()
    fill(rect, color: color(dark ? Palette.darkElevated : 0xFFFFFF))
    image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    strokeRounded(rect, radius: FizzCorner.card, color: color(dark ? 0x4B4C52 : 0xDADBE0), width: 0.6)
}

private enum FizzCorner {
    static let card: CGFloat = 14
}

private func drawTrafficLights(top: CGFloat, canvasHeight: CGFloat, x: CGFloat) {
    for (index, tint) in [color(0xFF5F57), color(0xFEBC2E), color(0x28C840)].enumerated() {
        tint.setFill()
        NSBezierPath(
            ovalIn: frame(x + CGFloat(index) * 20, top, 11, 11, canvasHeight: canvasHeight)
        ).fill()
    }
}

private func drawMainWindowChrome(canvas: NSSize, dark: Bool, selected: String,
                                  workspace: URL) {
    let theme = CanvasTheme(dark: dark)
    fill(NSRect(origin: .zero, size: canvas), color: theme.page)
    let window = frame(36, 28, 1368, 844, canvasHeight: canvas.height)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.34 : 0.12)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    fillRounded(window, radius: 22, color: theme.window)
    NSGraphicsContext.restoreGraphicsState()
    strokeRounded(window, radius: 22, color: theme.stroke, width: 0.7)

    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: window, xRadius: 22, yRadius: 22).addClip()
    fill(
        frame(36, 80, 214, 792, canvasHeight: canvas.height),
        color: theme.sidebar
    )
    drawLine(
        from: CGPoint(x: 250, y: canvas.height - 80),
        to: CGPoint(x: 250, y: 28),
        color: theme.stroke,
        width: 0.6
    )
    drawLine(
        from: CGPoint(x: 36, y: canvas.height - 80),
        to: CGPoint(x: 1404, y: canvas.height - 80),
        color: theme.stroke,
        width: 0.6
    )
    NSGraphicsContext.restoreGraphicsState()

    drawTrafficLights(top: 47, canvasHeight: canvas.height, x: 58)
    let logoURL = workspace.appendingPathComponent(
        dark ? "macos/Resources/FizzDeck_logo_dark.svg" : "macos/Resources/FizzDeck_logo_light.svg"
    )
    if let logo = NSImage(contentsOf: logoURL) {
        logo.draw(
            in: frame(104, 43, 19, 20, canvasHeight: canvas.height),
            from: .zero,
            operation: .sourceOver,
            fraction: 1
        )
    }
    drawText("FizzDeck", x: 130, top: 45, width: 110, canvasHeight: canvas.height,
             font: font(14, weight: .semibold), color: theme.ink)

    let nav = ["工作台", "项目库", "对话", "统计", "体检"]
    for (index, title) in nav.enumerated() {
        let top = 112 + CGFloat(index) * 38
        let row = frame(50, top, 182, 32, canvasHeight: canvas.height)
        if title == selected {
            fillRounded(row, radius: 9, color: theme.elevated)
            strokeRounded(row, radius: 9, color: theme.stroke, width: 0.6)
        }
        color(title == selected ? Palette.collar : (dark ? 0x77797F : 0xB5B7BE)).setFill()
        NSBezierPath(
            ovalIn: frame(66, top + 12, 7, 7, canvasHeight: canvas.height)
        ).fill()
        drawText(title, x: 84, top: top + 7, width: 130, canvasHeight: canvas.height,
                 font: font(12.5, weight: title == selected ? .semibold : .medium),
                 color: title == selected ? theme.ink : theme.secondary)
    }

    drawText("v0.9.18 · 58", x: 58, top: 834, width: 160, canvasHeight: canvas.height,
             font: mono(9.5), color: theme.tertiary)
}

private func drawProjectHeader(canvas: NSSize, dark: Bool, selectedTab: String) {
    let theme = CanvasTheme(dark: dark)
    let content = frame(250, 80, 1154, 792, canvasHeight: canvas.height)
    fill(content, color: theme.window)

    fillRounded(
        frame(274, 102, 36, 36, canvasHeight: canvas.height),
        radius: 9,
        color: theme.elevated
    )
    fillRounded(
        frame(282, 111, 20, 14, canvasHeight: canvas.height),
        radius: 4,
        color: color(Palette.amber, alpha: dark ? 0.78 : 0.86)
    )
    drawText("fizzdeck-research", x: 324, top: 101, width: 340, canvasHeight: canvas.height,
             font: font(17, weight: .semibold), color: theme.ink)
    drawText("~/Projects/fizzdeck-research · main", x: 324, top: 126, width: 400,
             canvasHeight: canvas.height, font: mono(10), color: theme.tertiary)
    drawText("打开", x: 1278, top: 111, width: 38, canvasHeight: canvas.height,
             font: font(11, weight: .medium), color: theme.secondary)
    fillRounded(
        frame(1322, 104, 58, 30, canvasHeight: canvas.height),
        radius: 8,
        color: theme.elevated
    )
    strokeRounded(
        frame(1322, 104, 58, 30, canvasHeight: canvas.height),
        radius: 8,
        color: theme.stroke,
        width: 0.7
    )
    drawText("详情", x: 1337, top: 112, width: 34, canvasHeight: canvas.height,
             font: font(10.5, weight: .medium), color: theme.secondary)

    let tabs = ["进度", "运行", "版本", "项目信息"]
    var tabX: CGFloat = 274
    for title in tabs {
        let width: CGFloat = title == "项目信息" ? 82 : 60
        if title == selectedTab {
            fillRounded(
                frame(tabX, 158, width, 30, canvasHeight: canvas.height),
                radius: 8,
                color: theme.elevated
            )
        }
        drawText(title, x: tabX, top: 166, width: width, canvasHeight: canvas.height,
                 font: font(11.5, weight: title == selectedTab ? .semibold : .medium),
                 color: title == selectedTab ? theme.ink : theme.secondary,
                 alignment: .center)
        tabX += width + 8
    }
    drawLine(
        from: CGPoint(x: 274, y: canvas.height - 196),
        to: CGPoint(x: 1388, y: canvas.height - 196),
        color: theme.stroke,
        width: 0.6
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

private func eyeTexture() -> CGImage? {
    let width = 280, height = 196
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: flags
    ) else { return nil }
    context.clear(CGRect(x: 0, y: 0, width: width, height: height))
    let eyeWidth: CGFloat = 42
    let eyeHeight: CGFloat = 108
    let spacing: CGFloat = 92
    let centerY = CGFloat(height) / 2
    context.setFillColor(color(Palette.ink).cgColor)
    for centerX in [CGFloat(width) / 2 - spacing / 2, CGFloat(width) / 2 + spacing / 2] {
        let rect = CGRect(
            x: centerX - eyeWidth / 2,
            y: centerY - eyeHeight / 2,
            width: eyeWidth,
            height: eyeHeight
        )
        context.addPath(
            CGPath(
                roundedRect: rect,
                cornerWidth: eyeWidth / 2,
                cornerHeight: eyeWidth / 2,
                transform: nil
            )
        )
        context.fillPath()
    }
    return context.makeImage()
}

private func environmentImage() -> CGImage? {
    let width = 256, height = 128
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: flags
    ) else { return nil }
    context.setFillColor(color(0x303135).cgColor)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let stops = [
        color(0xF5EDE1, alpha: 0.72).cgColor,
        color(0xA8A39A, alpha: 0.20).cgColor,
        color(0x303135, alpha: 0).cgColor,
    ]
    if let gradient = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: stops as CFArray,
        locations: [0, 0.38, 1]
    ) {
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 58, y: 128),
            end: CGPoint(x: 146, y: 18),
            options: []
        )
    }
    return context.makeImage()
}

private func addHeroLights(to scene: SCNScene) {
    func light(_ type: SCNLight.LightType, intensity: CGFloat, at position: SCNVector3) {
        let node = SCNNode()
        let source = SCNLight()
        source.type = type
        source.color = color(Palette.warmLamp)
        source.intensity = intensity
        node.light = source
        node.position = position
        scene.rootNode.addChildNode(node)
    }
    light(.omni, intensity: 90, at: SCNVector3(-2.8, 3.2, 4.2))
    light(.omni, intensity: 36, at: SCNVector3(3.2, 1.4, 2.8))
    light(.omni, intensity: 80, at: SCNVector3(0.5, 3.0, -3.2))
    light(.omni, intensity: 24, at: SCNVector3(0.4, 4.4, -0.4))
    light(.ambient, intensity: 26, at: SCNVector3Zero)
}

private func croppedToAlphaBounds(_ image: NSImage) -> NSImage {
    var proposedRect = CGRect(origin: .zero, size: image.size)
    guard let source = image.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) else {
        return image
    }
    let width = source.width
    let height = source.height
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: flags
    ), let raw = context.data else { return image }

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
    guard left <= right, top <= bottom else { return image }
    let bounds = CGRect(
        x: left,
        y: top,
        width: right - left + 1,
        height: bottom - top + 1
    ).insetBy(dx: -4, dy: -4)
        .intersection(CGRect(x: 0, y: 0, width: width, height: height))
    guard let cropped = source.cropping(to: bounds) else { return image }
    return NSImage(cgImage: cropped, size: NSSize(width: bounds.width, height: bounds.height))
}

private func render3DHero(modelURL: URL, output: URL) -> NSImage {
    let modelScene = try! SCNScene(url: modelURL, options: nil)
    guard let template = modelScene.rootNode.childNode(withName: "HeadRoot", recursively: true) else {
        fatalError("Missing HeadRoot in \(modelURL.path)")
    }

    let scene = SCNScene()
    scene.background.contents = NSColor.clear
    scene.lightingEnvironment.contents = environmentImage()
    scene.lightingEnvironment.intensity = 0.10
    addHeroLights(to: scene)

    let head = template.clone()
    let shell = matte(Palette.shell, roughness: 0.98)
    let screen = matte(Palette.screen, roughness: 0.86)
    screen.emission.contents = color(Palette.screen)
    screen.emission.intensity = 0.14
    let collar = matte(Palette.collar, roughness: 0.72)
    collar.emission.contents = color(Palette.collar)
    collar.emission.intensity = 0.16
    let materials: [String: SCNMaterial] = [
        "Chassis": shell, "VisorBezel": shell, "VisorScreen": screen,
        "AntennaCollar": collar, "AntennaStem": shell, "AntennaOrb": shell,
        "LeftArm": shell, "RightArm": shell, "LeftFoot": shell, "RightFoot": shell,
    ]
    for (name, material) in materials {
        head.childNode(withName: name, recursively: true)?.geometry?.materials = [material]
    }

    if let screenNode = head.childNode(withName: "VisorScreen", recursively: true),
       let eyes = eyeTexture() {
        let bounds = screenNode.boundingBox
        let plane = SCNPlane(
            width: bounds.max.x - bounds.min.x,
            height: bounds.max.y - bounds.min.y
        )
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

    let pivot = SCNNode()
    pivot.position = SCNVector3(0, -0.40, 0)
    pivot.eulerAngles = SCNVector3(0.09, -0.30, 0)
    pivot.addChildNode(head)
    head.childNode(withName: "LeftArmPivot", recursively: true)?.eulerAngles =
        SCNVector3(0, 0, -22 * CGFloat.pi / 180)
    head.childNode(withName: "RightArmPivot", recursively: true)?.eulerAngles =
        SCNVector3(0, 0, 22 * CGFloat.pi / 180)
    scene.rootNode.addChildNode(pivot)

    let cameraNode = SCNNode()
    let camera = SCNCamera()
    camera.fieldOfView = 30
    camera.zNear = 0.1
    camera.zFar = 30
    cameraNode.camera = camera
    cameraNode.position = SCNVector3(-0.78, 0.48, 4.60)
    cameraNode.look(at: SCNVector3(0, 0.38, 0))
    scene.rootNode.addChildNode(cameraNode)

    guard let device = MTLCreateSystemDefaultDevice() else {
        fatalError("Metal is unavailable")
    }
    let renderer = SCNRenderer(device: device, options: nil)
    renderer.scene = scene
    renderer.pointOfView = cameraNode
    let image = croppedToAlphaBounds(renderer.snapshot(
        atTime: 0,
        with: CGSize(width: 1100, height: 1100),
        antialiasingMode: .multisampling4X
    ))
    if let tiff = image.tiffRepresentation,
       let rep = NSBitmapImageRep(data: tiff),
       let data = rep.representation(using: .png, properties: [:]) {
        try! data.write(to: output)
    }
    return image
}

private func drawWorkbenchEmpty(dark: Bool, companion: NSImage, output: URL) {
    let canvas = NSSize(width: 1440, height: 900)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    let theme = CanvasTheme(dark: dark)
    drawMainWindowChrome(canvas: canvas, dark: dark, selected: "工作台", workspace: workspaceURL)

    let centerX: CGFloat = 827
    drawCompanion(
        companion,
        in: frame(centerX - 48, 340, 96, 96, canvasHeight: canvas.height),
        dark: dark
    )
    drawText("还没有项目", x: centerX - 260, top: 462, width: 520, canvasHeight: canvas.height,
             font: font(16, weight: .semibold), color: theme.ink, alignment: .center)
    drawText(
        "扫描常用目录或手动添加文件夹，FizzDeck 会分析 Git、AI 会话和体积。",
        x: centerX - 300, top: 492, width: 600, canvasHeight: canvas.height,
        font: font(12.5), color: theme.secondary, alignment: .center, lineSpacing: 3
    )

    let secondary = frame(centerX - 148, 550, 146, 32, canvasHeight: canvas.height)
    fillRounded(secondary, radius: 8, color: theme.card)
    strokeRounded(secondary, radius: 8, color: theme.stroke, width: 0.7)
    drawText("手动添加文件夹", x: secondary.minX, top: 558, width: secondary.width,
             canvasHeight: canvas.height, font: font(11, weight: .medium), color: theme.ink,
             alignment: .center)

    let primary = frame(centerX + 6, 550, 142, 32, canvasHeight: canvas.height)
    fillRounded(primary, radius: 8, color: theme.accent)
    drawText("扫描本机项目", x: primary.minX, top: 558, width: primary.width,
             canvasHeight: canvas.height, font: font(11, weight: .semibold), color: theme.accentInk,
             alignment: .center)

    save(bitmap, to: output)
}

private func drawProtectionPanel(canvas: NSSize, dark: Bool, rewind: NSImage) {
    let theme = CanvasTheme(dark: dark)
    drawProjectHeader(canvas: canvas, dark: dark, selectedTab: "项目信息")

    let panel = frame(274, 214, 754, 174, canvasHeight: canvas.height)
    fillRounded(panel, radius: 16, color: theme.card)
    strokeRounded(panel, radius: 16, color: theme.stroke, width: 0.7)

    color(0xD58A25, alpha: dark ? 0.92 : 0.86).setFill()
    fillRounded(
        frame(292, 230, 14, 14, canvasHeight: canvas.height),
        radius: 3.5,
        color: color(0xD58A25, alpha: dark ? 0.92 : 0.86)
    )
    drawText("还没有开启版本保护", x: 314, top: 226, width: 260,
             canvasHeight: canvas.height, font: font(13, weight: .semibold), color: theme.ink)

    let action = frame(880, 229, 132, 28, canvasHeight: canvas.height)
    fillRounded(action, radius: 7, color: theme.accent)
    drawText("开启版本保护", x: action.minX, top: 236, width: action.width,
             canvasHeight: canvas.height, font: font(10.5, weight: .semibold),
             color: theme.accentInk, alignment: .center)

    drawRewindCard(
        rewind,
        in: frame(292, 268, 68, 68, canvasHeight: canvas.height),
        dark: dark
    )
    drawText(
        "开启时会按技术栈补全忽略规则，并记下第一份可还原的基线。",
        x: 374, top: 282, width: 500, canvasHeight: canvas.height,
        font: font(12), color: theme.secondary, lineSpacing: 3
    )
    drawText(
        "首次基线可撤销 · 不改动现有文件",
        x: 374, top: 326, width: 420, canvasHeight: canvas.height,
        font: font(10), color: theme.tertiary
    )

    let cards: [(CGFloat, CGFloat, CGFloat, CGFloat, String, String)] = [
        (274, 408, 366, 142, "项目备注", "直接显示已保存内容，编辑时才展开输入。"),
        (658, 408, 370, 142, "储存空间", "占用 1.8 GB · 可清理 420 MB"),
        (274, 566, 366, 142, "技术栈", "Swift · SwiftUI · SceneKit · Python"),
        (658, 566, 370, 142, "文档", "README.md · HANDOFF.md · 3 个文档"),
    ]
    for (x, top, width, height, title, detail) in cards {
        let rect = frame(x, top, width, height, canvasHeight: canvas.height)
        fillRounded(rect, radius: 16, color: theme.card)
        strokeRounded(rect, radius: 16, color: theme.stroke, width: 0.7)
        drawText(title, x: x + 18, top: top + 16, width: width - 36,
                 canvasHeight: canvas.height, font: font(12, weight: .semibold),
                 color: theme.ink)
        drawText(detail, x: x + 18, top: top + 46, width: width - 36,
                 canvasHeight: canvas.height, font: font(10.5), color: theme.secondary,
                 lineSpacing: 2)
    }

    drawLine(
        from: CGPoint(x: 1052, y: canvas.height - 196),
        to: CGPoint(x: 1052, y: 28),
        color: theme.stroke,
        width: 0.7
    )
    fill(frame(1052, 196, 352, 676, canvasHeight: canvas.height),
         color: dark ? color(0x1D1E21) : color(0xF8F7F5))
    drawText("版本", x: 1072, top: 216, width: 180, canvasHeight: canvas.height,
             font: font(15, weight: .semibold), color: theme.ink)
    drawText("×", x: 1372, top: 215, width: 18, canvasHeight: canvas.height,
             font: font(14), color: theme.secondary, alignment: .center)
    drawText("版本保护", x: 1072, top: 244, width: 180, canvasHeight: canvas.height,
             font: mono(9.5), color: theme.tertiary)

    drawRewindCard(
        rewind,
        in: frame(1132, 276, 108, 108, canvasHeight: canvas.height),
        dark: dark
    )
    drawText(
        "开启后可从第一条基线查看变化或还原文件。",
        x: 1084, top: 410, width: 240, canvasHeight: canvas.height,
        font: font(12), color: theme.secondary, alignment: .center, lineSpacing: 3
    )
    let inspectorAction = frame(1084, 476, 240, 30, canvasHeight: canvas.height)
    fillRounded(inspectorAction, radius: 8, color: theme.accent)
    drawText("开启版本保护", x: inspectorAction.minX, top: 484,
             width: inspectorAction.width, canvasHeight: canvas.height,
             font: font(10.5, weight: .semibold), color: theme.accentInk,
             alignment: .center)
    drawLine(
        from: CGPoint(x: 1084, y: canvas.height - 536),
        to: CGPoint(x: 1324, y: canvas.height - 536),
        color: theme.stroke,
        width: 0.6
    )
    drawText("基线只在首次开启时创建", x: 1084, top: 554, width: 240,
             canvasHeight: canvas.height, font: font(9.5), color: theme.tertiary,
             alignment: .center)
}

private func drawProtectionPreview(dark: Bool, rewind: NSImage, output: URL) {
    let canvas = NSSize(width: 1440, height: 900)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    drawMainWindowChrome(canvas: canvas, dark: dark, selected: "项目库", workspace: workspaceURL)
    drawProtectionPanel(canvas: canvas, dark: dark, rewind: rewind)
    save(bitmap, to: output)
}

private func drawSettingsWindowChrome(canvas: NSSize, dark: Bool) {
    let theme = CanvasTheme(dark: dark)
    fill(NSRect(origin: .zero, size: canvas), color: theme.page)
    let window = frame(188, 72, 1064, 756, canvasHeight: canvas.height)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(dark ? 0.32 : 0.12)
    shadow.shadowBlurRadius = 26
    shadow.shadowOffset = NSSize(width: 0, height: -9)
    shadow.set()
    fillRounded(window, radius: 22, color: theme.window)
    NSGraphicsContext.restoreGraphicsState()
    strokeRounded(window, radius: 22, color: theme.stroke, width: 0.7)

    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: window, xRadius: 22, yRadius: 22).addClip()
    fill(frame(188, 124, 224, 704, canvasHeight: canvas.height), color: theme.sidebar)
    drawLine(
        from: CGPoint(x: 412, y: canvas.height - 124),
        to: CGPoint(x: 412, y: 72),
        color: theme.stroke,
        width: 0.6
    )
    drawLine(
        from: CGPoint(x: 188, y: canvas.height - 124),
        to: CGPoint(x: 1252, y: canvas.height - 124),
        color: theme.stroke,
        width: 0.6
    )
    NSGraphicsContext.restoreGraphicsState()

    drawTrafficLights(top: 93, canvasHeight: canvas.height, x: 210)
    drawText("设置", x: 300, top: 91, width: 120, canvasHeight: canvas.height,
             font: font(13, weight: .semibold), color: theme.ink)
    drawText("FizzDeck", x: 1120, top: 92, width: 110, canvasHeight: canvas.height,
             font: font(11, weight: .medium), color: theme.secondary, alignment: .right)

    let rows = ["通用", "外观", "终端与自动化", "Agent", "关于"]
    for (index, title) in rows.enumerated() {
        let top = 154 + CGFloat(index) * 38
        let row = frame(202, top, 196, 32, canvasHeight: canvas.height)
        if title == "关于" {
            fillRounded(row, radius: 9, color: theme.elevated)
            strokeRounded(row, radius: 9, color: theme.stroke, width: 0.6)
        }
        drawText(title, x: 218, top: top + 7, width: 165, canvasHeight: canvas.height,
                 font: font(12, weight: title == "关于" ? .semibold : .medium),
                 color: title == "关于" ? theme.ink : theme.secondary)
    }
}

private func drawAboutPreview(dark: Bool, companion: NSImage, output: URL) {
    let canvas = NSSize(width: 1440, height: 900)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    let theme = CanvasTheme(dark: dark)
    drawSettingsWindowChrome(canvas: canvas, dark: dark)
    let centerX: CGFloat = 832

    drawCompanion(
        companion,
        in: frame(centerX - 44, 146, 88, 88, canvasHeight: canvas.height),
        dark: dark
    )
    drawText("FizzDeck", x: centerX - 200, top: 250, width: 400,
             canvasHeight: canvas.height, font: font(22, weight: .semibold),
             color: theme.ink, alignment: .center)
    drawText("版本 0.9.18 · Build 58", x: centerX - 200, top: 282, width: 400,
             canvasHeight: canvas.height, font: font(10.5), color: theme.secondary,
             alignment: .center)

    let updateCard = frame(474, 336, 716, 98, canvasHeight: canvas.height)
    fillRounded(updateCard, radius: 16, color: theme.card)
    strokeRounded(updateCard, radius: 16, color: theme.stroke, width: 0.7)
    drawText("检查更新", x: 494, top: 354, width: 260, canvasHeight: canvas.height,
             font: font(12.5, weight: .semibold), color: theme.ink)
    drawText("已是最新版本", x: 494, top: 380, width: 260, canvasHeight: canvas.height,
             font: font(10.5), color: color(0x38A169))
    let updateButton = frame(1094, 363, 76, 28, canvasHeight: canvas.height)
    fillRounded(updateButton, radius: 7, color: theme.elevated)
    strokeRounded(updateButton, radius: 7, color: theme.stroke, width: 0.6)
    drawText("检查更新", x: updateButton.minX, top: 370, width: updateButton.width,
             canvasHeight: canvas.height, font: font(10, weight: .medium), color: theme.ink,
             alignment: .center)

    let detailsCard = frame(474, 454, 716, 154, canvasHeight: canvas.height)
    fillRounded(detailsCard, radius: 16, color: theme.card)
    strokeRounded(detailsCard, radius: 16, color: theme.stroke, width: 0.7)
    let details = [
        ("版本", "0.9.18"),
        ("Build", "58"),
        ("更新通道", "稳定版"),
        ("隐私", "项目数据留在本机"),
    ]
    for (index, row) in details.enumerated() {
        let top = 474 + CGFloat(index) * 30
        drawText(row.0, x: 494, top: top, width: 180, canvasHeight: canvas.height,
                 font: font(10.5, weight: .medium), color: theme.secondary)
        drawText(row.1, x: 930, top: top, width: 240, canvasHeight: canvas.height,
                 font: mono(10), color: theme.ink, alignment: .right)
        if index < details.count - 1 {
            drawLine(
                from: CGPoint(x: 494, y: canvas.height - top - 20),
                to: CGPoint(x: 1170, y: canvas.height - top - 20),
                color: theme.stroke,
                width: 0.5
            )
        }
    }

    let footerCard = frame(474, 628, 716, 112, canvasHeight: canvas.height)
    fillRounded(footerCard, radius: 16, color: theme.card)
    strokeRounded(footerCard, radius: 16, color: theme.stroke, width: 0.7)
    drawText("FizzDeck", x: 494, top: 646, width: 260, canvasHeight: canvas.height,
             font: font(12.5, weight: .semibold), color: theme.ink)
    drawText("一个安静的 macOS 项目工作台。", x: 494, top: 672, width: 420,
             canvasHeight: canvas.height, font: font(10.5), color: theme.secondary)
    drawText("官网 · GitHub · 许可", x: 920, top: 658, width: 250,
             canvasHeight: canvas.height, font: font(10.5, weight: .medium),
             color: theme.secondary, alignment: .right)
    save(bitmap, to: output)
}

private func drawAssetSpec(companion: AssetInfo, rewind: AssetInfo, output: URL) {
    let canvas = NSSize(width: 1600, height: 900)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    fill(NSRect(origin: .zero, size: canvas), color: color(Palette.board))

    drawText("01 / 2D ASSET SPEC", x: 40, top: 28, width: 500,
             canvasHeight: canvas.height, font: mono(12, weight: .bold),
             color: color(Palette.collar))
    drawText("从源 IP 到随包资源 · 按真实像素与磁盘体积标注",
             x: 40, top: 52, width: 900, canvasHeight: canvas.height,
             font: font(14, weight: .medium), color: color(0xC9C5BF))

    let panels: [(CGFloat, CGFloat, Bool, String)] = [
        (40, 106, false, "COMPANION · LIGHT"),
        (816, 106, true, "COMPANION · DARK"),
        (40, 504, false, "REWIND · LIGHT"),
        (816, 504, true, "REWIND · DARK"),
    ]

    for (x, top, dark, title) in panels {
        let rect = frame(x, top, 744, 350, canvasHeight: canvas.height)
        let background = dark ? color(Palette.darkPage) : color(Palette.lightPage)
        let inkColor = dark ? color(0xF2EEE8) : color(0x1A1B1F)
        let mutedColor = dark ? color(0xA8A39D) : color(0x71747D)
        fillRounded(rect, radius: 18, color: background)
        strokeRounded(rect, radius: 18, color: color(0x343539), width: 0.7)

        drawText(title, x: x + 24, top: top + 20, width: 420,
                 canvasHeight: canvas.height, font: mono(11, weight: .semibold),
                 color: color(Palette.collar))

        let preview = frame(x + 24, top + 58, 250, 250, canvasHeight: canvas.height)
        if title.hasPrefix("COMPANION") {
            drawCompanion(companion.image, in: preview, dark: dark)
            let detailsTop = top + 82
            drawText("fizzmallow-companion.png", x: x + 302, top: detailsTop,
                     width: 410, canvasHeight: canvas.height, font: mono(11, weight: .semibold),
                     color: inkColor)
            drawText("\(companion.dimensions)  ·  \(companion.sizeText)  ·  RGBA",
                     x: x + 302, top: detailsTop + 28, width: 410,
                     canvasHeight: canvas.height, font: mono(10.5), color: mutedColor)
            drawText("预乘 Alpha 缩放", x: x + 302, top: detailsTop + 58,
                     width: 410, canvasHeight: canvas.height, font: font(12, weight: .medium),
                     color: inkColor)
            drawText("透明区保持 0，边缘无白边或暗色描边。", x: x + 302, top: detailsTop + 82,
                     width: 390, canvasHeight: canvas.height, font: font(10.5),
                     color: mutedColor, lineSpacing: 2)
            drawText(dark ? "暗底：暖中性径向托底 12% → 0" : "浅底：极轻底部接触微影",
                     x: x + 302, top: detailsTop + 132, width: 390,
                     canvasHeight: canvas.height, font: font(10.5), color: mutedColor)
        } else {
            drawRewindCard(rewind.image, in: preview, dark: dark)
            let detailsTop = top + 82
            drawText("fizzmallow-rewind.png", x: x + 302, top: detailsTop,
                     width: 410, canvasHeight: canvas.height, font: mono(11, weight: .semibold),
                     color: inkColor)
            drawText("\(rewind.dimensions)  ·  \(rewind.sizeText)  ·  256 colors",
                     x: x + 302, top: detailsTop + 28, width: 410,
                     canvasHeight: canvas.height, font: mono(10.5), color: mutedColor)
            drawText("居中裁切 · 完整角色与底部卷线", x: x + 302, top: detailsTop + 58,
                     width: 410, canvasHeight: canvas.height, font: font(12, weight: .medium),
                     color: inkColor)
            drawText("圆角 14pt · hairline 细描边 · 深浅底均不溢光。",
                     x: x + 302, top: detailsTop + 82, width: 390,
                     canvasHeight: canvas.height, font: font(10.5), color: mutedColor,
                     lineSpacing: 2)
            drawText("场景卡不透明；失败回退到系统时钟箭头。",
                     x: x + 302, top: detailsTop + 132, width: 390,
                     canvasHeight: canvas.height, font: font(10.5), color: mutedColor)
        }

        drawLine(
            from: CGPoint(x: x + 24, y: canvas.height - top - 316),
            to: CGPoint(x: x + 720, y: canvas.height - top - 316),
            color: dark ? color(0x3A3B40) : color(0xE3E3E7),
            width: 0.5
        )
        drawText("Retina source → optimized PNG → Bundle.module / .app Resources",
                 x: x + 24, top: top + 322, width: 690,
                 canvasHeight: canvas.height, font: mono(9), color: mutedColor)
    }
    save(bitmap, to: output)
}

private func drawBrandOverview(web: AssetInfo, hero3d: NSImage, companion: AssetInfo,
                               rewind: AssetInfo, output: URL) {
    let canvas = NSSize(width: 1800, height: 780)
    let bitmap = makeBitmapCanvas(size: canvas)
    defer { NSGraphicsContext.restoreGraphicsState() }
    fill(NSRect(origin: .zero, size: canvas), color: color(Palette.board))
    drawText("03 / BRAND CONTINUITY", x: 58, top: 26, width: 500,
             canvasHeight: canvas.height, font: mono(12, weight: .bold),
             color: color(Palette.collar))
    drawText("官网 → SceneKit → 2D 伴生与回溯场景", x: 58, top: 50,
             width: 900, canvasHeight: canvas.height, font: font(14, weight: .medium),
             color: color(0xC9C5BF))

    let cards: [(CGFloat, String, String)] = [
        (58, "官网 · WebP", "\(web.dimensions) · transparent"),
        (486, "Phase 1.5 / 2 · USDZ", "SceneKit 离屏渲染 · 同一相机与材质"),
        (914, "2D · Companion", "\(companion.dimensions) · \(companion.sizeText)"),
        (1342, "2D · Rewind", "\(rewind.dimensions) · \(rewind.sizeText)"),
    ]
    for (index, cardData) in cards.enumerated() {
        let x = cardData.0
        let title = cardData.1
        let detail = cardData.2
        let card = frame(x, 92, 400, 620, canvasHeight: canvas.height)
        let cardFill = index == 1 ? color(0xF1EEE8) : color(0xF7F5F1)
        fillRounded(card, radius: 22, color: cardFill)
        strokeRounded(card, radius: 22, color: color(0xDCDAD4), width: 0.8)

        let art = frame(x + 22, 114, 356, 430, canvasHeight: canvas.height)
        switch index {
        case 0:
            drawRadialGlow(in: art.insetBy(dx: 18, dy: 24), dark: false)
            drawContactShadow(
                in: NSRect(
                    x: art.midX - 76,
                    y: art.minY + 16,
                    width: 152,
                    height: 8
                ),
                amount: 0.07
            )
            web.image.draw(in: aspectFit(web.image, in: art.insetBy(dx: 12, dy: 18)),
                           from: .zero, operation: .sourceOver, fraction: 1)
        case 1:
            drawContactShadow(
                in: NSRect(
                    x: art.midX - 72,
                    y: art.minY + 16,
                    width: 144,
                    height: 7
                ),
                amount: 0.08
            )
            hero3d.draw(in: aspectFit(hero3d, in: art), from: .zero,
                        operation: .sourceOver, fraction: 1)
        case 2:
            drawCompanion(companion.image, in: art.insetBy(dx: 18, dy: 10), dark: false)
        default:
            drawRewindCard(
                rewind.image,
                in: frame(x + 50, 156, 300, 300, canvasHeight: canvas.height),
                dark: false
            )
        }

        drawText(title, x: x + 24, top: 566, width: 352,
                 canvasHeight: canvas.height, font: font(13.5, weight: .semibold),
                 color: color(0x1B1C20))
        drawText(detail, x: x + 24, top: 594, width: 352,
                 canvasHeight: canvas.height, font: mono(9.5), color: color(0x6E7179))
        drawLine(
            from: CGPoint(x: x + 24, y: canvas.height - 624),
            to: CGPoint(x: x + 376, y: canvas.height - 624),
            color: color(0xDDDBD5),
            width: 0.6
        )
        let note = [
            "品牌源资产",
            "无嘴 + 暖象牙面屏 + 紫罗兰环",
            "透明伴生形象",
            "卷线叙事场景",
        ][index]
        drawText(note, x: x + 24, top: 638, width: 352,
                 canvasHeight: canvas.height, font: font(10.5), color: color(0x6E7179))
    }
    save(bitmap, to: output)
}

private func htmlDocument(outputDirectory: URL, metrics: [String: String],
                          generatedImages: [URL]) -> String {
    func src(_ name: String) -> String {
        outputDirectory.appendingPathComponent(name).path
    }
    func figure(_ name: String, title: String, detail: String, dark: Bool = false) -> String {
        """
        <figure class="card\(dark ? " dark" : "")">
          <img src="\(src(name))" alt="\(title)">
          <figcaption><b>\(title)</b><span>\(detail)</span></figcaption>
        </figure>
        """
    }

    let companion = metrics["companion"] ?? "—"
    let rewind = metrics["rewind"] ?? "—"
    let total = metrics["total"] ?? "—"
    let chips = [
        ("companion", companion),
        ("rewind", rewind),
        ("total", total),
        ("placement", "96 / 68 / 108 / 88pt"),
        ("3D", "live SceneKit frame"),
    ].map { "<span class=\"chip\"><strong>\($0.0)</strong> \($0.1)</span>" }.joined(separator: "\n")

    let placementCards = [
        figure("phase3-workbench-light.png", title: "工作台空状态 · Light", detail: "companion · 96pt"),
        figure("phase3-workbench-dark.png", title: "工作台空状态 · Dark", detail: "暖中性径向托底", dark: true),
        figure("phase3-protection-light.png", title: "版本保护 · Light", detail: "面板 68pt + 检查器 108pt"),
        figure("phase3-protection-dark.png", title: "版本保护 · Dark", detail: "rewind · 圆角细描边", dark: true),
        figure("phase3-about-light.png", title: "设置 → 关于 · Light", detail: "companion · 88pt"),
        figure("phase3-about-dark.png", title: "设置 → 关于 · Dark", detail: "暗底可读性", dark: true),
    ].joined(separator: "\n")

    return """
    <!doctype html>
    <html lang="zh-CN">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <title>Fizzmallow · Phase 3 Alignment</title>
      <style>
        :root { color-scheme:dark; --ink:#f4efe8; --muted:#aaa49d; --line:#353539; --violet:#7a55ff; }
        * { box-sizing:border-box; }
        body { margin:0; padding:46px; background:#121214; color:var(--ink);
          font-family:-apple-system,BlinkMacSystemFont,"SF Pro Display","PingFang SC",sans-serif; }
        header, main, footer { max-width:1480px; margin-left:auto; margin-right:auto; }
        header { margin-bottom:40px; }
        .eyebrow { color:var(--violet); font:700 11px ui-monospace,SFMono-Regular,Menlo,monospace;
          letter-spacing:.18em; text-transform:uppercase; }
        h1 { margin:12px 0 12px; font-size:clamp(30px,4vw,56px); letter-spacing:-.045em; line-height:1.02; }
        .lede { max-width:980px; margin:0; color:var(--muted); font-size:15px; line-height:1.72; }
        .spec { display:flex; flex-wrap:wrap; gap:9px; margin-top:22px; }
        .chip { padding:7px 11px; border:1px solid var(--line); border-radius:999px;
          color:#ded8d1; font:11px ui-monospace,SFMono-Regular,Menlo,monospace; }
        .chip strong { color:#fff; margin-right:5px; }
        main { display:grid; gap:48px; }
        section { display:grid; gap:16px; }
        .section-head { display:flex; align-items:baseline; justify-content:space-between; gap:20px;
          border-bottom:1px solid var(--line); padding-bottom:12px; }
        h2 { margin:0; font-size:16px; letter-spacing:.01em; }
        .section-head p { margin:0; color:var(--muted); font-size:11.5px; }
        .two { display:grid; grid-template-columns:repeat(2,minmax(0,1fr)); gap:14px; }
        .card { margin:0; overflow:hidden; border:1px solid var(--line); border-radius:18px; background:#1d1d20; }
        .card img { display:block; width:100%; height:auto; }
        .card figcaption { display:flex; align-items:baseline; justify-content:space-between;
          gap:10px; padding:10px 14px 12px; color:var(--muted); font-size:11px; }
        .card figcaption b { color:var(--ink); font-weight:600; }
        .dark { background:#1a1b1e; }
        .wide { border-radius:20px; }
        footer { margin-top:46px; padding-top:18px; border-top:1px solid var(--line);
          color:var(--muted); font-size:11px; line-height:1.8; }
        code { font-family:ui-monospace,SFMono-Regular,Menlo,monospace; color:#d7d0c7; }
        @media (max-width:900px) {
          body { padding:28px 18px; }
          .two { grid-template-columns:1fr; }
          .section-head { align-items:flex-start; flex-direction:column; gap:6px; }
        }
      </style>
    </head>
    <body>
      <header>
        <div class="eyebrow">FizzDeck · Phase 3</div>
        <h1>从 3D 到 2D：品牌终版收敛</h1>
        <p class="lede">同一 Identity contract 落到两枚轻量 2D 资源：透明伴生形象用于无项目空状态和关于页，卷线回溯场景用于版本保护指引。所有落位图按实际 SwiftUI 尺寸绘制；区域 03 的 3D 帧由脚本现场从 <code>DiscoveryScanLogo.usdz</code> 离屏渲染，不依赖旧临时文件。</p>
        <div class="spec">\(chips)</div>
      </header>
      <main>
        <section>
          <div class="section-head"><h2>区域 01 · 2D 资产规范与浅 / 暗底检视</h2><p>实际像素 · 实际文件体积 · 透明边缘</p></div>
          <figure class="card wide"><img src="\(src("phase3-asset-spec.png"))" alt="2D asset specification"><figcaption><b>asset spec</b><span>\(companion) + \(rewind) · total \(total)</span></figcaption></figure>
        </section>
        <section>
          <div class="section-head"><h2>区域 02 · 3 处落位页面实际语境预览</h2><p>浅色 &amp; 暗色 · 共 6 格</p></div>
          <div class="two">\(placementCards)</div>
        </section>
        <section>
          <div class="section-head"><h2>区域 03 · 官网到 App 品牌一致性总览</h2><p>官网 WebP · 现场 SceneKit 帧 · Companion · Rewind</p></div>
          <figure class="card wide"><img src="\(src("phase3-brand-overview.png"))" alt="Brand continuity overview"><figcaption><b>4 合 1</b><span>同一无嘴表情、暖象牙面屏、哑光炭黑机身与紫罗兰天线环</span></figcaption></figure>
        </section>
      </main>
      <footer>
        资源契约：每张 2D PNG &lt; 200 KB；Companion 保持 RGBA 平滑 Alpha；Rewind 512×512 圆角细描边。
        SwiftPM 与 <code>.app</code> 打包均从 <code>Resources/Mascot</code> 加载。HTML 使用裸绝对路径，共引用 \(generatedImages.count) 张生成图。
      </footer>
    </body>
    </html>
    """
}

private let workspaceURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)

let arguments = CommandLine.arguments
let outputDirectory = URL(
    fileURLWithPath: arguments.count > 1 ? arguments[1] : "/tmp/fizzmallow-phase3",
    isDirectory: true
)
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

if let existing = try? FileManager.default.contentsOfDirectory(
    at: outputDirectory,
    includingPropertiesForKeys: nil
) {
    for file in existing where file.lastPathComponent.hasPrefix("phase3-") {
        try? FileManager.default.removeItem(at: file)
    }
}

private let companion = loadAsset(
    "macos/Resources/Mascot/fizzmallow-companion.png",
    workspace: workspaceURL
)
private let rewind = loadAsset(
    "macos/Resources/Mascot/fizzmallow-rewind.png",
    workspace: workspaceURL
)
private let web = loadAsset("src/assets/fizzmallow-hero.webp", workspace: workspaceURL)
let modelURL = workspaceURL.appendingPathComponent("macos/Resources/DiscoveryScanLogo.usdz")
let hero3DURL = outputDirectory.appendingPathComponent("phase3-3d-hero.png")
let hero3D = render3DHero(modelURL: modelURL, output: hero3DURL)

let assetSpecURL = outputDirectory.appendingPathComponent("phase3-asset-spec.png")
let workbenchLightURL = outputDirectory.appendingPathComponent("phase3-workbench-light.png")
let workbenchDarkURL = outputDirectory.appendingPathComponent("phase3-workbench-dark.png")
let protectionLightURL = outputDirectory.appendingPathComponent("phase3-protection-light.png")
let protectionDarkURL = outputDirectory.appendingPathComponent("phase3-protection-dark.png")
let aboutLightURL = outputDirectory.appendingPathComponent("phase3-about-light.png")
let aboutDarkURL = outputDirectory.appendingPathComponent("phase3-about-dark.png")
let brandOverviewURL = outputDirectory.appendingPathComponent("phase3-brand-overview.png")

drawAssetSpec(companion: companion, rewind: rewind, output: assetSpecURL)
drawWorkbenchEmpty(dark: false, companion: companion.image, output: workbenchLightURL)
drawWorkbenchEmpty(dark: true, companion: companion.image, output: workbenchDarkURL)
drawProtectionPreview(dark: false, rewind: rewind.image, output: protectionLightURL)
drawProtectionPreview(dark: true, rewind: rewind.image, output: protectionDarkURL)
drawAboutPreview(dark: false, companion: companion.image, output: aboutLightURL)
drawAboutPreview(dark: true, companion: companion.image, output: aboutDarkURL)
drawBrandOverview(
    web: web,
    hero3d: hero3D,
    companion: companion,
    rewind: rewind,
    output: brandOverviewURL
)

let referencedImages = [
    assetSpecURL,
    workbenchLightURL,
    workbenchDarkURL,
    protectionLightURL,
    protectionDarkURL,
    aboutLightURL,
    aboutDarkURL,
    brandOverviewURL,
]
let totalBytes = companion.byteCount + rewind.byteCount
let metrics = [
    "companion": "\(companion.dimensions) · \(companion.sizeText) · RGBA",
    "rewind": "\(rewind.dimensions) · \(rewind.sizeText) · 256 colors",
    "total": String(format: "%.1f KB", Double(totalBytes) / 1024),
]
let document = htmlDocument(
    outputDirectory: outputDirectory,
    metrics: metrics,
    generatedImages: referencedImages
)
guard !document.contains("file://") else {
    fatalError("Alignment HTML must use bare absolute paths")
}

let imagePattern = try! NSRegularExpression(pattern: "<img[^>]+src=\"([^\"]+)\"")
let fullRange = NSRange(document.startIndex..<document.endIndex, in: document)
let matches = imagePattern.matches(in: document, range: fullRange)
guard matches.count == referencedImages.count else {
    fatalError("Expected \(referencedImages.count) image references, found \(matches.count)")
}
for match in matches {
    guard let range = Range(match.range(at: 1), in: document) else {
        fatalError("Invalid image source range")
    }
    let source = String(document[range])
    guard source.hasPrefix("/") else {
        fatalError("Image source is not a bare absolute path: \(source)")
    }
    let attributes = try! FileManager.default.attributesOfItem(atPath: source)
    let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
    guard size > 0 else { fatalError("Missing or empty image: \(source)") }
}

let htmlURL = outputDirectory.appendingPathComponent("phase3-alignment.html")
try document.write(to: htmlURL, atomically: true, encoding: .utf8)
let htmlBytes = (try FileManager.default.attributesOfItem(atPath: htmlURL.path)[.size] as? NSNumber)?.intValue ?? 0
guard htmlBytes > 0 else { fatalError("Empty HTML: \(htmlURL.path)") }

for file in referencedImages + [hero3DURL, htmlURL] {
    let size = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.intValue ?? 0
    guard size > 0 else { fatalError("Empty output: \(file.path)") }
    print("\(file.lastPathComponent): \(size) bytes")
}
print("3D scene: \(modelURL.path)")
print("HTML: \(htmlURL.path)")

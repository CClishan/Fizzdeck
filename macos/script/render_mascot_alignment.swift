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
    static let darkBackground: UInt32 = 0x1E1F22
    static let lamp: UInt32 = 0xF4EDE2
}

private enum Shot: String, CaseIterable {
    case frontLight = "3d-front-light"
    case heroLight = "3d-hero-light"
    case sideLight = "3d-side-light"
    case backLight = "3d-back-light"
    case heroDark = "3d-hero-dark"
    case frontDark = "3d-front-dark"

    var isDark: Bool { self == .heroDark || self == .frontDark }
    var view: CameraView {
        switch self {
        case .frontLight, .frontDark: .front
        case .heroLight, .heroDark: .hero
        case .sideLight: .side
        case .backLight: .back
        }
    }
}

private enum CameraView {
    case front
    case hero
    case side
    case back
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

private func eyeTexture() -> CGImage? {
    let width = 280, height = 196
    let space = CGColorSpaceCreateDeviceRGB()
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: space,
        bitmapInfo: flags
    ) else { return nil }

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
        let path = CGPath(
            roundedRect: rect,
            cornerWidth: eyeWidth / 2,
            cornerHeight: eyeWidth / 2,
            transform: nil
        )
        context.addPath(path)
        context.fillPath()
    }
    return context.makeImage()
}

private func environmentImage() -> CGImage? {
    let width = 256, height = 128
    let space = CGColorSpaceCreateDeviceRGB()
    let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: space,
        bitmapInfo: flags
    ) else { return nil }
    context.setFillColor(color(0x303135).cgColor)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    let stops = [
        color(0xF5EDE1, alpha: 0.72).cgColor,
        color(0xA8A39A, alpha: 0.20).cgColor,
        color(0x303135, alpha: 0).cgColor,
    ]
    if let gradient = CGGradient(colorsSpace: space, colors: stops as CFArray, locations: [0, 0.38, 1]) {
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 58, y: 128),
            end: CGPoint(x: 146, y: 18),
            options: []
        )
    }
    return context.makeImage()
}

private func applyMaterials(to head: SCNNode, dark: Bool) {
    let shell = matte(dark ? Palette.shellDark : Palette.shellLight, roughness: 0.98)
    let bezel = matte(dark ? Palette.shellDark : Palette.shellLight, roughness: 0.98)
    let screen = matte(dark ? Palette.screenDark : Palette.screenLight, roughness: 0.86)
    screen.emission.contents = color(dark ? Palette.screenDark : Palette.screenLight)
    screen.emission.intensity = dark ? 0.20 : 0.14
    let collar = matte(Palette.collar, roughness: 0.72)
    collar.emission.contents = color(Palette.collar)
    collar.emission.intensity = dark ? 0.22 : 0.16

    let materials: [String: SCNMaterial] = [
        "Chassis": shell,
        "VisorBezel": bezel,
        "VisorScreen": screen,
        "AntennaCollar": collar,
        "AntennaStem": shell,
        "AntennaOrb": shell,
        "LeftArm": shell,
        "RightArm": shell,
        "LeftFoot": shell,
        "RightFoot": shell,
    ]
    for (name, material) in materials {
        head.childNode(withName: name, recursively: true)?.geometry?.materials = [material]
    }

    guard let screenNode = head.childNode(withName: "VisorScreen", recursively: true),
          let eyes = eyeTexture() else { return }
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
    let key = SCNLight()
    key.type = .omni
    key.color = color(Palette.lamp)
    key.intensity = 90
    key.castsShadow = true
    key.shadowMode = .deferred
    key.shadowColor = color(0x000000, alpha: 0.30)
    key.shadowRadius = 8
    key.shadowSampleCount = 16
    key.shadowMapSize = CGSize(width: 1_024, height: 1_024)
    let keyNode = SCNNode()
    keyNode.light = key
    keyNode.position = SCNVector3(-2.8, 3.2, 4.2)
    scene.rootNode.addChildNode(keyNode)

    let fill = SCNLight()
    fill.type = .omni
    fill.color = color(Palette.lamp)
    fill.intensity = 36
    let fillNode = SCNNode()
    fillNode.light = fill
    fillNode.position = SCNVector3(3.2, 1.4, 2.8)
    scene.rootNode.addChildNode(fillNode)

    let rim = SCNLight()
    rim.type = .omni
    rim.color = color(Palette.lamp)
    rim.intensity = dark ? 115 : 80
    let rimNode = SCNNode()
    rimNode.light = rim
    rimNode.position = SCNVector3(0.5, 3.0, -3.2)
    scene.rootNode.addChildNode(rimNode)

    let top = SCNLight()
    top.type = .omni
    top.color = color(Palette.lamp)
    top.intensity = 24
    let topNode = SCNNode()
    topNode.light = top
    topNode.position = SCNVector3(0.4, 4.4, -0.4)
    scene.rootNode.addChildNode(topNode)

    let ambient = SCNLight()
    ambient.type = .ambient
    ambient.color = color(Palette.lamp)
    ambient.intensity = 26
    let ambientNode = SCNNode()
    ambientNode.light = ambient
    scene.rootNode.addChildNode(ambientNode)
}

private func addGround(to scene: SCNScene, at height: CGFloat) {
    let floor = SCNFloor()
    floor.reflectivity = 0
    floor.reflectionFalloffEnd = 0
    let material = SCNMaterial()
    material.lightingModel = .shadowOnly
    material.transparency = 1
    floor.materials = [material]
    let node = SCNNode(geometry: floor)
    node.position = SCNVector3(0, height, 0)
    scene.rootNode.addChildNode(node)
}

private func buildScene(
    modelURL: URL,
    shot: Shot,
    background: NSColor
) -> (SCNScene, SCNNode) {
    let source = try! SCNScene(url: modelURL, options: nil)
    guard let head = source.rootNode.childNode(withName: "HeadRoot", recursively: true) else {
        fatalError("Missing HeadRoot in \(modelURL.path)")
    }
    let scene = SCNScene()
    scene.background.contents = background
    scene.lightingEnvironment.contents = environmentImage()
    scene.lightingEnvironment.intensity = 0.10
    addLights(to: scene, dark: shot.isDark)
    addGround(to: scene, at: 0)

    applyMaterials(to: head, dark: shot.isDark)
    let content = SCNNode()
    if shot.view == .hero {
        content.position = SCNVector3(0, 0.035, 0)
        content.eulerAngles = SCNVector3(0.09, -0.30, 0)
    }
    content.addChildNode(head)
    scene.rootNode.addChildNode(content)

    let cameraNode = SCNNode()
    let camera = SCNCamera()
    camera.zNear = 0.1
    camera.zFar = 30
    camera.fieldOfView = 18
    cameraNode.camera = camera
    switch shot.view {
    case .hero:
        cameraNode.position = SCNVector3(0, 0.8525, 6.0)
        cameraNode.look(at: SCNVector3(0, 0.8525, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
    case .front:
        cameraNode.position = SCNVector3(0, 0.8525, 6.0)
        cameraNode.look(at: SCNVector3(0, 0.8525, 0), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
    case .side:
        cameraNode.position = SCNVector3(6.0, 0.8525, 0)
        cameraNode.eulerAngles.y = .pi / 2
    case .back:
        cameraNode.position = SCNVector3(0, 0.8525, -6.0)
        cameraNode.eulerAngles.y = .pi
    }
    scene.rootNode.addChildNode(cameraNode)
    return (scene, cameraNode)
}

private func render(shot: Shot, modelURL: URL, output: URL) {
    let background = color(shot.isDark ? Palette.darkBackground : Palette.lightBackground)
    let (scene, camera) = buildScene(modelURL: modelURL, shot: shot, background: background)
    guard let device = MTLCreateSystemDefaultDevice() else {
        fatalError("Metal is unavailable")
    }
    let renderer = SCNRenderer(device: device, options: nil)
    renderer.scene = scene
    renderer.pointOfView = camera
    renderer.autoenablesDefaultLighting = false
    let image = renderer.snapshot(
        atTime: 0,
        with: CGSize(width: 768, height: 768),
        antialiasingMode: .multisampling4X
    )
    guard let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Could not encode \(output.lastPathComponent)")
    }
    try! png.write(to: output)
}

private func html(referenceDirectory: URL, outputDirectory: URL) -> String {
    func fileURL(_ url: URL) -> String { url.path }
    let references = [
        ("正面", referenceDirectory.appendingPathComponent("turnaround/front-v01.png")),
        ("主视觉 3/4", referenceDirectory.appendingPathComponent("hero/hero-v05.png")),
        ("右侧", referenceDirectory.appendingPathComponent("turnaround/side-v02.png")),
        ("背面", referenceDirectory.appendingPathComponent("turnaround/back-v01.png")),
    ]
    for (_, url) in references {
        guard FileManager.default.fileExists(atPath: url.path) else {
            fatalError("Missing approved reference: \(url.path)")
        }
    }
    let lightShots = [
        ("正面", "3d-front-light.png"),
        ("3/4", "3d-hero-light.png"),
        ("右侧", "3d-side-light.png"),
        ("背面", "3d-back-light.png"),
    ]
    let darkShots = [
        ("暗色 3/4", "3d-hero-dark.png"),
        ("暗色正面", "3d-front-dark.png"),
    ]

    func cards(_ items: [(String, String)], dark: Bool = false) -> String {
        items.map { title, source in
            """
            <figure class="card\(dark ? " dark-card" : "")">
              <img src="\(source)" alt="\(title)">
              <figcaption>\(title)</figcaption>
            </figure>
            """
        }.joined(separator: "\n")
    }

    let referenceCards = cards(references.map { ($0.0, fileURL($0.1)) })
    let lightCards = cards(lightShots.map { ($0.0, fileURL(outputDirectory.appendingPathComponent($0.1))) })
    let darkCards = cards(darkShots.map { ($0.0, fileURL(outputDirectory.appendingPathComponent($0.1))) }, dark: true)

    return """
    <!doctype html>
    <html lang="zh-CN">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <title>Fizzmallow · Phase 1.5 Alignment</title>
      <style>
        :root { color-scheme: dark; --ink:#f4efe8; --muted:#a9a4a0; --line:#343438; --violet:#6438ff; }
        * { box-sizing: border-box; }
        body { margin:0; padding:48px; background:#121214; color:var(--ink);
          font-family:-apple-system,BlinkMacSystemFont,"SF Pro Display","PingFang SC",sans-serif; }
        header { max-width:1320px; margin:0 auto 42px; }
        .eyebrow { color:var(--violet); font-size:12px; font-weight:700; letter-spacing:.18em; text-transform:uppercase; }
        h1 { margin:12px 0 10px; font-size:clamp(28px,4vw,54px); letter-spacing:-.04em; line-height:1.02; }
        .lede { max-width:820px; margin:0; color:var(--muted); font-size:15px; line-height:1.7; }
        .spec { display:flex; flex-wrap:wrap; gap:10px; margin-top:22px; }
        .chip { padding:7px 11px; border:1px solid var(--line); border-radius:999px; color:#d9d4ce; font-size:12px; }
        .chip strong { color:#fff; font-weight:600; }
        main { max-width:1320px; margin:0 auto; display:grid; gap:48px; }
        section { display:grid; gap:16px; }
        .section-head { display:flex; align-items:baseline; justify-content:space-between; gap:20px; border-bottom:1px solid var(--line); padding-bottom:12px; }
        h2 { margin:0; font-size:16px; letter-spacing:.02em; }
        .section-head p { margin:0; color:var(--muted); font-size:12px; }
        .row { display:grid; gap:14px; }
        .four { grid-template-columns:repeat(4,minmax(0,1fr)); }
        .two { grid-template-columns:repeat(2,minmax(0,1fr)); max-width:900px; }
        .card { margin:0; overflow:hidden; border:1px solid var(--line); border-radius:18px; background:#1d1d20; }
        .card img { display:block; width:100%; aspect-ratio:1/1; object-fit:contain; }
        .card figcaption { padding:11px 14px 12px; color:var(--muted); font-size:12px; }
        .dark-card { background:#1e1f22; }
        footer { max-width:1320px; margin:44px auto 0; padding-top:18px; border-top:1px solid var(--line);
          color:var(--muted); font-size:11px; line-height:1.7; }
        @media (max-width:900px) { body { padding:28px 18px; } .four { grid-template-columns:repeat(2,minmax(0,1fr)); } }
        @media (max-width:560px) { .four, .two { grid-template-columns:1fr; } }
      </style>
    </head>
    <body>
      <header>
        <div class="eyebrow">FizzDeck · Phase 1.5</div>
        <h1>Fizzmallow 3D 造型与视觉对齐</h1>
        <p class="lede">真实 USDZ 经 SceneKit 离屏渲染。首行是批准身份参考，第二行检查正面、三分之四、右侧与背面，第三行检查深灰背景下的轮廓光和暖白面窗。</p>
        <div class="spec">
          <span class="chip"><strong>机身</strong> 1.32 × 1.02 × 0.78</span>
          <span class="chip"><strong>总高</strong> 1.70</span>
          <span class="chip"><strong>面窗</strong> 0.90 × 0.62</span>
          <span class="chip"><strong>紫环</strong> #6438FF</span>
          <span class="chip"><strong>眼睛</strong> 42 × 108 · spacing 92</span>
        </div>
      </header>
      <main>
        <section>
          <div class="section-head"><h2>01 · IP 身份参考</h2><p>approved hero-v05 · turnaround v01/v02</p></div>
          <div class="row four">
        \(referenceCards)
          </div>
        </section>
        <section>
          <div class="section-head"><h2>02 · Phase 1.5 SceneKit · 浅色模式</h2><p>background #FAF7F2</p></div>
          <div class="row four">
        \(lightCards)
          </div>
        </section>
        <section>
          <div class="section-head"><h2>03 · Phase 1.5 SceneKit · 暗色模式</h2><p>background #1E1F22 · rim clarity</p></div>
          <div class="row two">
        \(darkCards)
          </div>
        </section>
      </main>
      <footer>Geometry contract: HeadRoot Y=0 contact · soft rounded chassis · warm-ivory padded visor · matte charcoal shell · violet only at antenna collar · two short paddle arms · two centered feet · no mouth.</footer>
    </body>
    </html>
    """
}

let arguments = CommandLine.arguments
let outputDirectory = URL(
    fileURLWithPath: arguments.count > 1 ? arguments[1] : "/tmp/fizzmallow-phase1",
    isDirectory: true
)
let workspace = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let modelURL = workspace.appendingPathComponent("macos/Resources/DiscoveryScanLogo.usdz")
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

for shot in Shot.allCases {
    render(shot: shot, modelURL: modelURL, output: outputDirectory.appendingPathComponent("\(shot.rawValue).png"))
}

let referenceDirectory = URL(
    fileURLWithPath: "/Users/a003/Projects/ip-projects/fizzdeck/assets",
    isDirectory: true
)
let htmlURL = outputDirectory.appendingPathComponent("phase1-alignment.html")
try html(referenceDirectory: referenceDirectory, outputDirectory: outputDirectory)
    .write(to: htmlURL, atomically: true, encoding: .utf8)

for shot in Shot.allCases {
    let url = outputDirectory.appendingPathComponent("\(shot.rawValue).png")
    let size = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
    print("\(url.lastPathComponent): \(size) bytes")
}
print("HTML: \(htmlURL.path)")

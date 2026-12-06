#!/usr/bin/env swift

import AppKit
import Foundation
import SceneKit

private enum FizzmallowMetrics {
    static let bodyWidth: CGFloat = 1.32
    static let bodyHeight: CGFloat = 1.02
    static let bodyBottom: CGFloat = 0.12
    static let bodyFrontDepth: CGFloat = 0.36
    static let bodyBackDepth: CGFloat = 0.42
    static let bodyCenterY = bodyBottom + bodyHeight / 2

    static let screenWidth: CGFloat = 0.90
    static let screenHeight: CGFloat = 0.62
    static let screenCenterY: CGFloat = 0.65
    static let screenDepth: CGFloat = 0.12
    static let screenZ: CGFloat = 0.355

    static let collarRadius: CGFloat = 0.175
    static let collarHeight: CGFloat = 0.088
    static let stemRadius: CGFloat = 0.078
    static let stemHeight: CGFloat = 0.19
    static let orbRadius: CGFloat = 0.225

    static let armRadiusX: CGFloat = 0.145
    static let armRadiusY: CGFloat = 0.205
    static let armRadiusZ: CGFloat = 0.140
    static let armPivotX: CGFloat = 0.605
    static let armPivotY: CGFloat = 0.49
    static let armDrop: CGFloat = 0.12
    static let armAngle: CGFloat = 22 * .pi / 180

    static let footWidth: CGFloat = 0.36
    static let footHeight: CGFloat = 0.16
    static let footLength: CGFloat = 0.29
    static let footX: CGFloat = 0.32
    static let footZ: CGFloat = 0.025
}

private enum Palette {
    static let shell: UInt32 = 0x1B1C20
    static let screen: UInt32 = 0xEFE1CA
    static let bezel: UInt32 = 0x1B1C20
    static let collar: UInt32 = 0x6438FF
}

private func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

private func matteMaterial(_ hex: UInt32, roughness: CGFloat) -> SCNMaterial {
    let material = SCNMaterial()
    material.name = String(format: "Matte-%06X", hex)
    material.lightingModel = .physicallyBased
    material.diffuse.contents = color(hex)
    material.roughness.contents = NSNumber(value: Double(roughness))
    material.metalness.contents = NSNumber(value: 0)
    material.clearCoat.contents = NSNumber(value: 0)
    material.transparency = 1
    return material
}

private func node(_ name: String, geometry: SCNGeometry? = nil, position: SCNVector3 = SCNVector3Zero) -> SCNNode {
    let node = SCNNode()
    node.name = name
    node.geometry = geometry
    node.position = position
    return node
}

private func roundedRectangleOutline(
    width: CGFloat,
    height: CGFloat,
    cornerRadius: CGFloat,
    segmentsPerCorner: Int = 16
) -> [CGPoint] {
    let radius = min(max(cornerRadius, 0), min(width, height) / 2)
    let halfWidth = width / 2
    let halfHeight = height / 2
    let corners: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (halfWidth - radius, halfHeight - radius, 0, .pi / 2),
        (-halfWidth + radius, halfHeight - radius, .pi / 2, .pi),
        (-halfWidth + radius, -halfHeight + radius, .pi, 3 * .pi / 2),
        (halfWidth - radius, -halfHeight + radius, 3 * .pi / 2, 2 * .pi),
    ]
    var points: [CGPoint] = []
    for (centerX, centerY, start, end) in corners {
        for step in 0...segmentsPerCorner {
            let angle = start + (end - start) * CGFloat(step) / CGFloat(segmentsPerCorner)
            points.append(CGPoint(x: centerX + radius * cos(angle), y: centerY + radius * sin(angle)))
        }
    }
    return points
}

private func extrudedPlateGeometry(
    width: CGFloat,
    height: CGFloat,
    cornerRadius: CGFloat,
    depth: CGFloat,
    edgeRadius: CGFloat,
    bevelSteps: Int,
    material: SCNMaterial
) -> SCNGeometry {
    let halfDepth = depth / 2
    let bevel = min(edgeRadius, min(width, height) / 2, halfDepth)
    var ringSpecs: [(inset: CGFloat, z: CGFloat)] = []

    for step in 0...bevelSteps {
        let angle = CGFloat(step) / CGFloat(bevelSteps) * .pi / 2
        ringSpecs.append((
            bevel * (1 - sin(angle)),
            halfDepth - bevel * (1 - cos(angle))
        ))
    }
    ringSpecs.append((0, -halfDepth + bevel))
    for step in 1...bevelSteps {
        let angle = CGFloat(step) / CGFloat(bevelSteps) * .pi / 2
        ringSpecs.append((
            bevel * (1 - cos(angle)),
            -halfDepth + bevel * (1 - sin(angle))
        ))
    }

    var vertices: [SCNVector3] = []
    var indices: [UInt32] = []
    var rings: [[UInt32]] = []
    for spec in ringSpecs {
        let insetWidth = max(0.001, width - 2 * spec.inset)
        let insetHeight = max(0.001, height - 2 * spec.inset)
        let insetRadius = max(0, cornerRadius - spec.inset)
        let outline = roundedRectangleOutline(
            width: insetWidth,
            height: insetHeight,
            cornerRadius: insetRadius
        )
        var ring: [UInt32] = []
        for point in outline {
            ring.append(UInt32(vertices.count))
            vertices.append(SCNVector3(Float(point.x), Float(point.y), Float(spec.z)))
        }
        rings.append(ring)
    }

    guard let frontRing = rings.first, let backRing = rings.last else {
        fatalError("Plate requires rings")
    }
    let frontCenter = UInt32(vertices.count)
    vertices.append(SCNVector3(0, 0, Float(halfDepth)))
    let backCenter = UInt32(vertices.count)
    vertices.append(SCNVector3(0, 0, Float(-halfDepth)))
    for index in 0..<frontRing.count {
        let next = (index + 1) % frontRing.count
        indices.append(contentsOf: [frontCenter, frontRing[index], frontRing[next]])
        indices.append(contentsOf: [backCenter, backRing[next], backRing[index]])
    }
    for ringIndex in 0..<(rings.count - 1) {
        let lower = rings[ringIndex]
        let upper = rings[ringIndex + 1]
        for index in 0..<lower.count {
            let next = (index + 1) % lower.count
            indices.append(contentsOf: [
                lower[index], lower[next], upper[index],
                lower[next], upper[next], upper[index],
            ])
        }
    }

    var triangleNormals: [SCNVector3] = []
    triangleNormals.reserveCapacity(indices.count / 3)
    for triangleStart in stride(from: 0, to: indices.count, by: 3) {
        let a = vertices[Int(indices[triangleStart])]
        let b = vertices[Int(indices[triangleStart + 1])]
        let c = vertices[Int(indices[triangleStart + 2])]
        let ab = SCNVector3(b.x - a.x, b.y - a.y, b.z - a.z)
        let ac = SCNVector3(c.x - a.x, c.y - a.y, c.z - a.z)
        var normal = SCNVector3(
            ab.y * ac.z - ab.z * ac.y,
            ab.z * ac.x - ab.x * ac.z,
            ab.x * ac.y - ab.y * ac.x
        )
        let center = SCNVector3((a.x + b.x + c.x) / 3, (a.y + b.y + c.y) / 3, (a.z + b.z + c.z) / 3)
        if normal.x * center.x + normal.y * center.y + normal.z * center.z < 0 {
            indices.swapAt(triangleStart + 1, triangleStart + 2)
            normal = SCNVector3(-normal.x, -normal.y, -normal.z)
        }
        triangleNormals.append(normal)
    }

    var accumulated = Array(repeating: SCNVector3Zero, count: vertices.count)
    for triangle in 0..<(indices.count / 3) {
        let normal = triangleNormals[triangle]
        for offset in 0..<3 {
            let vertexIndex = Int(indices[triangle * 3 + offset])
            accumulated[vertexIndex].x += normal.x
            accumulated[vertexIndex].y += normal.y
            accumulated[vertexIndex].z += normal.z
        }
    }
    let normals = accumulated.map { normal -> SCNVector3 in
        let length = sqrt(normal.x * normal.x + normal.y * normal.y + normal.z * normal.z)
        guard length > 0 else { return SCNVector3(0, 0, 1) }
        return SCNVector3(normal.x / length, normal.y / length, normal.z / length)
    }

    let geometry = SCNGeometry(
        sources: [
            SCNGeometrySource(vertices: vertices),
            SCNGeometrySource(normals: normals),
        ],
        elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
    )
    geometry.materials = [material]
    return geometry
}

private func signedPower(_ value: CGFloat, _ exponent: CGFloat) -> CGFloat {
    guard value != 0 else { return 0 }
    return copysign(pow(abs(value), exponent), value)
}

/// A high-resolution superellipsoid rounded cuboid. The back receives a little
/// more depth than the front, giving the chassis its soft molded silhouette.
private func chassisGeometry(material: SCNMaterial) -> SCNGeometry {
    let latitudeSegments = 56
    let longitudeSegments = 112
    let latitudeExponent: CGFloat = 0.44
    let longitudeExponent: CGFloat = 0.42

    var vertices: [SCNVector3] = []
    var indices: [UInt32] = []
    var rings: [[UInt32]] = []

    for latitudeIndex in 1..<latitudeSegments {
        let latitude = -CGFloat.pi / 2
            + CGFloat.pi * CGFloat(latitudeIndex) / CGFloat(latitudeSegments)
        let latitudeScale = signedPower(cos(latitude), latitudeExponent)
        let y = FizzmallowMetrics.bodyHeight / 2 * signedPower(sin(latitude), latitudeExponent)
        var ring: [UInt32] = []
        ring.reserveCapacity(longitudeSegments)

        for longitudeIndex in 0..<longitudeSegments {
            let longitude = -CGFloat.pi
                + 2 * CGFloat.pi * CGFloat(longitudeIndex) / CGFloat(longitudeSegments)
            let x = FizzmallowMetrics.bodyWidth / 2
                * latitudeScale
                * signedPower(cos(longitude), longitudeExponent)
            let shapedZ = latitudeScale * signedPower(sin(longitude), longitudeExponent)
            let z = shapedZ >= 0
                ? FizzmallowMetrics.bodyFrontDepth * shapedZ
                : FizzmallowMetrics.bodyBackDepth * shapedZ
            ring.append(UInt32(vertices.count))
            vertices.append(SCNVector3(Float(x), Float(y), Float(z)))
        }
        rings.append(ring)
    }

    let bottomIndex = UInt32(vertices.count)
    vertices.append(SCNVector3(0, Float(-FizzmallowMetrics.bodyHeight / 2), 0))
    let topIndex = UInt32(vertices.count)
    vertices.append(SCNVector3(0, Float(FizzmallowMetrics.bodyHeight / 2), 0))

    guard let firstRing = rings.first, let lastRing = rings.last else {
        fatalError("Chassis requires latitude rings")
    }
    for longitudeIndex in 0..<longitudeSegments {
        let next = (longitudeIndex + 1) % longitudeSegments
        indices.append(contentsOf: [bottomIndex, firstRing[next], firstRing[longitudeIndex]])
        indices.append(contentsOf: [topIndex, lastRing[longitudeIndex], lastRing[next]])
    }

    for ringIndex in 0..<(rings.count - 1) {
        let lower = rings[ringIndex]
        let upper = rings[ringIndex + 1]
        for longitudeIndex in 0..<longitudeSegments {
            let next = (longitudeIndex + 1) % longitudeSegments
            indices.append(contentsOf: [
                lower[longitudeIndex], lower[next], upper[longitudeIndex],
                lower[next], upper[next], upper[longitudeIndex],
            ])
        }
    }

    var triangleNormals: [SCNVector3] = []
    triangleNormals.reserveCapacity(indices.count / 3)
    for triangleStart in stride(from: 0, to: indices.count, by: 3) {
        let a = vertices[Int(indices[triangleStart])]
        let b = vertices[Int(indices[triangleStart + 1])]
        let c = vertices[Int(indices[triangleStart + 2])]
        let ab = SCNVector3(b.x - a.x, b.y - a.y, b.z - a.z)
        let ac = SCNVector3(c.x - a.x, c.y - a.y, c.z - a.z)
        var normal = SCNVector3(
            ab.y * ac.z - ab.z * ac.y,
            ab.z * ac.x - ab.x * ac.z,
            ab.x * ac.y - ab.y * ac.x
        )
        let center = SCNVector3((a.x + b.x + c.x) / 3, (a.y + b.y + c.y) / 3, (a.z + b.z + c.z) / 3)
        if normal.x * center.x + normal.y * center.y + normal.z * center.z < 0 {
            indices.swapAt(triangleStart + 1, triangleStart + 2)
            normal = SCNVector3(-normal.x, -normal.y, -normal.z)
        }
        triangleNormals.append(normal)
    }

    var accumulated = Array(repeating: SCNVector3Zero, count: vertices.count)
    for triangle in 0..<(indices.count / 3) {
        let normal = triangleNormals[triangle]
        for offset in 0..<3 {
            let vertexIndex = Int(indices[triangle * 3 + offset])
            accumulated[vertexIndex].x += normal.x
            accumulated[vertexIndex].y += normal.y
            accumulated[vertexIndex].z += normal.z
        }
    }
    let normals = accumulated.map { normal -> SCNVector3 in
        let length = sqrt(normal.x * normal.x + normal.y * normal.y + normal.z * normal.z)
        guard length > 0 else { return SCNVector3(0, 1, 0) }
        return SCNVector3(normal.x / length, normal.y / length, normal.z / length)
    }

    let geometry = SCNGeometry(
        sources: [
            SCNGeometrySource(vertices: vertices),
            SCNGeometrySource(normals: normals),
        ],
        elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)]
    )
    geometry.materials = [material]
    geometry.name = "ChassisMesh"
    return geometry
}

private func makeScene() -> (SCNScene, SCNNode) {
    let scene = SCNScene()
    let headRoot = node("HeadRoot")
    scene.rootNode.addChildNode(headRoot)

    let shell = matteMaterial(Palette.shell, roughness: 0.98)
    let screen = matteMaterial(Palette.screen, roughness: 0.86)
    let bezel = matteMaterial(Palette.bezel, roughness: 0.98)
    let collar = matteMaterial(Palette.collar, roughness: 0.72)

    let chassis = node(
        "Chassis",
        geometry: chassisGeometry(material: shell),
        position: SCNVector3(0, Float(FizzmallowMetrics.bodyCenterY), 0)
    )
    headRoot.addChildNode(chassis)

    let bezelShape = extrudedPlateGeometry(
        width: 0.93,
        height: 0.65,
        cornerRadius: 0.21,
        depth: 0.06,
        edgeRadius: 0.012,
        bevelSteps: 6,
        material: bezel
    )
    headRoot.addChildNode(node(
        "VisorBezel",
        geometry: bezelShape,
        position: SCNVector3(0, Float(FizzmallowMetrics.screenCenterY), 0.335)
    ))

    let screenShape = extrudedPlateGeometry(
        width: FizzmallowMetrics.screenWidth,
        height: FizzmallowMetrics.screenHeight,
        cornerRadius: 0.20,
        depth: FizzmallowMetrics.screenDepth,
        edgeRadius: 0.048,
        bevelSteps: 8,
        material: screen
    )
    headRoot.addChildNode(node(
        "VisorScreen",
        geometry: screenShape,
        position: SCNVector3(0, Float(FizzmallowMetrics.screenCenterY), Float(FizzmallowMetrics.screenZ))
    ))

    let antennaRoot = node(
        "AntennaRoot",
        position: SCNVector3(0, Float(FizzmallowMetrics.bodyBottom + FizzmallowMetrics.bodyHeight - 0.015), 0)
    )
    headRoot.addChildNode(antennaRoot)

    let collarGeometry = extrudedPlateGeometry(
        width: FizzmallowMetrics.collarRadius * 2,
        height: FizzmallowMetrics.collarRadius * 2,
        cornerRadius: FizzmallowMetrics.collarRadius,
        depth: FizzmallowMetrics.collarHeight,
        edgeRadius: 0.036,
        bevelSteps: 6,
        material: collar
    )
    let collarNode = node(
        "AntennaCollar",
        geometry: collarGeometry,
        position: SCNVector3(0, Float(FizzmallowMetrics.collarHeight / 2), 0)
    )
    collarNode.eulerAngles.x = .pi / 2
    antennaRoot.addChildNode(collarNode)

    let stemGeometry = extrudedPlateGeometry(
        width: FizzmallowMetrics.stemRadius * 2,
        height: FizzmallowMetrics.stemRadius * 2,
        cornerRadius: FizzmallowMetrics.stemRadius,
        depth: FizzmallowMetrics.stemHeight,
        edgeRadius: 0.006,
        bevelSteps: 4,
        material: shell
    )
    let stemNode = node(
        "AntennaStem",
        geometry: stemGeometry,
        position: SCNVector3(0, Float(0.11), 0)
    )
    stemNode.eulerAngles.x = .pi / 2
    antennaRoot.addChildNode(stemNode)

    let orbGeometry = SCNSphere(radius: FizzmallowMetrics.orbRadius)
    orbGeometry.segmentCount = 64
    orbGeometry.materials = [shell]
    antennaRoot.addChildNode(node(
        "AntennaOrb",
        geometry: orbGeometry,
        position: SCNVector3(0, Float(0.35), 0)
    ))

    let armGeometry = SCNSphere(radius: 1)
    armGeometry.segmentCount = 32
    armGeometry.materials = [shell]

    func addArm(side: CGFloat, name: String, pivotName: String) {
        let pivot = node(
            pivotName,
            position: SCNVector3(
                Float(FizzmallowMetrics.armPivotX * side),
                Float(FizzmallowMetrics.armPivotY),
                0.015
            )
        )
        pivot.eulerAngles.z = FizzmallowMetrics.armAngle * side
        let arm = node(
            name,
            geometry: armGeometry,
            position: SCNVector3(0, Float(-FizzmallowMetrics.armDrop), 0)
        )
        arm.scale = SCNVector3(
            Float(FizzmallowMetrics.armRadiusX),
            Float(FizzmallowMetrics.armRadiusY),
            Float(FizzmallowMetrics.armRadiusZ)
        )
        pivot.addChildNode(arm)
        headRoot.addChildNode(pivot)
    }
    addArm(side: -1, name: "LeftArm", pivotName: "LeftArmPivot")
    addArm(side: 1, name: "RightArm", pivotName: "RightArmPivot")

    let footGeometry = SCNBox(
        width: FizzmallowMetrics.footWidth,
        height: FizzmallowMetrics.footHeight,
        length: FizzmallowMetrics.footLength,
        chamferRadius: 0.075
    )
    footGeometry.chamferSegmentCount = 18
    footGeometry.materials = [shell]
    for (name, x) in [("LeftFoot", -FizzmallowMetrics.footX), ("RightFoot", FizzmallowMetrics.footX)] {
        headRoot.addChildNode(node(
            name,
            geometry: footGeometry.copy() as? SCNGeometry,
            position: SCNVector3(Float(x), Float(FizzmallowMetrics.footHeight / 2), Float(FizzmallowMetrics.footZ))
        ))
    }

    return (scene, headRoot)
}

private func run(_ executable: String, _ arguments: [String]) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    let stdout = Pipe()
    let stderr = Pipe()
    process.standardOutput = stdout
    process.standardError = stderr
    try process.run()
    process.waitUntilExit()
    let output = String(data: stdout.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    let error = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    guard process.terminationStatus == 0 else {
        throw NSError(
            domain: "FizzmallowUSDZ",
            code: Int(process.terminationStatus),
            userInfo: [NSLocalizedDescriptionKey: "\(executable) failed\n\(output)\(error)"]
        )
    }
    return output + error
}

/// SceneKit's exporter omits the MaterialBindingAPI metadata that its own
/// material subsets require. Flatten the generated stage and add that metadata
/// before packaging the final USDZ, so usdchecker validates cleanly.
private func makeUSDSafe(source: URL, destinationUSDA: URL) throws {
    let text = try String(contentsOf: source, encoding: .utf8)
    var lines: [String] = []
    var waitingForMeshBody = false

    for rawLine in text.components(separatedBy: "\n") {
        let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
        let indent = String(rawLine.prefix { $0 == " " || $0 == "\t" })
        let isMesh = trimmed.hasPrefix("def Mesh \"")
        let isSubset = trimmed.hasPrefix("def GeomSubset \"")
        if isMesh || isSubset {
            lines.append(rawLine)
            lines.append("\(indent)(")
            lines.append("\(indent)    prepend apiSchemas = [\"MaterialBindingAPI\"]")
            lines.append("\(indent))")
            waitingForMeshBody = isMesh
            continue
        }
        if waitingForMeshBody && trimmed == "{" {
            lines.append(rawLine)
            lines.append("\(indent)    uniform token subsetFamily:materialBind:familyType = \"nonOverlapping\"")
            waitingForMeshBody = false
            continue
        }
        if trimmed == "float inputs:occlusion = 1" {
            continue
        }
        lines.append(rawLine)
    }
    try (lines.joined(separator: "\n") + "\n").write(to: destinationUSDA, atomically: true, encoding: .utf8)
}

let arguments = CommandLine.arguments
let workspace = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let defaultOutput = workspace.appendingPathComponent("macos/Resources/DiscoveryScanLogo.usdz")
let output = arguments.count > 1 ? URL(fileURLWithPath: arguments[1]) : defaultOutput
try FileManager.default.createDirectory(
    at: output.deletingLastPathComponent(),
    withIntermediateDirectories: true
)

let (scene, headRoot) = makeScene()
let bounds = headRoot.boundingBox
let height = bounds.max.y - bounds.min.y
let width = bounds.max.x - bounds.min.x
let depth = bounds.max.z - bounds.min.z

guard abs(bounds.min.y) < 0.001 else {
    fatalError("HeadRoot must contact Y=0; got \(bounds.min.y)")
}
guard (1.64...1.72).contains(height) else {
    fatalError("Fizzmallow height \(height) is outside the locked range")
}

let work = FileManager.default.temporaryDirectory.appendingPathComponent("fizzmallow-usdz-\(UUID().uuidString)")
try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: work) }

let rawUSDA = work.appendingPathComponent("raw.usda")
let safeUSDA = work.appendingPathComponent("safe.usda")
let safeUSDC = work.appendingPathComponent("safe.usdc")
let rawUSDZ = work.appendingPathComponent("raw.usdz")
scene.rootNode.name = "FizzmallowScene"
guard scene.write(to: rawUSDZ, options: nil, delegate: nil, progressHandler: nil) else {
    fatalError("SceneKit could not export \(rawUSDZ.path)")
}

_ = try run("/usr/bin/usdcat", [rawUSDZ.path, "-o", rawUSDA.path])
try makeUSDSafe(source: rawUSDA, destinationUSDA: safeUSDA)
_ = try run("/usr/bin/usdcat", [safeUSDA.path, "-o", safeUSDC.path])
try? FileManager.default.removeItem(at: output)
_ = try run("/usr/bin/usdzip", [output.path, safeUSDC.path])
_ = try run("/usr/bin/usdchecker", [output.path])

let reloaded = try SCNScene(url: output, options: nil)
guard let reloadedHead = reloaded.rootNode.childNode(withName: "HeadRoot", recursively: true) else {
    fatalError("Exported USDZ cannot be reopened with a HeadRoot node")
}
let attributes = try FileManager.default.attributesOfItem(atPath: output.path)
let size = attributes[.size] as? NSNumber ?? 0
print(String(format: "USDZ: %@", output.path))
print(String(format: "Bounds: width %.3f  height %.3f  depth %.3f  minY %.4f",
             width, height, depth, bounds.min.y))
print(String(format: "Reload: minY %.4f  scale (%.1f, %.1f, %.1f)",
             reloadedHead.boundingBox.min.y, reloadedHead.scale.x, reloadedHead.scale.y, reloadedHead.scale.z))
print(String(format: "File size: %.1f KB", size.doubleValue / 1024))

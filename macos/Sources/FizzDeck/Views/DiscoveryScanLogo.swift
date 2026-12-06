import AppKit
import Foundation
import SwiftUI

struct DiscoveryScanLogo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var controlActiveState

    @State private var blink: CGFloat = 1
    @State private var foundBeat = false
    @State private var delighted = false
    @State private var tapSequence = 0
    @State private var pulseSequence = 0

    let size: CGFloat
    let expression: DiscoveryMascotExpression
    let scanPulseID: UUID?
    let foundAt: ContinuousClock.Instant?
    let gazeX: Double
    let gazeY: Double
    var celebrating: Bool = false
    var onTap: (() -> Void)? = nil

    private var renderedExpression: DiscoveryMascotExpression {
        if celebrating { return .celebrating }
        if delighted { return .delighted }
        return expression
    }

    private var happyEyes: Bool {
        foundBeat || delighted || celebrating
            || expression == .found || expression == .delighted || expression == .celebrating
    }

    private var accessibilityValue: String {
        if renderedExpression == .ingesting {
            return FizzL10n.text("正在收纳项目", "Receiving projects")
        }
        if happyEyes {
            return FizzL10n.text("开心", "Delighted")
        }
        return ""
    }

    var body: some View {
        Button(action: tap) {
            FizzAvatarTV(
                size: size,
                expression: renderedExpression,
                gazeX: gazeX,
                gazeY: gazeY,
                blink: reduceMotion ? 1 : blink,
                happyEyes: happyEyes,
                beatSequence: tapSequence + pulseSequence,
                reduceMotion: reduceMotion
            )
            .frame(width: size, height: size)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fizzKeyboardAction(action: tap)
        .fizzQuietFocus(radius: FizzRadius.card)
        .accessibilityLabel("Fizz")
        .accessibilityValue(accessibilityValue)
        .help(FizzL10n.text("点一下 Fizz 看看", "Click Fizz"))
        .task(id: reduceMotion || controlActiveState == .inactive) {
            blink = 1
            guard !reduceMotion, controlActiveState != .inactive else { return }
            do {
                while !Task.isCancelled {
                    try await Task.sleep(for: .milliseconds(Int.random(in: 2800...5200)))
                    withAnimation(.easeIn(duration: 0.07)) { blink = 0.06 }
                    try await Task.sleep(for: .milliseconds(95))
                    withAnimation(.easeOut(duration: 0.09)) { blink = 1 }
                    if Double.random(in: 0..<1) < 0.2 {
                        try await Task.sleep(for: .milliseconds(190))
                        withAnimation(.easeIn(duration: 0.06)) { blink = 0.06 }
                        try await Task.sleep(for: .milliseconds(76))
                        withAnimation(.easeOut(duration: 0.08)) { blink = 1 }
                    }
                }
            } catch {
                return
            }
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
            } catch {
                return
            }
        }
        .task(id: tapSequence) {
            guard tapSequence > 0, !reduceMotion else { return }
            delighted = true
            do {
                try await Task.sleep(for: .milliseconds(1100))
            } catch {
                return
            }
            if !Task.isCancelled { delighted = false }
        }
        .task(id: scanPulseID) {
            guard scanPulseID != nil, !reduceMotion else { return }
            pulseSequence &+= 1
        }
    }

    private func tap() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        tapSequence &+= 1
        onTap?()
    }
}

enum MascotStageLayout {
    /// Avatar Lab's TV body bottom sits at 322 of its 372-unit scene.
    static let contactY: CGFloat = 0.81
}

enum FizzAvatarGeometry {
    static let sceneWidth: CGFloat = 310
    static let sceneHeight: CGFloat = 372
    static let sceneCenter = CGPoint(x: 155, y: 210)
    static let bodyBottom: CGFloat = 322

    static let bodyWidth: CGFloat = 224
    static let bodyHeight: CGFloat = 224
    static let bodyPower: CGFloat = 3.9
    static let bodyDepth: CGFloat = 224
    static let bodyFillet: CGFloat = 28

    static let apertureWidth: CGFloat = 150
    static let apertureHeight: CGFloat = 116
    static let apertureRadius: CGFloat = 28

    static let screenWidth: CGFloat = 136
    static let screenHeight: CGFloat = 102
    static let screenRadius: CGFloat = 22
    static let screenY: CGFloat = -2
    static let screenInset: CGFloat = 16
    static let screenLip: CGFloat = 7

    static let eyeWidth: CGFloat = 24
    static let eyeHeight: CGFloat = 54
    static let eyeGap: CGFloat = 34
    static let eyeY: CGFloat = 0

    static let antennaBaseY: CGFloat = -112
    static let antennaStemHeight: CGFloat = 32
    static let antennaStemWidth: CGFloat = 24
    static let antennaBallRadius: CGFloat = 25
    static let bevelSteps = 12

    static func squircleRing(
        width: CGFloat,
        height: CGFloat,
        power: CGFloat,
        z: CGFloat,
        cx: CGFloat = 0,
        cy: CGFloat = 0,
        segments: Int
    ) -> [FizzPoint3] {
        let count = max(24, segments * 4)
        let halfWidth = width / 2
        let halfHeight = height / 2
        let exponent = 2 / power
        return (0..<count).map { index in
            let angle = CGFloat(index) / CGFloat(count) * .pi * 2
            let cosValue = fizzCos(angle)
            let sinValue = fizzSin(angle)
            return FizzPoint3(
                x: cx + (cosValue < 0 ? -1 : 1) * fizzPow(abs(cosValue), exponent) * halfWidth,
                y: cy + (sinValue < 0 ? -1 : 1) * fizzPow(abs(sinValue), exponent) * halfHeight,
                z: z
            )
        }
    }

    static func roundedRect(
        width: CGFloat,
        height: CGFloat,
        radius: CGFloat,
        z: CGFloat,
        cx: CGFloat = 0,
        cy: CGFloat = 0,
        segments: Int
    ) -> [FizzPoint3] {
        let halfWidth = width / 2
        let halfHeight = height / 2
        let radius = min(radius, halfWidth, halfHeight)
        let corners: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (halfWidth - radius, -halfHeight + radius, -.pi / 2, 0),
            (halfWidth - radius, halfHeight - radius, 0, .pi / 2),
            (-halfWidth + radius, halfHeight - radius, .pi / 2, .pi),
            (-halfWidth + radius, -halfHeight + radius, .pi, .pi * 1.5),
        ]
        var points: [FizzPoint3] = []
        for (centerX, centerY, start, end) in corners {
            for step in 0...segments {
                let angle = start + (end - start) * CGFloat(step) / CGFloat(segments)
                points.append(FizzPoint3(
                    x: cx + centerX + fizzCos(angle) * radius,
                    y: cy + centerY + fizzSin(angle) * radius,
                    z: z
                ))
            }
        }
        return points
    }

    static func bodyRing(inset: CGFloat, z: CGFloat, segments: Int) -> [FizzPoint3] {
        squircleRing(
            width: bodyWidth - inset * 2,
            height: bodyHeight - inset * 2,
            power: bodyPower,
            z: z,
            segments: segments
        )
    }

    static func bodyBevelRings(sideZ: CGFloat, direction: CGFloat, segments: Int) -> [[FizzPoint3]] {
        (0...bevelSteps).map { level in
            let angle = CGFloat(level) / CGFloat(bevelSteps) * .pi / 2
            let inset = bodyFillet * (1 - fizzCos(angle))
            return bodyRing(
                inset: inset,
                z: sideZ + direction * bodyFillet * fizzSin(angle),
                segments: segments
            )
        }
    }

    static func perimeterNormal(_ points: [FizzPoint3], index: Int) -> FizzPoint3 {
        let current = points[index]
        let next = points[(index + 1) % points.count]
        let dx = next.x - current.x
        let dy = next.y - current.y
        let length = max(0.0001, fizzSqrt(dx * dx + dy * dy))
        return FizzPoint3(x: dy / length, y: -dx / length, z: 0)
    }

    static func rotate(_ point: FizzPoint3, pose: FizzAvatarPose) -> FizzPoint3 {
        let yaw = pose.yaw * .pi / 180
        let pitch = pose.pitch * .pi / 180
        let roll = pose.roll * .pi / 180
        let cosYaw = fizzCos(yaw)
        let sinYaw = fizzSin(yaw)
        let cosPitch = fizzCos(pitch)
        let sinPitch = fizzSin(pitch)
        let cosRoll = fizzCos(roll)
        let sinRoll = fizzSin(roll)

        let yAfterPitch = point.y * cosPitch - point.z * sinPitch
        let zAfterPitch = point.y * sinPitch + point.z * cosPitch
        let xAfterYaw = point.x * cosYaw + zAfterPitch * sinYaw
        let zAfterYaw = -point.x * sinYaw + zAfterPitch * cosYaw
        let xAfterRoll = xAfterYaw * cosRoll - yAfterPitch * sinRoll
        let yAfterRoll = xAfterYaw * sinRoll + yAfterPitch * cosRoll
        return FizzPoint3(x: xAfterRoll, y: yAfterRoll, z: zAfterYaw)
    }

    static func project(_ point: FizzPoint3, pose: FizzAvatarPose) -> CGPoint {
        let rotated = rotate(point, pose: pose)
        return CGPoint(
            x: sceneCenter.x + rotated.x * pose.squashX + pose.offsetX,
            y: sceneCenter.y + rotated.y * pose.squashY + pose.lift + pose.offsetY
        )
    }
}

struct FizzPoint3 {
    var x: CGFloat
    var y: CGFloat
    var z: CGFloat
}

struct FizzAvatarPose: Equatable {
    static let baseYaw: CGFloat = -25
    static let basePitch: CGFloat = -12

    var yaw: CGFloat
    var pitch: CGFloat
    var roll: CGFloat
    var offsetX: CGFloat
    var offsetY: CGFloat
    var lift: CGFloat
    var squashX: CGFloat
    var squashY: CGFloat
    var eyeX: CGFloat
    var eyeY: CGFloat
    var eyeOpen: CGFloat
    var eyeWidth: CGFloat
    var blink: CGFloat
    var antenna: CGFloat

    static func target(expression: DiscoveryMascotExpression, gazeX: Double, gazeY: Double) -> FizzAvatarPose {
        let preset = FizzAvatarPreset.forExpression(expression)
        let gazeX = min(1, max(-1, CGFloat(gazeX)))
        let gazeY = min(1, max(-1, CGFloat(gazeY)))
        let yaw = baseYaw + preset.yaw + gazeX * 24
        let pitch = basePitch + preset.pitch - gazeY * 18
        let antenna = preset.antenna
            - (yaw - baseYaw) * 0.26
            - (pitch - basePitch) * 0.17
        return FizzAvatarPose(
            yaw: yaw,
            pitch: pitch,
            roll: preset.roll,
            offsetX: gazeX * 7,
            offsetY: gazeY * 5,
            lift: 0,
            squashX: 1,
            squashY: 1,
            eyeX: preset.eyeX + gazeX * 8,
            eyeY: preset.eyeY + gazeY * 5.5,
            eyeOpen: preset.eyeOpen,
            eyeWidth: preset.eyeWidth,
            blink: 1,
            antenna: antenna
        )
    }
}

struct FizzAvatarPreset {
    var yaw: CGFloat
    var pitch: CGFloat
    var roll: CGFloat
    var eyeX: CGFloat
    var eyeY: CGFloat
    var eyeOpen: CGFloat
    var eyeWidth: CGFloat
    var antenna: CGFloat
    var breathe: CGFloat

    static func forExpression(_ expression: DiscoveryMascotExpression) -> FizzAvatarPreset {
        switch expression {
        case .ready:
            return idle
        case .scanStart, .looking:
            return listening
        case .found, .delighted, .celebrating:
            return success
        case .ingesting:
            return working
        case .empty:
            return waiting
        case .needsAttention:
            return error
        }
    }

    static let idle = FizzAvatarPreset(
        yaw: 0, pitch: 0, roll: 0,
        eyeX: 0, eyeY: 0, eyeOpen: 1, eyeWidth: 1,
        antenna: 0, breathe: 1
    )

    static let listening = FizzAvatarPreset(
        yaw: -3.4, pitch: -2.2, roll: 0,
        eyeX: 2.4, eyeY: -1.2, eyeOpen: 1.06, eyeWidth: 1.02,
        antenna: 4, breathe: 1.15
    )

    static let working = FizzAvatarPreset(
        yaw: 3.2, pitch: 5.4, roll: 0,
        eyeX: -2.2, eyeY: 2.6, eyeOpen: 0.68, eyeWidth: 0.92,
        antenna: -1.8, breathe: 1.65
    )

    static let waiting = FizzAvatarPreset(
        yaw: -2.2, pitch: 2.2, roll: 0,
        eyeX: 1.2, eyeY: 1.2, eyeOpen: 0.54, eyeWidth: 1,
        antenna: 0.8, breathe: 0.7
    )

    static let success = FizzAvatarPreset(
        yaw: 0, pitch: -3.4, roll: 0,
        eyeX: 0, eyeY: -1.2, eyeOpen: 1, eyeWidth: 1,
        antenna: 7, breathe: 1.35
    )

    static let error = FizzAvatarPreset(
        yaw: 0, pitch: 1.2, roll: 0,
        eyeX: 0, eyeY: 0, eyeOpen: 1.16, eyeWidth: 1.12,
        antenna: -6, breathe: 1.2
    )
}

private struct FizzAvatarTV: View {
    let size: CGFloat
    let expression: DiscoveryMascotExpression
    let gazeX: Double
    let gazeY: Double
    let blink: CGFloat
    let happyEyes: Bool
    let beatSequence: Int
    let reduceMotion: Bool

    @State private var pose: FizzAvatarPose
    @State private var tapLift: CGFloat = 0
    @State private var tapSquashX: CGFloat = 1
    @State private var tapSquashY: CGFloat = 1

    init(
        size: CGFloat,
        expression: DiscoveryMascotExpression,
        gazeX: Double,
        gazeY: Double,
        blink: CGFloat,
        happyEyes: Bool,
        beatSequence: Int,
        reduceMotion: Bool
    ) {
        self.size = size
        self.expression = expression
        self.gazeX = gazeX
        self.gazeY = gazeY
        self.blink = blink
        self.happyEyes = happyEyes
        self.beatSequence = beatSequence
        self.reduceMotion = reduceMotion
        _pose = State(initialValue: .target(expression: expression, gazeX: gazeX, gazeY: gazeY))
    }

    var body: some View {
        let sceneScale = size * MascotStageLayout.contactY / FizzAvatarGeometry.bodyBottom
        let sceneSize = CGSize(
            width: FizzAvatarGeometry.sceneWidth * sceneScale,
            height: FizzAvatarGeometry.sceneHeight * sceneScale
        )

        Group {
            if reduceMotion {
                Canvas { context, canvasSize in
                    draw(&context, canvasSize: canvasSize, date: nil)
                }
            } else {
                TimelineView(.animation) { timeline in
                    Canvas { context, canvasSize in
                        draw(&context, canvasSize: canvasSize, date: timeline.date)
                    }
                }
            }
        }
        .frame(width: sceneSize.width, height: sceneSize.height)
        .frame(width: size, height: size, alignment: .top)
        .onAppear { updatePose(animated: false) }
        .onChange(of: expression) { _, _ in updatePose() }
        .onChange(of: gazeX) { _, _ in updatePose() }
        .onChange(of: gazeY) { _, _ in updatePose() }
        .onChange(of: reduceMotion) { _, _ in updatePose(animated: false) }
        .task(id: beatSequence) {
            guard beatSequence > 0, !reduceMotion else { return }
            withAnimation(.spring(response: 0.17, dampingFraction: 0.52)) {
                tapLift = -9
                tapSquashX = 0.95
                tapSquashY = 1.05
            }
            do {
                try await Task.sleep(for: .milliseconds(135))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.52, dampingFraction: 0.64)) {
                tapLift = 0
                tapSquashX = 1
                tapSquashY = 1
            }
        }
    }

    private func updatePose(animated: Bool = true) {
        let target = FizzAvatarPose.target(expression: expression, gazeX: gazeX, gazeY: gazeY)
        guard animated, !reduceMotion else {
            pose = target
            return
        }
        withAnimation(.spring(response: 0.46, dampingFraction: 0.82)) {
            pose = target
        }
    }

    private func draw(_ context: inout GraphicsContext, canvasSize: CGSize, date: Date?) {
        let sceneScale = canvasSize.width / FizzAvatarGeometry.sceneWidth
        context.scaleBy(x: sceneScale, y: sceneScale)
        FizzAvatarRenderer(
            pose: renderPose(at: date),
            happyEyes: happyEyes,
            sceneScale: sceneScale
        ).draw(in: &context)
    }

    private func renderPose(at date: Date?) -> FizzAvatarPose {
        var value = pose
        value.blink = reduceMotion ? 1 : blink
        value.lift += tapLift
        value.squashX *= tapSquashX
        value.squashY *= tapSquashY
        guard !reduceMotion, let date else { return value }

        let preset = FizzAvatarPreset.forExpression(expression)
        let seconds = date.timeIntervalSinceReferenceDate
        let breatheRate: Double = expression == .empty ? 0.8 : 1.45
        let breathe = CGFloat(sin(seconds * breatheRate)) * preset.breathe
        value.lift += breathe * 1.3
        value.squashX *= 1 - breathe * 0.004
        value.squashY *= 1 + breathe * 0.009
        value.antenna += CGFloat(sin(seconds * 1.15)) * 1.1
        return value
    }
}

private struct FizzAvatarRenderer {
    let pose: FizzAvatarPose
    let happyEyes: Bool
    let sceneScale: CGFloat

    func draw(in context: inout GraphicsContext) {
        let frontZ = FizzAvatarGeometry.bodyDepth / 2
        let backZ = -frontZ
        let sideFrontZ = frontZ - FizzAvatarGeometry.bodyFillet
        let sideBackZ = backZ + FizzAvatarGeometry.bodyFillet
        let screenZ = frontZ - FizzAvatarGeometry.screenInset
        let eyeZ = screenZ + 1.6

        let frontSide = FizzAvatarGeometry.squircleRing(
            width: FizzAvatarGeometry.bodyWidth,
            height: FizzAvatarGeometry.bodyHeight,
            power: FizzAvatarGeometry.bodyPower,
            z: sideFrontZ,
            segments: FizzAvatarGeometry.bevelSteps
        )
        let backSide = FizzAvatarGeometry.squircleRing(
            width: FizzAvatarGeometry.bodyWidth,
            height: FizzAvatarGeometry.bodyHeight,
            power: FizzAvatarGeometry.bodyPower,
            z: sideBackZ,
            segments: FizzAvatarGeometry.bevelSteps
        )
        let frontCap = FizzAvatarGeometry.bodyRing(
            inset: FizzAvatarGeometry.bodyFillet,
            z: frontZ,
            segments: FizzAvatarGeometry.bevelSteps
        )
        let backCap = FizzAvatarGeometry.bodyRing(
            inset: FizzAvatarGeometry.bodyFillet,
            z: backZ,
            segments: FizzAvatarGeometry.bevelSteps
        )
        let frontInner = FizzAvatarGeometry.roundedRect(
            width: FizzAvatarGeometry.apertureWidth,
            height: FizzAvatarGeometry.apertureHeight,
            radius: FizzAvatarGeometry.apertureRadius,
            z: frontZ,
            cy: FizzAvatarGeometry.screenY,
            segments: FizzAvatarGeometry.bevelSteps
        )
        let screenWell = FizzAvatarGeometry.roundedRect(
            width: FizzAvatarGeometry.apertureWidth - FizzAvatarGeometry.screenLip * 2,
            height: FizzAvatarGeometry.apertureHeight - FizzAvatarGeometry.screenLip * 2,
            radius: FizzAvatarGeometry.apertureRadius - FizzAvatarGeometry.screenLip,
            z: screenZ,
            cy: FizzAvatarGeometry.screenY,
            segments: FizzAvatarGeometry.bevelSteps
        )
        let screenPanel = FizzAvatarGeometry.roundedRect(
            width: FizzAvatarGeometry.screenWidth,
            height: FizzAvatarGeometry.screenHeight,
            radius: FizzAvatarGeometry.screenRadius,
            z: screenZ + 0.8,
            cy: FizzAvatarGeometry.screenY,
            segments: FizzAvatarGeometry.bevelSteps
        )

        let projectedFrontSide = frontSide.map(project)
        let projectedBackSide = backSide.map(project)
        let projectedFront = frontCap.map(project)
        let projectedBack = backCap.map(project)
        let projectedInner = frontInner.map(project)
        let projectedWell = screenWell.map(project)
        let projectedScreen = screenPanel.map(project)

        context.fill(path(projectedBack), with: .color(FizzAvatarPalette.back))

        let backBevelRings = FizzAvatarGeometry.bodyBevelRings(
            sideZ: sideBackZ,
            direction: -1,
            segments: FizzAvatarGeometry.bevelSteps
        )
        var backStrips: [[CGPoint]] = []
        for level in 0..<FizzAvatarGeometry.bevelSteps {
            let current = backBevelRings[level]
            let next = backBevelRings[level + 1]
            let midAngle = (CGFloat(level) + 0.5) / CGFloat(FizzAvatarGeometry.bevelSteps) * .pi / 2
            let radialWeight = fizzCos(midAngle)
            let zWeight = -fizzSin(midAngle)
            for index in current.indices {
                let nextIndex = (index + 1) % current.count
                let normal2D = FizzAvatarGeometry.perimeterNormal(current, index: index)
                let normal = FizzAvatarGeometry.rotate(
                    FizzPoint3(
                        x: normal2D.x * radialWeight,
                        y: normal2D.y * radialWeight,
                        z: zWeight
                    ),
                    pose: pose
                )
                guard normal.z > 0 else { continue }
                backStrips.append([
                    project(current[index]),
                    project(current[nextIndex]),
                    project(next[nextIndex]),
                    project(next[index]),
                ])
            }
        }
        if !backStrips.isEmpty {
            let stripPath = quadPath(backStrips)
            context.fill(
                stripPath,
                with: objectRadial(
                    FizzAvatarPalette.backBevel,
                    in: stripPath.boundingRect,
                    center: UnitPoint(x: 0.4, y: 0.28),
                    radius: 0.9
                )
            )
        }

        var sides: [[CGPoint]] = []
        var topSides: [[CGPoint]] = []
        for index in frontSide.indices {
            let next = (index + 1) % frontSide.count
            let normal = FizzAvatarGeometry.rotate(
                FizzAvatarGeometry.perimeterNormal(frontSide, index: index),
                pose: pose
            )
            guard normal.z > 0 else { continue }
            let quad = [
                projectedFrontSide[index],
                projectedFrontSide[next],
                projectedBackSide[next],
                projectedBackSide[index],
            ]
            let sourceNormal = FizzAvatarGeometry.perimeterNormal(frontSide, index: index)
            if abs(sourceNormal.y) > abs(sourceNormal.x) {
                topSides.append(quad)
            } else {
                sides.append(quad)
            }
        }
        if !sides.isEmpty {
            context.fill(
                quadPath(sides),
                with: linear(
                    FizzAvatarPalette.side,
                    from: CGPoint(x: 160, y: 62),
                    to: CGPoint(x: 226, y: 286)
                )
            )
        }
        if !topSides.isEmpty {
            context.fill(
                quadPath(topSides),
                with: linear(
                    FizzAvatarPalette.sideTop,
                    from: CGPoint(x: 80, y: 74),
                    to: CGPoint(x: 230, y: 220)
                )
            )
        }

        let bevelRings = FizzAvatarGeometry.bodyBevelRings(
            sideZ: sideFrontZ,
            direction: 1,
            segments: FizzAvatarGeometry.bevelSteps
        )
        var bevelStrips: [[CGPoint]] = []
        for level in 0..<FizzAvatarGeometry.bevelSteps {
            let current = bevelRings[level]
            let next = bevelRings[level + 1]
            let midAngle = (CGFloat(level) + 0.5) / CGFloat(FizzAvatarGeometry.bevelSteps) * .pi / 2
            let radialWeight = fizzCos(midAngle)
            let zWeight = fizzSin(midAngle)
            for index in current.indices {
                let nextIndex = (index + 1) % current.count
                let normal2D = FizzAvatarGeometry.perimeterNormal(current, index: index)
                let normal = FizzAvatarGeometry.rotate(
                    FizzPoint3(
                        x: normal2D.x * radialWeight,
                        y: normal2D.y * radialWeight,
                        z: zWeight
                    ),
                    pose: pose
                )
                guard normal.z > 0 else { continue }
                bevelStrips.append([
                    project(current[index]),
                    project(current[nextIndex]),
                    project(next[nextIndex]),
                    project(next[index]),
                ])
            }
        }
        if !bevelStrips.isEmpty {
            let stripPath = quadPath(bevelStrips)
            context.fill(
                stripPath,
                with: objectRadial(
                    FizzAvatarPalette.bevel,
                    in: stripPath.boundingRect,
                    center: UnitPoint(x: 0.34, y: 0.16),
                    radius: 0.94
                )
            )
        }

        context.fill(path(projectedWell), with: .color(FizzAvatarPalette.inner))
        let screenPath = path(projectedScreen)
        context.fill(
            screenPath,
            with: objectLinear(
                FizzAvatarPalette.screen,
                in: screenPath.boundingRect,
                from: .topLeading,
                to: .bottomTrailing
            )
        )
        context.fill(
            screenPath,
            with: objectLinear(
                FizzAvatarPalette.screenShade,
                in: screenPath.boundingRect,
                from: .top,
                to: .bottom
            )
        )

        var innerWalls: [[CGPoint]] = []
        for index in frontInner.indices {
            let next = (index + 1) % frontInner.count
            innerWalls.append([
                projectedInner[index],
                projectedInner[next],
                projectedWell[next],
                projectedWell[index],
            ])
        }
        context.fill(quadPath(innerWalls), with: .color(FizzAvatarPalette.inner))

        let eyeOpen = max(0.02, pose.eyeOpen)
        let eyeHeight = FizzAvatarGeometry.eyeHeight * eyeOpen * pose.blink
        let eyeWidth = FizzAvatarGeometry.eyeWidth * pose.eyeWidth
        let leftCenter = CGPoint(
            x: -FizzAvatarGeometry.eyeGap + pose.eyeX,
            y: FizzAvatarGeometry.eyeY + pose.eyeY
        )
        let rightCenter = CGPoint(
            x: FizzAvatarGeometry.eyeGap + pose.eyeX,
            y: FizzAvatarGeometry.eyeY + pose.eyeY
        )
        if happyEyes {
            let archHeight = 13 * max(0.12, pose.blink)
            let left = happyPoints(
                cx: leftCenter.x,
                cy: leftCenter.y,
                z: eyeZ,
                width: eyeWidth * 1.05,
                archHeight: archHeight
            ).map(project)
            let right = happyPoints(
                cx: rightCenter.x,
                cy: rightCenter.y,
                z: eyeZ,
                width: eyeWidth * 1.05,
                archHeight: archHeight
            ).map(project)
            let style = StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round)
            context.stroke(path(left, closed: false), with: .color(FizzAvatarPalette.ink), style: style)
            context.stroke(path(right, closed: false), with: .color(FizzAvatarPalette.ink), style: style)
        } else {
            let left = FizzAvatarGeometry.roundedRect(
                width: eyeWidth,
                height: max(1, eyeHeight),
                radius: max(0.5, min(eyeWidth, eyeHeight) / 2),
                z: eyeZ,
                cx: leftCenter.x,
                cy: leftCenter.y,
                segments: FizzAvatarGeometry.bevelSteps
            ).map(project)
            let right = FizzAvatarGeometry.roundedRect(
                width: eyeWidth,
                height: max(1, eyeHeight),
                radius: max(0.5, min(eyeWidth, eyeHeight) / 2),
                z: eyeZ,
                cx: rightCenter.x,
                cy: rightCenter.y,
                segments: FizzAvatarGeometry.bevelSteps
            ).map(project)
            context.fill(path(left), with: .color(FizzAvatarPalette.ink))
            context.fill(path(right), with: .color(FizzAvatarPalette.ink))
        }

        var front = path(projectedFront)
        front.addPath(path(projectedInner))
        context.fill(
            front,
            with: objectLinear(
                FizzAvatarPalette.front,
                in: front.boundingRect,
                from: .topLeading,
                to: .bottomTrailing
            ),
            style: FillStyle(eoFill: true)
        )
        context.stroke(
            path(projectedFront),
            with: .color(FizzAvatarPalette.rim),
            lineWidth: 1.2 / max(sceneScale, 0.001)
        )
        context.stroke(
            path(projectedInner),
            with: .color(FizzAvatarPalette.innerRim),
            lineWidth: 1 / max(sceneScale, 0.001)
        )

        drawAntenna(in: &context)
    }

    private func drawAntenna(in context: inout GraphicsContext) {
        let angle = pose.antenna * .pi / 180
        let base = FizzPoint3(x: 0, y: FizzAvatarGeometry.antennaBaseY, z: 0)
        let top = FizzPoint3(
            x: fizzSin(angle) * FizzAvatarGeometry.antennaStemHeight,
            y: FizzAvatarGeometry.antennaBaseY - fizzCos(angle) * FizzAvatarGeometry.antennaStemHeight,
            z: 0
        )
        let projectedBase = project(base)
        let projectedTop = project(top)
        let stemX = projectedTop.x - projectedBase.x
        let stemY = projectedTop.y - projectedBase.y
        let stemLength = max(0.001, fizzSqrt(stemX * stemX + stemY * stemY))
        let halfStem = FizzAvatarGeometry.antennaStemWidth / 2
        let normalX = -stemY / stemLength * halfStem
        let normalY = stemX / stemLength * halfStem
        let stemQuad = [
            CGPoint(x: projectedBase.x + normalX, y: projectedBase.y + normalY),
            CGPoint(x: projectedTop.x + normalX, y: projectedTop.y + normalY),
            CGPoint(x: projectedTop.x - normalX, y: projectedTop.y - normalY),
            CGPoint(x: projectedBase.x - normalX, y: projectedBase.y - normalY),
        ]

        context.fill(
            Path(ellipseIn: CGRect(
                x: projectedBase.x - halfStem * 1.55,
                y: projectedBase.y - halfStem * 0.52,
                width: halfStem * 3.1,
                height: halfStem * 1.04
            )),
            with: .color(FizzAvatarPalette.collar)
        )
        context.fill(
            Path(ellipseIn: CGRect(
                x: projectedBase.x - halfStem,
                y: projectedBase.y - halfStem,
                width: halfStem * 2,
                height: halfStem * 2
            )),
            with: .color(FizzAvatarPalette.body)
        )
        let stemPath = path(stemQuad)
        context.fill(
            stemPath,
            with: objectLinear(
                FizzAvatarPalette.stem,
                in: stemPath.boundingRect,
                from: UnitPoint(x: 0, y: 0.5),
                to: UnitPoint(x: 1, y: 0.5)
            )
        )

        let directionX = fizzSin(angle)
        let directionY = -fizzCos(angle)
        let ballWorld = FizzPoint3(
            x: top.x + directionX * FizzAvatarGeometry.antennaBallRadius * 0.62,
            y: top.y + directionY * FizzAvatarGeometry.antennaBallRadius * 0.62,
            z: 0
        )
        let ball = project(ballWorld)
        let radius = FizzAvatarGeometry.antennaBallRadius
            * fizzSqrt(max(0.4, pose.squashX * pose.squashY))
        let ballRect = CGRect(
            x: ball.x - radius,
            y: ball.y - radius,
            width: radius * 2,
            height: radius * 2
        )
        context.fill(
            Path(ellipseIn: ballRect),
            with: objectRadial(
                FizzAvatarPalette.ball,
                in: ballRect,
                center: UnitPoint(x: 0.34, y: 0.28),
                radius: 0.78
            )
        )
        context.fill(
            Path(ellipseIn: CGRect(
                x: ball.x - radius * 0.32 - radius * 0.25,
                y: ball.y - radius * 0.34 - radius * 0.25,
                width: radius * 0.5,
                height: radius * 0.5
            )),
            with: .color(FizzAvatarPalette.shine)
        )
    }

    private func project(_ point: FizzPoint3) -> CGPoint {
        FizzAvatarGeometry.project(point, pose: pose)
    }

    private func path(_ points: [CGPoint], closed: Bool = true) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        if closed {
            path.closeSubpath()
        }
        return path
    }

    private func quadPath(_ quads: [[CGPoint]]) -> Path {
        var path = Path()
        for quad in quads where quad.count == 4 {
            path.move(to: quad[0])
            path.addLine(to: quad[1])
            path.addLine(to: quad[2])
            path.addLine(to: quad[3])
            path.closeSubpath()
        }
        return path
    }

    private func happyPoints(
        cx: CGFloat,
        cy: CGFloat,
        z: CGFloat,
        width: CGFloat,
        archHeight: CGFloat
    ) -> [FizzPoint3] {
        (0...14).map { index in
            let t = CGFloat(index) / 14
            return FizzPoint3(
                x: cx - width / 2 + width * t,
                y: cy + archHeight / 2 - fizzSin(.pi * t) * archHeight,
                z: z
            )
        }
    }

    private func linear(
        _ stops: [Gradient.Stop],
        from start: CGPoint,
        to end: CGPoint
    ) -> GraphicsContext.Shading {
        .linearGradient(Gradient(stops: stops), startPoint: start, endPoint: end)
    }

    private func objectLinear(
        _ stops: [Gradient.Stop],
        in rect: CGRect,
        from start: UnitPoint,
        to end: UnitPoint
    ) -> GraphicsContext.Shading {
        linear(
            stops,
            from: CGPoint(
                x: rect.minX + rect.width * start.x,
                y: rect.minY + rect.height * start.y
            ),
            to: CGPoint(
                x: rect.minX + rect.width * end.x,
                y: rect.minY + rect.height * end.y
            )
        )
    }

    private func objectRadial(
        _ stops: [Gradient.Stop],
        in rect: CGRect,
        center: UnitPoint,
        radius: CGFloat
    ) -> GraphicsContext.Shading {
        .radialGradient(
            Gradient(stops: stops),
            center: CGPoint(
                x: rect.minX + rect.width * center.x,
                y: rect.minY + rect.height * center.y
            ),
            startRadius: 0,
            endRadius: max(rect.width, rect.height) * radius
        )
    }
}

private enum FizzAvatarPalette {
    static let back = FizzAvatarTheme.avatarBack
    static let body = FizzAvatarTheme.avatarBody
    static let inner = FizzAvatarTheme.avatarInner
    static let ink = FizzAvatarTheme.avatarInk
    static let rim = FizzAvatarTheme.avatarRim
    static let innerRim = FizzAvatarTheme.avatarInnerRim
    static let shine = FizzAvatarTheme.avatarShine
    static let collar = FizzAvatarTheme.avatarCollar

    static let side = [
        Gradient.Stop(color: FizzAvatarTheme.avatarSideHi, location: 0),
        Gradient.Stop(color: FizzAvatarTheme.avatarSideMid, location: 0.42),
        Gradient.Stop(color: FizzAvatarTheme.avatarSideLo, location: 1),
    ]
    static let sideTop = [
        Gradient.Stop(color: FizzAvatarTheme.avatarSideTopHi, location: 0),
        Gradient.Stop(color: FizzAvatarTheme.avatarSideTopMid, location: 0.5),
        Gradient.Stop(color: FizzAvatarTheme.avatarSideTopLo, location: 1),
    ]
    static let bevel = [
        Gradient.Stop(color: FizzAvatarTheme.avatarBevelHi, location: 0),
        Gradient.Stop(color: FizzAvatarTheme.avatarBevelMid, location: 0.52),
        Gradient.Stop(color: FizzAvatarTheme.avatarBevelLo, location: 1),
    ]
    static let backBevel = [
        Gradient.Stop(color: FizzAvatarTheme.avatarBackBevelHi, location: 0),
        Gradient.Stop(color: FizzAvatarTheme.avatarBackBevelMid, location: 0.58),
        Gradient.Stop(color: FizzAvatarTheme.avatarBackBevelLo, location: 1),
    ]
    static let front = [
        Gradient.Stop(color: FizzAvatarTheme.avatarFrontHi, location: 0),
        Gradient.Stop(color: FizzAvatarTheme.avatarFrontMid, location: 0.58),
        Gradient.Stop(color: FizzAvatarTheme.avatarFrontLo, location: 1),
    ]
    static let screen = [
        Gradient.Stop(color: FizzAvatarTheme.avatarScreenHi, location: 0),
        Gradient.Stop(color: FizzAvatarTheme.avatarScreenMid, location: 0.6),
        Gradient.Stop(color: FizzAvatarTheme.avatarScreenLo, location: 1),
    ]
    static let screenShade = [
        Gradient.Stop(color: FizzAvatarTheme.avatarShadeTop, location: 0),
        Gradient.Stop(color: FizzAvatarTheme.avatarShadeMid, location: 0.52),
        Gradient.Stop(color: FizzAvatarTheme.avatarShadeBottom, location: 1),
    ]
    static let stem = [
        Gradient.Stop(color: FizzAvatarTheme.avatarStemHi, location: 0.08),
        Gradient.Stop(color: FizzAvatarTheme.avatarStemMid, location: 0.48),
        Gradient.Stop(color: FizzAvatarTheme.avatarStemLo, location: 1),
    ]
    static let ball = [
        Gradient.Stop(color: FizzAvatarTheme.avatarBallHi, location: 0),
        Gradient.Stop(color: FizzAvatarTheme.avatarBallMid, location: 0.44),
        Gradient.Stop(color: FizzAvatarTheme.avatarBallLo, location: 1),
    ]
}

private func fizzSin(_ value: CGFloat) -> CGFloat {
    CGFloat(sin(Double(value)))
}

private func fizzCos(_ value: CGFloat) -> CGFloat {
    CGFloat(cos(Double(value)))
}

private func fizzSqrt(_ value: CGFloat) -> CGFloat {
    CGFloat(sqrt(Double(value)))
}

private func fizzPow(_ base: CGFloat, _ exponent: CGFloat) -> CGFloat {
    CGFloat(pow(Double(base), Double(exponent)))
}

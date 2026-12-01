import CoreGraphics
import Foundation

enum DiscoveryMascotExpression: Equatable, Sendable {
    case ready
    case scanStart
    case looking
    case found
    case ingesting
    case empty
    case needsAttention
    case delighted
    case celebrating
}

enum FirstRunStageMath {
    enum DepthTier: Int, Equatable, Sendable {
        case distant, middle, foreground

        var opacity: Double { self == .distant ? 0.86 : 1 }

        func scale(jitter: CGFloat) -> CGFloat {
            switch self {
            case .distant: 0.82 + jitter * 0.04
            case .middle: 0.98 + jitter * 0.04
            case .foreground: 1.11 + jitter * 0.03
            }
        }
    }

    struct Folder: Identifiable, Equatable {
        static let hoverScale: CGFloat = 1.06
        static let hoverLift: CGFloat = 4

        let id: String
        var rect: CGRect
        let tilt: Double
        let scale: CGFloat
        let depthTier: DepthTier

        var center: CGPoint { CGPoint(x: rect.midX, y: rect.midY) }
        var lifted: Folder {
            var copy = self
            copy.rect = rect.insetBy(dx: -rect.width * (Self.hoverScale - 1) / 2,
                                    dy: -rect.height * (Self.hoverScale - 1) / 2)
                .offsetBy(dx: 0, dy: -Self.hoverLift)
            return copy
        }

        // Use each scaled card's bounds, including tilt and its largest hovered state.
        var clearance: CGRect {
            let angle = abs(tilt) * .pi / 180
            let raised = lifted.rect
            let width = raised.width * cos(angle) + raised.height * sin(angle)
            let height = raised.height * cos(angle) + raised.width * sin(angle)
            return CGRect(x: raised.midX - width / 2, y: raised.midY - height / 2, width: width, height: height)
                .union(rect).insetBy(dx: -4, dy: -5)
        }
    }

    struct Layout {
        let machine: CGRect
        let machineClearance: CGRect
        let artworkHeight: CGFloat
        let mascotSize: CGFloat
        let gazeOrigin: CGPoint
        let folders: [Folder]
    }

    // Leave earlier arrivals in place as the scan fills the orbit.
    static func layout(in size: CGSize, paths: [String], compact: Bool) -> Layout {
        let width = size.width
        let height = size.height
        let artworkHeight = compact ? 52 : min(128, max(76, width * 0.18))
        let mascotSize = compact ? 42 : min(116, max(76, width * 0.145))
        let machineWidth = compact ? min(106, width * 0.25) : min(216, width * 0.30)
        let machine = CGRect(x: (width - machineWidth) / 2, y: height * (compact ? 0.62 : 0.55) - artworkHeight / 2,
                             width: machineWidth, height: artworkHeight)
        let safe = CGRect(x: machine.minX - 12, y: machine.minY - mascotSize * 0.82 - 6,
                          width: machine.width + 24, height: machine.height + mascotSize * 0.82 + 18)
        let gaze = CGPoint(x: machine.midX + machineWidth * 0.10, y: machine.minY - mascotSize * 0.31)
        let folderWidth = compact ? 66 : min(110, max(92, width * 0.145))
        let folderHeight = folderWidth * 0.78
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: compact ? 8 : 16, dy: compact ? 3 : 10)
        let radiusX = max(0, bounds.width / 2 - folderWidth * 1.14 / 2 - 12)
        let radiusY = max(0, bounds.height / 2 - folderHeight * 1.14 / 2 - 15)

        let compactSlots: [(CGFloat, CGFloat)] = [(-0.98, -0.18), (0.98, 0.35), (0.54, -0.60), (-0.54, 0.65)]
        let orbit: [(CGPoint, DepthTier)] = if compact {
            compactSlots.enumerated().map { index, slot in
                (CGPoint(x: bounds.midX + slot.0 * radiusX, y: bounds.midY + slot.1 * radiusY),
                 index == 0 ? .distant : index == 1 ? .foreground : .middle)
            }
        } else {
            ring(in: bounds, avoiding: safe, radiusX: radiusX, radiusY: radiusY,
                 tile: CGSize(width: folderWidth, height: folderHeight))
        }

        var folders: [Folder] = []
        var slot = 0
        for path in paths.prefix(compact ? 4 : 12) {
            let seed = path.utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
            func nudge(_ bits: UInt32) -> CGFloat { CGFloat(bits & 255) / 127.5 - 1 }
            while slot < orbit.count {
                let (point, tier) = orbit[slot]
                slot += 1
                let center = CGPoint(x: point.x + nudge(seed) * 4, y: point.y + nudge(seed >> 8) * 4)
                let scale = tier.scale(jitter: nudge(seed >> 24))
                let width = folderWidth * scale, height = folderHeight * scale
                let folder = Folder(id: path, rect: CGRect(x: center.x - width / 2, y: center.y - height / 2,
                                                            width: width, height: height),
                                    tilt: Double(nudge(seed >> 16)) * 2.5, scale: scale, depthTier: tier)
                guard bounds.contains(folder.clearance), !folder.clearance.intersects(safe),
                      folders.allSatisfy({ !$0.clearance.intersects(folder.clearance) }) else { continue }
                folders.append(folder)
                break
            }
        }
        return Layout(machine: machine, machineClearance: safe, artworkHeight: artworkHeight,
                      mascotSize: mascotSize, gazeOrigin: gaze, folders: folders)
    }

    private static func ring(in bounds: CGRect, avoiding safe: CGRect, radiusX: CGFloat, radiusY: CGFloat,
                             tile: CGSize) -> [(CGPoint, DepthTier)] {
        let separation = tile.width + 26
        let columns = radiusX * 2 >= 3 * separation ? 4 : 3
        let span = min(radiusX, max(radiusX * 0.83, separation * CGFloat(columns - 1) / 2))
        let minY = bounds.midY - radiusY, maxY = bounds.midY + radiusY
        let upperLimit = safe.minY - tile.height / 2 - 16
        let lowerLimit = safe.maxY + tile.height * 1.14 / 2 + 16
        // A short stage needs to use more of its vertical room to fit the side lanes.
        let reach = min(0.91, max(0.76, (tile.height + 33) * 1.72 / max(radiusY, 1)))
        let upper = min(bounds.midY - radiusY * reach, upperLimit)
        let lower = max(bounds.midY + radiusY * reach, lowerLimit)
        func folder(_ column: Int, below: Bool) -> CGPoint {
            let x = bounds.midX + span * (2 * CGFloat(column) / CGFloat(columns - 1) - 1)
            let offsets: [CGFloat] = below ? [-7, 11, -10, 3] : [8, -10, 11, -3]
            let y = below ? min(maxY, max(lowerLimit, lower + offsets[column]))
                : max(minY, min(upperLimit, upper + offsets[column]))
            return CGPoint(x: x, y: y)
        }
        func side(_ x: CGFloat, _ fraction: CGFloat) -> CGPoint {
            CGPoint(x: bounds.midX + x * radiusX, y: upper + (lower - upper) * fraction)
        }
        let last = columns - 1
        var slots: [(CGPoint, DepthTier)] = [
            (folder(0, below: false), .distant), (folder(last, below: true), .foreground),
            (folder(last, below: false), .distant), (folder(0, below: true), .foreground),
            (folder(1, below: true), .middle), (side(-0.98, 0.32), .middle),
            (side(0.98, 0.65), .foreground), (folder(last - 1, below: false), .middle),
            (side(-0.93, 0.68), .foreground), (side(0.94, 0.31), .middle),
        ]
        if columns == 4 { slots += [(folder(1, below: false), .distant), (folder(2, below: true), .middle)] }
        return slots
    }

    static func normalizedGaze(toward target: CGPoint, from origin: CGPoint, in size: CGSize) -> CGPoint {
        func axis(_ target: CGFloat, _ origin: CGFloat, _ extent: CGFloat) -> CGFloat {
            let delta = target - origin
            return min(1, max(-1, delta / max(1, delta < 0 ? origin : extent - origin)))
        }
        return CGPoint(x: axis(target.x, origin.x, size.width), y: axis(target.y, origin.y, size.height))
    }

    struct PathRow: Identifiable, Equatable {
        let id: String
        let depth: Int
    }

    private static func pathParts(_ path: String) -> [Substring] {
        (path.hasPrefix("/") ? [""] : []) + path.split(separator: "/")
    }

    static func relativeDepth(of path: String, under root: String) -> Int? {
        guard !root.isEmpty else { return nil }
        let parts = pathParts(path), base = pathParts(root)
        return parts.starts(with: base) ? parts.count - base.count : nil
    }

    static func pathHierarchy(_ paths: [String], scanRoots: [String: String] = [:]) -> [PathRow] {
        let parts = paths.map(pathParts)
        let index = Dictionary(zip(parts, paths.indices), uniquingKeysWith: { first, _ in first })
        var byParent: [Int?: [Int]] = [:]
        for i in paths.indices where index[parts[i]] == i {
            var ancestor = parts[i]
            var parent: Int?
            while !ancestor.isEmpty {
                ancestor.removeLast()
                if let match = index[ancestor] { parent = match; break }
            }
            byParent[parent, default: []].append(i)
        }

        var rows: [PathRow] = []
        func appendChildren(of parent: Int?, depth: Int) {
            for i in byParent[parent, default: []] {
                let path = paths[i]
                let inherited = parent.map { depth + parts[i].count - parts[$0].count } ?? 0
                let relative = scanRoots[path].flatMap { relativeDepth(of: path, under: $0) } ?? 0
                let current = min(3, max(inherited, relative))
                rows.append(PathRow(id: path, depth: current))
                appendChildren(of: i, depth: current)
            }
        }
        appendChildren(of: nil, depth: 0)
        return rows
    }

    static func resolveExpression(
        isPlaces: Bool,
        isScanning: Bool,
        isPermissions: Bool,
        isScanLaunchWindow: Bool = false,
        isIngesting: Bool = false,
        discoveredCount: Int,
        selectedCount: Int,
        hasIssues: Bool,
        delighted: Bool,
        isCelebrating: Bool = false
    ) -> DiscoveryMascotExpression {
        if isIngesting { return .ingesting }
        if isCelebrating { return .celebrating }
        if delighted { return .delighted }
        if isScanning { return isScanLaunchWindow ? .scanStart : .looking }
        if isPlaces { return .ready }
        if isPermissions { return .found }
        if discoveredCount == 0 {
            return hasIssues ? .needsAttention : .empty
        }
        return selectedCount == 0 ? .empty : .found
    }
}

struct FirstRunIngestion: Equatable {
    static let duration: Duration = .milliseconds(880)
    static let completionPulse: Duration = .milliseconds(735)
    let savedPaths: Set<String>
    let startedAt: ContinuousClock.Instant

    init?(savedPaths: Set<String>, isInitialDiscovery: Bool, reduceMotion: Bool, startedAt: ContinuousClock.Instant = .now) {
        guard isInitialDiscovery, !reduceMotion, !savedPaths.isEmpty else { return nil }
        self.savedPaths = savedPaths
        self.startedAt = startedAt
    }

    var elapsed: Double {
        let interval = startedAt.duration(to: .now).components
        return Double(interval.seconds) + Double(interval.attoseconds) / 1e18
    }

    struct Sample {
        let progress: CGFloat
        let scale: CGFloat
        let opacity: Double
        let rotation: Double
        let wireLength: CGFloat

        func position(of folder: FirstRunStageMath.Folder, along cable: FirstRunPortBus.Cable, into center: CGPoint) -> CGPoint {
            let tip = cable.prefix(wireLength).end
            let dock = max(0, (progress - 0.78) / 0.22)
            return CGPoint(x: tip.x + (folder.center.x - cable.end.x) * wireLength + (center.x - cable.start.x) * dock,
                           y: tip.y + (folder.center.y - cable.end.y) * wireLength + (center.y - cable.start.y) * dock)
        }
    }

    static func sample(elapsed: Double, index: Int?, count: Int) -> Sample {
        func unit(_ value: Double) -> Double { min(1, max(0, value)) }
        guard let index else {
            let fade = unit(elapsed / 0.18)
            return Sample(progress: 0, scale: 1 - 0.14 * fade, opacity: 1 - fade, rotation: 0, wireLength: 1)
        }
        let delay = 0.075 + 0.035 * Double(min(index, 9))
        let duration = 0.54 - 0.024 * Double(min(max(count - 1, 0), 9))
        let t = unit((elapsed - delay) / duration)
        let pull = t * t * (1 + 0.4 * (1 - t))
        return Sample(progress: pull, scale: 1 - 0.78 * pull,
                      opacity: unit((1 - pull) / 0.32),
                      rotation: (index.isMultiple(of: 2) ? -1 : 1) * 14 * pull,
                      wireLength: 1 - pull)
    }
}

enum FirstRunPortBus {
    struct Cable: Equatable {
        let start: CGPoint
        let control1: CGPoint
        let control2: CGPoint
        let end: CGPoint

        // De Casteljau subdivision makes the lit tip and the drawn section share an endpoint.
        func prefix(_ t: CGFloat) -> Cable {
            func mix(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
                CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
            let a = mix(start, control1), b = mix(control1, control2), c = mix(control2, end)
            let d = mix(a, b), e = mix(b, c)
            return Cable(start: start, control1: a, control2: d, end: mix(d, e))
        }
    }

    private enum Side: CaseIterable {
        case left, right, top, bottom

        var normal: CGVector {
            switch self {
            case .left: CGVector(dx: -1, dy: 0)
            case .right: CGVector(dx: 1, dy: 0)
            case .top: CGVector(dx: 0, dy: -1)
            case .bottom: CGVector(dx: 0, dy: 1)
            }
        }

        var isVertical: Bool { self == .left || self == .right }

        static func facing(_ point: CGPoint, from rect: CGRect) -> Side {
            let dx = (point.x - rect.midX) / max(rect.width, 1)
            let dy = (point.y - rect.midY) / max(rect.height, 1)
            return abs(dx) > abs(dy) ? (dx < 0 ? .left : .right) : (dy < 0 ? .top : .bottom)
        }
    }

    static func cables(from machine: CGRect, to folders: [FirstRunStageMath.Folder]) -> [String: Cable] {
        let square = min(machine.width, machine.height)
        let angles = machine.insetBy(dx: (machine.width - square) / 2, dy: (machine.height - square) / 2)
        let sides = Dictionary(grouping: folders) { Side.facing(CGPoint(x: $0.rect.midX, y: $0.rect.midY), from: angles) }
        var result: [String: Cable] = [:]
        for side in Side.allCases {
            let neighbors = sides[side, default: []].sorted {
                side.isVertical ? $0.rect.midY < $1.rect.midY : $0.rect.midX < $1.rect.midX
            }
            for (index, folder) in neighbors.enumerated() {
                let span = min(side.isVertical ? machine.height : machine.width, 80) * 0.72
                let offset = neighbors.count > 1 ? span * (CGFloat(index) / CGFloat(neighbors.count - 1) - 0.5) : 0
                let start = CGPoint(x: machine.midX + side.normal.dx * machine.width / 2 + (side.isVertical ? 0 : offset),
                                    y: machine.midY + side.normal.dy * machine.height / 2 + (side.isVertical ? offset : 0))
                let (end, normal) = folderEdge(of: folder, toward: start)
                let reach = min(82, hypot(end.x - start.x, end.y - start.y) * 0.38)
                let arrivalReach = side.normal.dx * normal.dx + side.normal.dy * normal.dy < -0.7 ? reach : min(22, reach)
                result[folder.id] = Cable(start: start,
                                          control1: CGPoint(x: start.x + side.normal.dx * reach, y: start.y + side.normal.dy * reach),
                                          control2: CGPoint(x: end.x + normal.dx * arrivalReach, y: end.y + normal.dy * arrivalReach),
                                          end: end)
            }
        }
        return result
    }

    private static func folderEdge(of folder: FirstRunStageMath.Folder, toward start: CGPoint) -> (CGPoint, CGVector) {
        let r = folder.rect
        let angle = folder.tilt * .pi / 180
        let c = cos(angle), s = sin(angle)
        let dx = start.x - r.midX, dy = start.y - r.midY
        let point = CGPoint(x: r.midX + dx * c + dy * s, y: r.midY - dx * s + dy * c)
        let side = Side.facing(point, from: r)
        let edge: CGPoint = switch side {
        case .left, .right:
            CGPoint(x: side == .left ? r.minX : r.maxX, y: min(r.minY + r.height * 0.78, max(r.minY + r.height * 0.50, point.y)))
        case .top:
            CGPoint(x: r.minX + r.width * 0.30, y: r.minY) // The flat top of the tab.
        case .bottom:
            CGPoint(x: min(r.minX + r.width * 0.82, max(r.minX + r.width * 0.18, point.x)), y: r.maxY)
        }
        let x = edge.x - r.midX, y = edge.y - r.midY
        let n = side.normal
        return (CGPoint(x: r.midX + x * c - y * s, y: r.midY + x * s + y * c),
                CGVector(dx: n.dx * c - n.dy * s, dy: n.dx * s + n.dy * c))
    }
}

enum FirstRunCelebration {
    static let duration = 0.9
    static let count = 11

    struct Dot: Equatable {
        var x: CGFloat
        var y: CGFloat
        var radius: CGFloat
        var opacity: Double
        var star: Bool
    }

    static func dots(elapsed: Double) -> [Dot] {
        let t = min(1, max(0, elapsed / duration))
        let travel = t * (2 - t)
        let fade = t < 0.12 ? t / 0.12 : max(0, 1 - (t - 0.12) / 0.88)
        return (0..<count).map { index in
            let angle = (Double(index) / Double(count)) * Double.pi * 2 - Double.pi / 2
            let distance = (22 + CGFloat(index % 4) * 8) * travel
            let fall = 14 * t * t
            return Dot(
                x: CGFloat(cos(angle)) * distance,
                y: CGFloat(sin(angle)) * distance * 0.72 + fall,
                radius: index.isMultiple(of: 2) ? 2.2 : 1.5,
                opacity: fade * (index.isMultiple(of: 2) ? 0.72 : 0.48),
                star: index.isMultiple(of: 3)
            )
        }
    }
}

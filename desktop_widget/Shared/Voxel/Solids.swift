// Solids — the tanks and the things that stand about, as flat-sided solids built from a few
// blocks. x is ahead, y to the right and z up, in metres.

import Foundation

/// The tanks there are to draw. What each can do is up to the game.
enum Make {
    case scout, medium, heavy, landship

    /// Half its length and width, and its height.
    var body: Vec {
        switch self {
        case .scout: Vec(3.2, 2.0, 2.8)
        case .medium: Vec(4.0, 2.4, 3.5)
        case .heavy: Vec(4.8, 3.0, 4.0)
        case .landship: Vec(10, 4.6, 7.5)
        }
    }
}

struct Face3 {
    var corners: [Vec]
    var color: Vec
    var normal: Vec
    var glows = false
}

struct Solid {
    var faces: [Face3] = []

    mutating func add(_ corners: [Vec], _ color: Vec, glows: Bool = false) {
        faces.append(Face3(corners: corners, color: color, normal: unit(cross(corners[1] - corners[0], corners[2] - corners[0])), glows: glows))
    }

    /// A block from its floor to its roof, each a rectangle from back to front (x) and half its width (y).
    mutating func block(_ low: (back: Double, front: Double, half: Double, z: Double), _ high: (back: Double, front: Double, half: Double, z: Double),
                        y: Double = 0, _ color: Vec, glows: Bool = false) {
        func corners(_ r: (back: Double, front: Double, half: Double, z: Double)) -> [Vec] {
            [Vec(r.back, y - r.half, r.z), Vec(r.front, y - r.half, r.z), Vec(r.front, y + r.half, r.z), Vec(r.back, y + r.half, r.z)]
        }
        let a = corners(low), b = corners(high)
        add([b[0], b[1], b[2], b[3]], color, glows: glows)
        for i in 0..<4 { add([a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]], color, glows: glows) }
    }

    /// A spike with several sides, for trees.
    mutating func cone(_ z: Double, _ top: Double, _ radius: Double, _ color: Vec, sides: Int = 5) {
        for i in 0..<sides {
            let a = Point(angle: Double(i) / Double(sides) * 2 * .pi, radius), b = Point(angle: Double(i + 1) / Double(sides) * 2 * .pi, radius)
            add([Vec(a.x, a.y, z), Vec(b.x, b.y, z), Vec(0, 0, top)], color)
        }
    }

    /// A tread down one side, with its wheels.
    mutating func tread(_ y: Double, _ long: Double, _ tall: Double, _ wide: Double, wheels: Int) {
        let dark = Vec(0.13, 0.12, 0.14)
        block((-long * 0.80, long * 0.78, wide, 0), (-long, long, wide, tall * 0.62), y: y, dark)
        block((-long, long, wide, tall * 0.62), (-long * 0.9, long * 0.9, wide, tall), y: y, dark)
        let out = y + (y > 0 ? wide + 0.03 : -wide - 0.03), r = tall * 0.33
        for i in 0..<wheels {
            let x = long * 0.76 * (Double(i) / Double(wheels - 1) * 2 - 1)
            var rim = (0..<6).map { Vec(x + cos(Double($0) * .pi / 3) * r, out, tall * 0.42 + sin(Double($0) * .pi / 3) * r) }
            if y > 0 { rim.reverse() }
            add(rim, Vec(0.42, 0.40, 0.40))
        }
    }

    // MARK: Tanks

    struct Parts { var hull: Solid, turret: Solid, height: Double, turrets: [Vec] }

    static func parts(_ make: Make, _ livery: Vec) -> Parts {
        var hull = Solid(), turret = Solid()
        switch make {
        case .scout:
            let paint = Vec(0.93, 0.74, 0.22)
            hull.tread(-1.55, 3.1, 1.1, 0.4, wheels: 4)
            hull.tread(1.55, 3.1, 1.1, 0.4, wheels: 4)
            hull.block((-2.7, 2.9, 1.2, 0.5), (-2.4, 1.0, 1.2, 1.7), paint)
            turret.block((-1.0, 0.9, 0.95, 0), (-0.8, 0.4, 0.6, 0.85), paint * 0.92)
            turret.block((0.6, 3.0, 0.12, 0.35), (0.6, 3.0, 0.12, 0.58), Vec(0.2, 0.2, 0.22))
            return Parts(hull: hull, turret: turret, height: 1.7, turrets: [Vec(-0.3, 0, 1.7)])
        case .medium:
            let paint = livery
            hull.tread(-1.95, 4.0, 1.4, 0.5, wheels: 5)
            hull.tread(1.95, 4.0, 1.4, 0.5, wheels: 5)
            hull.block((-3.7, 3.8, 1.5, 0.6), (-3.7, 2.4, 2.3, 1.95), paint)
            hull.block((-3.75, -3.72, 1.0, 1.0), (-3.75, -3.72, 1.0, 1.5), Vec(1, 0.62, 0.2), glows: true)
            turret.block((-1.8, 1.7, 1.55, 0), (-1.5, 0.8, 1.1, 1.25), paint * 0.9)
            turret.block((-0.9, -0.1, 0.45, 1.25), (-0.8, -0.2, 0.4, 1.55), paint * 0.7)
            turret.block((1.2, 5.0, 0.16, 0.45), (1.2, 5.0, 0.16, 0.78), Vec(0.22, 0.20, 0.22))
            turret.block((4.6, 5.3, 0.27, 0.38), (4.6, 5.3, 0.27, 0.85), Vec(0.16, 0.15, 0.17))
            return Parts(hull: hull, turret: turret, height: 1.95, turrets: [Vec(-0.2, 0, 1.95)])
        case .heavy:
            let paint = livery * 0.55 + Vec(0.08, 0.08, 0.10)
            hull.tread(-2.45, 4.8, 1.7, 0.62, wheels: 6)
            hull.tread(2.45, 4.8, 1.7, 0.62, wheels: 6)
            hull.block((-4.5, 4.9, 1.9, 0.7), (-4.4, 3.4, 2.9, 2.3), paint)
            hull.block((-4.56, -4.53, 1.5, 1.0), (-4.5, -4.47, 1.5, 1.8), Vec(1, 0.62, 0.2), glows: true)
            turret.block((-2.6, 2.2, 1.7, 0), (-2.5, 1.5, 1.7, 1.55), paint * 0.88)
            turret.block((2.0, 2.5, 1.3, 0.1), (1.6, 2.4, 1.3, 1.4), paint * 1.15)
            turret.block((-1.6, -0.6, 0.55, 1.55), (-1.5, -0.7, 0.5, 1.9), paint * 0.7)
            turret.block((2.2, 7.0, 0.22, 0.5), (2.2, 7.0, 0.22, 0.95), Vec(0.20, 0.20, 0.24))
            turret.block((6.4, 7.4, 0.38, 0.4), (6.4, 7.4, 0.38, 1.05), Vec(0.14, 0.14, 0.17))
            return Parts(hull: hull, turret: turret, height: 2.3, turrets: [Vec(-0.3, 0, 2.3)])
        case .landship:
            let paint = Vec(0.46, 0.44, 0.42), trim = livery
            for y in [-3.9, 3.9] { hull.tread(y, 10, 3.0, 0.85, wheels: 9) }
            hull.block((-9.2, 9.6, 3.2, 1.0), (-9.0, 7.4, 4.2, 4.0), paint)
            hull.block((-9.05, 7.5, 4.25, 3.6), (-9.0, 7.4, 4.25, 4.0), trim)
            hull.block((-3.6, 1.4, 2.6, 4.0), (-3.2, 0.8, 2.1, 6.4), paint * 0.9)
            hull.block((-2.4, 0.95, 1.7, 5.4), (-2.4, 0.95, 1.7, 5.8), Vec(1, 0.85, 0.4), glows: true)
            for y in [-1.8, 1.8] {
                hull.block((-7.6, -6.4, 0.6, 4.0), (-7.4, -6.6, 0.45, 7.4), y: y, paint * 0.6)
                hull.block((-9.35, -9.25, 1.2, 1.6), (-9.35, -9.25, 1.2, 3.4), y: y, Vec(1, 0.55, 0.15), glows: true)
            }
            turret.block((-2.0, 1.9, 1.7, 0), (-1.8, 1.2, 1.4, 1.4), paint * 0.95)
            for y in [-0.6, 0.6] { turret.block((1.4, 6.2, 0.2, 0.5), (1.4, 6.2, 0.2, 0.9), y: y, Vec(0.18, 0.18, 0.20)) }
            return Parts(hull: hull, turret: turret, height: 4.0, turrets: [Vec(4.4, 0, 4.0), Vec(-1.1, 0, 6.4)])
        }
    }

    // MARK: Things that stand about

    static func plant(_ growth: Field.Growth, _ color: Vec) -> Solid {
        var s = Solid()
        switch growth {
        case .pine:
            s.block((-0.22, 0.22, 0.22, 0), (-0.2, 0.2, 0.2, 1.6), Vec(0.32, 0.22, 0.17))
            s.cone(1.3, 4.6, 1.9, color)
            s.cone(3.2, 6.6, 1.35, color * 1.15)
        case .cactus:
            s.block((-0.4, 0.4, 0.4, 0), (-0.32, 0.32, 0.32, 4.4), color)
            s.block((-0.25, 0.25, 0.65, 1.7), (-0.25, 0.25, 0.65, 2.2), y: 0.9, color * 0.95)
            s.block((-0.25, 0.25, 0.25, 2.0), (-0.2, 0.2, 0.2, 3.7), y: 1.35, color * 1.05)
            s.block((-0.25, 0.25, 0.55, 2.3), (-0.25, 0.25, 0.55, 2.7), y: -0.8, color * 0.95)
            s.block((-0.25, 0.25, 0.25, 2.5), (-0.2, 0.2, 0.2, 3.4), y: -1.15, color * 1.05)
        case .snag:
            s.cone(0, 6.2, 0.42, color, sides: 4)
            s.add([Vec(0, 0.1, 2.4), Vec(0, 0.1, 2.9), Vec(0.2, 2.0, 4.2)], color * 1.2)
            s.add([Vec(0.2, 2.0, 4.2), Vec(0, 0.1, 2.9), Vec(0, 0.1, 2.4)], color * 1.2)
            s.add([Vec(0, -0.1, 3.3), Vec(0, -0.1, 3.7), Vec(-0.3, -1.6, 5.0)], color * 1.2)
            s.add([Vec(-0.3, -1.6, 5.0), Vec(0, -0.1, 3.7), Vec(0, -0.1, 3.3)], color * 1.2)
        case .rock:
            let ring = [(1.5, 0.2), (1.1, 1.3), (-0.5, 1.6), (-1.6, 0.5), (-1.0, -1.2), (0.7, -1.4)].map { Vec($0.0, $0.1, -0.6) }
            let cap = ring.map { Vec($0.x * 0.62 + 0.15, $0.y * 0.62 - 0.1, 2.4 + $0.x * 0.5) }
            for i in 0..<6 { s.add([ring[i], ring[(i + 1) % 6], cap[(i + 1) % 6], cap[i]], color * (0.9 + Double(i % 3) * 0.08)) }
            s.add(cap, color * 1.15)
        }
        return s
    }

    static let crate: Solid = {
        var s = Solid()
        s.block((-1.3, 1.3, 1.3, 0.2), (-1.3, 1.3, 1.3, 2.4), Vec(0.92, 0.94, 0.90))
        s.block((-1.36, 1.36, 0.3, 0.7), (-1.36, 1.36, 0.3, 1.9), Vec(0.2, 0.8, 0.35), glows: true)
        s.block((-0.3, 0.3, 1.36, 0.7), (-0.3, 0.3, 1.36, 1.9), Vec(0.2, 0.8, 0.35), glows: true)
        s.block((-0.95, 0.95, 0.3, 2.42), (-0.95, 0.95, 0.3, 2.46), Vec(0.2, 0.8, 0.35), glows: true)
        s.block((-0.3, 0.3, 0.95, 2.42), (-0.3, 0.3, 0.95, 2.46), Vec(0.2, 0.8, 0.35), glows: true)
        return s
    }()
}

struct Plant {
    var at: Point, z: Double, size: Double
    /// When it was knocked down, and which way it fell.
    var fell: Double?
    var way = 0.0
}

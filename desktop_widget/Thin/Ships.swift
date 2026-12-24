// Ships — everything solid there is to draw: your own ship, the raiders, the mail boat, their
// carrier, missiles and rocks. x is ahead, y to the right and z up, in metres. It uses only
// Foundation.

import Foundation

extension Solid {
    /// A flat side turned to face away from `middle`.
    mutating func skin(_ corners: [Vec], _ color: Vec, from middle: Vec, glows: Bool = false) {
        let normal = cross(corners[1] - corners[0], corners[2] - corners[0])
        add(dot(normal, corners[0] - middle) < 0 ? corners.reversed() : corners, color, glows: glows)
    }

    /// A shape between two outlines with the same number of corners, closed at both ends.
    mutating func loft(_ a: [Vec], _ b: [Vec], _ color: Vec, glows: Bool = false) {
        let middle = (a + b).reduce(Vec(), +) / Double(a.count + b.count)
        skin(a, color * 0.9, from: middle, glows: glows)
        skin(b, color, from: middle, glows: glows)
        for i in a.indices {
            let j = (i + 1) % a.count
            skin([a[i], a[j], b[j], b[i]], color, from: middle, glows: glows)
        }
    }

    /// A box, tapering from its back end to its front: half its width, its floor and its roof at each.
    mutating func hull(_ back: Double, _ front: Double, _ a: (half: Double, low: Double, high: Double), _ b: (half: Double, low: Double, high: Double),
                       y: Double = 0, _ color: Vec, glows: Bool = false) {
        func end(_ x: Double, _ e: (half: Double, low: Double, high: Double)) -> [Vec] {
            [Vec(x, y - e.half, e.low), Vec(x, y + e.half, e.low), Vec(x, y + e.half, e.high), Vec(x, y - e.half, e.high)]
        }
        loft(end(back, a), end(front, b), color, glows: glows)
    }

    /// A wing: its outline, from above, with how high each corner is, and how thick it is. `both` adds the other one.
    mutating func wing(_ outline: [Vec], _ thick: Double, _ color: Vec, both: Bool = true) {
        let up = Vec(0, 0, thick / 2)
        for side in both ? [1.0, -1.0] : [1.0] {
            let flat = outline.map { Vec($0.x, $0.y * side, $0.z) }
            loft(flat.map { $0 - up }, flat.map { $0 + up }, color)
        }
    }

    mutating func pair(_ y: Double, _ part: (inout Solid, Double) -> Void) { for side in [-1.0, 1] { part(&self, y * side) } }

    // MARK: Ships

    /// Yours: a mail plane that grew guns.
    static func kite(_ paint: Vec, _ trim: Vec) -> Solid {
        var s = Solid()
        let steel = Vec(0.42, 0.43, 0.50)
        s.hull(-6.5, 2.0, (1.5, -0.9, 1.1), (1.5, -1.0, 1.0), paint)
        s.hull(2.0, 9.5, (1.5, -1.0, 1.0), (0.35, -0.5, 0.0), paint)
        s.hull(-1.8, 1.2, (0.8, 1.0, 2.1), (0.7, 1.0, 1.9), Vec(0.16, 0.22, 0.34))
        s.hull(1.2, 4.0, (0.7, 1.0, 1.9), (0.3, 0.7, 0.8), Vec(0.45, 0.72, 0.86))
        s.wing([Vec(1.5, 1.4, 0), Vec(-3.0, 9.5, -1.2), Vec(-5.6, 9.5, -1.2), Vec(-5.4, 1.4, 0)], 0.45, paint * 0.92)
        s.wing([Vec(-2.6, 8.4, -1.0), Vec(-3.0, 9.6, -1.2), Vec(-5.7, 9.6, -1.2), Vec(-5.7, 8.4, -1.0)], 0.6, trim)
        s.pair(3.6) { s, y in
            s.hull(-7.6, 0.4, (0.95, -1.3, 0.7), (0.7, -1.0, 0.4), y: y, steel)
            s.hull(-7.9, -7.7, (0.7, -1.0, 0.4), (0.7, -1.0, 0.4), y: y, Vec(1, 0.72, 0.36), glows: true)
        }
        s.pair(6.4) { s, y in s.hull(-3.2, 3.4, (0.22, -1.0, -0.55), (0.14, -0.9, -0.65), y: y, steel * 0.7) }
        s.loft([Vec(-3.0, -0.14, 1.0), Vec(-6.4, -0.14, 1.0), Vec(-7.4, -0.14, 4.2), Vec(-6.0, -0.14, 4.2)],
               [Vec(-3.0, 0.14, 1.0), Vec(-6.4, 0.14, 1.0), Vec(-7.4, 0.14, 4.2), Vec(-6.0, 0.14, 4.2)], trim)
        return s
    }

    /// The raiders, all in one mission's paint.
    static func raider(_ kind: Kind, _ paint: Vec) -> Solid {
        var s = Solid()
        let dark = Vec(0.20, 0.18, 0.24), fire = Vec(1, 0.42, 0.24)
        switch kind {
        case .gust:
            // A dart: two blades and an eye.
            s.hull(-4, 4.5, (1.4, -0.9, 1.1), (0.5, -0.4, 0.4), paint)
            s.hull(-4.3, -4.1, (0.9, -0.5, 0.7), (0.9, -0.5, 0.7), fire, glows: true)
            s.hull(0.8, 3.0, (0.55, 0.6, 1.3), (0.3, 0.4, 0.7), Vec(1, 0.80, 0.30), glows: true)
            s.wing([Vec(1.0, 1.0, 0), Vec(5.5, 6.6, -1.8), Vec(-1.6, 6.9, -2.0), Vec(-3.8, 1.0, 0)], 0.4, paint * 0.8)
            s.wing([Vec(-1.6, 0.6, 0.8), Vec(-4.2, 3.0, 3.6), Vec(-5.2, 3.0, 3.6), Vec(-3.8, 0.6, 0.8)], 0.3, dark)
        case .squall:
            // Four wings in a cross, with a rocket on each of the lower ones.
            s.hull(-6, 6, (1.7, -1.4, 1.4), (0.7, -0.7, 0.5), paint)
            s.hull(-6.3, -6.1, (1.2, -0.9, 0.9), (1.2, -0.9, 0.9), fire, glows: true)
            s.hull(1.0, 3.6, (0.8, 1.0, 1.9), (0.5, 0.6, 1.0), Vec(1, 0.80, 0.30), glows: true)
            for up in [1.0, -1.0] {
                s.wing([Vec(0.5, 1.2, 0.5 * up), Vec(-3.0, 8.2, 4.2 * up), Vec(-5.6, 8.2, 4.2 * up), Vec(-5.4, 1.2, 0.5 * up)], 0.4, paint * (up > 0 ? 0.88 : 0.7))
            }
            s.pair(8.2) { s, y in
                s.hull(-6.2, 0.6, (0.6, -5.0, -3.6), (0.4, -4.7, -3.9), y: y, dark)
                s.hull(-5.8, -1.0, (0.4, 3.7, 4.6), (0.3, 3.9, 4.4), y: y, dark)
            }
        case .gale:
            // Heavy and square, with its torpedoes slung under it.
            s.hull(-9, 5, (3.4, -2.0, 2.4), (3.0, -1.8, 1.8), paint)
            s.hull(5, 9.5, (3.0, -1.8, 1.8), (1.4, -1.0, 0.4), paint * 0.9)
            s.hull(3.0, 6.0, (1.4, 1.8, 3.0), (1.0, 1.4, 1.9), Vec(1, 0.80, 0.30), glows: true)
            s.wing([Vec(2.5, 3.0, 0.4), Vec(0.5, 10.5, 1.8), Vec(-6.0, 10.5, 1.8), Vec(-8.0, 3.0, 0.4)], 0.9, paint * 0.82)
            s.pair(7.8) { s, y in
                s.hull(-9.5, 1.5, (1.5, 0.2, 3.0), (1.2, 0.5, 2.6), y: y, dark)
                s.hull(-9.8, -9.6, (1.1, 0.6, 2.6), (1.1, 0.6, 2.6), y: y, fire, glows: true)
            }
            s.pair(1.8) { s, y in s.hull(-5, 4, (0.7, -3.4, -2.0), (0.5, -3.2, -2.2), y: y, Vec(0.75, 0.74, 0.70)) }
        case .mistral:
            // Long, swept forward, and black with a stripe.
            let black = Vec(0.17, 0.16, 0.22)
            s.hull(-7, 1, (1.5, -1.0, 1.2), (1.4, -0.9, 1.1), black)
            s.hull(1, 11, (1.4, -0.9, 1.1), (0.2, -0.3, 0.0), paint)
            s.hull(-0.5, 3.8, (0.8, 1.0, 2.0), (0.4, 0.7, 1.0), Vec(1, 0.86, 0.5), glows: true)
            s.wing([Vec(-1.0, 1.2, 0), Vec(4.5, 10.5, 0.8), Vec(1.5, 10.8, 0.8), Vec(-6.8, 1.2, 0)], 0.45, black)
            s.wing([Vec(2.6, 8.6, 0.65), Vec(4.8, 10.7, 0.85), Vec(1.4, 11.0, 0.85), Vec(0.0, 8.6, 0.65)], 0.6, paint)
            s.wing([Vec(-3.0, 1.0, 0.8), Vec(-7.5, 3.6, 4.4), Vec(-8.8, 3.6, 4.4), Vec(-6.8, 1.0, 0.8)], 0.35, paint)
            s.pair(2.4) { s, y in
                s.hull(-8.4, -2, (0.9, -0.9, 0.9), (0.7, -0.6, 0.6), y: y, Vec(0.32, 0.31, 0.38))
                s.hull(-8.7, -8.5, (0.65, -0.6, 0.6), (0.65, -0.6, 0.6), y: y, Vec(0.75, 0.5, 1), glows: true)
            }
        case .turret:
            s.hull(-3.4, 3.4, (3.4, -1.0, 1.0), (3.4, -1.0, 1.0), dark)
            s.hull(-2.4, 2.6, (2.2, 1.0, 3.4), (1.8, 1.0, 2.8), paint * 0.9)
            s.pair(0.9) { s, y in s.hull(2.0, 7.5, (0.35, 1.7, 2.4), (0.3, 1.75, 2.35), y: y, Vec(0.5, 0.48, 0.52)) }
        case .engine:
            s.hull(-10, 4, (6.0, -6, 6), (7.0, -7, 7), Vec(0.34, 0.32, 0.38))
            s.hull(-10.6, -10.2, (4.6, -4.6, 4.6), (4.6, -4.6, 4.6), Vec(1, 0.52, 0.22), glows: true)
        }
        return s
    }

    static let rocket: Solid = {
        var s = Solid()
        s.hull(-2.2, 1.4, (0.36, -0.36, 0.36), (0.36, -0.36, 0.36), Vec(0.9, 0.9, 0.86))
        s.hull(1.4, 2.6, (0.36, -0.36, 0.36), (0.05, -0.05, 0.05), Vec(0.9, 0.3, 0.2))
        s.wing([Vec(-1.2, 0.3, 0), Vec(-2.0, 1.2, 0), Vec(-2.4, 1.2, 0), Vec(-2.3, 0.3, 0)], 0.1, Vec(0.5, 0.5, 0.55))
        return s
    }()

    /// The mail boat: a string of parcels behind a small, round-shouldered cab.
    static let mailBoat: Solid = {
        var s = Solid()
        let cream = Vec(0.92, 0.88, 0.78), red = Vec(0.82, 0.22, 0.20), steel = Vec(0.45, 0.46, 0.52)
        s.hull(-70, 52, (3, -3, 3), (3, -3, 3), steel)
        for i in 0..<4 {
            let x = -56.0 + Double(i) * 25, tone = [Vec(0.86, 0.62, 0.30), Vec(0.36, 0.58, 0.62), Vec(0.80, 0.44, 0.36), Vec(0.60, 0.62, 0.40)][i]
            s.hull(x, x + 21, (10, -10, 10), (10, -10, 10), tone)
            s.hull(x + 9, x + 12, (10.3, -10.3, 10.3), (10.3, -10.3, 10.3), cream)
        }
        s.hull(46, 62, (11, -9, 11), (10, -8, 9), cream)
        s.hull(62, 72, (10, -8, 9), (5, -4, 3), cream)
        s.hull(58, 66, (8, 3, 9.6), (7.4, 3, 7.4), Vec(1, 0.86, 0.5), glows: true)
        s.hull(46.5, 50, (11.3, -9.3, 11.3), (11.3, -9.3, 11.3), red)
        s.hull(-84, -66, (12, -9, 9), (10, -8, 8), cream * 0.8)
        for y in [-6.0, 6] { s.hull(-85, -84.3, (4, -4, 4), (4, -4, 4), y: y, Vec(0.5, 0.8, 1), glows: true) }
        return s
    }()

    /// The raiders' carrier.
    static func tempest(_ paint: Vec) -> Solid {
        var s = Solid()
        let plate = Vec(0.36, 0.33, 0.38), dark = Vec(0.17, 0.15, 0.19), lamp = Vec(1, 0.66, 0.30)
        s.hull(-150, 60, (30, -18, 16), (26, -16, 14), plate)
        s.hull(60, 175, (26, -16, 14), (6, -5, 2), plate * 1.1)
        s.hull(-140, -20, (52, -9, 5), (34, -8, 4), plate * 0.86)
        s.hull(-20, 60, (34, -8, 4), (26, -7, 3), plate * 0.92)
        // The hole they fly out of, right through it.
        s.hull(20, 58, (27, -5, 3), (26.6, -5, 3), dark)
        for x in [24.0, 34, 44] { s.hull(x, x + 1.5, (27.6, -5.4, -4.6), (27.4, -5.4, -4.6), lamp, glows: true) }
        // Its bridge.
        s.hull(-110, -62, (13, 16, 34), (10, 15, 30), plate * 1.15)
        s.hull(-104, -70, (17, 34, 41), (13, 32, 38), plate)
        s.hull(-69.8, -68.6, (11, 33, 36.6), (11, 33, 36.6), lamp, glows: true)
        s.hull(-90, -87, (0.8, 41, 60), (0.4, 41, 58), dark)
        // Its stripe, and lights down its sides.
        s.hull(66, 84, (25.6, -15.8, 14.2), (22.2, -14.2, 12.4), paint)
        for i in 0..<9 { s.hull(-128 + Double(i) * 19, -123 + Double(i) * 19, (30.6, 8, 9.4), (30.4, 8, 9.4), lamp, glows: true) }
        return s
    }

    /// A lump, as rough as its seed makes it. `fine` cuts each side in four.
    static func rock(_ seed: UInt64, _ color: Vec, fine: Bool) -> Solid {
        var dice = Dice(state: seed)
        let g = (1 + 5.0.squareRoot()) / 2
        let base = [Vec(-1, g, 0), Vec(1, g, 0), Vec(-1, -g, 0), Vec(1, -g, 0), Vec(0, -1, g), Vec(0, 1, g), Vec(0, -1, -g), Vec(0, 1, -g),
                    Vec(g, 0, -1), Vec(g, 0, 1), Vec(-g, 0, -1), Vec(-g, 0, 1)].map(unit)
        let sides = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
                     (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
        let stretch = Vec(dice.roll(0.75...1.15), dice.roll(0.75...1.15), dice.roll(0.7...1)), off = Vec(dice.roll(0...50), dice.roll(0...50), 0)
        func lump(_ p: Vec) -> Vec { p * stretch * (0.66 + 0.62 * Sky.cloud(p * 1.4 + off, 3)) }
        var s = Solid()
        for (a, b, c) in sides {
            let (p, q, r) = (base[a], base[b], base[c])
            let parts = fine ? { let (x, y, z) = (unit(p + q), unit(q + r), unit(r + p)); return [[p, x, z], [x, q, y], [z, y, r], [x, y, z]] }() : [[p, q, r]]
            for part in parts { s.skin(part.map(lump), color * dice.roll(0.86...1.1), from: Vec()) }
        }
        return s
    }
}

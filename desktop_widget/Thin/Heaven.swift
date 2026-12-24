// Heaven — the sky of each mission: planets, rings, clouds of gas and a hole in space, painted once
// on the inside of a box round you and looked up for each pixel after that. It uses only Foundation.

import Foundation

/// Where a mission is flown: what's in its sky, and how things there are lit.
struct Place {
    /// Which way the sun is.
    var sun: Vec
    var sunlight: Vec, shade: Vec
    /// The sun's glare: its colour, and how strong it is.
    var flare = Vec(1, 0.95, 0.85), glare = 1.0
    var dust = Vec(0.7, 0.75, 0.9)
    var starry = 900
    /// The colour of the sky that way.
    var paint: (Vec) -> Vec
}

final class Heaven {
    private static let side = 512
    private let box: UnsafeMutablePointer<Ink>
    let stars: [(way: Vec, color: Ink, big: Bool)]

    init(_ place: Place) {
        let side = Heaven.side, box = UnsafeMutablePointer<Ink>.allocate(capacity: 6 * side * side)
        box.initialize(repeating: 0xFF000000, count: 6 * side * side)
        self.box = box
        DispatchQueue.concurrentPerform(iterations: 6 * 32) { job in
            let face = job / 32
            for row in job % 32 * side / 32..<(job % 32 + 1) * side / 32 {
                for column in 0..<side {
                    let a = (Double(column) + 0.5) / Double(side) * 2 - 1, b = (Double(row) + 0.5) / Double(side) * 2 - 1
                    let s = face % 2 == 0 ? 1.0 : -1.0
                    let d = face < 2 ? Vec(s, a, b) : face < 4 ? Vec(a, s, b) : Vec(a, b, s)
                    box[(face * side + row) * side + column] = ink(place.paint(unit(d)))
                }
            }
        }
        // No stars in front of anything bright, which has to be a planet or a cloud.
        var dice = Dice(state: 21), stars: [(Vec, Ink, Bool)] = []
        for _ in 0..<place.starry {
            let z = dice.roll(-1...1), turn = dice.roll(-3.14159...3.14159), wide = (1 - z * z).squareRoot()
            let way = Vec(cos(turn) * wide, sin(turn) * wide, z), bright = pow(dice.roll(0.25...1), 2.2), warm = dice.roll(-0.18...0.18)
            let under = place.paint(way)
            guard max(under.x, under.y, under.z) < 0.24 else { continue }
            stars.append((way, ink(bright + warm, bright, bright - warm + 0.05), bright > 0.8))
        }
        self.stars = stars
    }
    deinit { box.deallocate() }

    @inline(__always) func look(_ d: Vec) -> Ink {
        let x = abs(d.x), y = abs(d.y), z = abs(d.z), face: Int, a: Double, b: Double, half = Double(Heaven.side) / 2
        if x >= y, x >= z { (face, a, b) = (d.x > 0 ? 0 : 1, d.y / x, d.z / x) }
        else if y >= z { (face, a, b) = (d.y > 0 ? 2 : 3, d.x / y, d.z / y) }
        else { (face, a, b) = (d.z > 0 ? 4 : 5, d.x / z, d.y / z) }
        let column = min(Heaven.side - 1, max(0, Int((a + 1) * half))), row = min(Heaven.side - 1, max(0, Int((b + 1) * half)))
        return box[(face * Heaven.side + row) * Heaven.side + column]
    }
}

// MARK: What skies are made of

enum Sky {
    /// A number from 0 to 1 for a whole-numbered place, always the same one.
    @inline(__always) private static func knot(_ x: Int, _ y: Int, _ z: Int) -> Double {
        var h = UInt64(bitPattern: Int64(x &* 73_856_093 ^ y &* 19_349_663 ^ z &* 83_492_791))
        h = (h ^ (h >> 30)) &* 0xBF58_476D_1CE4_E5B9
        h = (h ^ (h >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((h ^ (h >> 31)) >> 11) / Double(1 << 53)
    }

    /// Smooth lumps, from 0 to 1.
    static func lumps(_ p: Vec) -> Double {
        let low = p.rounded(.down), t = p - low, s = t * t * (Vec(3, 3, 3) - 2 * t)
        let x = Int(low.x), y = Int(low.y), z = Int(low.z)
        func along(_ y: Int, _ z: Int) -> Double { let a = knot(x, y, z); return a + (knot(x + 1, y, z) - a) * s.x }
        func sheet(_ z: Int) -> Double { let a = along(y, z); return a + (along(y + 1, z) - a) * s.y }
        let a = sheet(z)
        return a + (sheet(z + 1) - a) * s.z
    }

    /// Lumps on lumps.
    static func cloud(_ p: Vec, _ layers: Int = 5) -> Double {
        var sum = 0.0, weight = 0.5, q = p
        for _ in 0..<layers {
            sum += lumps(q) * weight
            q = q * 2.03 + Vec(11.3, 5.7, 3.1)
            weight *= 0.5
        }
        return sum / (1 - weight * 2)
    }

    /// Gas hanging in space: dark with streaks of two colours.
    static func gas(_ d: Vec, _ a: Vec, _ b: Vec, _ thin: Double, _ off: Vec = Vec()) -> Vec {
        let warp = Vec(cloud(d * 2 + off, 3), cloud(d * 2 + off + Vec(7, 1, 4), 3), cloud(d * 2 + off + Vec(2, 9, 5), 3))
        let n = cloud(d * 2.2 + warp * 1.7 + off), m = cloud(d * 3.1 + warp * 2.3 + off + Vec(4, 4, 4))
        let k = pow(max(0, n - thin) / (1 - thin), 1.6) * 2.4
        return blend(a, b, (m - 0.3) * 2.2) * k
    }

    struct Ball {
        /// Which way it is, one over how wide it looks (the sine), and which way its poles go.
        var way: Vec, wide: Double, pole: Vec
        init(_ way: Vec, _ wide: Double, pole: Vec = Vec(0, 0, 1)) { (self.way, self.wide, self.pole) = (unit(way), wide, unit(pole)) }

        /// Where a look that way meets it, as the way out from its middle, and how far off.
        func hit(_ d: Vec) -> (Vec, Double)? {
            let far = 1 / wide, b = far * dot(d, way), inside = 1 - far * far + b * b
            guard b > 0, inside > 0 else { return nil }
            let t = b - inside.squareRoot()
            return (d * t - way * far, t)
        }

        /// Its air, glowing round its edge on the side towards the sun.
        func air(_ d: Vec, _ sun: Vec, _ color: Vec, _ depth: Double) -> Vec {
            let far = 1 / wide, b = far * dot(d, way)
            guard b > 0 else { return Vec() }
            let near = d * b - way * far, up = size(near) - 1
            guard up > -0.02, up < depth * 6 else { return Vec() }
            let lit = clamp(dot(unit(near), sun) * 0.8 + 0.35, 0, 1)
            return color * (exp(-max(0, up) / depth) * lit)
        }
    }

    /// A world with seas, land and weather.
    static func world(_ n: Vec, _ d: Vec, _ sun: Vec, sea: Vec, land: Vec, high: Vec, air: Vec) -> Vec {
        let ground = cloud(n * 2.6 + Vec(3, 8, 1), 6), lit = max(0, dot(n, sun))
        var color = ground < 0.52 ? blend(sea * 0.7, sea, ground * 2) : blend(land, high, (ground - 0.52) * 7)
        let sky = cloud(Vec(n.x * 3, n.y * 3, n.z * 7) + Vec(1, 1, 1) * (cloud(n * 4, 3) * 2.2), 5)
        color = blend(color, Vec(1, 1, 1), ease(0.50, 0.68, sky) * 0.92)
        color = color * (pow(lit, 0.75) * 1.05 + 0.012)
        // Towns on the dark side.
        if lit < 0.06, ground > 0.53, sky < 0.55 {
            let lamps = lumps(n * 90) * lumps(n * 23)
            if lamps > 0.45 { color += Vec(1, 0.72, 0.35) * (lamps - 0.45) * 2.4 * (1 - lit / 0.06) }
        }
        // More air to look through towards the edge.
        let edge = pow(1 - max(0, -dot(n, d)), 3)
        return color + air * (edge * clamp(dot(n, sun) + 0.25, 0, 1))
    }

    /// A big striped world, all weather.
    static func giant(_ n: Vec, _ d: Vec, _ ball: Ball, _ sun: Vec, _ bands: [Vec]) -> Vec {
        let up = dot(n, ball.pole), stir = cloud(Vec(n.x * 3, n.y * 3, up * 14), 5) - 0.5
        let t = (up * 0.5 + 0.5) * 11 + stir * 1.5, k = Int(t.rounded(.down)), part = ease(0.25, 0.75, t - Double(k))
        let color = blend(bands[abs(k) % bands.count], bands[abs(k + 1) % bands.count], part) * (0.86 + stir * 0.5)
        let lit = max(0, dot(n, sun)), edge = max(0, -dot(n, d))
        return color * (pow(lit, 0.8) * (0.55 + 0.5 * edge) + 0.006)
    }

    /// Its rings, as their colour and how much they hide.
    static func rings(_ d: Vec, _ ball: Ball, _ sun: Vec, _ color: Vec) -> (Vec, Double, Double)? {
        let middle = ball.way / ball.wide, down = dot(d, ball.pole)
        guard abs(down) > 1e-5 else { return nil }
        let t = dot(middle, ball.pole) / down, q = d * t - middle, r = size(q)
        guard t > 0, r > 1.25, r < 2.45 else { return nil }
        var thick = 0.35 + 0.65 * lumps(Vec(r * 26, 0, 0)) * (0.5 + 0.5 * lumps(Vec(r * 90, 3, 0)))
        if r > 1.98, r < 2.06 { thick *= 0.08 }
        thick *= ease(1.25, 1.36, r) * ease(2.45, 2.38, r)
        // In the shadow of its world?
        let along = dot(q, sun), aside = size(q - sun * along)
        let lit = along < 0 && aside < 1 ? 0.04 : 1.0
        return (color * (lit * (0.6 + 0.4 * lumps(Vec(r * 40, 9, 0)))), thick, t)
    }

    static func moon(_ n: Vec, _ sun: Vec, _ color: Vec) -> Vec {
        let rough = cloud(n * 6, 5), pits = pow(1 - abs(lumps(n * 9) * 2 - 1), 4)
        return color * ((0.55 + rough * 0.8 - pits * 0.3) * pow(max(0, dot(n, sun)), 0.7) + 0.008)
    }

    static func sun(_ d: Vec, _ sun: Vec, _ color: Vec, _ wide: Double) -> Vec {
        let off = acos(clamp(dot(d, sun), -1, 1))
        return off < wide ? Vec(1, 1, 0.97) : color * (0.6 * exp(-(off - wide) / 0.05) + 0.22 * exp(-(off - wide) / 0.22))
    }

    /// An old star, near and boiling.
    static func ember(_ d: Vec, _ ball: Ball) -> Vec {
        let halo = size(d * (dot(d, ball.way) / ball.wide) - ball.way / ball.wide) - 1
        guard let (n, _) = ball.hit(d) else {
            guard dot(d, ball.way) > 0 else { return Vec() }
            let tongues = pow(cloud(unit(d * (dot(d, ball.way) / ball.wide) - ball.way / ball.wide) * 5, 4), 2) * 1.6
            let glow = Vec(1, 0.26, 0.10) * (0.75 * exp(-halo / (0.03 + 0.12 * tongues))) + Vec(0.45, 0.06, 0.08) * exp(-halo / 0.5)
            return glow * ease(0, 0.6, dot(d, ball.way))
        }
        let edge = max(0, -dot(n, d)), boil = cloud(n * 7 + Vec(1, 1, 1) * cloud(n * 5, 3) * 3, 5)
        let hot = blend(Vec(0.62, 0.07, 0.05), Vec(1, 0.50, 0.16), (boil - 0.25) * 1.9)
        return blend(hot, Vec(1, 0.86, 0.46), (boil - 0.62) * 5) * (0.42 + 0.68 * pow(edge, 0.6)) * (boil < 0.30 ? 0.45 : 1)
    }

    /// A hole in space, with what's falling into it going round, and its far side bent up over the top.
    static func hole(_ d: Vec, _ way: Vec, _ up: Vec, _ wide: Double, _ behind: (Vec) -> Vec) -> Vec {
        let ahead = dot(d, way)
        guard ahead > 0 else { return behind(d) }
        let across = unit(cross(way, up)), over = cross(across, way)
        let flat = d / ahead, x = dot(flat, across) / wide, y = dot(flat, over) / wide, r = (x * x + y * y).squareRoot()
        // Light from beyond bends as it goes by.
        var color = r < 1 ? Vec() : behind(unit(way + (across * x + over * y) * (wide * (1 - 1.1 / (r * r)))))
        func fire(_ r: Double, _ side: Double, _ turn: Double) -> Vec {
            let swirl = cloud(Vec(r * 5, cos(turn + r * 1.4) * 2.2, sin(turn + r * 1.4) * 2.2), 5)
            let heat = clamp(1.5 - r * 0.32, 0, 1) * (0.35 + swirl * 1.15)
            // The side coming towards us is brighter.
            return blend(Vec(0.90, 0.20, 0.10), Vec(1, 0.90, 0.72), heat * 1.25 - 0.35) * (heat * (1.0 - 0.45 * side) * 1.35)
        }
        // Over the top and under the bottom.
        if r > 1.0, r < 2.3 {
            let k = ease(1.0, 1.10, r) * ease(2.3, 1.25, r) * (y > 0 ? 1 : 0.55)
            color += fire(1.4 + (r - 1) * 2.2, x / r, atan2(y, x)) * k
        }
        // And straight across in front.
        let tilt = 0.13, q = (x * x + (y / tilt) * (y / tilt)).squareRoot()
        if q > 1.5, q < 4.6, y < 0 || r > 1.0 {
            let k = ease(1.5, 1.8, q) * ease(4.6, 3.0, q)
            color = blend(color, fire(q, x / q, atan2(y / tilt, x)), k * 0.95)
        }
        return color
    }
}

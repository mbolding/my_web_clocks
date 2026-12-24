// Lens — what you see from a ship that can point any way: the sky, taken from a picture painted on
// the inside of a box (Heaven.swift), and solids, streaks and blots of light set into it by
// comparing distances. It uses only Foundation.

import Foundation

/// Which way something points: ahead, to its right and up.
struct Stance {
    var f = Vec(0, 1, 0), r = Vec(1, 0, 0), u = Vec(0, 0, 1)

    init() {}
    /// Pointing along `f`, with its top as near to `up` as it can be.
    init(_ f: Vec, up: Vec = Vec(0, 0, 1)) {
        self.f = unit(f)
        var side = cross(self.f, up)
        if size(side) < 1e-6 { side = cross(self.f, Vec(0, 1, 0.01)) }
        r = unit(side)
        u = cross(r, self.f)
    }

    /// Turns to the right, nose up, and over to the right, in radians, as whoever is inside sees it.
    mutating func turn(right a: Double = 0, up b: Double = 0, over c: Double = 0) {
        if a != 0 { (f, r) = (f * cos(a) + r * sin(a), r * cos(a) - f * sin(a)) }
        if b != 0 { (f, u) = (f * cos(b) + u * sin(b), u * cos(b) - f * sin(b)) }
        if c != 0 { (r, u) = (r * cos(c) - u * sin(c), u * cos(c) + r * sin(c)) }
        // Small errors would add up.
        f = unit(f)
        r = unit(r - f * dot(r, f))
        u = cross(r, f)
    }

    /// From its own terms, with x ahead, y to the right and z up, to everybody's.
    @inline(__always) func out(_ p: Vec) -> Vec { f * p.x + r * p.y + u * p.z }
    /// And back again.
    @inline(__always) func into(_ p: Vec) -> Vec { Vec(dot(p, f), dot(p, r), dot(p, u)) }
}

final class Lens {
    static let width = Screen.width, height = 180
    static let middle = Point(x: 192, y: 88)

    let screen: Screen
    /// One over how far away each pixel is; nothing for the sky.
    private let near: UnsafeMutablePointer<Float>
    private(set) var at = Vec(), way = Stance()
    /// How many pixels off centre something is when it's as far aside as it is away.
    private(set) var reach = 215.0
    var sun = Vec(0, 0, 1), sunlight = Vec(1, 1, 1), shade = Vec(0.2, 0.2, 0.2)
    private var seen: [Vec] = [], spots: [(x: Double, y: Double, w: Double)] = []

    init(on screen: Screen) {
        self.screen = screen
        near = .allocate(capacity: Lens.width * Lens.height)
        near.initialize(repeating: 0, count: Lens.width * Lens.height)
    }
    deinit { near.deallocate() }

    func aim(_ at: Vec, _ way: Stance, reach: Double = 215) { (self.at, self.way, self.reach) = (at, way, reach) }
    func light(_ place: Place) { (sun, sunlight, shade) = (place.sun, place.sunlight, place.shade) }

    // MARK: Sky

    func sky(_ heaven: Heaven) {
        let w = Lens.width, h = Lens.height, pixels = screen.pixels, near = near, way = way, reach = reach
        DispatchQueue.concurrentPerform(iterations: 6) { slice in
            for y in h * slice / 6..<h * (slice + 1) / 6 {
                var d = way.f * reach + way.u * (Lens.middle.y - Double(y) - 0.5) + way.r * (0.5 - Lens.middle.x)
                for i in y * w..<(y + 1) * w {
                    pixels[i] = heaven.look(d)
                    near[i] = 0
                    d += way.r
                }
            }
        }
    }

    /// The stars, as points, since they would twinkle if they were painted on with the rest.
    func stars(_ heaven: Heaven) {
        for star in heaven.stars {
            let z = dot(star.way, way.f)
            guard z > 0.3 else { continue }
            let x = Int(Lens.middle.x + dot(star.way, way.r) / z * reach), y = Int(Lens.middle.y - dot(star.way, way.u) / z * reach)
            guard x >= 0, y >= 0, x < Lens.width - 1, y < Lens.height - 1 else { continue }
            screen.plot(x, y, star.color, .light)
            if star.big {
                let soft = dim(star.color, 90)
                for (a, b) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { screen.plot(x + a, y + b, soft, .light) }
            }
        }
    }

    /// The glare of the sun, when nothing is in front of it. Says how strong it is, from 0 to 1.
    @discardableResult func glare(_ tint: Vec, _ strength: Double) -> Double {
        let z = dot(sun, way.f)
        guard strength > 0, z > 0.35 else { return 0 }
        let p = Point(x: Lens.middle.x + dot(sun, way.r) / z * reach, y: Lens.middle.y - dot(sun, way.u) / z * reach)
        let x = Int(p.x), y = Int(p.y)
        guard x > -60, x < Lens.width + 60, y > -60, y < Lens.height + 60 else { return 0 }
        if x >= 0, y >= 0, x < Lens.width, y < Lens.height, near[y * Lens.width + x] > 0 { return 0 }
        for (r, k) in [(70.0, 0.035), (44, 0.05), (26, 0.08), (15, 0.14)] { disc(p, r, ink(tint * k * strength), .light) }
        // Ghosts of it down the line through the middle.
        for (k, r, c) in [(-0.5, 7.0, 0.05), (-0.9, 13, 0.035), (0.45, 4, 0.06)] {
            disc(Lens.middle + (p - Lens.middle) * k, r, ink(Vec(tint.z, tint.y, tint.x) * c * strength), .light)
        }
        return strength * clamp(1.3 - (p - Lens.middle).length / 200, 0, 1)
    }

    /// A disc that stays in the window.
    private func disc(_ at: Point, _ radius: Double, _ color: Ink, _ blend: Screen.Blend) {
        for y in max(0, Int(at.y - radius))..<max(0, Int(at.y - radius), min(Lens.height, Int(at.y + radius) + 1)) {
            let dy = Double(y) - at.y, half = max(0, radius * radius - dy * dy).squareRoot()
            screen.row(y, Int(at.x - half), Int(at.x + half), color, blend)
        }
    }

    // MARK: Solids

    /// A place on the screen, and one over how far ahead it is, or nil when it's behind.
    func place(_ p: Vec) -> (Point, Double)? {
        let v = p - at, z = dot(v, way.f)
        guard z > 0.5 else { return nil }
        return (Point(x: Lens.middle.x + dot(v, way.r) / z * reach, y: Lens.middle.y - dot(v, way.u) / z * reach), 1 / z)
    }

    /// Whether any of a ball might be in view.
    func shows(_ p: Vec, _ radius: Double) -> Bool {
        let v = p - at, z = dot(v, way.f)
        guard z > -radius else { return false }
        let wide = max(0, z) * Lens.middle.x / reach + radius * 1.4, tall = max(0, z) * 95 / reach + radius * 1.4
        return abs(dot(v, way.r)) < wide && abs(dot(v, way.u)) < tall
    }

    func draw(_ shape: Solid, _ spot: Vec, _ stance: Stance, size k: Double = 1, burnt: Double = 0, flash: Double = 0) {
        // Everything is worked out from where the shape is, which saves turning each corner twice.
        let eye = stance.into(at - spot) / k, sun = stance.into(sun), off = spot - at
        let base = Vec(dot(off, way.r), dot(off, way.u), dot(off, way.f))
        let ax = Vec(dot(stance.f, way.r), dot(stance.f, way.u), dot(stance.f, way.f)) * k
        let ay = Vec(dot(stance.r, way.r), dot(stance.r, way.u), dot(stance.r, way.f)) * k
        let az = Vec(dot(stance.u, way.r), dot(stance.u, way.u), dot(stance.u, way.f)) * k
        for face in shape.faces where dot(face.normal, face.corners[0] - eye) < 0 {
            var color = face.color
            if burnt > 0 { color = blend(color, Vec(0.10, 0.08, 0.08), burnt) }
            if !face.glows || burnt > 0.5 {
                // Lit by the sun, and a little by you, so that a dark side can still be read.
                let toward = max(0, -dot(face.normal, unit(face.corners[0] - eye)))
                color = color * (shade * (0.95 + 0.75 * toward) + sunlight * max(0, dot(face.normal, sun)))
            }
            if flash > 0 { color = blend(color, Vec(1, 1, 0.95), flash * 0.8) }
            seen.removeAll(keepingCapacity: true)
            for c in face.corners { seen.append(base + ax * c.x + ay * c.y + az * c.z) }
            fill(ink(color))
        }
    }

    /// Fills the flat side in `seen` (aside, up and away), where nothing is nearer.
    private func fill(_ color: Ink) {
        spots.removeAll(keepingCapacity: true)
        let edge = 0.6
        var before = seen[seen.count - 1], top = Double.infinity, bottom = -Double.infinity
        func add(_ v: Vec) {
            let w = 1 / v.z, y = Lens.middle.y - v.y * w * reach
            (top, bottom) = (min(top, y), max(bottom, y))
            spots.append((Lens.middle.x + v.x * w * reach, y, w))
        }
        for v in seen {
            if (v.z > edge) != (before.z > edge) { add(before + (v - before) * ((edge - before.z) / (v.z - before.z))) }
            if v.z > edge { add(v) }
            before = v
        }
        guard spots.count > 2, bottom > 0, top < Double(Lens.height) else { return }
        let first = max(0, Int((max(top, -1) - 0.5).rounded(.up))), last = min(Lens.height - 1, Int((min(bottom, 9999) - 0.5).rounded(.up)) - 1)
        guard first <= last else { return }
        for y in first...last {
            let mid = Double(y) + 0.5
            var lx = Double.infinity, lw = 0.0, rx = -Double.infinity, rw = 0.0, a = spots[spots.count - 1]
            for b in spots {
                if (a.y <= mid) != (b.y <= mid) {
                    let t = (mid - a.y) / (b.y - a.y), x = a.x + (b.x - a.x) * t, w = a.w + (b.w - a.w) * t
                    if x < lx { (lx, lw) = (x, w) }
                    if x > rx { (rx, rw) = (x, w) }
                }
                a = b
            }
            guard rx > 0, lx < Double(Lens.width) else { continue }
            let from = max(0, Int((max(lx, -1) - 0.5).rounded(.up))), to = min(Lens.width, Int((min(rx, 9999) - 0.5).rounded(.up)))
            guard from < to else { continue }
            let step = Float((rw - lw) / max(0.001, rx - lx))
            var w = Float(lw + (Double(from) + 0.5 - lx) * (rw - lw) / max(0.001, rx - lx))
            for i in y * Lens.width + from..<y * Lens.width + to {
                if w >= near[i] {
                    near[i] = w
                    screen.pixels[i] = color
                }
                w += step
            }
        }
    }

    // MARK: Lights

    /// A round blot of light or smoke, cut off by whatever is in front of it.
    func puff(_ p: Vec, _ radius: Double, _ color: Ink, _ blend: Screen.Blend = .light, least: Double = 0, most: Double = 130) {
        guard let (p, w) = place(p) else { return }
        let r = min(most, max(least, radius * w * reach))
        guard r > 0.35, p.x + r > 0, p.x - r < Double(Lens.width), p.y + r > 0, p.y - r < Double(Lens.height) else { return }
        let front = Float(1 / max(0.3, 1 / w - radius * 0.7))
        for y in max(0, Int(p.y - r))...max(0, min(Lens.height - 1, Int(p.y + r))) {
            let dy = Double(y) + 0.5 - p.y, half = max(0, r * r - dy * dy).squareRoot(), left = Int((p.x - half).rounded())
            spray(y, left, max(left + 1, Int((p.x + half).rounded())), front, color, blend)
        }
    }

    /// The rim of a ball of light spreading out.
    func ring(_ p: Vec, _ radius: Double, _ thick: Double, _ color: Ink) {
        guard let (p, w) = place(p) else { return }
        let r = radius * w * reach, inner = max(0, r - max(1, thick * w * reach))
        guard r > 1, r < 900 else { return }
        for y in max(0, Int(p.y - r))..<max(0, Int(p.y - r), min(Lens.height, Int(p.y + r) + 1)) {
            let dy = Double(y) + 0.5 - p.y, half = max(0, r * r - dy * dy).squareRoot(), hole = max(0, inner * inner - dy * dy).squareRoot()
            if hole < 1 { spray(y, Int(p.x - half), Int(p.x + half), Float(w), color, .light); continue }
            spray(y, Int(p.x - half), Int(p.x - hole), Float(w), color, .light)
            spray(y, Int(p.x + hole), Int(p.x + half), Float(w), color, .light)
        }
    }

    @inline(__always) private func spray(_ y: Int, _ left: Int, _ right: Int, _ front: Float, _ color: Ink, _ blend: Screen.Blend) {
        let from = max(0, left), to = min(Lens.width, right)
        guard from < to else { return }
        for i in y * Lens.width + from..<y * Lens.width + to where near[i] <= front {
            switch blend {
            case .solid: screen.pixels[i] = color
            case .light: screen.pixels[i] = add(screen.pixels[i], color)
            case .veil(let amount): screen.pixels[i] = mix(screen.pixels[i], color, amount)
            }
        }
    }

    /// A straight streak of light between two places, cut off by whatever is in front of it.
    func streak(_ from: Vec, _ to: Vec, _ radius: Double, _ color: Ink, least: Double = 0.5, most: Double = 14) {
        func seen(_ p: Vec) -> Vec { let v = p - at; return Vec(dot(v, way.r), dot(v, way.u), dot(v, way.f)) }
        var a = seen(from), b = seen(to)
        guard max(a.z, b.z) > 0.8 else { return }
        if a.z < 0.8 { a += (b - a) * ((0.8 - a.z) / (b.z - a.z)) }
        if b.z < 0.8 { b += (a - b) * ((0.8 - b.z) / (a.z - b.z)) }
        func spot(_ v: Vec) -> Vec { Vec(Lens.middle.x + v.x / v.z * reach, Lens.middle.y - v.y / v.z * reach, 1 / v.z) }
        let p = spot(a), q = spot(b), wide = abs(q.x - p.x) > abs(q.y - p.y)
        // A step to each row or column, whichever it crosses more of, and as thick as it's near.
        let (start, end) = wide ? (p.x, q.x) : (p.y, q.y), limit = Double(wide ? Lens.width : Lens.height)
        let low = max(0, min(start, end)), high = min(limit - 1, max(start, end))
        guard low <= high else { return }
        let across = wide ? Lens.height : Lens.width
        for i in Int(low)...Int(high) {
            let t = abs(end - start) < 0.5 ? 0 : clamp((Double(i) - start) / (end - start), 0, 1), v = p + (q - p) * t
            let r = min(most, max(least, radius * v.z * reach)), mid = wide ? v.y : v.x, front = Float(v.z)
            guard mid > -20, mid < Double(across) + 20 else { continue }
            let first = max(0, Int((mid - r).rounded()))
            for j in first..<max(first, min(across, Int((mid + r).rounded()) + 1)) {
                let k = wide ? j * Lens.width + i : i * Lens.width + j
                if near[k] <= front { screen.pixels[k] = add(screen.pixels[k], color) }
            }
        }
    }
}

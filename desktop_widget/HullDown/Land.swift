// Land — the ground of a battlefield: a square kilometre of heights and colours, one of each
// to a metre, whose edges join up so that there is no end to drive off. Shells dig into it and
// treads mark it. It uses only Foundation.

import Foundation

typealias Vec = SIMD3<Double>

@inline(__always) func dot(_ a: Vec, _ b: Vec) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
@inline(__always) func cross(_ a: Vec, _ b: Vec) -> Vec {
    Vec(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}
func size(_ a: Vec) -> Double { dot(a, a).squareRoot() }
func unit(_ a: Vec) -> Vec { let l = size(a); return l > 0 ? a / l : a }
@inline(__always) func ink(_ c: Vec) -> Ink { ink(c.x, c.y, c.z) }
@inline(__always) func blend(_ a: Vec, _ b: Vec, _ t: Double) -> Vec { a + (b - a) * max(0, min(1, t)) }
func clamp(_ v: Double, _ low: Double, _ high: Double) -> Double { max(low, min(high, v)) }
/// From 0 to 1 as `v` goes from `a` to `b`, easing at both ends.
@inline(__always) func ease(_ a: Double, _ b: Double, _ v: Double) -> Double {
    let t = max(0, min(1, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)
}
/// The shorter way round to an angle.
func turn(_ a: Double) -> Double { atan2(sin(a), cos(a)) }

/// x is east, y north and z up. A heading is clockwise from north, in radians.
func headed(_ a: Double) -> Point { Point(x: sin(a), y: cos(a)) }
func bearing(_ p: Point) -> Double { atan2(p.x, p.y) }

final class Land {
    static let side = 1024, mask = 1023
    let look: Field
    let heights: UnsafeMutablePointer<Float>
    let colors: UnsafeMutablePointer<Ink>
    /// How scorched or churned up each metre is, from 0 to 1.
    private let wear: UnsafeMutablePointer<Float>
    private let grain: UnsafeMutablePointer<Float>
    private(set) var top = 0.0

    init(_ look: Field, seed: UInt64) {
        self.look = look
        let count = Land.side * Land.side
        heights = .allocate(capacity: count)
        colors = .allocate(capacity: count)
        wear = .allocate(capacity: count)
        grain = .allocate(capacity: count)
        colors.initialize(repeating: 0, count: count)
        wear.initialize(repeating: 0, count: count)
        let broad = Land.noise([5, 11, 23], seed), fine = Land.noise([29, 59, 118], seed &+ 77)
        let speck = Land.noise([256, 512], seed &+ 154)
        for i in 0..<count {
            heights[i] = Float(look.shape(Double(broad[i]), Double(fine[i])))
            grain[i] = speck[i]
        }
        top = Double((0..<count).reduce(Float(0)) { max($0, heights[$1]) })
        paint(0, 0, Land.side, Land.side)
    }

    deinit {
        heights.deallocate()
        colors.deallocate()
        wear.deallocate()
        grain.deallocate()
    }

    /// Smooth lumps of several sizes added up, from 0 to 1, that repeat every kilometre.
    private static func noise(_ periods: [Int], _ seed: UInt64) -> [Float] {
        var out = [Float](repeating: 0, count: side * side), dice = Dice(state: seed), weight: Float = 1, total: Float = 0
        for period in periods {
            let knots = (0..<period * period).map { _ in Float(dice.roll(0...1)) }
            // Where each metre falls between two knots, and how far along.
            let steps = (0..<side).map { i -> (Int, Int, Float) in
                let at = Double(i) * Double(period) / Double(side), low = Int(at), t = Float(at - Double(low))
                return (low, (low + 1) % period, t * t * t * (t * (t * 6 - 15) + 10))
            }
            for y in 0..<side {
                let (a, b, v) = steps[y]
                for x in 0..<side {
                    let (c, d, u) = steps[x]
                    let low = knots[a * period + c] * (1 - u) + knots[a * period + d] * u
                    let high = knots[b * period + c] * (1 - u) + knots[b * period + d] * u
                    out[y * side + x] += (low * (1 - v) + high * v) * weight
                }
            }
            total += weight
            weight *= 0.45
        }
        return out.map { $0 / total }
    }

    // MARK: Asking

    @inline(__always) func height(_ x: Double, _ y: Double) -> Double {
        let fx = x.rounded(.down), fy = y.rounded(.down)
        let x0 = Int(fx) & Land.mask, y0 = (Int(fy) & Land.mask) << 10
        let x1 = (x0 + 1) & Land.mask, y1 = (y0 + Land.side) & (Land.mask << 10)
        let u = Float(x - fx), v = Float(y - fy)
        let a = heights[y0 + x0], b = heights[y0 + x1], c = heights[y1 + x0], d = heights[y1 + x1]
        let low = a + (b - a) * u
        return Double(low + (c + (d - c) * u - low) * v)
    }
    func height(_ p: Point) -> Double { height(p.x, p.y) }

    /// The way from one place to another, the shorter way round.
    @inline(__always) static func way(_ from: Point, _ to: Point) -> Point {
        Point(x: wrap(to.x - from.x), y: wrap(to.y - from.y))
    }
    @inline(__always) static func wrap(_ d: Double) -> Double { d - 1024 * (d / 1024).rounded() }
    static func way(_ from: Vec, _ to: Vec) -> Vec { Vec(wrap(to.x - from.x), wrap(to.y - from.y), to.z - from.z) }

    /// Whether nothing but air lies between two places.
    func clear(_ from: Vec, _ to: Vec) -> Bool {
        let way = Land.way(from, to), long = (way.x * way.x + way.y * way.y).squareRoot()
        let steps = max(2, Int(long / 1.5))
        for i in 1..<steps {
            let p = from + way * (Double(i) / Double(steps))
            if height(p.x, p.y) > p.z { return false }
        }
        return true
    }

    // MARK: Marking

    /// Digs a hole, with the dirt thrown up round it.
    func crater(_ at: Point, _ radius: Double) {
        let reach = Int(radius * 1.8) + 1, cx = Int(at.x.rounded(.down)), cy = Int(at.y.rounded(.down))
        for y in cy - reach...cy + reach {
            for x in cx - reach...cx + reach {
                let d = Point(x: Double(x) - at.x, y: Double(y) - at.y).length / radius
                let i = (y & Land.mask) << 10 + (x & Land.mask)
                let dig = d < 1 ? -(1 - d * d) * 0.42 : d < 1.6 ? sin((d - 1) / 0.6 * .pi) * 0.09 : 0
                heights[i] += Float(dig * radius)
                wear[i] = max(wear[i], Float(clamp(1.35 - d * 0.8, 0, 0.8)))
            }
        }
        paint(cx - reach - 1, cy - reach - 1, reach * 2 + 3, reach * 2 + 3)
    }

    /// Heaps the ground up to a height in one place, for the ridge in the icon.
    func raise(_ at: Point, to top: Double) {
        let cx = Int(at.x.rounded()), cy = Int(at.y.rounded())
        for y in cy - 6...cy + 6 {
            for x in cx - 6...cx + 6 {
                let d = Point(x: Double(x) - at.x, y: Double(y) - at.y).length / 6, i = (y & Land.mask) << 10 + (x & Land.mask)
                let now = Double(heights[i])
                heights[i] = Float(max(now, now + (top - now) * ease(1, 0, d)))
            }
        }
        paint(cx - 8, cy - 8, 17, 17)
    }

    /// Leaves the print of a tread.
    func mark(_ at: Point) {
        let x = Int(at.x.rounded()), y = Int(at.y.rounded()), i = (y & Land.mask) << 10 + (x & Land.mask)
        guard wear[i] < 0.3 else { return }
        wear[i] = 0.34
        paint(x, y, 1, 1)
    }

    /// Works out the colour of some of the ground from its height, its slope and the light.
    private func paint(_ left: Int, _ bottom: Int, _ wide: Int, _ tall: Int) {
        let look = look, sun = look.sunWay, flat = Point(x: sun.x, y: sun.y).unit
        let climb = sun.z / max(0.05, (sun.x * sun.x + sun.y * sun.y).squareRoot())
        let work = { (row: Int) in
            let y = bottom + row
            for x in left..<left + wide {
                func at(_ x: Int, _ y: Int) -> Double { Double(self.heights[(y & Land.mask) << 10 + (x & Land.mask)]) }
                let i = (y & Land.mask) << 10 + (x & Land.mask), h = Double(self.heights[i])
                let normal = unit(Vec(at(x - 1, y) - at(x + 1, y), at(x, y - 1) - at(x, y + 1), 2))
                var lit = max(0, dot(normal, sun))
                // In the shadow of a hill?
                var far = 3.0
                while far < 130, lit > 0 {
                    let over = at(x + Int(flat.x * far), y + Int(flat.y * far)) - (h + climb * far)
                    if over > 0 { lit *= max(0, 1 - over * 0.8) }
                    far *= 1.35
                }
                let base = look.ground(h, normal.z, Double(self.grain[i]))
                let worn = blend(base, look.churned, Double(self.wear[i]))
                let light = look.shade + look.sunlight * lit
                self.colors[i] = ink(worn * light * (0.86 + 0.28 * Double(self.grain[i])))
            }
        }
        if tall > 64 { DispatchQueue.concurrentPerform(iterations: tall, execute: work) } else { (0..<tall).forEach(work) }
    }
}

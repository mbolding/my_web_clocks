// Models — the ships, drones and balls, built from a few solid shapes and rendered to little
// sprites from every angle they need when the game starts, the way the games of 1994 had it
// done on a workstation over a weekend.

import Foundation

typealias Spot3 = SIMD3<Double>

func dot(_ a: Spot3, _ b: Spot3) -> Double { (a * b).sum() }
func size(_ a: Spot3) -> Double { dot(a, a).squareRoot() }
func unit(_ a: Spot3) -> Spot3 { let l = size(a); return l > 0 ? a / l : a }

/// Turns about x, then y, then z. x goes right, y up and z out of the screen.
struct Turn {
    private let rows: (Spot3, Spot3, Spot3)

    init(x: Double = 0, y: Double = 0, z: Double = 0) {
        let (cx, sx, cy, sy, cz, sz) = (cos(x), sin(x), cos(y), sin(y), cos(z), sin(z))
        rows = (Spot3(cz * cy, cz * sy * sx - sz * cx, cz * sy * cx + sz * sx),
                Spot3(sz * cy, sz * sy * sx + cz * cx, sz * sy * cx - cz * sx),
                Spot3(-sy, cy * sx, cy * cx))
    }

    @inline(__always) func callAsFunction(_ p: Spot3) -> Spot3 { Spot3(dot(rows.0, p), dot(rows.1, p), dot(rows.2, p)) }
    /// The same turn the other way.
    @inline(__always) func back(_ p: Spot3) -> Spot3 { rows.0 * p.x + rows.1 * p.y + rows.2 * p.z }
}

struct Solid {
    enum Shape {
        case ball(Spot3)                    // its three radii
        case rod(to: Spot3, Double, Double) // from `at` to there, thick at each end
        case box(Spot3, round: Double)      // half its sides
        case ring(Double, Double)           // round the z axis, and how thick
    }
    var shape: Shape
    var at = Spot3()
    var color: Spot3
    var shine = 0.6
    /// Lit from within.
    var glows = false

    /// How far a point is from the surface, or a little less.
    func distance(_ point: Spot3) -> Double {
        let p = point - at
        switch shape {
        case .ball(let r):
            let k = size(p / r)
            return (k - 1) * r.min()
        case .rod(let to, let thick, let end):
            let along = to - at, h = max(0, min(1, dot(p, along) / dot(along, along)))
            return size(p - along * h) - (thick + (end - thick) * h)
        case .box(let half, let round):
            let q = Spot3(abs(p.x), abs(p.y), abs(p.z)) - half + round
            let out = Spot3(max(q.x, 0), max(q.y, 0), max(q.z, 0))
            return size(out) + min(q.max(), 0) - round
        case .ring(let wide, let thick):
            let flat = (p.x * p.x + p.y * p.y).squareRoot() - wide
            return (flat * flat + p.z * p.z).squareRoot() - thick
        }
    }
}

struct Model {
    var solids: [Solid]
    /// How far out from the middle it goes, in pixels.
    var reach: Double

    func render(_ turn: Turn) -> Sprite {
        let half = Int(reach.rounded(.up)) + 1, side = half * 2, fine = 3
        var colors = [Spot3](repeating: Spot3(), count: side * side)
        var cover = [Int](repeating: 0, count: side * side)
        let light = unit(Spot3(-0.45, 0.75, 0.6)), glint = unit(light + Spot3(0, 0, 1))
        let ray = turn.back(Spot3(0, 0, -1))
        for y in 0..<side * fine {
            for x in 0..<side * fine {
                let sx = (Double(x) + 0.5) / Double(fine) - Double(half)
                let sy = Double(half) - (Double(y) + 0.5) / Double(fine)
                if sx * sx + sy * sy > reach * reach { continue }
                let from = turn.back(Spot3(sx, sy, reach))
                var far = 0.0, hit: Solid?
                for _ in 0..<48 {
                    let p = from + ray * far
                    var near = Double.infinity, which = 0
                    for (i, solid) in solids.enumerated() {
                        let d = solid.distance(p)
                        if d < near { (near, which) = (d, i) }
                    }
                    if near < 0.06 { hit = solids[which]; break }
                    far += near
                    if far > reach * 2 { break }
                }
                guard let hit else { continue }
                let p = from + ray * far, e = 0.05
                let slope = Spot3(hit.distance(p + Spot3(e, 0, 0)) - hit.distance(p - Spot3(e, 0, 0)),
                                  hit.distance(p + Spot3(0, e, 0)) - hit.distance(p - Spot3(0, e, 0)),
                                  hit.distance(p + Spot3(0, 0, e)) - hit.distance(p - Spot3(0, 0, e)))
                let n = turn(unit(slope))
                var c: Spot3
                if hit.glows {
                    c = hit.color * (0.65 + 0.5 * n.z)
                } else {
                    let lit = max(0, dot(n, light)), sky = 0.5 + 0.5 * n.y
                    c = hit.color * (0.16 + 0.85 * lit) + hit.color * Spot3(0.12, 0.16, 0.34) * sky
                    // Light from behind picks out the lower edge.
                    c += Spot3(0.5, 0.2, 0.45) * pow(1 - max(0, n.z), 3) * max(0, -n.y) * 0.8
                    c += Spot3(1, 1, 1) * pow(max(0, dot(n, glint)), 28) * hit.shine
                }
                let i = (y / fine) * side + x / fine
                colors[i] += c
                cover[i] += 1
            }
        }
        var sprite = Sprite(width: side, height: side, pixels: [Ink](repeating: 0, count: side * side))
        func solid(_ x: Int, _ y: Int) -> Bool {
            x >= 0 && y >= 0 && x < side && y < side && cover[y * side + x] * 2 > fine * fine
        }
        for y in 0..<side {
            for x in 0..<side {
                let i = y * side + x
                if solid(x, y) {
                    let c = colors[i] / Double(cover[i])
                    sprite.pixels[i] = ink(c.x, c.y, c.z)
                } else if solid(x - 1, y) || solid(x + 1, y) || solid(x, y - 1) || solid(x, y + 1) {
                    // A dark line round it, to stand out from whatever is behind.
                    sprite.pixels[i] = 0xFF0A0614
                }
            }
        }
        return sprite
    }
}

/// Every sprite in the game.
struct Models {
    /// The player's ship, from climbing to diving; level is the middle one.
    let ship: [Sprite]
    let foes: [Foe.Kind: [Sprite]]
    let disk: [Sprite]
    let bob: Sprite
    /// Copper balls for the snake, from small to large.
    let balls: [Sprite]
    /// The snake's head, looking left and looking right.
    let head: [Sprite]

    private static let steel = Spot3(0.78, 0.82, 0.92), copper = Spot3(0.95, 0.48, 0.2)
    private static let glass = Spot3(0.15, 0.5, 0.95), dark = Spot3(0.22, 0.22, 0.32)

    static let shipModel = Model(solids: [
        Solid(shape: .rod(to: [13, -0.4, 0], 3, 0.7), at: [-7, 0, 0], color: steel, shine: 0.8),
        Solid(shape: .ball([4.2, 2.3, 1.9]), at: [2, 2, 0], color: glass, shine: 1),
        Solid(shape: .rod(to: [-7, -0.5, 11], 1.7, 0.7), at: [1, -0.5, 2], color: copper),
        Solid(shape: .rod(to: [-7, -0.5, -11], 1.7, 0.7), at: [1, -0.5, -2], color: copper),
        Solid(shape: .rod(to: [-7.5, -0.5, 6], 1.5, 1.9), at: [1, -0.5, 6], color: steel),
        Solid(shape: .rod(to: [-7.5, -0.5, -6], 1.5, 1.9), at: [1, -0.5, -6], color: steel),
        Solid(shape: .rod(to: [-10.5, 6.5, 0], 1.5, 0.7), at: [-5, 1.5, 0], color: copper),
    ], reach: 16)

    static let ballModel = Model(solids: [Solid(shape: .ball([13, 13, 13]), color: copper, shine: 1.1)], reach: 14)

    init() {
        let level = 0.42   // everything is seen from a little above
        var jobs: [(Model, Turn)] = []
        func job(_ model: Model, _ turns: [Turn]) -> Range<Int> {
            jobs += turns.map { (model, $0) }
            return (jobs.count - turns.count)..<jobs.count
        }
        let (steel, copper, glass, dark) = (Models.steel, Models.copper, Models.glass, Models.dark)

        let ship = job(Models.shipModel, (-3...3).map { Turn(x: level + Double($0) * 0.3) })
        // Every drone turns through 16 frames.
        func spin(_ count: Int = 16, _ turn: (Double) -> Turn) -> [Turn] {
            (0..<count).map { turn(Double($0) / Double(count) * 2 * .pi) }
        }
        let violet = Spot3(0.62, 0.35, 0.95), green = Spot3(0.3, 0.85, 0.5)
        let dart = job(Model(solids: [
            Solid(shape: .rod(to: [-9, 0, 0], 2.6, 0.6), at: [4, 0, 0], color: violet),
            Solid(shape: .rod(to: [7, 0, 7], 1.2, 0.5), at: [0, 0, 1], color: steel),
            Solid(shape: .rod(to: [7, 0, -7], 1.2, 0.5), at: [0, 0, -1], color: steel),
            Solid(shape: .ball([1.8, 1.8, 1.8]), at: [6, 0, 0], color: [1, 0.6, 0.2], glows: true),
        ], reach: 10), spin { Turn(x: level + $0) })
        let ring = job(Model(solids: [
            Solid(shape: .ring(7.5, 2.3), color: green),
            Solid(shape: .ball([3, 3, 3]), color: [1, 0.35, 0.3], glows: true),
        ], reach: 11), spin { Turn(x: 0.5, y: $0) })
        let eye = job(Model(solids: [
            Solid(shape: .ball([10, 10, 10]), color: steel, shine: 1),
            Solid(shape: .ring(10, 1.9), color: dark),
            Solid(shape: .ball([4.6, 4.6, 4.6]), at: [-7.4, 0, 0], color: [1, 0.25, 0.35], glows: true),
            Solid(shape: .rod(to: [3, 15, 0], 1.6, 0.6), at: [1, 9, 0], color: copper),
            Solid(shape: .rod(to: [3, -15, 0], 1.6, 0.6), at: [1, -9, 0], color: copper),
        ], reach: 16), spin { Turn(x: level, y: 0.5 + 0.35 * sin($0)) })
        let cube = job(Model(solids: [
            Solid(shape: .box([10, 10, 10], round: 1.5), color: glass),
            Solid(shape: .box([11, 11, 4], round: 1), color: steel),
            Solid(shape: .box([11, 4, 11], round: 1), color: steel),
            Solid(shape: .box([4, 11, 11], round: 1), color: steel),
        ], reach: 19), spin(24) { Turn(x: 0.6 + $0, y: $0 * 2) })
        var spikes = [Solid(shape: .ball([5.5, 5.5, 5.5]), color: dark, shine: 1)]
        for axis: Spot3 in [[1, 0, 0], [0, 1, 0], [0, 0, 1], [-1, 0, 0], [0, -1, 0], [0, 0, -1]] {
            spikes.append(Solid(shape: .rod(to: axis * 9.5, 1.5, 0.7), at: axis * 4, color: [1, 0.55, 0.2], glows: true))
        }
        let mine = job(Model(solids: spikes, reach: 11), spin { Turn(x: $0, y: $0) })
        let disk = job(Model(solids: [
            Solid(shape: .box([7.5, 7.5, 1.2], round: 0.6), color: [0.2, 0.4, 0.95]),
            Solid(shape: .box([4.5, 2.6, 1.5], round: 0.2), at: [0, 5, 0], color: steel),
            Solid(shape: .box([5.6, 3.6, 1.5], round: 0.2), at: [0, -3, 0], color: [1, 0.95, 0.8]),
        ], reach: 12), spin { Turn(x: 0.25, y: $0) })
        let bob = job(Model(solids: [Solid(shape: .ball([4, 4, 4]), color: copper, shine: 1.2)], reach: 5), [Turn()])
        let balls = (0..<12).map { i in
            let r = 4.0 + Double(i)
            return job(Model(solids: [Solid(shape: .ball([r, r, r]), color: copper, shine: 1.1)], reach: r + 1), [Turn()]).lowerBound
        }
        let head = job(Model(solids: [
            Solid(shape: .ball([19, 13, 14]), at: [2, 0, 0], color: copper, shine: 1),
            Solid(shape: .rod(to: [-22, 1.5, 0], 9, 5), at: [-6, 3, 0], color: copper, shine: 1),
            Solid(shape: .rod(to: [-19, -9, 0], 5, 3), at: [-2, -7, 0], color: [0.75, 0.32, 0.14]),
            Solid(shape: .ball([3.6, 3.6, 3]), at: [-6, 9, 8], color: [0.6, 1, 0.3], glows: true),
            Solid(shape: .rod(to: [-21, -7, 5], 1.6, 0.4), at: [-20, 0, 5], color: [1, 1, 0.9]),
            Solid(shape: .rod(to: [14, 17, 8], 3, 0.6), at: [2, 10, 7], color: steel),
            Solid(shape: .rod(to: [14, 17, -8], 3, 0.6), at: [2, 10, -7], color: steel),
        ], reach: 28), [Turn(x: 0.2, y: 0.35)])

        // Every core at once, so the title is up in a moment.
        var made = [Sprite?](repeating: nil, count: jobs.count)
        let lock = NSLock(), list = jobs
        DispatchQueue.concurrentPerform(iterations: list.count) { i in
            let sprite = list[i].0.render(list[i].1)
            lock.lock()
            made[i] = sprite
            lock.unlock()
        }
        func take(_ range: Range<Int>) -> [Sprite] { range.map { made[$0]! } }
        self.ship = take(ship)
        foes = [.dart: take(dart), .ring: take(ring), .eye: take(eye), .cube: take(cube), .mine: take(mine)]
        self.disk = take(disk)
        self.bob = made[bob.lowerBound]!
        self.balls = balls.map { made[$0]! }
        let left = made[head.lowerBound]!
        self.head = [left, left.mirrored]
    }
}

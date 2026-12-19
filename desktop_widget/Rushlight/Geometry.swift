// Geometry — points, dice and the tile grid the cellars are laid out on.

import Foundation

struct Point: Equatable {
    var x = 0.0, y = 0.0
    static func + (a: Point, b: Point) -> Point { Point(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Point, b: Point) -> Point { Point(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Point, k: Double) -> Point { Point(x: a.x * k, y: a.y * k) }
    static func += (a: inout Point, b: Point) { a = a + b }
    static func heading(_ angle: Double) -> Point { Point(x: cos(angle), y: sin(angle)) }
    var length: Double { (x * x + y * y).squareRoot() }
    var angle: Double { atan2(y, x) }
    /// The same direction at length 1, or zero if it has none.
    var unit: Point { length > 0.0001 ? self * (1 / length) : Point() }
    func distance(to p: Point) -> Double { (self - p).length }
    /// The angle between two directions, 0 to pi.
    func turn(to p: Point) -> Double { abs(remainder(angle - p.angle, 2 * .pi)) }
}

/// A square of the grid.
struct Spot: Hashable {
    var x: Int, y: Int
    init(_ x: Int, _ y: Int) { (self.x, self.y) = (x, y) }
    init(_ p: Point) { (x, y) = (Int((p.x / Grid.tile).rounded(.down)), Int((p.y / Grid.tile).rounded(.down))) }
    var middle: Point { Point(x: (Double(x) + 0.5) * Grid.tile, y: (Double(y) + 0.5) * Grid.tile) }
    var beside: [Spot] { [Spot(x + 1, y), Spot(x - 1, y), Spot(x, y + 1), Spot(x, y - 1)] }
}

struct Room {
    var x: Int, y: Int, w: Int, h: Int
    var middle: Spot { Spot(x + w / 2, y + h / 2) }
    /// Whether the two would be closer than two squares apart.
    func crowds(_ r: Room) -> Bool {
        x < r.x + r.w + 2 && r.x < x + w + 2 && y < r.y + r.h + 2 && r.y < y + h + 2
    }
    func holds(_ s: Spot) -> Bool { s.x >= x && s.x < x + w && s.y >= y && s.y < y + h }
}

/// Which squares are open floor. Everything else is rock.
struct Grid {
    static let tile = 16.0
    static let across = 52, down = 36
    private(set) var open = [Bool](repeating: false, count: across * down)

    static func index(_ s: Spot) -> Int? {
        s.x >= 0 && s.y >= 0 && s.x < across && s.y < down ? s.y * across + s.x : nil
    }
    func isOpen(_ s: Spot) -> Bool { Grid.index(s).map { open[$0] } ?? false }

    /// Opens a square, unless it's on the very edge of the map.
    mutating func dig(_ s: Spot) {
        guard s.x > 0, s.y > 0, s.x < Grid.across - 1, s.y < Grid.down - 1, let i = Grid.index(s) else { return }
        open[i] = true
    }
    mutating func dig(_ r: Room) {
        for y in r.y..<r.y + r.h { for x in r.x..<r.x + r.w { dig(Spot(x, y)) } }
    }
    /// Digs a passage two squares wide with one bend.
    mutating func dig(from a: Spot, to b: Spot, acrossFirst: Bool) {
        let bend = acrossFirst ? Spot(b.x, a.y) : Spot(a.x, b.y)
        for (p, q) in [(a, bend), (bend, b)] {
            for y in min(p.y, q.y)...max(p.y, q.y) + 1 {
                for x in min(p.x, q.x)...max(p.x, q.x) + 1 { dig(Spot(x, y)) }
            }
        }
    }

    /// Whether nothing but floor lies between two places. The last square itself may be
    /// rock, so that walls can be seen.
    func clear(from a: Point, to b: Point) -> Bool {
        let way = b - a, end = Spot(b), steps = Int(way.length / 4) + 1
        for i in 1...steps {
            let s = Spot(a + way * (Double(i) / Double(steps)))
            if s == end { return true }
            if !isOpen(s) { return false }
        }
        return true
    }

    /// Steps from a square to every other one, or Int.max where there's no way.
    func steps(from start: Spot, around blocked: Set<Spot> = []) -> [Int] {
        var far = [Int](repeating: .max, count: Grid.across * Grid.down)
        guard let first = Grid.index(start) else { return far }
        far[first] = 0
        var queue = [start], at = 0
        while at < queue.count {
            let s = queue[at]
            at += 1
            let next = far[s.y * Grid.across + s.x] + 1
            for n in s.beside where isOpen(n) && !blocked.contains(n) {
                let i = n.y * Grid.across + n.x
                if far[i] == .max {
                    far[i] = next
                    queue.append(n)
                }
            }
        }
        return far
    }
}

/// SplitMix64, so a game can be replayed from its seed.
struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

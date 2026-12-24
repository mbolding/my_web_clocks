// Bosses — three of the old effects, grown large and angry: a glenz solid that loses its
// faces, a twister with gun ports on its sides, and a snake of copper balls.

import Foundation

class Boss {
    let name: String
    let whole: Double
    let level: Level
    var health: Double
    var at: Point
    var age = 0.0
    var hurt = 0.0
    var dead: Bool { health <= 0 }
    var left: Double { max(0, health / whole) }

    init(_ name: String, health: Double, at: Point, level: Level) {
        (self.name, self.health, self.at, self.level) = (name, health, at, level)
        whole = health
    }

    /// Fires each time so many seconds go by, sooner on the harder levels.
    private var clocks: [Int: Double] = [:]
    func every(_ seconds: Double, _ clock: Int, _ dt: Double) -> Bool {
        clocks[clock, default: seconds * 0.6] -= dt * level.rate
        guard clocks[clock]! <= 0 else { return false }
        clocks[clock] = seconds
        return true
    }

    func move(_ flight: Flight, _ dt: Double) {
        age += dt
        hurt = max(0, hurt - dt)
        if !dead { act(flight, dt) }
    }

    func harm(_ bite: Double) {
        health -= bite
        hurt = 0.06
    }

    func act(_ flight: Flight, _ dt: Double) {}
    /// Whether a shot at `p` is stopped, having done whatever harm it does.
    func shot(at p: Point, bite: Double, _ flight: Flight) -> Bool { false }
    func burnt(y: Double, half: Double, bite: Double, _ flight: Flight) {}
    func touches(_ p: Point, _ radius: Double) -> Bool { false }
}

/// A see-through solid of 24 faces, which break off one by one down to the core.
final class Glenz: Boss {
    static let faces = 24
    private var standing = Glenz.faces
    private var turn = 0.0
    /// How many faces are left. The last third of its health is the core alone.
    var facesLeft: Int { Int((Double(Glenz.faces) * (left - 0.33) / 0.67).rounded(.up)).clamped(0, Glenz.faces) }
    var bare: Bool { facesLeft == 0 }
    var radius: Double { bare ? 17 : 46 }

    init(_ level: Level) { super.init("GLENZ", health: 1200, at: Point(x: 460, y: 108), level: level) }

    override func act(_ flight: Flight, _ dt: Double) {
        let come = min(1, age / 2.5), pace = bare ? 1.7 : 0.8
        turn += dt * pace
        let place = Point(x: 292 + sin(turn * 0.7) * (bare ? 34 : 14), y: 108 + sin(turn) * (bare ? 66 : 42))
        at = Point(x: 460 + (place.x - 460) * come * (2 - come), y: place.y)
        guard age > 2.5 else { return }
        while standing > facesLeft {
            standing -= 1
            flight.note(.broke(at + Point(angle: Double(standing) * 2.4, 34)))
            if standing == 12 || standing == 0 { flight.call(.ring, .sine(y: 108, swing: 40, speed: 60), disk: true) }
        }
        if bare {
            if every(0.13, 0, dt) {
                for arm in 0..<2 { flight.bullet(from: at, angle: age * 2.1 + Double(arm) * .pi, speed: 68) }
            }
            if every(1.7, 1, dt) { flight.fan(from: at, count: 3, spread: 0.2, speed: 105, needle: true) }
        } else if standing > 12 {
            if every(1.9, 0, dt) { flight.burst(from: at, count: 14, speed: 62, turned: age) }
            if every(2.7, 1, dt) { flight.fan(from: at, count: 3, spread: 0.16, speed: 95, needle: true) }
        } else {
            if every(1.6, 0, dt) {
                flight.burst(from: at, count: 12, speed: 58, turned: age)
                flight.burst(from: at, count: 12, speed: 82, turned: age + 0.26)
            }
            if every(2.1, 1, dt) { flight.fan(from: at, count: 5, spread: 0.2, speed: 92, needle: true) }
            if every(5, 2, dt) { flight.call(.dart, .hunt(y: at.y, speed: 140)) }
        }
    }

    override func shot(at p: Point, bite: Double, _ flight: Flight) -> Bool {
        guard (p - at).length < radius else { return false }
        harm(bite)
        return true
    }
    override func burnt(y: Double, half: Double, bite: Double, _ flight: Flight) {
        if abs(y - at.y) < half + radius * 0.8 { harm(bite) }
    }
    override func touches(_ p: Point, _ radius: Double) -> Bool { (p - at).length < self.radius * 0.85 + radius }
}

/// A twisting column. Each gun port rides on one of its four sides and can only be hurt, and
/// can only fire, while that side faces you.
final class Twister: Boss {
    struct Port { let y: Double, side: Double; var health: Double }
    static let size = 25.0
    private(set) var ports: [Port]
    private var spin = 0.0, last = 0

    init(_ level: Level) {
        let each = 255.0
        ports = [36.0, 72, 108, 144, 180].enumerated().map { Port(y: $1, side: Double($0 * 3 % 4) * .pi / 2, health: each) }
        super.init("TWISTER", health: each * 5, at: Point(x: 450, y: 108), level: level)
        last = ports.count
    }

    /// How far round the column is turned at a height.
    func angle(_ y: Double) -> Double { spin + sin(y * 0.021 + age * 0.55) * 1.5 }
    /// 1 when a port looks straight at you, 0 edge on, less than that round the back.
    func facing(_ port: Port) -> Double { cos(angle(port.y) + port.side) }
    /// Where a port is, moving across the column as it turns.
    func spot(_ port: Port) -> Point { Point(x: at.x + sin(angle(port.y) + port.side) * Twister.size, y: port.y) }

    override func act(_ flight: Flight, _ dt: Double) {
        let come = min(1, age / 2.5), open = ports.filter { $0.health > 0 }
        at.x = 450 + (302 + sin(age * 0.5) * 16 - 450) * come * (2 - come)
        spin += dt * (0.75 + 0.22 * Double(5 - open.count))
        guard age > 2.8 else { return }
        if open.count < last {
            last = open.count
            if last == 3 || last == 1 { flight.call(.ring, .sine(y: 108, swing: 50, speed: 60), disk: true) }
        }
        for (i, port) in ports.enumerated() where port.health > 0 && facing(port) > 0.35 {
            let rest = open.count > 3 ? 1.5 : open.count > 1 ? 1.05 : 0.5
            if every(rest, i, dt) {
                if open.count > 1 { flight.aim(from: spot(port), speed: 88) } else { flight.fan(from: spot(port), count: 5, spread: 0.22, speed: 90) }
            }
        }
        // A wall of bullets from top to bottom, with a way through where a copper bar is.
        if every(open.count > 2 ? 6 : 4.6, 9, dt) {
            let gap = (flight.bars.first?.y ?? 108).clamped(34, 190)
            for y in stride(from: 10.0, through: 214, by: 13) where abs(y - gap) > 25 {
                flight.bullet(from: Point(x: at.x - 20, y: y), angle: .pi, speed: 66)
            }
        }
    }

    private func harm(port i: Int, _ bite: Double, _ flight: Flight) {
        guard ports[i].health > 0 else { return }
        let bite = min(bite, ports[i].health)
        ports[i].health -= bite
        harm(bite)
        if ports[i].health <= 0.001 {
            ports[i].health = 0
            if !ports.contains(where: { $0.health > 0 }) { health = 0 }
            flight.note(.broke(spot(ports[i])))
        }
    }

    override func shot(at p: Point, bite: Double, _ flight: Flight) -> Bool {
        guard abs(p.x - at.x) < Twister.size + 3 else { return false }
        if let i = ports.indices.first(where: { ports[$0].health > 0 && facing(ports[$0]) > 0.15 && abs(p.y - ports[$0].y) < 15 }) {
            harm(port: i, bite, flight)
        }
        return true
    }
    override func burnt(y: Double, half: Double, bite: Double, _ flight: Flight) {
        for i in ports.indices where facing(ports[i]) > 0.15 && abs(y - ports[i].y) < half + 8 { harm(port: i, bite, flight) }
    }
    override func touches(_ p: Point, _ radius: Double) -> Bool { abs(p.x - at.x) < Twister.size + radius }
}

/// The copperhead. Its body follows its head, takes little harm, and gets shorter.
final class Snake: Boss {
    static let longest = 24
    private var way = 0.0, standing = Snake.longest, reach = 0.0
    var length: Int { 7 + Int((Double(Snake.longest - 7) * left).rounded(.up)) }

    init(_ level: Level) { super.init("COPPERHEAD", health: 2000, at: Point(x: 440, y: 108), level: level) }

    /// Where the snake is, some way along its path.
    private func path(_ s: Double) -> Point {
        let wide = 78 + reach
        return Point(x: 292 - reach * 0.55 + sin(s * 0.73) * wide, y: 108 + sin(s * 1.21 + 0.6) * 74)
    }
    /// One of the balls of its body, 0 being just behind the head, and how near it is to you
    /// from -1 to 1. It slides in from the right when it arrives.
    func ball(_ i: Int) -> (at: Point, near: Double) {
        let s = way - Double(i + 1) * 0.105
        return (path(s) + slide, cos(s * 1.9))
    }
    func radius(_ i: Int) -> Double { 13 - 8 * Double(i) / Double(Snake.longest) }
    private var slide: Point { Point(x: 260 * pow(1 - min(1, age / 3), 2)) }
    /// Which way the head looks, 1 for left.
    private(set) var looks = 1.0

    override func act(_ flight: Flight, _ dt: Double) {
        let rage = left < 0.33 ? 2 : left < 0.66 ? 1 : 0
        way += dt * [0.95, 1.15, 1.35][rage]
        reach += ((rage == 2 ? 46 : rage == 1 ? 20 : 0) - reach) * dt * 0.5
        at = path(way) + slide
        looks += ((flight.at.x < at.x ? 1 : -1) - looks) * min(1, dt * 5)
        while standing > length {
            flight.note(.broke(ball(standing - 1).at))
            standing -= 1
            if standing == 18 || standing == 12 { flight.call(.ring, .sine(y: 108, swing: 50, speed: 60), disk: true) }
        }
        guard age > 3 else { return }
        if every([1.25, 1.15, 1.0][rage], 0, dt) { flight.fan(from: at, count: rage == 0 ? 3 : 5, spread: 0.2, speed: 98, needle: true) }
        if every([4.2, 3.6, 3.4][rage], 1, dt) {
            // Every other ball spits one out, above and below.
            for i in stride(from: 0, to: length, by: 3) {
                let p = ball(i).at
                flight.bullet(from: p, angle: .pi / 2 + 0.5, speed: 52)
                flight.bullet(from: p, angle: -.pi / 2 - 0.5, speed: 52)
            }
        }
        if rage > 0, every(rage == 1 ? 2.8 : 2.2, 2, dt) { flight.burst(from: at, count: 12, speed: 66, turned: age) }
        if rage == 2, every(4.5, 3, dt) { flight.call(.dart, .hunt(y: 40, speed: 150)); flight.call(.dart, .hunt(y: 176, speed: 150)) }
    }

    override func shot(at p: Point, bite: Double, _ flight: Flight) -> Bool {
        if (p - at).length < 19 { harm(bite); return true }
        for i in 0..<length where (p - ball(i).at).length < radius(i) + 2 {
            harm(bite * 0.4)
            return true
        }
        return false
    }
    override func burnt(y: Double, half: Double, bite: Double, _ flight: Flight) {
        if at.x > flight.at.x, abs(y - at.y) < half + 14 { harm(bite) }
        else if (0..<length).contains(where: { ball($0).at.x > flight.at.x && abs(ball($0).at.y - y) < half + 8 }) { harm(bite * 0.5) }
    }
    override func touches(_ p: Point, _ radius: Double) -> Bool {
        (p - at).length < 15 + radius || (0..<length).contains { (p - ball($0).at).length < self.radius($0) * 0.8 + radius }
    }
}

extension Comparable {
    func clamped(_ low: Self, _ high: Self) -> Self { min(max(self, low), high) }
}

// Bot — drives a tank tolerably, for the battle behind the title and for checking the balance
// after a change. `Manner` is what sort of player it stands in for.

import Foundation

struct Bot {
    enum Manner {
        /// Stops to aim, leads, keeps its front to the enemy and moves while loading.
        case fair
        /// Drives about with the trigger held and never aims.
        case masher
        /// Aims well but sits still out in the open.
        case sitter
    }
    var manner = Manner.fair
    /// How well it lays the gun, in radians.
    var slop = 0.006
    private var dice = Dice(state: 9), off = 0.0, clock = 0.0, bend = 0.0, seen = 0.0

    init(_ manner: Manner = .fair, slop: Double = 0.006, seed: UInt64 = 9) {
        (self.manner, self.slop) = (manner, slop)
        dice = Dice(state: seed)
    }

    mutating func drive(_ b: Battle) -> Drive {
        clock -= Battle.step
        if clock <= 0 {
            clock = dice.roll(0.5...1.4)
            off = dice.roll(-1...1) * slop
            bend = dice.roll(-1...1)
        }
        var out = Drive()
        func go(_ x: Double, _ y: Double) { (out.left, out.right) = Chassis.mixed(clamp(x, -1, 1), clamp(y, -1, 1)) }
        if manner == .masher {
            go(bend, 1)
            out.fire = true
            return out
        }
        let you = b.you
        guard let foe = b.enemies.filter({ !$0.dead }).min(by: {
            Land.way(you.at, $0.at).length * ($0.sees ? 1 : 2) < Land.way(you.at, $1.at).length * ($1.sees ? 1 : 2)
        }) else {
            if let crate = b.crate {
                let to = turn(bearing(Land.way(you.at, crate)) - you.heading)
                go(to * 2, abs(to) < 0.6 ? 1 : 0)
            }
            return out
        }
        let way = Land.way(you.at, foe.at), far = way.length
        let ahead = foe.velocity * (far / Battle.speed)
        let miss = turn(bearing(way + ahead) + off - you.heading)
        // A moment to notice somebody.
        seen = foe.sees ? seen + Battle.step : 0
        var x = miss * 5, y = 0.0
        if !foe.sees || far > 260 { y = abs(miss) < 0.7 ? 1 : 0 }
        // While loading, back and forth, front to them.
        else if b.load > 0.9, manner == .fair { y = far < 70 ? -1 : (Int(b.time / 3) % 2 == 0 ? 1 : -1) }
        out.zoom = y == 0 && far > 90 && abs(miss) < 0.15 ? 0.7 : 0
        go(x, y)
        out.fire = foe.sees && seen > 0.4 && b.wander < 0.006 && abs(miss - off) < 0.004 + 2 / far + slop
        return out
    }
}

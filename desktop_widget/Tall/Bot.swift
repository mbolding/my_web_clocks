// Bot — drives a machine tolerably, for checking the balance after a change. `Manner` is what
// sort of player it stands in for.

import Foundation

struct Bot {
    enum Manner {
        /// Leads, watches its heat, keeps moving in a walker and stops to shoot in a tank.
        case fair
        /// Wanders about with everything held down.
        case masher
        /// Aims well but never moves.
        case sitter
    }
    var manner = Manner.fair
    /// How well it lays the guns, in radians.
    var slop = 0.012
    private var dice: Dice, off = Point(), clock = 0.0, bend = 0.0, seen = 0.0, tired = false

    init(_ manner: Manner = .fair, slop: Double = 0.012, seed: UInt64 = 9) {
        (self.manner, self.slop) = (manner, slop)
        dice = Dice(state: seed)
    }

    mutating func drive(_ b: Battle) -> Drive {
        clock -= Battle.step
        if clock <= 0 {
            clock = dice.roll(0.5...1.4)
            off = Point(x: dice.roll(-1...1) * slop, y: dice.roll(-1...1) * slop)
            bend = dice.roll(-1...1)
        }
        var out = Drive()
        if manner == .masher {
            out.walk = Point(x: bend * 0.6, y: 1)
            out.twist.x = sin(b.time * 0.9)
            (out.right, out.left, out.trick) = (true, true, Int(b.time * 4) % 2 == 0)
            return out
        }
        let you = b.you
        guard let foe = b.enemies.filter({ !$0.dead }).min(by: {
            Land.way(you.at, $0.at).length * ($0.sees ? 1 : 2) < Land.way(you.at, $1.at).length * ($1.sees ? 1 : 2)
        }) else {
            if let crate = b.crate, manner == .fair {
                let to = turn(bearing(Land.way(you.at, crate)) - you.heading)
                out.walk = Point(x: clamp(to * 2, -1, 1), y: abs(to) < 0.6 ? 1 : 0)
            }
            return out
        }
        let way = Land.way(you.at, foe.at), far = way.length, main = b.ride.arms[0]
        let ahead = main.speed > 0 ? foe.velocity * (far / main.speed) : Point()
        let miss = turn(bearing(way + ahead) + off.x - you.turret)
        // A moment to notice somebody.
        seen = foe.sees ? seen + Battle.step : 0
        out.twist.x = clamp(miss * 5, -1, 1)
        let to = turn(bearing(way) - you.heading)
        if manner == .fair {
            if you.kind.walks {
                // Across them, first one way and then the other, or towards them if they're hidden or far.
                let hand = Int(b.time / 9) % 2 == 0 ? 1.0 : -1.0
                let want = !foe.sees || far > 230 ? to : to + hand * (far < 70 ? 1.7 : 1.15)
                out.walk = Point(x: clamp(turn(want) * 1.6, -1, 1), y: 1)
                if b.ride.trick == .jets { out.trick = !b.shells.filter { !$0.mine && $0.arm != .repeater && Land.way(you.at, Point(x: $0.at.x, y: $0.at.y)).length < 45 }.isEmpty }
            } else {
                let loading = b.loads[0] > 1
                out.walk = Point(x: clamp(to * 2, -1, 1), y: !foe.sees || far > 260 ? (abs(to) < 0.7 ? 1 : 0) : loading ? (far < 70 ? -1 : Int(b.time / 3) % 2 == 0 ? 1 : -1) : 0)
            }
        }
        // Lets it cool before it has to.
        if b.heat > 72 { tired = true } else if b.heat < 35 { tired = false }
        if b.ride.trick == .coolant, b.heat > 70 { out.trick = true }
        if b.ride.trick == .smoke, b.whole < 0.5, foe.sees, b.clouds.isEmpty, b.loads[0] > 1.5 { out.trick = Int(b.time * 2) % 2 == 0 }
        let near = abs(miss - off.x) < 0.006 + 2 / far + slop, ready = foe.sees && seen > 0.4 && !tired
        out.right = ready && near && (you.kind.walks || b.wander < 0.007)
        out.left = ready && (b.ride.arms[1] == .rockets ? b.lock >= 1 : near && far < 170)
        return out
    }
}

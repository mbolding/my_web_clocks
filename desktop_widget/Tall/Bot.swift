// Bot — drives a machine tolerably, for checking the balance after a change. `Manner` is what
// sort of player it stands in for.

import Foundation

/// Bots steer as people do, with the stick taken from where they're looking.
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
    private var dice: Dice, off = Point(), clock = 0.0, bend = 0.0, want: Double?, seen = 0.0, tired = false

    init(_ manner: Manner = .fair, slop: Double = 0.012, seed: UInt64 = 9) {
        (self.manner, self.slop) = (manner, slop)
        dice = Dice(state: seed)
    }

    mutating func drive(_ b: Battle) -> Drive {
        var out = steer(b)
        let much = out.walk.y == 0 ? abs(out.walk.x) : 1, back = out.walk.y < 0 ? -1.0 : 1
        let way = b.you.heading + out.walk.x / 1.6 - b.you.turret
        out.walk = out.walk.length > 0 ? Point(x: sin(way) * much * back, y: cos(way) * much * back) : Point()
        // What slides needn't turn first.
        if b.you.kind.slides, manner == .fair, let want { out.walk = Point(x: sin(want - b.you.turret), y: cos(want - b.you.turret)) }
        out.follow = true
        return out
    }

    private mutating func steer(_ b: Battle) -> Drive {
        want = nil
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
        let blind = b.ride == .mule
        guard let foe = b.enemies.filter({ !$0.dead }).min(by: {
            Land.way(you.at, $0.at).length * ($0.sees ? 1 : 2) < Land.way(you.at, $1.at).length * ($1.sees ? 1 : 2)
        }) else {
            if let crate = b.crate, manner == .fair {
                let to = turn(bearing(Land.way(you.at, crate)) - you.heading)
                out.walk = Point(x: clamp(to * 2, -1, 1), y: abs(to) < 0.6 ? 1 : 0)
                want = bearing(Land.way(you.at, crate))
            }
            return out
        }
        let way = Land.way(you.at, foe.markAt), far = way.length, main = blind && (foe.kind.flies || foe.sees && far < 110) ? b.ride.arms[1] : b.ride.arms[0]
        let ahead = foe.velocity * main.flight(far)
        let miss = turn(bearing(way + ahead) + off.x - you.turret)
        // A moment to notice somebody.
        seen = foe.sees ? seen + Battle.step : 0
        out.twist.x = clamp(miss * 5, -1, 1)
        let to = turn(bearing(way) - you.heading)
        if manner == .fair {
            if you.kind.walks || you.kind.slides {
                // Across them, first one way and then the other, or towards them if they're hidden or far.
                let hand = Int(b.time / 9) % 2 == 0 ? 1.0 : -1.0
                // A Ram and a Tick want to be close.
                let near = b.ride == .ram || b.ride == .tick ? 40.0 : 70, aim = !foe.sees || far > 230 ? to : to + hand * (far < near ? 1.7 : near < 70 && far > 60 ? 0.6 : 1.15)
                want = you.heading + aim
                out.walk = Point(x: clamp(turn(aim) * 1.6, -1, 1), y: 1)
                if b.ride.trick == .jets { out.trick = !b.shells.filter { !$0.mine && $0.arm != .repeater && Land.way(you.at, Point(x: $0.at.x, y: $0.at.y)).length < 45 }.isEmpty }
            } else {
                let loading = b.loads[0] > 1
                out.walk = Point(x: clamp(to * 2, -1, 1), y: !foe.sees || far > 260 ? (abs(to) < 0.7 ? 1 : 0) : loading ? (far < 70 ? -1 : Int(b.time / 3) % 2 == 0 ? 1 : -1) : 0)
            }
        }
        // Lets it cool before it has to.
        if b.heat > 72 { tired = true } else if b.heat < 35 { tired = false }
        if b.ride.trick == .coolant, b.heat > 70 { out.trick = true }
        let coming = b.shells.contains { !$0.mine && Land.way(you.at, Point(x: $0.at.x, y: $0.at.y)).length < 40 }
        if b.ride.trick == .shield, b.whole < 0.8, b.shield == 0, coming { out.trick = Int(b.time * 2) % 2 == 0 }
        if b.ride.trick == .mend, b.whole < 0.6 { out.trick = Int(b.time * 2) % 2 == 0 }
        if b.ride.trick == .charge, manner == .fair, far < 45, !foe.kind.flies, abs(miss) < 0.2, !b.burning ? b.fuel > 0.7 : true { out.trick = true }
        if b.ride.trick == .smoke, b.whole < 0.5, foe.sees, b.clouds.isEmpty, b.loads[0] > 1.5 { out.trick = Int(b.time * 2) % 2 == 0 }
        let near = abs(miss - off.x) < 0.006 + 2 / far + slop, ready = (foe.sees && seen > 0.4 || blind && !foe.sees && far < 240) && !tired
        out.right = ready && near && (you.kind.walks || b.ride == .skate || b.wander < (blind ? 0.03 : 0.007)) && !(blind && main == .repeater) && !(b.ride.arms[0] == .scatter && far > 95)
        out.left = ready && (b.ride.arms[1] == .rockets ? b.lock >= 1 : near && foe.sees && (!blind || main == .repeater) && far < (b.ride.arms[1] == .scatter ? 95 : b.ride.arms[1] == .lance ? 330 : 170))
        return out
    }
}

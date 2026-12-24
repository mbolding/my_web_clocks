// Bot — flies tolerably, for checking the balance after a change. `Manner` is what sort of player
// it stands in for.

import Foundation

struct Bot {
    enum Manner {
        /// Puts the sight on the ring, shoots in bursts, and dodges some of what comes.
        case fair
        /// Goes round in circles with everything held down.
        case masher
        /// Sits still with its brakes on, shooting at whatever goes by.
        case sitter
    }
    var manner = Manner.fair
    /// How well it aims, in radians, and how long it takes to notice things.
    var slop = 0.03
    private var dice: Dice, off = Point(), clock = 0.0, rest = 0.0, lazy = Point(), bank = 0.0, away = Vec()

    init(_ manner: Manner = .fair, slop: Double = 0.03, seed: UInt64 = 9) {
        (self.manner, self.slop) = (manner, slop)
        dice = Dice(state: seed)
    }

    mutating func drive(_ f: Fight) -> Drive {
        let you = f.you
        var out = Drive()
        clock -= Fight.step
        rest -= Fight.step
        if clock <= 0 {
            clock = dice.roll(0.3...0.9)
            off = Point(x: dice.roll(-1...1) * slop, y: dice.roll(-1...1) * slop)
        }
        if manner == .masher {
            out.steer = Point(x: sin(f.time * 0.5), y: sin(f.time * 0.8) * 0.5)
            (out.fire, out.missile, out.throttle) = (true, Int(f.time * 6) % 2 == 0, sin(f.time) > 0 ? 1 : 0)
            out.dodge = Int(f.time) % 2 == 0 ? 1 : -1
            return out
        }
        guard let t = f.target, let p = f.lead(t) else { return out }
        // Round to the ring, the way a thumb does it: hard over when it's far off, gently at the end.
        let v = you.way.into(p - you.at), far = size(t.at - you.at)
        let miss = Point(x: atan2(v.y, v.x) + off.x, y: atan2(v.z, max(1, (v.x * v.x + v.y * v.y).squareRoot())) + off.y)
        var want = Point(x: clamp(miss.x * 2.6, -1, 1), y: clamp(miss.y * 2.6, -1, 1))
        if manner == .fair {
            // Steers off anything big in front.
            for (at, r) in f.rocks.map({ ($0.at, $0.radius) }) {
                let d = you.way.into(at - you.at)
                if d.x > 0, d.x < 130 + r, abs(d.y) < r + 14, abs(d.z) < r + 14 { want = Point(x: d.y > 0 ? -1 : 1, y: d.z > 0 ? -0.6 : 0.6) }
            }
            // Goes past the big ships and round again, rather than into them.
            bank -= Fight.step
            if let hulk = f.hulk {
                if let out = hulk.push(you.at + you.way.f * 120, 26) { (bank, away) = (4.5, unit(out)) }
                if bank > 0, size(you.at - hulk.at) < 520 {
                    let v = you.way.into(unit(away + unit(you.at - hulk.at) + you.way.f * 0.4))
                    want = Point(x: v.y, y: v.z).unit
                }
            }
            if far > 520, abs(miss.x) < 0.5 { out.throttle = 1 }
            if abs(miss.x) > 1.2, far < 260 { out.throttle = -1 }
            let close = f.bolts.contains { !$0.mine && size($0.at - you.at) < 60 && dot($0.going, you.at - $0.at) > 0 } || f.rockets.contains { !$0.mine && size($0.at - you.at) < 110 }
            if close, dice.roll(0...1) < 0.05 { out.dodge = dice.roll(0...1) < 0.5 ? 1 : -1 }
        } else { out.throttle = -1 }
        // A stick can't be flicked across in no time.
        lazy += (want - lazy) * min(1, Fight.step * 8)
        out.steer = lazy
        if you.heat > 0.8 { rest = 1.2 }
        out.fire = rest <= 0 && far < 500 && hypot(miss.x - off.x, miss.y - off.y) < 0.09
        out.missile = manner == .fair && f.lock >= 1 && far > 160 && Int(f.time * 5) % 2 == 0
        return out
    }
}

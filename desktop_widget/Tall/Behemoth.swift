// Behemoth — the last enemy: a crawler as big as a street, rolling at the gate you're there to
// hold. Its guns, its rocket racks and its two treads are each knocked off by themselves. Losing
// tread slows it, losing guns quietens it, and with every gun gone its armour is open. It's in
// the spirit of the old board games about one huge tank against everybody.

import Foundation

/// Something on the crawler that can be shot off it.
struct Mount {
    enum Sort { case main, side, rack, tread }
    let sort: Sort, name: String
    /// Its middle, and half its size, on the hull: ahead, to the right and up.
    let spot: Vec, half: Vec
    /// What it fires, which way it rests from straight ahead, and how far round from there it goes.
    var arm: Arm?, rest = 0.0, reach = 0.0
    let full: Double
    var life: Double
    var load = 0.0, windup = 0.0, burst = 0, error = Point(), way = 0.0
    var flash = 0.0
    /// Whether there's a clear shot at it from where you are.
    var seen = false
    var gone: Bool { life <= 0 }

    init(_ sort: Sort, _ name: String, _ spot: Vec, _ half: Vec, _ full: Double, _ arm: Arm? = nil, rest: Double = 0, reach: Double = 0) {
        (self.sort, self.name, self.spot, self.half, self.full, self.arm, self.rest, self.reach) = (sort, name, spot, half, full, arm, rest, reach)
        (life, way) = (full, rest)
    }

    var worth: Int { switch sort { case .main: 800; case .side: 300; case .rack: 400; case .tread: 600 } }
    /// Seconds between its shots.
    var wait: Double { switch sort { case .main: 6.5; case .side: 7; case .rack: 11.5; case .tread: 0 } }
    /// How far off it opens fire: the great guns as far as you can hit it from, so that there's no hanging back.
    var range: Double { switch sort { case .main: 430; case .rack: 340; default: 260 } }
    /// How far its muzzle is from its middle.
    var long: Double { switch sort { case .main: 8; case .side: 3.4; default: 1.5 } }

    static let all = [
        Mount(.main, "FORE GUN", Vec(8.2, 0, 9.0), Vec(3.2, 2.7, 1.8), 165, .hammer, rest: 0, reach: 2.4),
        Mount(.main, "AFT GUN", Vec(-9.6, 0, 9.0), Vec(3.2, 2.7, 1.8), 165, .hammer, rest: .pi, reach: 2.4),
        Mount(.side, "SIDE GUN", Vec(7.5, 8.4, 5.7), Vec(1.8, 1.4, 1.3), 75, .repeater, rest: .pi / 2, reach: 1.6),
        Mount(.side, "SIDE GUN", Vec(7.5, -8.4, 5.7), Vec(1.8, 1.4, 1.3), 75, .repeater, rest: -.pi / 2, reach: 1.6),
        Mount(.side, "SIDE LANCE", Vec(-7.5, 8.4, 5.7), Vec(1.8, 1.4, 1.3), 75, .lance, rest: .pi / 2, reach: 1.6),
        Mount(.side, "SIDE LANCE", Vec(-7.5, -8.4, 5.7), Vec(1.8, 1.4, 1.3), 75, .lance, rest: -.pi / 2, reach: 1.6),
        Mount(.rack, "ROCKETS", Vec(-1.0, 5.6, 8.5), Vec(1.9, 1.5, 1.4), 85, .rockets, rest: 0, reach: 9),
        Mount(.rack, "MORTAR", Vec(-1.0, -5.6, 8.5), Vec(1.9, 1.5, 1.4), 85, .mortar, rest: 0, reach: 9),
        Mount(.tread, "RIGHT TREAD", Vec(0, 7.4, 2.1), Vec(16.4, 1.7, 2.2), 300),
        Mount(.tread, "LEFT TREAD", Vec(0, -7.4, 2.1), Vec(16.4, 1.7, 2.2), 300),
    ]
}

extension Machine {
    var giant: Bool { kind == .giant }
    var stance: Outlook.Stance { Outlook.Stance(at: Vec(at.x, at.y, z), heading: heading, pitch: pitch, roll: roll) }
    /// Where a place out in the world is on the hull.
    func inside(_ p: Vec) -> Vec {
        let s = stance, way = Land.way(s.at, p)
        return Vec(dot(way, s.x), dot(way, s.y), dot(way, s.z))
    }
    /// What to point at: the part of a giant the sight has picked out, or the middle of anything else.
    var mark: Vec {
        guard giant else { return middle }
        return stance(focus.map { mounts[$0].spot } ?? Vec(-1, 0, 9))
    }
    var markAt: Point { giant ? { Point(x: $0.x, y: $0.y) }(mark) : at }
    /// Whether every gun is gone, which leaves its armour open.
    var bare: Bool { giant && mounts.allSatisfy { $0.gone || $0.sort == .tread } }
    /// How much of its treads are left, from 0 to 1.
    var tread: Double {
        var much = 0.0
        for m in mounts where m.sort == .tread && !m.gone { much += 0.2 + 0.3 * m.life / m.full }
        return much
    }

    /// Whether a place on the hull is inside its armour.
    func solid(_ l: Vec, _ extra: Double = 0) -> Bool {
        guard l.z > -1 else { return false }
        return abs(l.x) < 16.4 + extra && abs(l.y) < 9 + extra && l.z < 4.4 + extra
            || abs(l.x) < 14.5 + extra && abs(l.y) < 7.4 + extra && l.z < 7.2 + extra
            || abs(l.x + 1) < 3.8 + extra && abs(l.y) < 3.2 + extra && l.z < 15 + extra
    }
    /// The nearest part still on it to a place on the hull, if it's near enough.
    func part(_ l: Vec, _ extra: Double) -> Int? {
        var best: Int?, least = Double.infinity
        for (i, m) in mounts.enumerated() where !m.gone {
            let d = l - m.spot, out = Vec(max(0, abs(d.x) - m.half.x), max(0, abs(d.y) - m.half.y), max(0, abs(d.z) - m.half.z)), far = size(out)
            if far <= extra, far < least { (best, least) = (i, far) }
        }
        return best
    }
    /// How far a place on the ground is from its sides, and the nearest place on them.
    func gap(_ p: Point) -> Double {
        let way = Land.way(at, p), f = forward
        return Point(x: max(0, abs(way.along(f)) - body.x), y: max(0, abs(way.x * f.y - way.y * f.x) - body.y)).length
    }
    func near(_ p: Point, _ up: Double) -> Vec {
        let l = inside(Vec(p.x, p.y, z))
        return stance(Vec(clamp(l.x, -body.x, body.x), clamp(l.y, -body.y, body.y), up))
    }
}

extension Battle {
    /// How fast it comes on, whole.
    private var pace: Double { Kind.giant.speed * [0.8, 1, 1.15][level.rawValue] }
    /// How far it still has to go.
    var threat: Double? {
        guard let e = enemies.first(where: { $0.giant && !$0.dead }), let gate else { return nil }
        return max(0, Land.way(e.at, gate).length - 26)
    }

    // MARK: What it does

    func loom(_ e: Machine, _ dt: Double) {
        e.age += dt
        for i in e.mounts.indices { e.mounts[i].flash = max(0, e.mounts[i].flash - dt * 3) }
        e.flash = max(0, e.flash - dt * 3)
        guard let gate else { return }
        let to = Land.way(e.at, gate), halt = e.dead || fallen != nil
        let want = halt ? 0 : pace * e.tread, speed = e.speed + clamp(want - e.speed, -2 * dt, 0.8 * dt)
        (e.left, e.right) = (speed, speed)
        if !halt { e.heading = turn(e.heading + clamp(turn(bearing(to) - e.heading), -1, 1) * 0.2 * min(1, speed) * dt) }
        let was = e.at
        e.at += e.forward * (speed * dt)
        e.at = Point(x: e.at.x - 1024 * (e.at.x / 1024).rounded(.down), y: e.at.y - 1024 * (e.at.y / 1024).rounded(.down))
        e.settle(dt, on: land)
        if e.dead { return }
        // It flattens whatever is in its way, and leaves a road behind it.
        if Int(was.x + was.y) != Int(e.at.x + e.at.y) {
            for side in [-7.4, 7.4] { for x in [-15.0, -13] { let p = e.stance(Vec(x, side, 0)); land.mark(Point(x: p.x, y: p.y)) } }
        }
        for i in plants.indices where plants[i].fell == nil && e.gap(plants[i].at) < 1 { fell(i, e.heading) }
        for i in blocks.indices where blocks[i].fell == nil && blocks[i].style != Block.fort && e.gap(blocks[i].at) < max(blocks[i].half.x, blocks[i].half.y) { topple(i) }
        if to.length < 26, fallen == nil, won == nil {
            for i in blocks.indices where blocks[i].style == Block.fort && blocks[i].fell == nil { topple(i, true) }
            fall()
        }
        guard !you.dead, won == nil, fallen == nil else { return }
        for i in e.mounts.indices where !e.mounts[i].gone && e.mounts[i].arm != nil { serve(e, i, dt) }
    }

    /// One of its guns, which follows you, gives warning and fires, as the smaller machines do.
    private func serve(_ e: Machine, _ i: Int, _ dt: Double) {
        var m = e.mounts[i]
        defer { e.mounts[i] = m }
        let arm = m.arm!, at = e.stance(m.spot), way = Land.way(Point(x: at.x, y: at.y), you.at), far = way.length
        let flight = arm == .lance || arm == .rockets ? 0 : arm == .mortar ? arm.flight(far) * 0.7 : far / Battle.theirs
        let spot = way + you.velocity * flight + m.error
        let off = turn(bearing(spot) - e.heading - m.rest), inReach = abs(off) < m.reach
        let swing = turn(m.rest + clamp(off, -m.reach, m.reach) - m.way), most = (m.sort == .main ? 0.7 : 1.3) * dt
        // Not through its own tower, but the long way round doesn't matter from here.
        m.way = turn(m.way + clamp(swing, -most, most))
        func shot() {
            let aim = e.heading + m.way, f = headed(aim)
            loose(e, arm, max(8, spot.length - m.long), gun: (at + Vec(f.x, f.y, 0) * m.long, aim))
        }
        if m.burst > 0 {
            m.load -= dt
            if m.load <= 0 {
                m.burst -= 1
                shot()
                m.load = m.burst > 0 ? 0.11 : m.wait * level.wait * dice.roll(0.85...1.2)
            }
            return
        }
        if m.windup > 0 {
            m.windup -= dt
            guard m.windup <= 0 else { return }
            m.windup = 0
            m.load = m.wait * level.wait * dice.roll(0.85...1.2)
            if arm == .repeater { (m.burst, m.load) = (6, 0) } else { shot() }
            return
        }
        m.load -= dt * (e.sees || arm == .mortar ? 1 : 0.4)
        guard m.load <= 0, e.sees || arm == .mortar, inReach, far < m.range, abs(swing) < 0.05 else { return }
        // Only so many at once, whoever they belong to.
        guard e.mounts.filter({ $0.windup > 0 || $0.burst > 0 }).count < 2 else { return }
        m.windup = arm == .rockets ? 1.2 : 0.95
        let astray = (1.6 + far * 0.026 + min(4.6, you.velocity.length * 0.24)) * (1.15 - 0.85 * ranged) * level.miss
        m.error = Point(angle: dice.roll(0...2 * .pi), astray * dice.roll(0...1)) + (arm == .lance ? you.velocity * -0.28 : Point())
        events.append(arm == .rockets || arm == .mortar ? .incoming : .aimed)
    }

    // MARK: What is done to it

    /// Which part of it the sight is nearest to, of those with nothing in the way.
    func pick(_ e: Machine) {
        guard !e.bare else { return e.focus = nil }
        var best: Int?, least = Double.infinity
        for (i, m) in e.mounts.enumerated() where !m.gone && m.seen {
            let way = Land.way(eye, e.stance(m.spot)), flat = Point(x: way.x, y: way.y)
            let off = Point(x: turn(bearing(flat) - you.turret), y: (atan2(way.z, max(1, flat.length)) - you.tilt) * 0.6).length * (i == e.focus ? 0.6 : 1)
            if off < least { (best, least) = (i, off) }
        }
        e.focus = best
    }

    /// Whether its own bulk is in the way of each part.
    func survey(_ e: Machine) {
        let from = e.inside(eye)
        for i in e.mounts.indices {
            let m = e.mounts[i], way = m.spot - from, long = size(way), stop = max(m.half.y, m.half.z) + 1.4
            var t = max(0, long - 60), clear = true
            while t < long - stop {
                if e.solid(from + way * (t / long), -0.1) {
                    clear = false
                    break
                }
                t += 0.7
            }
            // A tread is seen from its own side, or end on.
            e.mounts[i].seen = m.sort == .tread ? from.y * m.spot.y > 0 && abs(from.y) > 8 || abs(from.x) > 17 : clear
        }
    }

    /// A hit on it: on a part, or on armour that hardly minds while it still has a gun.
    func chip(_ e: Machine, _ punch: Double, at p: Vec, going: Vec, reach: Double = 0.7) {
        if let i = e.part(e.inside(p), reach) {
            e.mounts[i].life -= punch
            e.mounts[i].flash = min(1, e.mounts[i].flash + punch / 30)
            if punch > 25 {
                (e.mounts[i].windup, e.mounts[i].burst) = (0, 0)
                e.mounts[i].load = max(e.mounts[i].load, 1.2)
            }
            return e.mounts[i].gone ? tear(e, i) : events.append(.struck(p, 1, false))
        }
        let side = e.side(going)
        e.life -= punch * (e.bare ? 1 : side == 2 ? 0.35 : 0.12)
        if e.bare || side == 2 { e.flash = min(1, e.flash + punch / 60) }
        if e.life <= 0 { return finish(e, side) }
        events.append(e.bare || side == 2 ? .struck(p, 1, false) : .blocked(p))
    }

    private func tear(_ e: Machine, _ i: Int) {
        let m = e.mounts[i], paid = m.worth * pay * level.pay
        (e.mounts[i].life, e.mounts[i].windup, e.mounts[i].burst) = (0, 0, 0)
        if e.focus == i { e.focus = nil }
        score += paid
        salvage += m.worth / 10
        events.append(.torn(e.stance(m.spot), m.name, paid))
        if m.sort == .tread, e.tread == 0 { events.append(.halted) } else if e.bare { events.append(.bared) }
        // Help comes for both sides as it's whittled down.
        let lost = e.mounts.filter(\.gone).count
        if lost % 3 == 2 { drop() }
        if lost == 3 || lost == 6 {
            let from = bearing(Land.way(you.at, e.at))
            let pair: [Kind] = lost == 3 ? [.tank(.scout), .tank(.scout)] : [.car(.skate), .tank(.medium)]
            for (i, kind) in pair.enumerated() { arrive(kind, from + (i == 0 ? -0.5 : 0.5)) }
        }
    }
}

// MARK: - Drawing

struct BehemothParts {
    var hull = Solid(), vents = Solid(), treads = [Solid(), Solid()], main = Solid(), side = Solid(), lance = Solid(), rack = Solid(), tube = Solid(), stump = Solid()

    init(_ livery: Vec) {
        let dark = Vec(0.15, 0.14, 0.17), steel = Vec(0.36, 0.35, 0.39), plate = livery * 0.45 + Vec(0.14, 0.13, 0.16), lamp = Vec(1, 0.78, 0.36), fire = Vec(1, 0.42, 0.12)
        // The hull: a ram for a nose, a deck, and a tower with a bridge near the top.
        hull.slab((-14.5, 14.2, 5.6, 1.4), (-14.5, 15.2, 7.4, 4.6), dark)
        hull.slab((-14.6, 15.2, 7.4, 4.6), (-14.0, 11.6, 7.0, 7.2), plate)
        hull.slab((14.6, 16.8, 5.0, 1.2), (14.0, 15.4, 6.2, 5.0), livery)
        for y in [-4.4, -2.2, 0, 2.2, 4.4] { hull.slab((15.6, 17.6, 0.35, 1.6), (15.0, 15.6, 0.35, 4.6), y: y, steel) }
        for y in [-7.42, 7.42] { hull.slab((-13.6, 12.2, 0.12, 6.0), (-13.6, 12.0, 0.12, 6.5), y: y, livery) }
        hull.slab((-4.8, 2.8, 3.2, 7.2), (-4.0, 1.8, 2.7, 11.6), plate * 0.92)
        hull.slab((-3.9, 2.4, 3.3, 11.6), (-3.6, 1.6, 2.9, 14.0), livery)
        hull.slab((2.1, 2.5, 2.8, 12.2), (1.9, 2.25, 2.7, 13.2), lamp, glows: true)
        for y in [-3.32, 3.32] { hull.slab((-3.0, 1.4, 0.06, 12.3), (-3.0, 1.4, 0.06, 13.0), y: y * 0.96, lamp, glows: true) }
        hull.slab((-3.0, -2.6, 0.2, 14.0), (-2.9, -2.7, 0.1, 19.0), dark)
        hull.slab((-1.4, 0.6, 1.4, 14.0), (-1.2, 0.2, 1.0, 14.9), steel)
        for y in [-3.9, 3.9] { hull.slab((-6.6, -5.0, 0.7, 7.2), (-6.7, -5.4, 0.55, 12.4), y: y, dark) }
        // Its engines, behind and through the sides of the tower, which show once it's open.
        for y in [-3.6, 0, 3.6] { hull.slab((-14.75, -14.6, 1.3, 2.4), (-14.75, -14.6, 1.3, 5.6), y: y, fire, glows: true) }
        for y in [-3.1, 3.1] { for x in [-3.2, -1.0, 1.2] { vents.slab((x - 0.7, x + 0.7, 0.35, 8.0), (x - 0.7, x + 0.7, 0.35, 11.0), y: y, fire, glows: true) } }
        vents.slab((2.3, 2.9, 1.8, 8.0), (1.8, 2.3, 1.6, 11.0), fire, glows: true)
        // The left one and the right one, each with its wheels outwards.
        treads[0].tread(-0.001, 16.4, 4.3, 1.65, wheels: 11)
        treads[1].tread(0.001, 16.4, 4.3, 1.65, wheels: 11)
        // The guns: two in the great turrets, one in each at the sides.
        main.slab((-3.0, 2.8, 2.6, -1.8), (-2.6, 1.6, 2.0, 1.4), livery * 0.9)
        main.slab((-1.4, 0.2, 0.9, 1.4), (-1.3, 0, 0.7, 2.0), steel)
        for y in [-1.0, 1.0] {
            main.slab((1.8, 8.4, 0.36, -0.4), (1.8, 8.4, 0.36, 0.4), y: y, dark)
            main.slab((7.4, 9.0, 0.55, -0.6), (7.4, 9.0, 0.55, 0.6), y: y, steel * 0.7)
        }
        for (long, tip) in [(3.4, dark), (4.0, Vec(0.3, 0.75, 1.0))] {
            var s = Solid()
            s.slab((-1.6, 1.5, 1.3, -1.2), (-1.3, 1.0, 1.0, 1.2), plate * 1.15)
            s.slab((1.2, long, 0.24, -0.25), (1.2, long, 0.24, 0.25), dark)
            s.slab((long, long + 0.3, 0.3, -0.3), (long, long + 0.3, 0.3, 0.3), tip, glows: long > 3.5)
            if long > 3.5 { lance = s } else { side = s }
        }
        rack.slab((-1.8, 1.8, 1.5, -1.3), (-1.8, 1.8, 1.5, 1.4), livery * 0.8)
        for y in [-0.95, 0, 0.95] { for z in [-0.6, 0.7] { rack.slab((1.8, 1.9, 0.32, z - 0.35), (1.8, 1.9, 0.32, z + 0.35), y: y, Vec(1, 0.4, 0.2), glows: true) } }
        tube.slab((-1.7, 1.7, 1.4, -1.3), (-1.4, 1.4, 1.2, -0.2), steel)
        tube.slab((-1.2, 0.4, 0.8, -0.4), (0.6, 2.0, 0.75, 2.6), livery * 0.8)
        tube.slab((0.5, 2.1, 0.9, 2.5), (0.7, 2.3, 0.9, 2.9), dark)
        // What's left where something was.
        stump.slab((-1.5, 1.4, 1.3, -1.6), (-1.0, 0.6, 0.8, -0.5), Vec(0.3, 0.2, 0.16))
        stump.slab((0.2, 1.1, 0.2, -1.4), (0.9, 1.7, 0.15, 0.3), y: 0.5, dark)
    }
}

extension Models {
    func behemoth(_ m: Machine, _ parts: BehemothParts, _ view: Outlook, _ clock: Double) {
        var body = m.stance
        if m.dead { body = Outlook.Stance(at: body.at - Vec(0, 0, min(1.2, m.age * 0.3)), heading: m.heading, pitch: m.pitch - min(0.05, m.age * 0.01), roll: m.roll + min(0.09, m.age * 0.02)) }
        else { body.at.z += sin(clock * 37) * 0.03 }
        view.draw(parts.hull, body, burnt: m.dead, flash: m.flash)
        if m.bare, !m.dead, Int(clock * 5) % 3 > 0 { view.draw(parts.vents, body) }
        for mount in m.mounts {
            let at = body(mount.spot)
            if mount.sort == .tread {
                view.draw(parts.treads[mount.spot.y > 0 ? 1 : 0], Outlook.Stance(at: body(Vec(0, mount.spot.y, mount.gone ? -0.7 : 0)), heading: m.heading, pitch: m.pitch, roll: m.roll), burnt: mount.gone || m.dead, flash: mount.flash)
                continue
            }
            var way = Outlook.Stance(at: at, heading: m.heading + mount.way, pitch: mount.sort == .main ? 0.04 : 0)
            if mount.gone || m.dead {
                way.at = body(mount.spot - Vec(0, 0, 0.2))
                view.draw(parts.stump, way, size: mount.sort == .main ? 1.7 : 1, burnt: true)
                continue
            }
            let shape = switch mount.arm { case .hammer: parts.main; case .lance: parts.lance; case .rockets: parts.rack; case .mortar: parts.tube; default: parts.side }
            view.draw(shape, way, flash: mount.flash)
            if mount.windup > 0 {
                let k = 1 - min(1, mount.windup / 0.95)
                view.puff(way(Vec(mount.long + 0.6, 0, mount.arm == .mortar ? 2.6 : 0)), 0.7 + k, mount.arm == .lance ? ink(0.2, 0.5 + 0.5 * k, 1) : ink(1, 0.25 + 0.5 * k, 0.1), .light, least: 2)
            }
        }
    }
}

extension Solid {
    /// The gate: two towers with a door between them, and a light over it. It's drawn as a house is.
    static func gate(_ b: Block) -> Solid {
        var s = Solid()
        let stone = Vec(0.62, 0.60, 0.62), trim = Vec(0.24, 0.50, 0.56), dark = Vec(0.20, 0.21, 0.26), lamp = Vec(1.0, 0.86, 0.5), x = b.half.x, y = b.half.y, h = b.tall
        for i in [-1.0, 1] {
            let mid = i * (x - 4)
            s.block((mid - 4, mid + 4, y, 0), (mid - 3.4, mid + 3.4, y * 0.85, h), stone)
            s.block((mid - 4.2, mid + 4.2, y + 0.3, h), (mid - 4.2, mid + 4.2, y + 0.3, h + 1.6), trim)
            for z in [5.0, 9, 13] where z < h - 2 { for side in [-1.0, 1] { s.block((mid - 0.5, mid + 0.5, 0.1, z), (mid - 0.5, mid + 0.5, 0.1, z + 2), y: side * y * 0.98, lamp, glows: true) } }
        }
        s.block((-x + 7, x - 7, y * 0.5, 0), (-x + 7, x - 7, y * 0.5, h * 0.62), dark)
        s.block((-x + 7, x - 7, y * 0.7, h * 0.62), (-x + 7, x - 7, y * 0.7, h * 0.8), stone * 0.9)
        s.block((-0.12, 0.12, y * 0.53, 0), (-0.12, 0.12, y * 0.53, h * 0.62), lamp, glows: true)
        return s
    }
}

// MARK: - The panel's word on it

extension Dash {
    /// Its parts, each the colour of what's left of it, and how far it has to go.
    static func behemoth(_ b: Battle, clock: Double, on s: Screen) {
        guard let e = b.enemies.first(where: { $0.giant && !$0.dead }), let far = b.threat else { return }
        s.box(4, 4, 92, 33, 0xFF04080C, .veil(170))
        func tone(_ m: Mount) -> Ink { m.gone ? 0xFF3A2A30 : m.life < m.full * 0.4 ? red : m.life < m.full * 0.8 ? amber : green }
        // Seen from above, with its nose to the right.
        for (i, m) in e.mounts.enumerated() {
            let x = 48 + Int((m.spot.x * 2.2).rounded()), y = 20 + Int((m.spot.y * 1.4).rounded())
            let c = i == e.focus && Int(clock * 6) % 2 == 0 ? 0xFFFFFFFF : tone(m)
            if m.sort == .tread { s.box(12, y - 1, 72, 3, c) } else if m.sort == .main { s.box(x - 4, y - 3, 9, 7, c) } else { s.box(x - 2, y - 1, 5, 3, c) }
        }
        let core = e.life / e.kind.life
        s.box(36, 18, 20, 5, dark)
        s.box(36, 18, Int((20 * core).rounded(.up)), 5, e.bare && Int(clock * 6) % 2 == 0 ? 0xFFFFFFFF : e.bare ? red : 0xFF6A7A84)
        let line = "GATE \(Int(far)) M", close = far < 120
        s.box(376 - Screen.wide(line), 4, Screen.wide(line) + 4, 11, 0xFF04080C, .veil(170))
        s.write(line, 378 - Screen.wide(line), 6, close ? (Int(clock * 4) % 2 == 0 ? red : cream) : amber)
    }
}

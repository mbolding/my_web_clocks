// Minds — what the enemies decide: where to go, when to stop, and when to shoot. Each kind has a
// habit of its own, and each gives a moment's warning before it fires.

import Foundation

extension Battle {
    func think(_ e: Machine, _ dt: Double) {
        e.age += dt
        e.flash = max(0, e.flash - dt * 3)
        func go(_ gas: Double, _ bend: Double) {
            if e.kind.walks { _ = e.walk(e.lame || e.dead ? 0 : gas, e.lame || e.dead ? 0 : bend, best: e.kind.speed, spin: e.kind.spin, dt, on: land) }
            else { e.roll(clamp(gas + bend, -1, 1), clamp(gas - bend, -1, 1), best: e.kind.speed, spin: e.kind.spin, dt, on: land) }
        }
        if e.dead { return go(0, 0) }
        let way = Land.way(e.at, you.at), far = way.length, toYou = bearing(way)
        e.clock -= dt
        var want = e.heading, gas = 0.0
        func circle(_ near: Double, _ out: Double) {
            if e.clock <= 0 {
                e.clock = dice.roll(4...9)
                e.hand = dice.roll(0...1) < 0.5 ? -1 : 1
            }
            want = far > out ? toYou + 0.25 * e.hand : toYou + e.hand * (.pi / 2 - clamp((far - near) / 60, -0.9, 0.9))
            gas = 1
        }
        switch e.kind {
        case .tank(.scout): circle(60, 140)
        case .walker(.heron): circle(85, 150)
        case .tank(.medium):
            // Goes to a place, stops to fire once or twice, and goes to another.
            if let goal = e.goal {
                let to = Land.way(e.at, goal)
                (want, gas) = (bearing(to), 1)
                if to.length < 9 || e.clock <= 0 && e.sees {
                    e.goal = nil
                    e.clock = 7
                    e.shots = dice.roll(0...1) < 0.5 ? 1 : 2
                }
            } else {
                want = toYou
                if e.shots <= 0 || (e.clock <= 0 && !e.sees) || e.clock < -6 { choose(e, far) }
            }
        case .tank(.heavy): (want, gas) = (toYou, !e.sees || far > 150 ? 1 : 0)
        case .walker(.ox): (want, gas) = (far > 75 ? toYou + 0.5 * e.hand : toYou + 1.4 * e.hand, !e.sees || far > 100 ? 1 : 0.55)
        case .tank(.landship), .walker(.colossus): (want, gas) = (far > 100 ? toYou : toYou + 0.9 * e.hand, far > 75 ? 1 : 0.5)
        }

        // Keep out of the way of the others, and round the houses.
        for other in enemies where other !== e && gas > 0 {
            let gap = Land.way(e.at, other.at)
            if gap.length < 20, abs(turn(bearing(gap) - want)) < 0.8 { want += turn(bearing(gap) - want) > 0 ? -0.9 : 0.9 }
        }
        if gas > 0, e.kind.scale == 1 {
            for b in blocks where b.fell == nil {
                let gap = Land.way(e.at, b.at)
                guard gap.length < 26, abs(turn(bearing(gap) - want)) < 0.75 else { continue }
                want += turn(bearing(gap) - want) > 0 ? -1.1 : 1.1
                break
            }
            // Held up by a bank: try round it.
            let ahead = (land.height(e.at + e.forward * 6) - land.height(e.at)) / 6
            e.stuck = ahead > (e.kind.walks ? 1.3 : 0.8) ? 1.4 : max(0, e.stuck - dt)
            if e.stuck > 0 { want = e.heading + 1.2 * e.hand }
        }
        let off = turn(want - e.heading)
        go(gas * max(0, 1 - abs(off) * 0.8), clamp(off * 2.4, -1, 1))

        // The guns follow where you will be, more or less.
        let arm = e.kind.arms[e.turnAbout % e.kind.arms.count]
        let flight = arm == .lance ? 0 : far / Battle.theirs, ahead = you.dead ? Point() : you.velocity * (arm == .rockets ? 0 : flight)
        let spot = way + ahead + e.error
        let swing = turn(bearing(spot) - e.turret), most = (e.kind == .tank(.heavy) ? 0.8 : e.kind.scale > 1 ? 0.9 : 1.4) * dt
        e.turret = turn(e.turret + clamp(swing, -most, most))
        // A walker's torso only goes so far round.
        if e.kind.walks { e.turret = turn(e.heading + clamp(turn(e.turret - e.heading), -1.9, 1.9)) }
        e.tilt += (atan2(eye.z - 2 - e.crown.z, max(5, far)) - e.tilt) * min(1, dt * 3)
        guard !you.dead, won == nil else { return (e.windup, e.burst) = (0, 0) }
        if e.burst > 0 {
            // The rest of a run from a repeater.
            e.load -= dt
            if e.load <= 0 {
                e.burst -= 1
                loose(e, .repeater, spot.length)
                e.load = e.burst > 0 ? 0.11 : e.kind.wait * level.wait * dice.roll(0.85...1.2)
            }
            return
        }
        if e.windup > 0 {
            e.windup -= dt
            guard e.windup <= 0 else { return }
            e.windup = 0
            e.shots -= 1
            e.turnAbout += 1
            e.load = e.kind.wait * level.wait * dice.roll(0.85...1.2)
            if arm == .repeater { (e.burst, e.load) = (6, 0) } else { loose(e, arm, spot.length) }
            return
        }
        e.load -= dt * (e.sees ? 1 : 0.4)
        let still = e.kind != .tank(.medium) || e.goal == nil
        if e.load <= 0, e.sees, still, far < 300, abs(swing) < 0.05 {
            // Only so many at once, so that a crowd is a danger and not a wall.
            guard enemies.filter({ !$0.dead && ($0.windup > 0 || $0.burst > 0) }).count < 2 else { return }
            e.windup = arm == .rockets ? 1.1 : 0.85
            // Going fast spoils their aim, and standing about lets them find the range.
            let astray = (1.6 + far * 0.026 + you.velocity.length * 0.24) * (1.15 - 0.85 * ranged) * level.miss * (e.kind == .tank(.scout) ? 1.4 : 1)
            // A lance is slow to follow, so it's thrown off by going fast across it.
            let late = arm == .lance ? you.velocity * -0.28 : Point()
            e.error = Point(angle: dice.roll(0...2 * .pi), astray * dice.roll(0...1)) + late
            events.append(arm == .rockets ? .incoming : .aimed)
        }
    }

    private func choose(_ e: Machine, _ far: Double) {
        let from = bearing(Land.way(you.at, e.at)), reach = clamp(far * 0.8, 70, 125)
        // The best of a few places: one with a view of you.
        var best: Point?
        for _ in 0..<5 {
            let p = you.at + headed(from + dice.roll(-0.9...0.9)) * (reach * dice.roll(0.85...1.2))
            best = best ?? p
            if open(Vec(p.x, p.y, land.height(p) + 3), eye) {
                best = p
                break
            }
        }
        e.goal = best
        e.clock = dice.roll(4...8)
    }

    private func loose(_ e: Machine, _ arm: Arm, _ far: Double) {
        let flat = headed(e.turret), side = Vec(flat.y, -flat.x, 0) * (e.kind.walks ? (e.turnAbout % 2 == 0 ? 2.4 : -2.4) * e.kind.scale : 0)
        let from = Vec(e.at.x, e.at.y, e.z + (e.kind.walks ? e.hip + 1.6 * e.kind.scale : e.body.z * 0.8)) + side
        // At the middle of you: the chest of a walker, or the hull of a tank.
        let up = you.z + (you.kind.walks ? you.hip + dice.roll(-1.5...2) : 1.7) - from.z
        // From the arm, not the middle, so that it still comes together where you are.
        let toe = atan2(dot(side, Vec(flat.y, -flat.x, 0)), max(10, far))
        let dir = headed(e.turret - toe)
        func going(_ climb: Double, _ aside: Double = 0) -> Vec {
            let d = headed(bearing(dir) + aside)
            return Vec(d.x * cos(climb), d.y * cos(climb), sin(climb))
        }
        let out = e.body.x + 1.5
        switch arm {
        case .lance:
            let d = going(atan2(up, far))
            burn(e, from: from + d * out, d)
        case .rockets:
            for i in 0..<(e.kind.scale > 1 ? 8 : 5) {
                let d = going(atan2(up, far) + 0.12, (Double(i) - 2) * 0.08)
                shells.append(Shell(at: from + Vec(0, 0, 1.5) + d * (out + Double(i) * 0.8), going: d * 62, arm: arm, mine: false, punch: e.kind.hurt(arm),
                                    prey: you, steer: 0.55))
            }
        default:
            let speed = arm == .repeater ? 130 : Battle.theirs
            let climb = Chassis.climb(far, up, speed, Battle.gravity) ?? 0.2, d = going(climb + (arm == .repeater ? dice.roll(-0.012...0.012) : 0), arm == .repeater ? dice.roll(-0.014...0.014) : 0)
            shells.append(Shell(at: from + d * out, going: d * speed, arm: arm, mine: false, punch: e.kind.hurt(arm)))
        }
        events.append(.enemyFired(from + going(0) * out, arm))
    }
}

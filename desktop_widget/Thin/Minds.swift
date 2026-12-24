// Minds — how the raiders fly. A few come at you while the rest hang about where you can see
// them; each comes in, shoots, breaks off ahead of you and gives you its tail; and one that's been
// in your sights for a while slips away. It uses only Foundation.

import Foundation

extension Fight {
    func think(_ foe: Foe, _ dt: Double) {
        foe.flash = max(0, foe.flash - dt * 7)
        foe.load -= dt
        if let mount = foe.mount { return man(foe, Hulk.mounts[mount], dt) }
        foe.clock -= dt
        foe.slip -= dt
        foe.missile -= dt
        let to = you.at - foe.at, far = size(to), kind = foe.kind

        // Do you have it in your sights?
        let mine = dot(you.way.f, unit(to * -1))
        foe.seen = mine > 0.985 && far < 480 ? foe.seen + dt : max(0, foe.seen - dt * 2)
        let nerve = kind == .mistral ? 0.55 : kind == .squall ? 1.1 : 1.6
        if foe.seen > nerve, foe.slip <= 0, kind != .gale, foe.mood != .evade { slip(foe) }

        var want: Vec, pace = kind.speed
        switch foe.mood {
        case .bomb:
            guard let hulk, hulk.broke == nil else { return leave(foe) }
            let way = hulk.at - foe.at, off = size(way)
            want = unit(way)
            if off > 700 { pace *= 1.5 }
            if off < 480, dot(foe.way.f, want) > 0.97, foe.missile <= 0 {
                foe.missile = 5
                theyLaunch(foe, atHulk: true)
            }
            if off < 190 { leave(foe, 5) }
        case .attack:
            want = unit((Fight.meet(foe.at, you.at, you.velocity, Bolt.theirs) ?? you.at) - foe.at)
            if far > 420 { pace *= kind == .mistral ? 2 : 1.6 }
            aimed(foe, want, far, dt)
            if far < 95 || foe.clock <= 0 { leave(foe) }
        case .away:
            want = foe.goal
            pace *= 1.1
            if foe.clock <= 0 { decide(foe) }
        case .loiter:
            want = unit(foe.goal - foe.at)
            if size(foe.goal - foe.at) < 70 || foe.clock <= 0 { decide(foe) }
        case .evade:
            want = foe.goal
            pace *= kind == .mistral ? 1.5 : 1.15
            if foe.clock <= 0 { decide(foe) }
        }
        if over, foe.mood == .attack { leave(foe) }
        want = unit(want + swerve(foe, far, to))

        let turn = kind.turn * (foe.mood == .evade ? 1.35 : 1) * (level == .easy ? 0.85 : 1)
        let old = foe.way.f, new = Fight.toward(old, want, turn * dt)
        // Leaning into the turn, as an aeroplane would.
        let pull = (new - old) / dt, up = unit(foe.way.u + (unit(Vec(0, 0, 0.7) + pull * 1.6) - foe.way.u) * min(1, dt * 4))
        foe.way = Stance(new, up: up)
        foe.speed += (pace - foe.speed) * min(1, dt * 1.6)
        foe.at += foe.velocity * dt
    }

    /// Shoots when you're about where its nose is.
    private func aimed(_ foe: Foe, _ want: Vec, _ far: Double, _ dt: Double) {
        guard !over else { return }
        let on = dot(foe.way.f, want)
        if foe.burst > 0 {
            foe.windup -= dt
            if foe.windup <= 0 {
                foe.burst -= 1
                foe.windup = 0.13
                let side = foe.burst % 2 == 0 ? 1.0 : -1.0
                theyShoot(foe.at + foe.way.out(Vec(5, 3 * side, 0)), on > 0.97 ? want : foe.way.f, foe.kind.bite)
                if foe.burst == 0 { foe.load = dice.roll(1.0...2.0) * (level == .hard ? 0.7 : 1) }
            }
        } else if on > 0.985, far > 70, far < 460, foe.load <= 0, clear(foe.at, you.at) {
            (foe.burst, foe.windup) = (foe.kind.burst, 0.40)
        }
        if foe.kind == .squall || foe.kind == .mistral, foe.missile <= 0, on > 0.96, far > 220, far < 700, foe.burst == 0,
           !rockets.contains(where: { !$0.mine && !$0.atHulk }) {
            foe.missile = dice.roll(9...14)
            theyLaunch(foe)
            say(.warned)
        }
    }

    /// Past you and off ahead, where you can go after it.
    private func leave(_ foe: Foe, _ long: Double = 0) {
        (foe.mood, foe.clock, foe.burst) = (.away, max(long, dice.roll(2.2...3.8)), 0)
        let side = you.way.r * dice.roll(-0.9...0.9) + you.way.u * dice.roll(-0.6...0.6)
        foe.goal = unit(foe.way.f * 0.6 + you.way.f * 0.5 + side)
    }

    private func slip(_ foe: Foe) {
        (foe.mood, foe.clock, foe.burst, foe.seen) = (.evade, dice.roll(1.1...1.9), 0, 0)
        foe.slip = foe.clock + (foe.kind == .mistral ? 1.8 : 3.5)
        let turn = dice.roll(-3.1...3.1)
        foe.goal = unit(foe.way.f * 0.35 + you.way.r * cos(turn) + you.way.u * (sin(turn) * 0.8))
    }

    private func decide(_ foe: Foe) {
        if foe.kind == .gale, let hulk, hulk.kind == .mailBoat, hulk.broke == nil { return foe.mood = .bomb }
        let busy = foes.filter { $0 !== foe && $0.kind.flies && $0.life > 0 && $0.mood == .attack }.count
        if busy < level.attackers, !over {
            (foe.mood, foe.clock) = (.attack, dice.roll(9...14))
        } else {
            (foe.mood, foe.clock) = (.loiter, dice.roll(3...5))
            foe.goal = you.at + you.way.out(Vec(dice.roll(330...520), dice.roll(-240...240), dice.roll(-120...140)))
        }
    }

    /// Round rocks, the big ships, each other and you, and back from the edge.
    private func swerve(_ foe: Foe, _ far: Double, _ to: Vec) -> Vec {
        var push = Vec()
        for rock in rocks {
            let d = rock.at - foe.at, ahead = dot(d, foe.way.f), room = rock.radius + 24
            guard ahead > -room, ahead < room + 130 else { continue }
            let aside = foe.way.f * ahead - d, miss = size(aside)
            if miss < room { push += unit(aside + foe.way.u * 0.01) * (2.2 * (1 - miss / room) + 0.4) }
        }
        if let hulk {
            let spot = foe.at + foe.way.f * 55
            if let out = hulk.push(spot, 28) ?? hulk.push(foe.at, 24) { push += unit(out) * 2.4 }
        }
        for other in foes where other !== foe && other.kind.flies {
            let d = foe.at - other.at, near = size(d)
            if near < 45, near > 0 { push += d / near * (1 - near / 45) * 1.2 }
        }
        if far < 70 { push -= unit(to) * 1.6 }
        let out = size(foe.at)
        if out > Fight.edge - 200 { push -= foe.at / out * min(2, (out - Fight.edge + 200) / 150) }
        return push
    }

    /// Whether there's nothing but space between two places.
    func clear(_ a: Vec, _ b: Vec) -> Bool {
        let d = b - a, long = max(1, dot(d, d))
        return !rocks.contains { rock in
            let t = clamp(dot(rock.at - a, d) / long, 0, 1), off = a + d * t - rock.at
            return dot(off, off) < rock.radius * rock.radius
        }
    }

    /// The carrier's guns, which go along with it.
    private func man(_ foe: Foe, _ mount: (gun: Bool, at: Vec, up: Vec), _ dt: Double) {
        guard let hulk else { return }
        foe.at = hulk.out(mount.at)
        guard mount.gun else { return foe.way = hulk.stance }
        let up = hulk.stance.out(mount.up), to = you.at - foe.at, far = size(to)
        // Only the nearest few can bear at once.
        let nearer = foes.filter { $0.kind == .turret && size($0.at - you.at) < far }.count
        let reach = far < 520 && nearer < level.attackers && dot(unit(to), up) > -0.02 && !over
        let want = reach ? unit((Fight.meet(foe.at, you.at, you.velocity, Bolt.theirs) ?? you.at) - foe.at) : hulk.stance.f
        foe.way = Stance(Fight.toward(foe.way.f, want, 1.4 * dt), up: up)
        if foe.burst > 0 {
            foe.windup -= dt
            guard foe.windup <= 0 else { return }
            foe.burst -= 1
            foe.windup = 0.16
            theyShoot(foe.at + foe.way.out(Vec(7, foe.burst % 2 == 0 ? 0.9 : -0.9, 2)), foe.way.f, foe.kind.bite)
            if foe.burst == 0 { foe.load = dice.roll(2.6...4.6) * (level == .hard ? 0.7 : 1) }
        } else if reach, foe.load <= 0, dot(foe.way.f, want) > 0.99 { (foe.burst, foe.windup) = (foe.kind.burst, 0.45) }
    }
}

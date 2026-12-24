// Smoke — fire, smoke, dirt and sparks, and turrets blown sky high. Nothing here changes the
// battle; it is only what the battle looks like.

import Foundation

struct Smoke {
    private struct Lid { var at: Vec, going: Vec, make: Make, heading: Double, tumble = 0.0, spin: Double, down = false }
    private var puffs = Puffs(), lids: [Lid] = []
    private var clock = 0.0

    mutating func take(_ event: Event, _ b: Battle) {
        switch event {
        case .dug(let p, let r):
            let dirt = b.look.churned * (b.look.shade + b.look.sunlight * 0.5) * 1.5
            for _ in 0..<26 { puffs.put(.dirt, p, Puffs.spray(6, up: r * 5.5), 0.35, 0, 1.6, dirt * Double.random(in: 0.7...1.3)) }
            for _ in 0..<7 { puffs.put(.smoke, p + Vec(0, 0, 0.6), Puffs.spray(2.4, up: 3), 1.1, 2.0, 1.7, dirt * 1.2) }
            for _ in 0..<4 { puffs.put(.fire, p + Vec(0, 0, 0.5), Puffs.spray(2, up: 3), 1.2, 3, 0.25) }
        case .bounced(let p):
            for _ in 0..<26 { puffs.put(.spark, p, Puffs.spray(16, up: 15), 0.13, 0, 0.7) }
            for _ in 0..<3 { puffs.put(.fire, p, Puffs.spray(1, up: 2), 0.8, 3, 0.18) }
        case .struck(let p, _):
            for _ in 0..<34 { puffs.put(.spark, p, Puffs.spray(14, up: 16), 0.14, 0, 0.9) }
            for _ in 0..<9 { puffs.put(.fire, p, Puffs.spray(4, up: 5), 1.0, 3, 0.4) }
            for _ in 0..<7 { puffs.put(.smoke, p, Puffs.spray(2, up: 5), 1.0, 2, 1.6, Vec(0.16, 0.15, 0.16)) }
        case .killed(let p, let make, _):
            let big = make == .landship ? 2.2 : make == .heavy ? 1.3 : 1
            for _ in 0..<Int(46 * big) { puffs.put(.spark, p, Puffs.spray(20 * big, up: 26 * big), 0.17, 0, 1.6) }
            for _ in 0..<Int(20 * big) { puffs.put(.fire, p + Puffs.spray(2 * big, up: 1), Puffs.spray(5 * big, up: 9 * big), 1.5 * big, 3.4, 0.8) }
            for _ in 0..<Int(16 * big) { puffs.put(.smoke, p, Puffs.spray(3 * big, up: 9 * big), 1.6 * big, 2.2, 3.2, Vec(0.13, 0.12, 0.13)) }
            if make != .landship { lids.append(Lid(at: p, going: Puffs.spray(5, up: 0) + Vec(0, 0, .random(in: 15...22)), make: make, heading: .random(in: -3...3), spin: .random(in: 3...6))) }
        case .hurt:
            for _ in 0..<20 { puffs.put(.spark, b.eye + Vec(b.you.forward.x, b.you.forward.y, -0.3) * 3, Puffs.spray(9, up: 9), 0.05, 0, 0.6) }
        case .fired:
            let f = b.you.forward, tip = b.eye + Vec(f.x * 6, f.y * 6, -0.9)
            // Off to both sides, clear of the sight.
            for i in 0..<8 {
                let aside = Vec(f.y, -f.x, 0) * (i % 2 == 0 ? 1.0 : -1.0)
                puffs.put(.dust, tip + aside * 0.4, aside * Double.random(in: 2...7) + Vec(f.x, f.y, 0) * 3 + Puffs.spray(0.6, up: 0.8), 0.3, 1.1, 0.7, Vec(0.75, 0.72, 0.70))
            }
        case .enemyFired(let p):
            for _ in 0..<5 { puffs.put(.fire, p, Puffs.spray(3, up: 2), 1.1, 3, 0.16) }
            for _ in 0..<6 { puffs.put(.smoke, p, Puffs.spray(3, up: 2.4), 0.9, 1.8, 1.4, Vec(0.7, 0.67, 0.65)) }
        case .felled(let p):
            for _ in 0..<8 { puffs.put(.dirt, p + Vec(0, 0, 2.5), Puffs.spray(4, up: 5), 0.22, 0, 0.9, b.look.plantColor) }
        default: break
        }
    }

    mutating func update(_ dt: Double, _ b: Battle) {
        clock += dt
        puffs.update(dt)
        for i in lids.indices where !lids[i].down {
            lids[i].going.z -= 14 * dt
            lids[i].at += lids[i].going * dt
            lids[i].tumble += lids[i].spin * dt
            let floor = b.land.height(lids[i].at.x, lids[i].at.y)
            if lids[i].at.z < floor, lids[i].going.z < 0 {
                (lids[i].at.z, lids[i].down, lids[i].tumble) = (floor - 0.2, true, .random(in: -0.5...0.5))
                for _ in 0..<8 { puffs.put(.smoke, lids[i].at, Puffs.spray(3, up: 2), 0.7, 1.6, 1, b.look.churned) }
            }
        }
        if clock > 0.07 {
            clock = 0
            let dust = b.look.ground(8, 1, 0.5) * (b.look.shade + b.look.sunlight * 0.5)
            for e in b.enemies {
                let far = Land.way(b.you.at, e.at).length
                guard far < 380 else { continue }
                if e.dead {
                    if e.age < 45 {
                        puffs.put(.smoke, e.middle + Puffs.spray(1.1, up: 1.4), Puffs.spray(0.7, up: 0) + Vec(0.6, 0, 3.6), 0.6, 0.9, 3.4, Vec(0.15, 0.14, 0.15))
                        if e.age < 14 || Int(e.age * 3) % 3 == 0 { puffs.put(.fire, e.middle + Puffs.spray(1.2, up: 1), Vec(0, 0, 3), 0.7, 0.2, 0.45) }
                    }
                } else if abs(e.speed) > 3 {
                    puffs.put(.dust, Vec(e.at.x, e.at.y, e.z + 0.5) - Vec(e.forward.x, e.forward.y, 0) * e.make.body.x, Puffs.spray(1, up: 1.4), 0.8, 1.7, 1.3, dust)
                }
            }
        }
    }

    func draw(_ view: Outlook, _ b: Battle) {
        for lid in lids { view.turret(lid.make, lid.at, lid.heading, lid.tumble) }
        puffs.draw(view)
    }
}

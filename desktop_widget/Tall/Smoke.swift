// Smoke — fire, dirt, sparks, dust and falling houses. Nothing here changes the battle; it is only
// what the battle looks like.

import Foundation

struct Smoke {
    private var puffs = Puffs()
    private var clock = 0.0

    mutating func take(_ event: Event, _ b: Battle) {
        let light = b.look.shade + b.look.sunlight * 0.5
        switch event {
        case .dug(let p, let r):
            let dirt = b.look.churned * light * 1.5
            if r < 1.05 {
                for _ in 0..<5 { puffs.put(.dirt, p, Puffs.spray(3, up: 5), 0.18, 0, 0.7, dirt) }
                puffs.put(.dust, p, Puffs.spray(1, up: 1.5), 0.5, 1.5, 0.6, dirt * 1.2)
                return
            }
            for _ in 0..<22 { puffs.put(.dirt, p, Puffs.spray(6, up: r * 5.5), 0.35, 0, 1.6, dirt * Double.random(in: 0.7...1.3)) }
            for _ in 0..<6 { puffs.put(.smoke, p + Vec(0, 0, 0.6), Puffs.spray(2.4, up: 3), 1.1, 2.0, 1.7, dirt * 1.2) }
            for _ in 0..<4 { puffs.put(.fire, p + Vec(0, 0, 0.5), Puffs.spray(2, up: 3), 1.2, 3, 0.25) }
        case .struck(let p, _, _):
            for _ in 0..<14 { puffs.put(.spark, p, Puffs.spray(12, up: 13), 0.13, 0, 0.7) }
            for _ in 0..<3 { puffs.put(.fire, p, Puffs.spray(2, up: 3), 0.8, 3, 0.25) }
        case .lamed(let p):
            for _ in 0..<30 { puffs.put(.spark, p, Puffs.spray(14, up: 14), 0.16, 0, 1.1) }
            for _ in 0..<8 { puffs.put(.smoke, p, Puffs.spray(3, up: 5), 1.0, 2, 2, Vec(0.16, 0.15, 0.16)) }
        case .killed(let p, let kind, _):
            let big = kind == .giant ? 4 : kind.scale > 1 || kind == .tank(.landship) ? 2.3 : kind == .walker(.ram) ? 1.8 : kind.walks ? 1.4 : 1
            for _ in 0..<Int(46 * big) { puffs.put(.spark, p, Puffs.spray(20 * big, up: 26 * big), 0.17, 0, 1.6) }
            for _ in 0..<Int(20 * big) { puffs.put(.fire, p + Puffs.spray(2 * big, up: 1), Puffs.spray(5 * big, up: 9 * big), 1.5 * big, 3.4, 0.8) }
            for _ in 0..<Int(16 * big) { puffs.put(.smoke, p, Puffs.spray(3 * big, up: 9 * big), 1.6 * big, 2.2, 3.2, Vec(0.13, 0.12, 0.13)) }
        case .torn(let p, _, _):
            for _ in 0..<60 { puffs.put(.spark, p, Puffs.spray(20, up: 24), 0.17, 0, 1.4) }
            for _ in 0..<16 { puffs.put(.fire, p + Puffs.spray(1.4, up: 1), Puffs.spray(5, up: 9), 1.7, 3.4, 0.7) }
            for _ in 0..<12 { puffs.put(.smoke, p, Puffs.spray(3, up: 8), 1.6, 2.2, 2.8, Vec(0.13, 0.12, 0.13)) }
        case .collapsed(let p, let wide):
            for _ in 0..<34 {
                let at = p + Vec(.random(in: -wide...wide), .random(in: -wide...wide), .random(in: 0...3))
                puffs.put(.smoke, at, Puffs.spray(5, up: 5), 1.8, 2.8, 2.4, b.look.churned * light * 1.9)
                puffs.put(.dirt, at + Vec(0, 0, 3), Puffs.spray(6, up: 9), 0.4, 0, 1.5, Vec(0.4, 0.36, 0.36) * light)
            }
        case .blocked(let p):
            for _ in 0..<7 { puffs.put(.spark, p, Puffs.spray(9, up: 9), 0.11, 0, 0.45) }
        case .mended:
            for _ in 0..<16 { puffs.put(.spark, b.eye + Vec(headed(b.you.turret).x, headed(b.you.turret).y, 0) * 4 + Puffs.spray(2, up: 0) - Vec(0, 0, 1.2), Puffs.spray(3, up: 6), 0.05, 0, 0.7) }
        case .landed(let hard):
            let dust = b.look.ground(8, 1, 0.5) * light
            for i in 0..<Int(10 + 24 * hard) {
                let out = Point(angle: Double(i) * 0.7, 9)
                puffs.put(.dust, Vec(b.you.at.x, b.you.at.y, b.you.z + 0.5), Vec(out.x, out.y, 1.5), 1, 2.4, 1.1, dust)
            }
        case .enemyFired(let p, let arm):
            if arm == .repeater || arm == .scatter { return puffs.put(.fire, p, Vec(), 0.6, 2, 0.08) }
            for _ in 0..<5 { puffs.put(.fire, p, Puffs.spray(3, up: 2), 1.1, 3, 0.16) }
            if arm != .lance { for _ in 0..<6 { puffs.put(.smoke, p, Puffs.spray(3, up: 2.4), 0.9, 1.8, 1.4, Vec(0.7, 0.67, 0.65)) } }
        case .felled(let p):
            for _ in 0..<8 { puffs.put(.dirt, p + Vec(0, 0, 2.5), Puffs.spray(4, up: 5), 0.22, 0, 0.9, b.look.plantColor) }
        case .smoke(let p):
            for i in 0..<46 {
                let out = Point(angle: Double(i) * 2.4, Double(i) * 0.24)
                puffs.put(.smoke, p + Vec(out.x, out.y, .random(in: -3...5)), Puffs.spray(0.5, up: 0.5) - Vec(1, 0, 0), 2.6, 0.5, 8.5, Vec(0.80, 0.80, 0.82) * light)
            }
        case .coolant:
            for i in 0..<14 {
                let f = headed(b.you.turret), s = i % 2 == 0 ? 1.0 : -1.0
                puffs.put(.dust, b.eye + Vec(f.x * 4 + f.y * 2.6 * s, f.y * 4 - f.x * 2.6 * s, -2.2), Vec(f.y * s, -f.x * s, 0) * 3 + Puffs.spray(1, up: 3), 0.5, 2, 1, Vec(0.9, 0.95, 1))
            }
        default: break
        }
    }

    mutating func update(_ dt: Double, _ b: Battle) {
        clock += dt
        puffs.update(dt)
        for s in b.shells where s.arm == .rockets { puffs.put(.dust, s.at - s.going * 0.02, Vec(), 0.35, 1.3, 0.8, Vec(0.85, 0.82, 0.80)) }
        guard clock > 0.07 else { return }
        clock = 0
        let dust = b.look.ground(8, 1, 0.5) * (b.look.shade + b.look.sunlight * 0.5)
        for e in b.enemies where e.giant {
            // Smoke from its funnels and from wherever something was, and once it's done for, fire all over.
            let s = e.stance
            if !e.dead { for y in [-3.9, 3.9] { puffs.put(.smoke, s(Vec(-6, y, 12.6)), Puffs.spray(0.4, up: 0) + Vec(0.8, 0, 4), 0.7, 1.1, 2.4, Vec(0.22, 0.21, 0.23)) } }
            for m in e.mounts where m.gone && m.sort != .tread && Int.random(in: 0...2) == 0 { puffs.put(.smoke, s(m.spot), Puffs.spray(0.5, up: 0) + Vec(0.6, 0, 3.4), 0.6, 0.9, 2.6, Vec(0.15, 0.14, 0.15)) }
            if e.dead, e.age < 7 {
                let p = s(Vec(.random(in: -14...14), .random(in: -7...7), .random(in: 3...11)))
                for _ in 0..<5 { puffs.put(.fire, p, Puffs.spray(4, up: 8), 2.2, 4, 0.6) }
                for _ in 0..<12 { puffs.put(.spark, p, Puffs.spray(16, up: 22), 0.17, 0, 1.3) }
                puffs.put(.smoke, p, Puffs.spray(2, up: 8), 2.4, 2.4, 3.4, Vec(0.13, 0.12, 0.13))
            }
        }
        for e in b.enemies {
            guard Land.way(b.you.at, e.at).length < 380 else { continue }
            if e.dead {
                if e.age < 40 {
                    puffs.put(.smoke, e.middle + Puffs.spray(1.1, up: 1.4), Puffs.spray(0.7, up: 0) + Vec(0.6, 0, 3.6), 0.6, 0.9, 3.4, Vec(0.15, 0.14, 0.15))
                    if e.age < 14 || Int(e.age * 3) % 3 == 0 { puffs.put(.fire, e.middle + Puffs.spray(1.2, up: 1), Vec(0, 0, 3), 0.7, 0.2, 0.45) }
                }
            } else {
                if abs(e.speed) > 3, !e.kind.flies { puffs.put(.dust, Vec(e.at.x, e.at.y, e.z + 0.5) - Vec(e.forward.x, e.forward.y, 0) * e.body.x, Puffs.spray(1, up: 1.4), 0.8, 1.7, 1.3, dust) }
                if e.life < e.kind.life * 0.4, !e.giant { puffs.put(.smoke, e.middle + Vec(0, 0, 1), Puffs.spray(0.5, up: 0) + Vec(0.6, 0, 3), 0.4, 0.8, 2, Vec(0.25, 0.24, 0.25)) }
            }
        }
        for block in b.blocks { if let fell = block.fell, b.time - fell < 10 { puffs.put(.smoke, Vec(block.at.x, block.at.y, block.z + 1) + Puffs.spray(3, up: 1), Vec(0.6, 0, 1.5), 1, 1, 2.5, dust * 0.7) } }
    }

    func draw(_ view: Outlook) { puffs.draw(view) }
}

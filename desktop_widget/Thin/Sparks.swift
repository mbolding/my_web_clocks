// Sparks — fire, smoke, shards and spreading rings of light. They are only for show, so they take
// their chances from the system's dice. Nothing falls, since there is nowhere to fall to. It uses
// only Foundation.

import Foundation

struct Sparks {
    enum Stuff { case fire, smoke, spark, ring, shard }
    private struct Spark { var at: Vec, going: Vec, stuff: Stuff, size: Double, grow: Double, life: Double, age = 0.0, color: Vec, stance = Stance() }
    private var all: [Spark] = []
    /// Explosions still to come, for something big breaking up.
    private var later: [(wait: Double, at: Vec, size: Double)] = []

    private static let shard: Solid = {
        var s = Solid()
        s.hull(-1, 1, (0.8, -0.15, 0.15), (0.2, -0.1, 0.1), Vec(1, 1, 1))
        return s
    }()

    static func spray(_ speed: Double) -> Vec {
        var p = Vec()
        repeat { p = Vec(.random(in: -1...1), .random(in: -1...1), .random(in: -1...1)) } while dot(p, p) > 1
        return p * speed
    }

    mutating func put(_ stuff: Stuff, _ at: Vec, _ going: Vec, _ size: Double, _ grow: Double, _ life: Double, _ color: Vec = Vec(1, 1, 1)) {
        guard all.count < 700 else { return }
        all.append(Spark(at: at, going: going, stuff: stuff, size: size, grow: grow, life: life * .random(in: 0.75...1.2), color: color, stance: Stance(Sparks.spray(1) + Vec(0.01, 0, 0))))
    }

    mutating func blast(_ at: Vec, _ big: Double, _ going: Vec = Vec(), paint: Vec = Vec(0.5, 0.5, 0.5)) {
        for _ in 0..<Int(10 + big * 4) { put(.fire, at + Sparks.spray(3 * big), going + Sparks.spray(13 * big), .random(in: 2...4.5) * big, 5 * big, 0.65 + big * 0.12) }
        for _ in 0..<Int(5 + big * 3) { put(.smoke, at + Sparks.spray(3 * big), going + Sparks.spray(8 * big), 3 * big, 5 * big, 1.5, Vec(0.10, 0.09, 0.12)) }
        for _ in 0..<Int(16 + big * 6) { put(.spark, at, going + Sparks.spray(75 + 30 * big), 0.5 + big * 0.1, 0, 1.0) }
        for _ in 0..<Int(5 + big * 3) { put(.shard, at, going + Sparks.spray(26 * big.squareRoot()), .random(in: 0.9...2.6) * big.squareRoot(), 0, 2.6, paint) }
        put(.ring, at, going, 3 * big, 75 * big.squareRoot(), 0.55, Vec(1, 0.75, 0.45))
    }

    mutating func take(_ event: Event, _ f: Fight) {
        let paint = f.mission.paint
        switch event {
        case .struck(let p): for _ in 0..<5 { put(.spark, p, Sparks.spray(45), 0.5, 0, 0.4) }
            put(.fire, p, Vec(), 2.2, 3, 0.16)
        case .glanced(let p): put(.ring, p, Vec(), 3, 26, 0.25, Vec(0.35, 0.65, 1))
        case .killed(let p, let kind, _): blast(p, kind == .gust ? 1 : kind == .squall || kind == .turret ? 1.3 : kind == .engine ? 3.2 : kind == .mistral ? 2.4 : 1.8, paint: paint)
        case .burst(let p): blast(p, 0.7)
        case .chipped(let p):
            for _ in 0..<4 { put(.shard, p, Sparks.spray(16), 0.7, 0, 0.9, f.mission.rockColor) }
            put(.smoke, p, Sparks.spray(3), 1.5, 5, 0.5, f.mission.rockColor * 0.7)
        case .hulkHit(let p): for _ in 0..<3 { put(.spark, p, Sparks.spray(30), 0.5, 0, 0.35) }
        case .breaking:
            guard let hulk = f.hulk else { break }
            for i in 0..<16 {
                let along = hulk.kind == .tempest ? Double.random(in: -140...160) : .random(in: -80...65), wide = hulk.kind == .tempest ? 26.0 : 10
                later.append((Double(i) * 0.19, hulk.out(Vec(along, .random(in: -wide...wide), .random(in: -12...14))), i > 12 ? 6 : .random(in: 2...4)))
            }
        default: break
        }
    }

    mutating func update(_ dt: Double, _ f: Fight) {
        for i in later.indices { later[i].wait -= dt }
        for blast in later where blast.wait <= 0 { self.blast(blast.at, blast.size) }
        later.removeAll { $0.wait <= 0 }
        for foe in f.foes where foe.kind.flies && foe.life < foe.kind.life * 0.45 && Double.random(in: 0...1) < dt * 26 {
            put(.smoke, foe.at - foe.way.f * 5, foe.velocity * 0.2 + Sparks.spray(3), 1.6, 5, 1.1, Vec(0.14, 0.12, 0.15))
            if Bool.random() { put(.fire, foe.at - foe.way.f * 4, foe.velocity * 0.6 + Sparks.spray(4), 1.5, 2, 0.3) }
        }
        for r in f.rockets where Double.random(in: 0...1) < dt * 45 { put(.smoke, r.at - r.way * 3, Sparks.spray(1.5), 0.8, 3, 0.9, r.mine ? Vec(0.45, 0.48, 0.55) : Vec(0.5, 0.3, 0.3)) }
        for i in all.indices {
            all[i].age += dt
            all[i].at += all[i].going * dt
            all[i].size += all[i].grow * dt
            switch all[i].stuff {
            case .fire, .smoke: all[i].going *= 1 - 1.9 * dt
            case .shard: all[i].stance.turn(right: 3.1 * dt, up: 4.7 * dt)
            default: break
            }
        }
        all.removeAll { $0.age >= $0.life }
    }

    func draw(_ lens: Lens) {
        for s in all where s.stuff == .shard && lens.shows(s.at, s.size) { lens.draw(Sparks.colored(s.color), s.at, s.stance, size: s.size, burnt: min(0.7, s.age / s.life)) }
        // The furthest first, so that near smoke hides far fire.
        for (_, s) in all.filter({ $0.stuff != .shard }).map({ (dot($0.at - lens.at, lens.way.f), $0) }).sorted(by: { $0.0 > $1.0 }) {
            let t = s.age / s.life
            switch s.stuff {
            case .fire:
                let c = t < 0.25 ? Vec(1, 0.92, 0.66) : t < 0.6 ? Vec(1, 0.50, 0.16) : Vec(0.62, 0.13, 0.12)
                lens.puff(s.at, s.size * (1 - t * 0.4), ink(c * 0.62))
            case .smoke: lens.puff(s.at, s.size, ink(s.color), .veil(Int(120 * (1 - t))), most: 60)
            case .spark: lens.streak(s.at, s.at - s.going * 0.035, 0.12, ink(Vec(1, 0.85 - 0.6 * t, 0.5 - 0.45 * t) * (1 - t * 0.6)), least: 0, most: 1.5)
            case .ring: lens.ring(s.at, s.size, s.size * 0.16, ink(s.color * (0.75 * (1 - t))))
            case .shard: break
            }
        }
    }

    private static func colored(_ color: Vec) -> Solid {
        var s = shard
        for i in s.faces.indices { s.faces[i].color = color }
        return s
    }
}

// View — puts one moment of a fight in front of the lens: the sky, the ships, the rocks, the shots
// and the dust that shows how fast you're going. It uses only Foundation.

import Foundation

/// Everything there is to draw in one mission, worked out once.
struct Models {
    static let paint = Vec(0.93, 0.90, 0.82), trim = Vec(0.96, 0.42, 0.26)
    static let kite = Solid.kite(paint, trim)
    private var raiders: [Kind: Solid] = [:]
    private var rocks: [(rough: Solid, fine: Solid)] = []
    private var hulk: Solid?
    let heaven: Heaven, place: Place

    init(_ mission: Mission, _ heaven: Heaven) {
        (self.heaven, place) = (heaven, mission.heaven)
        for kind in Kind.allCases { raiders[kind] = .raider(kind, mission.paint) }
        if mission.rocks > 0 { rocks = (0..<9).map { (.rock(UInt64($0 + 3), mission.rockColor, fine: false), .rock(UInt64($0 + 3), mission.rockColor, fine: true)) } }
        hulk = mission.hulk.map { $0 == .mailBoat ? .mailBoat : .tempest(mission.paint) }
    }

    func world(_ f: Fight, _ lens: Lens, _ sparks: Sparks, _ clock: Double) {
        lens.light(place)
        lens.sky(heaven)
        lens.stars(heaven)
        for rock in f.rocks where lens.shows(rock.at, rock.radius * 1.3) {
            let model = rocks[rock.shape % rocks.count]
            lens.draw(size(rock.at - lens.at) < rock.radius * 9 ? model.fine : model.rough, rock.at, rock.stance, size: rock.radius)
        }
        if let h = f.hulk, let hulk { big(h, hulk, f, lens, clock) }
        for foe in f.foes { raider(foe, f, lens, clock) }
        for r in f.rockets {
            lens.draw(.rocket, r.at, Stance(r.way), size: r.atHulk ? 2 : 1.4)
            lens.puff(r.at - r.way * 4, 1.3, r.mine ? ink(0.25, 0.45, 0.7) : ink(1, 0.45, 0.2), least: 1.2, most: 9)
            lens.puff(r.at - r.way * 4, 0.7, ink(0.6, 0.6, 0.6), least: 0.6, most: 4)
        }
        for bolt in f.bolts { shot(bolt, lens) }
        sparks.draw(lens)
    }

    private func big(_ h: Hulk, _ model: Solid, _ f: Fight, _ lens: Lens, _ clock: Double) {
        var gone = 0.0
        if let broke = h.broke { gone = f.time - broke }
        // It breaks up behind the biggest of the explosions.
        guard gone < 3.0, lens.shows(h.at, 190) else { return }
        lens.draw(model, h.at, h.stance, burnt: min(0.8, gone * 0.5), flash: h.flash * 0.35)
        guard gone == 0, h.kind == .mailBoat else { return }
        for y in [-6.0, 6] { flame(h.out(Vec(-85, y, 0)), h.stance.f * -1, 4.2, 16 + sin(clock * 31 + y), Vec(0.35, 0.65, 1), lens) }
    }

    private func raider(_ foe: Foe, _ f: Fight, _ lens: Lens, _ clock: Double) {
        guard lens.shows(foe.at, foe.kind.radius * 3), let model = raiders[foe.kind] else { return }
        let k = foe.kind.flies ? 1.4 : 1
        lens.draw(model, foe.at, foe.way, size: k, flash: foe.flash)
        let stir = 1 + 0.2 * sin(clock * 43 + foe.born * 9), push = foe.speed / max(1, foe.kind.speed)
        func burn(_ p: Vec, _ wide: Double, _ color: Vec = Vec(1, 0.42, 0.18)) { flame(foe.at + foe.way.out(p * k), foe.way.f * -1, wide * k, wide * k * 5 * push * stir, color, lens) }
        switch foe.kind {
        case .gust: burn(Vec(-4.4, 0, 0.1), 0.9)
        case .squall: burn(Vec(-6.4, 0, 0), 1.2)
        case .gale: for y in [-7.8, 7.8] { burn(Vec(-10, y, 1.6), 1.3) }
        case .mistral: for y in [-2.4, 2.4] { burn(Vec(-8.8, y, 0), 0.9, Vec(0.66, 0.42, 1)) }
        case .engine:
            burn(Vec(-10.8, 0, 0), 5, Vec(1, 0.45, 0.16))
            // Something keeps your shots off it for as long as the guns are there.
            if f.guarded { lens.ring(foe.at, 15 + sin(clock * 5) * 0.4, 0.8, ink(0.10, 0.20, 0.34)) }
        case .turret: break
        }
        if foe.burst > 0, foe.windup > 0 {
            // Its guns light up just before they fire.
            lens.puff(foe.at + foe.way.out(Vec(foe.kind == .turret ? 7.5 : 6, 0, foe.kind == .turret ? 2 : 0)), 1.5, ink(1, 0.55, 0.30), least: 1.8)
        }
    }

    /// A jet of light behind something.
    private func flame(_ p: Vec, _ way: Vec, _ wide: Double, _ long: Double, _ color: Vec, _ lens: Lens) {
        lens.streak(p, p + way * long, wide * 0.7, ink(color * 0.45), least: 0.3)
        lens.streak(p, p + way * long * 0.5, wide * 0.35, ink(Vec(0.7, 0.7, 0.7)), least: 0)
        lens.puff(p, wide * 1.5, ink(color * 0.4), least: 1)
    }

    private func shot(_ b: Bolt, _ lens: Lens) {
        let way = unit(b.going)
        if b.mine {
            // They would fill the window as they leave.
            guard b.age > 0.03 else { return }
            let long = min(b.age * Bolt.speed, 16)
            lens.streak(b.at - way * long, b.at, 0.42, ink(0.10, 0.50, 0.42), least: 0.6, most: 2.6)
            lens.streak(b.at - way * long * 0.8, b.at, 0.14, ink(0.65, 0.85, 0.75), least: 0, most: 0.9)
        } else {
            lens.streak(b.at - way * 11, b.at, 0.8, ink(0.75, 0.18, 0.16), least: 1.1, most: 7)
            lens.streak(b.at - way * 9, b.at, 0.3, ink(0.4, 0.6, 0.4), least: 0.3, most: 3)
        }
    }

    /// Specks that go by, in a box that goes with you: without them there'd be no telling that you move.
    func dust(_ lens: Lens, _ going: Vec) {
        var dice = Dice(state: 4)
        let box = 190.0, tint = place.dust
        for _ in 0..<130 {
            var q = Vec(dice.roll(0...box), dice.roll(0...box), dice.roll(0...box)) - lens.at
            q -= (q / box).rounded(.toNearestOrAwayFromZero) * box
            let z = dot(q, lens.way.f), k = min(1, (z - 4) / 14) * clamp(1.15 - z / 95, 0, 1) * dice.roll(0.35...0.85)
            guard k > 0.03 else { continue }
            lens.streak(lens.at + q, lens.at + q + going * 0.022, 0.05, ink(tint * k), least: 0, most: 1)
        }
    }

    /// Your own ship from outside, for the title and the icon.
    static func ship(_ at: Vec, _ way: Stance, _ lens: Lens, _ clock: Double) {
        lens.draw(kite, at, way)
        for y in [-3.6, 3.6] {
            let p = at + way.out(Vec(-7.9, y, -0.3)), long = 9 + sin(clock * 37 + y) * 1.2
            lens.streak(p, p - way.f * long, 0.9, ink(0.10, 0.34, 0.50), least: 0.5, most: 20)
            lens.streak(p, p - way.f * long * 0.55, 0.45, ink(0.6, 0.65, 0.6), least: 0, most: 12)
            lens.puff(p, 1.5, ink(0.12, 0.34, 0.5))
        }
    }
}

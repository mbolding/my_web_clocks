// Puffs — fire, smoke, dirt, dust and sparks: round blots that fly, spread and fade. They are
// only for show, so they take their chances from the system's dice. It uses only Foundation.

import Foundation

struct Puffs {
    enum Stuff { case fire, smoke, dirt, spark, dust }
    private struct Puff { var at: Vec, going: Vec, stuff: Stuff, size: Double, grow: Double, life: Double, age = 0.0, color: Vec }
    private var all: [Puff] = []

    static func spray(_ speed: Double, up: Double) -> Vec {
        Vec(.random(in: -speed...speed), .random(in: -speed...speed), .random(in: up * 0.2...up))
    }

    mutating func put(_ stuff: Stuff, _ at: Vec, _ going: Vec, _ size: Double, _ grow: Double, _ life: Double, _ color: Vec = Vec(1, 1, 1)) {
        guard all.count < 700 else { return }
        all.append(Puff(at: at, going: going, stuff: stuff, size: size, grow: grow, life: life * .random(in: 0.7...1.2), color: color))
    }

    mutating func update(_ dt: Double) {
        for i in all.indices {
            all[i].age += dt
            all[i].at += all[i].going * dt
            all[i].size += all[i].grow * dt
            switch all[i].stuff {
            case .dirt, .spark: all[i].going.z -= 17 * dt
            case .smoke, .dust, .fire: all[i].going *= 1 - 1.7 * dt
            }
            if all[i].stuff == .smoke { all[i].going.x += 1.3 * dt }
        }
        all.removeAll { $0.age >= $0.life }
    }

    func draw(_ view: Outlook) {
        // The furthest first, so that near smoke hides far fire.
        let eye = view.camera.at
        let order = all.map { p -> (Double, Puff) in
            let way = Land.way(eye, p.at)
            return (dot(way, way), p)
        }.sorted { $0.0 > $1.0 }
        for (_, p) in order {
            let t = p.age / p.life
            switch p.stuff {
            case .fire:
                let c = t < 0.3 ? Vec(1, 0.9, 0.55) : t < 0.65 ? Vec(1, 0.52, 0.14) : Vec(0.6, 0.14, 0.06)
                view.puff(p.at, p.size * (1 - t * 0.4), ink(c * 0.75), .light)
            case .smoke: view.puff(p.at, p.size, ink(p.color), .veil(Int(135 * (1 - t))))
            case .dust: view.puff(p.at, p.size, ink(p.color), .veil(Int(80 * (1 - t))), most: 24)
            case .dirt: view.puff(p.at, p.size, ink(p.color), .solid, least: 0.6)
            case .spark: view.puff(p.at, p.size, ink(Vec(1, 0.85 - 0.6 * t, 0.45 - 0.4 * t)), .solid, least: 0.6, most: 2.5)
            }
        }
    }
}

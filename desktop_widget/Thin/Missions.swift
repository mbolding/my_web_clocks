// Missions — the five there are to fly: what's in the sky, who is waiting, and what Control has to
// say about it. It uses only Foundation.

import Foundation

struct Mission {
    var name: String, place: String
    var brief: [String]
    /// Who comes, a group at a time, and what Control says as each arrives.
    var groups: [[Kind]], calls: [String]
    var rocks = 0, rockColor = Vec(0.5, 0.45, 0.42)
    var hulk: Hulk.Kind?
    /// What the raiders paint their ships, to stand out here.
    var paint: Vec
    var heaven: Place

    static let all: [Mission] = [
        Mission(name: "FIRST POST", place: "OVER MARROW, MORNING",
                brief: ["RAIDERS ARE AFTER THE MORNING MAIL.", "KEEP THEM OFF IT."],
                groups: [[.gust, .gust], [.gust, .gust, .gust], [.squall, .gust], [.squall, .squall, .gust]],
                calls: ["TWO OF THEM, AHEAD OF YOU", "THREE MORE COMING UP", "THE BIG ONE CARRIES MISSILES", "ONE MORE LOT AND YOU'RE CLEAR"],
                paint: Vec(0.95, 0.38, 0.22), heaven: Sky.marrow),
        Mission(name: "THE GRAVEL", place: "THE RINGS OF OLD TOBY",
                brief: ["THEY HIDE AMONG THE ROCKS.", "ROCKS STOP SHOTS, THEIRS AND YOURS."],
                groups: [[.gust, .gust, .gust], [.squall, .squall], [.gust, .gust, .gust, .gust], [.squall, .squall, .squall]],
                calls: ["MIND THE ROCKS", "TWO SQUALLS IN THE GRAVEL", "FOUR GUSTS, ALL OVER THE PLACE", "THAT'S THE REST OF THEM"],
                rocks: 78, rockColor: Vec(0.66, 0.56, 0.48),
                paint: Vec(0.18, 0.66, 0.70), heaven: Sky.toby),
        Mission(name: "SECOND CLASS", place: "THE LANTERN CLOUD",
                brief: ["STAY WITH THE MAIL BOAT.", "THE GALES CARRY TORPEDOES. STOP THEM FIRST."],
                groups: [[.gale, .gust, .gust], [.gale, .gale, .squall], [.gale, .gale, .squall, .gust, .gust]],
                calls: ["A GALE IS AFTER THE MAIL BOAT", "TWO MORE GALES", "LAST LOT, LOOK AFTER HER"],
                hulk: .mailBoat,
                paint: Vec(0.96, 0.78, 0.24), heaven: Sky.lantern),
        Mission(name: "BIG RED DOOR", place: "BESIDE AN OLD STAR",
                brief: ["THIS IS WHERE THEY COME FROM.", "GUNS FIRST, THEN THE ENGINES."],
                groups: [[.gust, .gust, .gust], [.squall, .squall]],
                calls: ["THAT'S THEIR CARRIER, THE TEMPEST", "SHE'S SENDING OUT SQUALLS"],
                hulk: .tempest,
                paint: Vec(0.36, 0.74, 0.92), heaven: Sky.oldStar),
        Mission(name: "THIN AIR", place: "THE EDGE OF THE DRAIN",
                brief: ["THE MISTRALS LEAD THEM.", "NOBODY HAS OUTFLOWN ONE YET."],
                groups: [[.squall, .squall, .gust], [.mistral, .gust, .gust], [.squall, .squall, .squall], [.mistral, .mistral]],
                calls: ["DON'T LOOK AT THE HOLE", "A MISTRAL, IT'S FAST", "MORE SQUALLS, KEEP MOVING", "TWO MISTRALS. GOOD LUCK"],
                rocks: 26, rockColor: Vec(0.40, 0.34, 0.36),
                paint: Vec(0.92, 0.30, 0.52), heaven: Sky.drain),
    ]
}

extension Sky {
    /// A blue world filling the lower half.
    static let marrow: Place = {
        let sun = unit(Vec(0.80, 0.22, 0.52)), world = Ball(Vec(0.05, 0.55, -0.84), 0.86, pole: Vec(0.4, 0.2, 0.9)), moon = Ball(Vec(-0.62, 0.70, 0.34), 0.055)
        return Place(sun: sun, sunlight: Vec(1.10, 0.96, 0.80), shade: Vec(0.17, 0.24, 0.36)) { d in
            if let (n, _) = world.hit(d) {
                return Sky.world(n, d, sun, sea: Vec(0.05, 0.22, 0.46), land: Vec(0.24, 0.36, 0.18), high: Vec(0.62, 0.50, 0.34), air: Vec(0.35, 0.65, 1.0))
            }
            var c = Sky.sun(d, sun, Vec(1, 0.80, 0.50), 0.030) + world.air(d, sun, Vec(0.36, 0.66, 1.0), 0.020)
            if let (n, _) = moon.hit(d) { c += Sky.moon(n, sun, Vec(0.80, 0.76, 0.72)) } else { c += Sky.gas(d, Vec(0.06, 0.10, 0.20), Vec(0.12, 0.07, 0.18), 0.42) }
            return c
        }
    }()

    /// A striped giant, and its rings from close to.
    static let toby: Place = {
        let sun = unit(Vec(-0.75, 0.30, 0.42)), ball = Ball(Vec(0.32, 0.92, 0.10), 0.46, pole: Vec(0.26, -0.20, 0.95)), moon = Ball(Vec(-0.75, 0.62, 0.05), 0.045)
        let bands = [Vec(0.92, 0.76, 0.54), Vec(0.74, 0.46, 0.30), Vec(0.96, 0.86, 0.68), Vec(0.60, 0.52, 0.48), Vec(0.88, 0.62, 0.40), Vec(0.50, 0.56, 0.60)]
        return Place(sun: sun, sunlight: Vec(1.05, 0.96, 0.84), shade: Vec(0.22, 0.20, 0.27), dust: Vec(0.9, 0.8, 0.68)) { d in
            var c = Sky.gas(d, Vec(0.16, 0.10, 0.08), Vec(0.05, 0.08, 0.14), 0.42, Vec(20, 0, 0)) + Sky.sun(d, sun, Vec(1, 0.88, 0.66), 0.026), far = Double.infinity
            if let (n, t) = ball.hit(d) { (c, far) = (Sky.giant(n, d, ball, sun, bands), t) }
            else { c += ball.air(d, sun, Vec(0.9, 0.7, 0.5), 0.008) * 0.5 }
            if let (n, _) = moon.hit(d) { c = Sky.moon(n, sun, Vec(0.70, 0.78, 0.84)) }
            if let (color, thick, t) = Sky.rings(d, ball, sun, Vec(0.90, 0.78, 0.62)), t < far { c = blend(c, color, thick * 0.92) }
            return c
        }
    }()

    /// Inside a cloud, lit from within.
    static let lantern: Place = {
        let sun = unit(Vec(-0.35, 0.90, 0.30)), one = Ball(Vec(0.70, 0.70, -0.16), 0.17), two = Ball(Vec(0.93, 0.34, 0.12), 0.07)
        return Place(sun: sun, sunlight: Vec(0.92, 0.90, 0.96), shade: Vec(0.28, 0.20, 0.36), flare: Vec(0.75, 0.9, 1), glare: 0.8, dust: Vec(0.8, 0.65, 0.95)) { d in
            if let (n, _) = one.hit(d) { return Sky.moon(n, sun, Vec(0.46, 0.62, 0.74)) + Vec(0.03, 0.02, 0.05) }
            if let (n, _) = two.hit(d) { return Sky.moon(n, sun, Vec(0.86, 0.66, 0.58)) + Vec(0.03, 0.02, 0.05) }
            let near = pow(max(0, dot(d, sun)), 5)
            var c = Sky.gas(d, Vec(0.62, 0.16, 0.42), Vec(0.10, 0.40, 0.56), 0.30, Vec(5, 30, 2)) * (0.55 + near * 0.8)
            // Dust standing in front of it.
            c = c * (1 - 0.75 * ease(0.52, 0.66, Sky.cloud(d * 3.4 + Vec(40, 2, 2), 5)))
            return c + Vec(0.05, 0.02, 0.08) + Vec(0.24, 0.30, 0.42) * near * 0.5 + Sky.sun(d, sun, Vec(0.6, 0.8, 1), 0.014)
        }
    }()

    static let oldStar: Place = {
        let ball = Ball(Vec(-0.42, 0.88, 0.12), 0.56), sun = ball.way
        return Place(sun: sun, sunlight: Vec(1.35, 0.50, 0.26), shade: Vec(0.40, 0.26, 0.36), flare: Vec(1, 0.3, 0.15), glare: 0, dust: Vec(1, 0.5, 0.35)) { d in
            Sky.ember(d, ball) + Sky.gas(d, Vec(0.20, 0.04, 0.06), Vec(0.10, 0.05, 0.14), 0.38, Vec(0, 9, 30))
        }
    }()

    static let drain: Place = {
        let way = unit(Vec(0.10, 0.97, 0.16)), up = unit(Vec(-0.30, 0, 0.95))
        return Place(sun: way, sunlight: Vec(1.10, 0.78, 0.56), shade: Vec(0.20, 0.22, 0.36), glare: 0, dust: Vec(1, 0.8, 0.6)) { d in
            Sky.hole(d, way, up, 0.15) { Sky.gas($0, Vec(0.07, 0.15, 0.32), Vec(0.26, 0.10, 0.24), 0.36, Vec(9, 9, 1)) }
        }
    }()
}

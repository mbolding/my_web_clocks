// Cars — what the machines on neither legs nor treads are built of, and the Tick's four legs. x is
// ahead, y to the right and z up, in metres.

import Foundation

extension Car {
    func parts(_ livery: Vec) -> Solid.Parts {
        var hull = Solid(), turret = Solid()
        let dark = Vec(0.17, 0.16, 0.19), steel = Vec(0.34, 0.34, 0.38), glass = Vec(1.0, 0.75, 0.25), fire = Vec(1, 0.5, 0.15)
        switch self {
        case .skate:
            // A fat skirt, a sharp nose, and a fan in a hoop at the back.
            hull.slab((-3.3, 3.0, 2.2, 0.25), (-3.0, 2.7, 1.9, 1.0), dark)
            hull.slab((-3.1, 3.5, 1.7, 1.0), (-2.8, 1.2, 1.3, 1.7), livery)
            for y in [-0.95, 0.95] {
                hull.slab((-3.5, -2.6, 0.7, 1.3), (-3.5, -2.6, 0.7, 2.9), y: y, livery * 0.75)
                hull.slab((-3.56, -3.5, 0.5, 1.5), (-3.56, -3.5, 0.5, 2.7), y: y, fire, glows: true)
            }
            turret.slab((-0.9, 0.9, 0.8, 0), (-0.7, 0.4, 0.55, 0.8), livery * 1.1)
            turret.slab((0.5, 0.75, 0.45, 0.25), (0.4, 0.6, 0.4, 0.6), glass, glows: true)
            for y in [-1.0, 1.0] { turret.slab((-0.5, 2.2, 0.16, 0.2), (-0.5, 2.2, 0.16, 0.5), y: y, dark) }
            return Solid.Parts(hull: hull, turret: turret, height: 1.7, turrets: [Vec(-0.5, 0, 1.7)])
        case .mule:
            // A truck on six wheels, with a stubby mortar on its bed.
            for y in [-1.75, 1.75] {
                for x in [-2.9, -0.9, 2.6] { hull.wheel(Vec(x, y, 0.85), 0.85, 0.35, dark, steel) }
            }
            hull.slab((-4.0, 3.9, 1.5, 0.8), (-4.0, 3.7, 1.5, 1.5), steel)
            hull.slab((1.6, 4.0, 1.8, 1.4), (1.6, 3.2, 1.6, 3.2), livery)
            hull.slab((3.3, 3.75, 1.3, 2.2), (3.1, 3.4, 1.25, 2.9), glass, glows: true)
            hull.slab((-4.1, 1.3, 1.9, 1.5), (-4.1, 1.3, 1.9, 1.9), livery * 0.8)
            hull.slab((-4.15, -4.1, 1.4, 1.0), (-4.15, -4.1, 1.4, 1.4), fire, glows: true)
            turret.slab((-1.1, 1.1, 1.1, 0), (-0.9, 0.9, 0.9, 0.7), steel)
            // The tube points well up.
            turret.slab((-0.9, 0.3, 0.55, 0.5), (0.7, 1.7, 0.5, 2.7), livery * 0.9)
            turret.slab((0.6, 1.8, 0.62, 2.6), (0.75, 1.95, 0.62, 3.0), dark)
            return Solid.Parts(hull: hull, turret: turret, height: 1.9, turrets: [Vec(-1.6, 0, 1.9)])
        case .gunship:
            hull.slab((-2.0, 1.6, 0.9, 0.5), (-1.8, 1.0, 0.8, 2.3), livery)
            hull.slab((1.0, 3.2, 0.7, 0.6), (0.9, 1.8, 0.6, 2.0), livery * 1.1)
            hull.slab((1.9, 2.7, 0.62, 1.2), (1.5, 2.0, 0.5, 1.9), glass, glows: true)
            hull.slab((-6.4, -1.8, 0.22, 1.5), (-6.4, -1.8, 0.35, 2.1), livery * 0.8)
            hull.slab((-6.8, -5.9, 0.1, 1.5), (-7.1, -6.4, 0.1, 3.4), livery * 1.2)
            for y in [-1.9, 1.9] {
                hull.slab((-0.8, 0.5, 1.0, 1.2), (-0.7, 0.3, 1.0, 1.4), y: y * 0.75, livery * 0.7)
                hull.slab((-1.0, 1.3, 0.35, 0.6), (-1.0, 1.3, 0.35, 1.2), y: y, dark)
                hull.slab((1.3, 1.36, 0.25, 0.7), (1.3, 1.36, 0.25, 1.1), y: y, fire, glows: true)
            }
            // Its rotor, which goes round.
            turret.slab((-0.25, 0.25, 0.25, -0.5), (-0.2, 0.2, 0.2, 0.15), dark)
            turret.slab((-5.2, 5.2, 0.2, 0.1), (-5.2, 5.2, 0.2, 0.18), dark)
            turret.slab((-0.2, 0.2, 5.2, 0.1), (-0.2, 0.2, 5.2, 0.18), dark)
            return Solid.Parts(hull: hull, turret: turret, height: 2.8, turrets: [Vec(-0.4, 0, 2.8)])
        }
    }
}

extension Solid {
    /// A wheel standing on edge, a flat-sided drum.
    mutating func wheel(_ at: Vec, _ r: Double, _ half: Double, _ tyre: Vec, _ rim: Vec) {
        let round = (0..<8).map { Point(x: cos(Double($0) * .pi / 4) * r, y: sin(Double($0) * .pi / 4) * r) }
        for i in 0..<8 {
            let a = round[i], b = round[(i + 1) % 8]
            add([at + Vec(a.x, -half, a.y), at + Vec(a.x, half, a.y), at + Vec(b.x, half, b.y), at + Vec(b.x, -half, b.y)], tyre)
        }
        add(round.map { at + Vec($0.x, -half, $0.y) }, rim)
        add(round.reversed().map { at + Vec($0.x, half, $0.y) }, rim)
    }
}

extension Models {
    func car(_ m: Machine, _ parts: Solid.Parts, _ view: Outlook, _ clock: Double) {
        let flies = m.kind.flies, rotor = flies && !m.dead
        var body = Outlook.Stance(at: Vec(m.at.x, m.at.y, m.z), heading: flies ? m.turret : m.heading, pitch: m.pitch, roll: m.roll)
        if m.kind == .car(.skate), !m.dead { body.at.z += 0.25 + sin(clock * 5 + m.at.x) * 0.10 }
        view.draw(parts.hull, body, burnt: m.dead, flash: m.flash)
        for spot in parts.turrets {
            let at = body(spot)
            view.draw(parts.turret, Outlook.Stance(at: at, heading: rotor ? clock * 23 : flies ? m.turret + 0.5 : m.turret, pitch: m.pitch * (flies ? 1 : 0.6), roll: flies ? m.roll : 0),
                      burnt: m.dead, flash: flies ? 0 : m.flash)
            if m.windup > 0 { glint(flies ? body(Vec(1.8, 1.9, 0.9)) : at + Vec(headed(m.turret).x * 2.4, headed(m.turret).y * 2.4, m.kind == .car(.mule) ? 2.8 : 0.4), m, view) }
        }
    }

    /// Four legs, each reaching out and down to a foot, which go in pairs from corner to corner.
    func crawler(_ m: Machine, _ parts: WalkerParts, _ view: Outlook, _ land: Land) {
        let hips = Vec(m.at.x, m.at.y, m.z + m.hip - m.kind.hip * 0.25 * (m.dead ? m.sunk : 0) + abs(sin(m.gait * 2 * .pi)) * 0.15 * m.pace)
        let burnt = m.dead, sore = m.lame && !m.dead, (long, short) = parts.bones
        view.draw(parts.pelvis, Outlook.Stance(at: hips, heading: m.heading), burnt: burnt, flash: m.flash * 0.5)
        let way = m.drift.length > 0.3 ? m.drift.unit : Point()
        for i in 0..<4 {
            let out = m.heading + .pi / 4 + Double(i) * .pi / 2, f = headed(out), hip = hips + Vec(f.x, f.y, 0) * parts.hips
            var t = m.gait + (i % 2 == 0 ? 0 : 0.5)
            t -= t.rounded(.down)
            // Half the time on the ground, going back under it, and half swinging forward.
            let swing = t < 0.5 ? 1 - t * 4 : 2 * ease(0, 1, (t - 0.5) * 2) - 1, up = t < 0.5 ? 0 : sin((t - 0.5) * 2 * .pi) * 0.9 * m.pace
            let spread = 3.5 + m.sunk * 0.9, spot = m.at + f * spread + way * (swing * 1.25 * m.pace)
            let foot = Vec(spot.x, spot.y, land.height(spot) + up + 0.1), reach = foot - hip
            let flat = Point(x: reach.x, y: reach.y), turned = bearing(flat), far = min(size(reach), long + short - 0.02), down = atan2(reach.z, flat.length)
            let bend = acos(clamp((long * long + far * far - short * short) / (2 * long * far), -1, 1)), thigh = down + bend
            let a = Vec(headed(turned).x, headed(turned).y, 0), knee = hip + a * (cos(thigh) * long) + Vec(0, 0, sin(thigh) * long)
            let end = hip + a * (cos(down) * far) + Vec(0, 0, sin(down) * far), shin = atan2(end.z - knee.z, dot(end - knee, a))
            view.draw(parts.thigh, Outlook.Stance(at: hip, heading: turned, pitch: thigh), burnt: burnt || sore, flash: m.flash)
            view.draw(parts.shin, Outlook.Stance(at: knee, heading: turned, pitch: shin), burnt: burnt || sore, flash: m.flash)
        }
        let torso = Outlook.Stance(at: hips, heading: m.turret, pitch: m.dead ? -0.2 : m.tilt * 0.6, roll: m.dead ? 0.3 * m.sunk : 0)
        view.draw(parts.torso, torso, burnt: m.dead, flash: m.flash)
        if m.windup > 0 { glint(torso(Vec(2.4, 1.3, 0.8)), m, view) }
    }
}

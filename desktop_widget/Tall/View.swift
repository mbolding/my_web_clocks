// View — how big the view from the cockpit is, and what this game puts in it: walkers on their two
// legs, tanks, houses, shells and beams. The ground and the drawing are in Shared/Voxel/Outlook.swift.

import Foundation

extension Outlook {
    static let width = Screen.width, height = 180
    static let middle = Point(x: 192, y: 86)
}

/// Everything there is to draw on one field, worked out once.
struct Models {
    private var walkers: [Frame: WalkerParts] = [:], cars: [Car: Solid.Parts] = [:]
    /// Your own tank, for the title.
    private var yours: Solid.Parts?
    private var giant: BehemothParts?
    private var houses: [Solid] = [], rubble: [Solid] = []

    init(_ b: Battle) {
        for f in [Frame.heron, .ox, .colossus, .ram, .tick] { walkers[f] = WalkerParts(f, b.look.paint) }
        for c in [Car.skate, .mule, .gunship] { cars[c] = c.parts(b.look.paint) }
        if b.look.gated { giant = BehemothParts(b.look.paint) }
        if let town = Town.all[b.field] {
            houses = b.blocks.map { $0.style == Block.fort ? Solid.gate($0) : town.house($0) }
            rubble = b.blocks.map(town.rubble)
        }
    }

    /// Paints the driver's machines for the driver rather than the enemy.
    mutating func paint(_ livery: Vec) {
        for f in [Frame.heron, .ox, .ram, .tick] { walkers[f] = WalkerParts(f, livery) }
        for c in [Car.skate, .mule] { cars[c] = c.parts(livery) }
        yours = Solid.parts(.medium, livery)
    }

    func machine(_ m: Machine, _ view: Outlook, _ land: Land, _ clock: Double) {
        switch m.kind {
        case .tank(let make): tank(m, make, view, clock)
        case .giant: if let giant { behemoth(m, giant, view, clock) }
        case .car(let car): if let parts = cars[car] { self.car(m, parts, view, clock) }
        case .walker(.tick): if let parts = walkers[.tick] { crawler(m, parts, view, land) }
        case .walker(let frame): if let parts = walkers[frame] { walker(m, parts, view, land, clock) }
        }
    }

    private func tank(_ t: Machine, _ make: Make, _ view: Outlook, _ clock: Double) {
        guard let parts = make == .medium && yours != nil ? yours : view.parts[make] else { return }
        var body = Outlook.Stance(at: Vec(t.at.x, t.at.y, t.z), heading: t.heading, pitch: t.pitch, roll: t.roll)
        // It shivers a little with its engine running.
        if !t.dead { body.at.z += sin(clock * 47 + t.at.x) * 0.03 }
        view.draw(parts.hull, body, burnt: t.dead, flash: t.flash)
        guard !t.dead || make == .landship else { return }
        for (i, spot) in parts.turrets.enumerated() {
            let off = turn(t.turret - t.heading)
            var turret = Outlook.Stance(at: Vec(), heading: t.dead ? t.heading + 0.4 : t.turret, pitch: t.pitch * cos(off) - t.roll * sin(off) * 0.5, roll: 0)
            turret.at = body(spot)
            view.draw(parts.turret, turret, size: i == 1 ? 0.8 : 1, burnt: t.dead, flash: t.flash)
            if t.windup > 0 { glint(turret(Vec(t.body.x + 1.6, 0, 0.7)), t, view) }
        }
    }

    /// The gun lights up just before it fires.
    func glint(_ at: Vec, _ m: Machine, _ view: Outlook) {
        let k = 1 - min(1, m.windup / 0.85), lance = m.kind.arms[m.turnAbout % m.kind.arms.count] == .lance
        view.puff(at, (0.5 + k * 0.7) * m.kind.scale, lance ? ink(0.2, 0.5 + 0.5 * k, 1) : ink(1, 0.25 + 0.5 * k, 0.1), .light, least: 1.6)
    }

    private func walker(_ m: Machine, _ parts: WalkerParts, _ view: Outlook, _ land: Land, _ clock: Double) {
        let k = m.kind.scale, f = m.forward, ahead = Vec(f.x, f.y, 0), side = Vec(f.y, -f.x, 0)
        // It dips as each foot comes down, and leans the way it's going.
        let dip = abs(sin(m.gait * 2 * .pi)) * 0.35 * m.pace * k
        var hips = Vec(m.at.x, m.at.y, m.z + m.hip - 0.35 * k + dip)
        if m.dead { hips.z -= m.kind.hip * 0.25 * m.sunk }
        let lean = m.dead ? -0.5 * m.sunk : -0.05 * m.speed / m.kind.speed
        view.draw(parts.pelvis, Outlook.Stance(at: hips, heading: m.heading), size: k, burnt: m.dead, flash: m.flash * 0.5)
        let (long, short) = (parts.bones.thigh * k, parts.bones.shin * k)
        for i in 0..<2 {
            let out = parts.hips * k * (i == 0 ? 1 : -1), hip = hips + side * out
            var (fore, up) = m.foot(i)
            if m.sunk > 0.05 { fore += (i == 0 ? 0.9 : -1.6) * m.sunk * k }
            let under = Point(x: hip.x + f.x * fore, y: hip.y + f.y * fore)
            // On the ground, or hanging under it in the air.
            let floor = m.aloft ? m.z - 0.6 : land.height(under) + up
            let ankle = floor + parts.ankle * k
            // Two bones between the hip and the ankle, with the knee where it has to be.
            let dx = fore, dz = ankle - hip.z, reach = min((dx * dx + dz * dz).squareRoot(), long + short - 0.02), down = atan2(dz, dx)
            let bend = acos(clamp((long * long + reach * reach - short * short) / (2 * long * reach), -1, 1))
            let thigh = down + (parts.bird ? -bend : bend), knee = hip + ahead * (cos(thigh) * long) + Vec(0, 0, sin(thigh) * long)
            let end = hip + ahead * (cos(down) * reach) + Vec(0, 0, sin(down) * reach), shin = atan2(end.z - knee.z, dot(end - knee, ahead))
            let burnt = m.dead, sore = m.lame && !m.dead
            view.draw(parts.thigh, Outlook.Stance(at: hip, heading: m.heading, pitch: thigh), size: k, burnt: burnt || sore, flash: m.flash)
            view.draw(parts.shin, Outlook.Stance(at: knee, heading: m.heading, pitch: shin), size: k, burnt: burnt || sore, flash: m.flash)
            view.draw(parts.foot, Outlook.Stance(at: end, heading: m.heading, pitch: up > 0 ? -0.25 * up / k : 0), size: k, burnt: burnt)
        }
        let sway = sin(m.gait * 2 * .pi) * 0.04 * m.pace
        let torso = Outlook.Stance(at: hips, heading: m.turret, pitch: lean + (m.dead ? 0 : m.tilt * 0.6), roll: sway + (m.dead ? 0.35 * m.sunk : 0))
        view.draw(parts.torso, torso, size: k, burnt: m.dead, flash: m.flash)
        if m.windup > 0 {
            let y = m.kind == .walker(.heron) ? 1.75 : m.kind == .walker(.ram) ? 2.3 : 2.7, arm = m.kind.arms[m.turnAbout % m.kind.arms.count]
            for s in arm == .rockets ? [-1.0] : arm == .lance && k > 1 ? [-1.0, 1] : [1.0] { glint(torso(Vec(3.6, y * s, 1.5) * k), m, view) }
        }
        if m.aloft, m.lift > -2 {
            for s in [-1.0, 1] { view.puff(torso(Vec(-2.2, 0.6 * s, 0.4)), 0.8, ink(0.5, 0.7, 1), .light) }
        }
    }

    func blocks(_ b: Battle, _ view: Outlook) {
        let eye = Point(x: view.camera.at.x, y: view.camera.at.y)
        for (i, block) in b.blocks.enumerated() {
            let way = Land.way(eye, block.at), z = way.along(view.ahead), wide = block.half.x + block.half.y
            guard z > -wide, z < 400, abs(way.along(view.right)) < max(0, z) * Outlook.middle.x / view.camera.reach + wide + 4 else { continue }
            let at = Vec(block.at.x, block.at.y, block.z)
            // Stood square to the map, so north is ahead.
            guard let fell = block.fell else {
                view.draw(houses[i], Outlook.Stance(at: at, heading: .pi / 2))
                continue
            }
            let t = b.time - fell
            if t < 1.4 { view.draw(houses[i], Outlook.Stance(at: at - Vec(0, 0, t * t * block.tall * 0.55), heading: .pi / 2, pitch: t * 0.10, roll: t * 0.08)) }
            view.draw(rubble[i], Outlook.Stance(at: at, heading: .pi / 2))
        }
    }
}

extension Outlook {
    func shell(_ s: Shell) {
        // Yours would fill the sight as it leaves the gun.
        if s.mine, s.age < 0.05 { return }
        let tint: Vec = switch s.arm {
        case .repeater, .scatter: s.mine ? Vec(1, 0.85, 0.35) : Vec(1, 0.4, 0.2)
        case .rockets: Vec(1, 0.75, 0.4)
        default: s.mine ? Vec(1, 0.95, 0.6) : Vec(1, 0.45, 0.2)
        }
        let small = s.arm == .repeater || s.arm == .scatter, big = small ? 0.14 : s.arm == .mortar ? 0.5 : 0.28, count = small ? 4 : 7
        for i in 0..<count {
            let k = 1 - Double(i) / Double(count)
            puff(s.at - s.going * (Double(i) * 0.006), big * k + 0.06, ink(tint * k), .light, least: s.mine ? 0.8 : 1.5 * k, most: 14)
        }
    }

    func beam(_ b: Beam) {
        let k = 1 - b.age / 0.3, tint = b.mine ? Vec(0.25, 0.9, 1.0) : Vec(1.0, 0.25, 0.45)
        streak(b.from, b.to, 0.34 * k + 0.05, ink(tint * (0.55 * k)), least: 2.2 * k, most: 6)
        streak(b.from, b.to, 0.10, ink(Vec(1, 1, 1) * (0.8 * k)), least: 0.6, most: 2)
        puff(b.to, 1.1 * k, ink(tint * k), .light, least: 2)
    }
}

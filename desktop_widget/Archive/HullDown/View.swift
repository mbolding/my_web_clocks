// View — how big the view over the gun is, and what this game puts in it: its tanks and shells.
// The ground and the drawing are in Shared/Voxel/Outlook.swift.

import Foundation

extension Outlook {
    static let width = Screen.width, height = 178
    static let middle = Point(x: 192, y: 84)

    func tank(_ t: Tank, _ clock: Double) {
        guard let parts = parts[t.make] else { return }
        let hull = Stance(at: Vec(t.at.x, t.at.y, t.z), heading: t.heading, pitch: t.pitch, roll: t.roll)
        // It shivers a little with its engine running.
        let shake = t.dead ? 0 : sin(clock * 47 + t.at.x) * 0.03
        var body = hull
        body.at.z += shake
        draw(parts.hull, body, burnt: t.dead, flash: t.flash)
        guard !t.dead || t.make == .landship else { return }
        for (i, spot) in parts.turrets.enumerated() {
            var turret = Stance(at: Vec(), heading: t.dead ? t.heading + 0.4 : t.turret, pitch: t.pitch * cos(turn(t.turret - t.heading)) - t.roll * sin(turn(t.turret - t.heading)) * 0.5, roll: 0)
            turret.at = body(spot)
            draw(parts.turret, turret, size: i == 1 ? 0.8 : 1, burnt: t.dead, flash: t.flash)
            if t.glint > 0 {
                // The gun lights up just before it fires.
                let tip = turret(Vec(t.make.body.x + 1.6, 0, 0.7)), k = 1 - t.glint / 0.85
                puff(tip, 0.5 + k * 0.7, ink(1, 0.25 + 0.5 * k, 0.1), .light, least: 1.4)
            }
        }
    }

    func shell(_ s: Shell) {
        // Yours would fill the sight as it leaves the gun.
        if s.from == nil, s.age < 0.07 { return }
        let tint = s.from == nil ? Vec(1, 0.95, 0.6) : Vec(1, 0.45, 0.2)
        for i in 0..<7 {
            let k = 1 - Double(i) / 7
            puff(s.at - s.going * (Double(i) * 0.006), 0.28 * k + 0.08, ink(tint * k), .light, least: s.from == nil ? 1 : 1.6 * k, most: 14)
        }
    }
}

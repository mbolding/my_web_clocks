// Dash — the cockpit: its frame, the guns at either hand, the sight, the compass along the top, and
// the panel, with the machine's plates seen from above, its heat, and a radar.

import Foundation

extension Screen {
    static let width = 384, height = 216
}

enum Dash {
    static let top = Outlook.height
    static let cream: Ink = 0xFFE8F4F0, amber: Ink = 0xFFFFB648, red: Ink = 0xFFFF4A40, green: Ink = 0xFF5CE8A0, blue: Ink = 0xFF58D0FF
    static let grey: Ink = 0xFF7C8C94, dark: Ink = 0xFF0E1418

    // MARK: The cockpit

    /// The guns on either side, or a tank's barrel, which kick back as they fire, and the window's frame.
    static func cockpit(_ b: Battle, _ kicks: [Double], _ bob: Point, on s: Screen) {
        let light = b.look.shade + b.look.sunlight * 0.5, foot = Double(top) + 2
        func shade(_ c: Vec) -> Ink { ink(c * light) }
        guard b.zoom < 0.5 else { return }
        let drop = b.zoom * 130 + bob.y
        if b.ride.apart {
            for (gun, side) in [(0, 1.0), (1, -1.0)] {
                let kick = kicks[gun], arm = b.ride.arms[gun], wide = arm == .rockets ? 30.0 : arm == .hammer ? 20 : arm == .scatter ? 24 : 13
                func x(_ v: Double) -> Double { 192 + side * (v + bob.x * side) }
                let y = 146 + drop + kick * 12, far = 96.0, near = 158.0
                // From the shoulder at the corner to the muzzle, lit along the top.
                for (from, to, tone) in [(0.0, 0.35, 0.52), (0.35, 0.75, 0.36), (0.75, 1.0, 0.22)] {
                    s.fill([Point(x: x(near + wide * 1.4 - 10), y: foot + 8 - (1 - from) * wide * 2.2), Point(x: x(far), y: y + from * wide),
                            Point(x: x(far), y: y + to * wide), Point(x: x(near + wide * 1.4 - 10), y: foot + 8 - (1 - to) * wide * 2.2)], shade(Vec(tone, tone * 1.02, tone * 1.1)))
                }
                let mouth = Point(x: x(far), y: y + wide / 2)
                if arm == .rockets {
                    s.fill([Point(x: x(far - 3), y: y - 2), Point(x: x(far + 4), y: y - 2), Point(x: x(far + 4), y: y + wide + 2), Point(x: x(far - 3), y: y + wide + 2)], shade(Vec(0.30, 0.31, 0.34)))
                    for i in 0..<3 { s.box(Int(x(far - 1)), Int(y) + 3 + i * 9, 3, 6, b.loads[gun] == 0 ? red : dark) }
                } else {
                    s.fill([Point(x: x(far - 4), y: y - 2), Point(x: x(far + 7), y: y - 3), Point(x: x(far + 7), y: y + wide + 3), Point(x: x(far - 4), y: y + wide + 2)], shade(Vec(0.24, 0.25, 0.29)))
                    if arm == .lance { s.box(Int(x(far + 1)) - 2, Int(y) + 2, 4, Int(wide) - 3, mix(dark, blue, 60 + Int(196 * (1 - b.loads[gun] / arm.load)))) }
                }
                if kick > 0.7 {
                    let c = arm == .lance ? Vec(0.1, 0.4, 0.5) : Vec(0.5, 0.28, 0.08), big = arm == .repeater ? 0.6 : 1
                    for (r, k) in [(24.0, 0.6), (14, 1), (7, 1.4)] { s.disc(mouth, r * big, ink(c * k), .light) }
                }
            }
            if b.ride == .skate {
                // The nose of the hull, low in front.
                s.fill([Point(x: 96, y: foot), Point(x: 170, y: 164 + drop), Point(x: 214, y: 164 + drop), Point(x: 288, y: foot)], shade(Vec(0.30, 0.42, 0.46)))
                s.fill([Point(x: 170, y: 164 + drop), Point(x: 174, y: 161 + drop), Point(x: 210, y: 161 + drop), Point(x: 214, y: 164 + drop)], shade(Vec(0.50, 0.62, 0.64)))
            }
        } else if b.ride == .mule {
            // The roof of the cab, and the mortar's fat tube pointing up over it.
            let y = drop, k = kicks[0] * 14
            s.fill([Point(x: 60, y: foot), Point(x: 110, y: 168 + y), Point(x: 274, y: 168 + y), Point(x: 324, y: foot)], shade(Vec(0.34, 0.37, 0.36)))
            s.fill([Point(x: 110, y: 168 + y), Point(x: 116, y: 165 + y), Point(x: 268, y: 165 + y), Point(x: 274, y: 168 + y)], shade(Vec(0.52, 0.55, 0.52)))
            for (from, to, tone) in [(-1.0, -0.4, 0.34), (-0.4, 0.3, 0.46), (0.3, 1.0, 0.26)] {
                s.fill([Point(x: 258 + from * 17, y: foot), Point(x: 252 + from * 14, y: 138 + y + k), Point(x: 252 + to * 14, y: 138 + y + k), Point(x: 258 + to * 17, y: foot)], shade(Vec(tone, tone * 1.04, tone * 1.05)))
            }
            s.fill([Point(x: 235, y: 142 + y + k), Point(x: 236, y: 134 + y + k), Point(x: 268, y: 134 + y + k), Point(x: 269, y: 142 + y + k)], shade(Vec(0.20, 0.21, 0.23)))
            s.fill([Point(x: 150, y: foot), Point(x: 154, y: 156 + y), Point(x: 160, y: 156 + y), Point(x: 163, y: foot)], shade(Vec(0.20, 0.21, 0.23)))
            if kicks[0] > 0.75 { for (r, c) in [(30.0, 0.6), (18, 1), (9, 1.4)] { s.disc(Point(x: 252, y: 130 + y), r, ink(Vec(0.5, 0.28, 0.08) * c), .light) } }
            if kicks[1] > 0.6 { s.disc(Point(x: 157, y: 153 + y), 7, ink(0.6, 0.4, 0.14), .light) }
        } else {
            let y = drop + kicks[0] * 16
            s.fill([Point(x: 78, y: foot), Point(x: 132, y: 166 + y), Point(x: 252, y: 166 + y), Point(x: 306, y: foot)], shade(Vec(0.32, 0.36, 0.38)))
            s.fill([Point(x: 132, y: 166 + y), Point(x: 138, y: 163 + y), Point(x: 246, y: 163 + y), Point(x: 252, y: 166 + y)], shade(Vec(0.50, 0.55, 0.56)))
            let tip = 130 + y
            for (from, to, tone) in [(-1.0, -0.45, 0.32), (-0.45, 0.15, 0.48), (0.15, 0.6, 0.36), (0.6, 1.0, 0.22)] {
                s.fill([Point(x: 192 + from * 13, y: foot), Point(x: 192 + from * 4.6, y: tip), Point(x: 192 + to * 4.6, y: tip), Point(x: 192 + to * 13, y: foot)], shade(Vec(tone, tone * 1.04, tone * 1.06)))
            }
            s.fill([Point(x: 184, y: tip + 7), Point(x: 185, y: tip - 3), Point(x: 199, y: tip - 3), Point(x: 200, y: tip + 7)], shade(Vec(0.24, 0.25, 0.26)))
            s.fill([Point(x: 156, y: foot), Point(x: 160, y: 158 + y), Point(x: 165, y: 158 + y), Point(x: 167, y: foot)], shade(Vec(0.20, 0.21, 0.23)))
            if kicks[0] > 0.75 { for (r, k) in [(26.0, 0.6), (16, 1), (8, 1.4)] { s.disc(Point(x: 192, y: tip - 6), r, ink(Vec(0.5, 0.28, 0.08) * k), .light) } }
            if kicks[1] > 0.6 { s.disc(Point(x: 162, y: 156 + y), 7, ink(0.6, 0.4, 0.14), .light) }
        }
        guard b.ride.kind.walks else { return }
        // Struts round the window.
        let strut = shade(Vec(0.13, 0.14, 0.17)), edge = shade(Vec(0.34, 0.37, 0.42))
        for side in [-1.0, 1.0] {
            func p(_ x: Double, _ y: Double) -> Point { Point(x: 192 + side * x, y: y + bob.y * 0.4) }
            s.fill([p(120, -4), p(146, -4), p(193, 34), p(193, 52)], strut)
            s.fill([p(118, -4), p(120, -4), p(193, 52), p(193, 54)], edge)
            s.fill([p(184, 30), p(200, 30), p(200, 190), p(178, 190)], strut)
            s.fill([p(183, 40), p(184, 40), p(178, 190), p(177, 190)], edge)
        }
    }

    // MARK: The sight

    static func sight(_ b: Battle, _ view: Outlook, clock: Double, on s: Screen) {
        guard !b.dead, let (p, _) = view.place(b.aim) else { return }
        let at = Point(x: p.x, y: clamp(p.y, 12, Double(top) - 12)), ring = 4 + b.wander * view.camera.reach
        let on = b.target.map { $0.holds(b.aim, 1.2) } ?? false
        let color: Ink = b.stopped > 0 ? red : on ? green : cream
        for i in 0..<32 where i % 8 > 1 {
            let q = at + Point(angle: Double(i) / 32 * 2 * .pi - 0.1, ring)
            if q.y < Double(top) { s.plot(Int(q.x.rounded()), Int(q.y.rounded()), color) }
        }
        s.plot(Int(at.x), Int(at.y), color)
        // How nearly each gun is ready, in an arc on its own side.
        for (gun, side) in [(0, 1.0), (1, -1.0)] {
            let arm = b.ride.arms[gun], full = arm == .repeater ? (b.belt == 0 ? b.kit.change : 0) : arm.load * b.kit.load(gun)
            let part = full > 0 ? 1 - b.loads[gun] / full : 1
            for i in 0..<20 {
                let a = (Double(i) / 19 - 0.5) * 1.8, q = at + Point(x: side * cos(a) * (ring + 7), y: -sin(a) * (ring + 7))
                if q.y < Double(top) { s.plot(Int(q.x.rounded()), Int(q.y.rounded()), Double(i) / 19 <= part ? (part >= 1 ? green : amber) : 0xFF3A464C) }
            }
        }
        if let t = b.target, let (q, w) = view.place(t.mark) {
            // Round the whole of it, or the part of a giant that's picked out.
            let part = t.focus.map { t.mounts[$0] }, tread = part?.sort == .tread
            let wide = t.giant ? (tread ? 4 : part?.half.x ?? 3) : t.body.y, high = t.giant ? part?.half.z ?? 3 : t.body.z * 0.5
            let half = max(6, wide * w * view.camera.reach * 1.3), tall = max(6, high * w * view.camera.reach * 1.1)
            for sx in [-1.0, 1] {
                for sy in [-1.0, 1] {
                    let c = Point(x: q.x + sx * half, y: q.y + sy * tall)
                    guard c.y < Double(top) - 4 else { continue }
                    for i in 0..<4 {
                        s.plot(Int(c.x - sx * Double(i)), Int(c.y), red)
                        s.plot(Int(c.x), Int(c.y - sy * Double(i)), red)
                    }
                }
            }
            if q.y > 20, q.y < Double(top) - 12 {
                let x = Int(q.x + half) + 4, y = Int(q.y - tall)
                s.write("\(Int(1 / w))", x, y, cream)
                // What it has left, and its legs.
                s.box(x, y + 9, 22, 3, dark)
                s.box(x, y + 9, Int((22 * max(0, part.map { $0.life / $0.full } ?? t.life / t.kind.life)).rounded(.up)), 3, red)
                if let part { s.write(part.name, min(x, 380 - Screen.wide(part.name)), y + 15, amber) }
                if t.kind.walks {
                    s.box(x, y + 13, 22, 2, dark)
                    s.box(x, y + 13, Int((22 * max(0, t.legs / (t.kind.life * 0.42))).rounded(.up)), 2, amber)
                }
            }
            if b.level != .hard, t.velocity.length > 1.5, let lead = b.lead, let (l, _) = view.place(lead), l.y < Double(top) - 3 {
                let blink: Ink = Int(clock * 8) % 2 == 0 ? 0xFFFFFFFF : green
                for i in -2...2 {
                    s.plot(Int(l.x) + i, Int(l.y), blink)
                    s.plot(Int(l.x), Int(l.y) + i, blink)
                }
            }
            if b.ride.arms.contains(.rockets), b.lock > 0 {
                // A diamond that closes on whoever the rockets are getting hold of.
                let r = 8 + (1 - b.lock) * 34, c: Ink = b.lock >= 1 ? red : amber, on = b.lock < 1 || Int(clock * 10) % 3 > 0
                let corners = [Point(x: 0, y: -r), Point(x: r, y: 0), Point(x: 0, y: r), Point(x: -r, y: 0)].map { q + $0 }
                if on { for i in 0..<4 where max(corners[i].y, corners[(i + 1) % 4].y) < Double(top) { s.line(corners[i], corners[(i + 1) % 4], c, .veil(210)) } }
            }
        }
        if b.zoom > 0.5 {
            let r = 88 + (1 - b.zoom) * 160
            for y in 0..<top {
                let dy = Double(y) - Outlook.middle.y, half = Int(max(0, r * r - dy * dy).squareRoot() * 1.45)
                s.row(y, 0, 192 - half, 0xFF03060A, .veil(225))
                s.row(y, 192 + half, 384, 0xFF03060A, .veil(225))
            }
        }
    }

    static func compass(_ b: Battle, on s: Screen) {
        s.box(112, 0, 160, 10, 0xFF000000, .veil(120))
        let names = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"], facing = b.you.turret
        for i in 0..<24 {
            let off = turn(Double(i) * .pi / 12 - facing) * 80
            guard abs(off) < 76 else { continue }
            if i % 3 == 0 { s.write(names[i / 3], 192 + Int(off) - Screen.wide(names[i / 3]) / 2, 2, i % 6 == 0 ? cream : grey) } else { s.box(192 + Int(off), 3, 1, 4, grey) }
        }
        if let gate = b.gate, b.fallen == nil {
            let off = turn(bearing(Land.way(b.you.at, gate)) - facing) * 80
            s.box(191 + Int(clamp(off, -78, 78)), 8, 3, 3, green)
        }
        for e in b.enemies where !e.dead {
            let off = turn(bearing(Land.way(b.you.at, e.at)) - facing) * 80
            s.box(191 + Int(clamp(off, -78, 78)), 9, 3, 2, e.sees ? red : 0xFF9A3A34)
        }
        // Which way the legs or the hull are going.
        let legs = 192 + Int(clamp(-b.twisted * 80, -78, 78))
        for i in 0..<4 { s.box(legs - i, 11 + i, i * 2 + 1, 1, amber) }
        // Red at the side a shell came from.
        for wound in b.wounds {
            let off = turn(wound.from - facing), k = 1 - wound.age / 1.6
            let at = Point(x: 192 + sin(off) * 74, y: 88 - cos(off) * 56), side = Point(x: cos(off), y: sin(off)), out = Point(x: sin(off), y: -cos(off))
            s.fill([at + side * -15, at + out * 9, at + side * 15, at + out * 3], red, .veil(Int(230 * k)))
        }
    }

    // MARK: The panel

    static func panel(_ b: Battle, clock: Double, on s: Screen) {
        for y in top..<Screen.height {
            let t = Double(y - top) / 36
            s.row(y, 0, Screen.width, ink(0.13 - t * 0.07, 0.16 - t * 0.08, 0.19 - t * 0.09))
        }
        s.row(top, 0, 384, 0xFF4C6470)
        s.row(top + 1, 0, 384, 0xFF06090C)
        plates(b, clock: clock, on: s)
        heat(b, clock: clock, on: s)
        radar(b, clock: clock, on: s)
        guns(b, clock: clock, on: s)
        s.write(String(format: "%07d", b.score), 322, 184, cream)
        for i in 0..<b.left { s.box(322 + i * 7, 195, 5, 4, red) }
        for i in 0..<b.look.groups.count { s.box(357 + i * 7, 195, 5, 4, i < b.group ? 0xFF2E7A5A : 0xFF303C42) }
        if b.pay > 1 { s.write("X\(b.pay)", 322, 204, hue(clock)) }
    }

    /// The machine from above, each plate the colour of what's left of it.
    private static func plates(_ b: Battle, clock: Double, on s: Screen) {
        func tone(_ part: Double) -> Ink { part <= 0 ? 0xFF3A2024 : part < 0.3 ? red : part < 0.65 ? amber : green }
        let full = b.full, at = (x: 24, y: 198)
        s.box(at.x - 9, at.y - 14, 19, 5, tone(b.plates[0] / full[0]))
        s.box(at.x + 11, at.y - 9, 5, 17, tone(b.plates[1] / full[1]))
        s.box(at.x - 9, at.y + 8, 19, 5, tone(b.plates[2] / full[2]))
        s.box(at.x - 15, at.y - 9, 5, 17, tone(b.plates[3] / full[3]))
        let core = b.core / b.fullCore
        s.box(at.x - 8, at.y - 7, 17, 13, dark)
        if core > 0.4 || Int(clock * 5) % 2 == 0 { s.box(at.x - 8, at.y + 6 - Int((13 * core).rounded(.up)), 17, Int((13 * core).rounded(.up)), core < 0.4 ? red : core < 0.75 ? amber : 0xFF2E8A64) }
        // Which way the legs point from here.
        let way = Point(angle: -b.twisted - .pi / 2, 6)
        s.line(Point(x: 24, y: 197), Point(x: 24, y: 197) + way, 0xFFFFFFFF)
    }

    private static func heat(_ b: Battle, clock: Double, on s: Screen) {
        guard b.ride.kind.walks else {
            s.write("BELT", 48, 184, grey)
            s.box(48, 194, 88, 7, dark)
            for i in 0..<b.belt * 22 / b.kit.belt { s.box(49 + i * 4, 195, 3, 5, amber) }
            return trick(b, on: s)
        }
        s.write(b.stopped > 0 ? "STOPPED" : b.heat > 78 ? "TOO HOT" : "HEAT", 48, 184, b.heat > 78 || b.stopped > 0 ? (Int(clock * 6) % 2 == 0 ? red : cream) : grey)
        s.box(48, 194, 88, 7, dark)
        let long = Int(86 * min(1, b.heat / 100))
        for i in 0..<long { s.box(49 + i, 195, 1, 5, ink(blend(blend(Vec(0.25, 0.75, 0.95), Vec(1, 0.72, 0.2), Double(i) / 45), Vec(1, 0.2, 0.15), Double(i - 45) / 36))) }
        s.box(48 + 68, 193, 1, 9, cream)
        trick(b, on: s)
    }

    private static func trick(_ b: Battle, on s: Screen) {
        s.write(b.ride.trickName, 48, 205, grey)
        if b.ride.trick.burns {
            let x = 52 + Screen.wide(b.ride.trickName), long = 136 - x
            s.box(x, 206, long, 5, dark)
            s.box(x + 1, 207, Int(Double(long - 2) * b.fuel), 3, b.fuel > 0.15 ? blue : red)
        } else { for i in 0..<b.most { s.box(137 - (b.most - i) * 6, 205, 5, 6, i < b.tricks ? blue : dark) } }
    }

    private static func radar(_ b: Battle, clock: Double, on s: Screen) {
        let at = Point(x: 192, y: 198), r = 17.0, reach = 300.0
        s.disc(at, r + 1.5, 0xFF4C6470)
        s.disc(at, r, 0xFF061418)
        s.ring(at, r * 0.5, 0xFF0C3038, .solid)
        let sweep = clock * 2.4
        for i in 0..<16 { s.line(at, at + Point(angle: sweep - Double(i) * 0.04, r - 1), ink(0, 0.03, 0.035), .light) }
        // What the view takes in, and the way the legs go.
        for side in [-0.65, 0.65] { s.line(at, at + Point(angle: side - .pi / 2, r - 1), 0xFF14505C) }
        s.line(at, at + Point(angle: -b.twisted - .pi / 2, 7), amber)
        func spot(_ p: Point) -> (Point, Bool) {
            let way = Land.way(b.you.at, p), a = bearing(way) - b.you.turret - .pi / 2, far = way.length / reach
            return (at + Point(angle: a, min(1, far) * (r - 1.5)), far > 1)
        }
        if let crate = b.crate {
            let (p, _) = spot(crate)
            for i in -1...1 {
                s.plot(Int(p.x.rounded()) + i, Int(p.y.rounded()), 0xFFFFFFFF)
                s.plot(Int(p.x.rounded()), Int(p.y.rounded()) + i, 0xFFFFFFFF)
            }
        }
        if let gate = b.gate, b.fallen == nil {
            let (p, _) = spot(gate)
            s.box(Int(p.x.rounded()) - 1, Int(p.y.rounded()) - 1, 3, 3, green)
        }
        for e in b.enemies {
            let (p, out) = spot(e.at)
            if e.dead { s.plot(Int(p.x.rounded()), Int(p.y.rounded()), 0xFF2E5A58) } else { s.box(Int(p.x.rounded()) - (e.giant ? 1 : 0), Int(p.y.rounded()), e.giant ? 5 : e.kind.life > 150 ? 3 : 2, 2, out ? 0xFF8A3028 : red) }
        }
        s.plot(192, 198, green)
    }

    private static func guns(_ b: Battle, clock: Double, on s: Screen) {
        for (row, gun) in [1, 0].enumerated() {
            let arm = b.ride.arms[gun], y = 184 + row * 14, part = arm == .repeater && b.belt > 0 ? 1 : 1 - b.loads[gun] / (arm == .repeater ? b.kit.change : arm.load * b.kit.load(gun))
            s.write(gun == 0 ? "R" : "L", 226, y, amber)
            s.write(arm.name, 238, y, part >= 1 && b.stopped == 0 ? cream : grey)
            s.box(238, y + 9, 70, 2, dark)
            s.box(238, y + 9, Int(70 * part), 2, part >= 1 ? green : amber)
        }
    }
}

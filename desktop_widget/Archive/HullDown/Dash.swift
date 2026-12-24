// Dash — the instruments under the view, the gun and its sight, and the compass along the top.

import Foundation

extension Screen {
    static let width = 384, height = 216
}

enum Dash {
    static let top = Outlook.height
    static let cream: Ink = 0xFFFFE8C0, amber: Ink = 0xFFFFB040, red: Ink = 0xFFFF4A38, green: Ink = 0xFF62E06A, grey: Ink = 0xFF8A8894, dark: Ink = 0xFF17151C

    /// The barrel, which kicks back when it fires, and the front of the tank under it.
    static func gun(_ b: Battle, _ kick: Double, _ view: Outlook, on s: Screen) {
        guard b.zoom < 0.5 else { return }
        // It points where it's laid, so it dips out of the way of anything below.
        let low = view.place(b.aim).map { clamp($0.0.y - 112, 0, 40) } ?? 0
        let drop = b.zoom * 130 + kick * 16 + low, light = b.look.shade + b.look.sunlight * 0.55
        func shade(_ c: Vec) -> Ink { ink(c * light) }
        let foot = Double(Dash.top) + 2
        // The deck.
        s.fill([Point(x: 70, y: foot), Point(x: 128, y: 163 + drop), Point(x: 256, y: 163 + drop), Point(x: 314, y: foot)], shade(Vec(0.36, 0.42, 0.30)))
        s.fill([Point(x: 128, y: 163 + drop), Point(x: 134, y: 160 + drop), Point(x: 250, y: 160 + drop), Point(x: 256, y: 163 + drop)], shade(Vec(0.52, 0.58, 0.42)))
        for x in [146.0, 230] { s.disc(Point(x: x, y: 171 + drop), 4, shade(Vec(0.24, 0.28, 0.20))) }
        // The barrel, lit from one side.
        let tip = 126 + drop
        for (from, to, tone) in [(-1.0, -0.45, 0.30), (-0.45, 0.15, 0.46), (0.15, 0.6, 0.36), (0.6, 1.0, 0.22)] {
            s.fill([Point(x: 192 + from * 13, y: foot), Point(x: 192 + from * 4.6, y: tip), Point(x: 192 + to * 4.6, y: tip), Point(x: 192 + to * 13, y: foot)],
                   shade(Vec(tone, tone * 1.06, tone * 0.86)))
        }
        s.fill([Point(x: 185, y: tip + 7), Point(x: 185.5, y: tip - 3), Point(x: 198.5, y: tip - 3), Point(x: 199, y: tip + 7)], shade(Vec(0.24, 0.25, 0.22)))
        s.box(186, Int(tip) - 3, 12, 1, shade(Vec(0.6, 0.62, 0.52)))
        if kick > 0.75 {
            for (r, c) in [(26.0, ink(0.35, 0.16, 0.04)), (16, ink(0.6, 0.4, 0.12)), (8, ink(0.6, 0.6, 0.4))] { s.disc(Point(x: 192, y: tip - 6), r, c, .light) }
        }
    }

    /// The ring shows how far a shot may stray, and closes as you hold still.
    static func sight(_ b: Battle, _ view: Outlook, clock: Double, on s: Screen) {
        guard !b.dead, let (p, _) = view.place(b.aim) else { return }
        let ready = b.load == 0, still = b.wander < 0.0065
        let at = Point(x: 192, y: clamp(p.y, 12, Double(top) - 12)), ring = 3 + b.wander * view.camera.reach
        let color: Ink = !ready ? grey : b.target != nil && still ? green : still ? cream : amber
        let count = 28
        for i in 0..<count where i % 7 > 0 {
            let q = at + Point(angle: Double(i) / Double(count) * 2 * .pi, ring)
            if q.y < Double(top) { s.plot(Int(q.x.rounded()), Int(q.y.rounded()), color) }
        }
        s.plot(192, Int(at.y), color)
        for (dx, dy) in [(-1.0, 0.0), (1, 0), (0, 1)] {
            for i in 4..<9 { s.plot(192 + Int(dx * (ring + Double(i) - 1)), Int(at.y + dy * (ring + Double(i) - 1)), color, .veil(200)) }
        }
        if b.load > 0 {
            // Loading, as a bar under the ring.
            s.box(180, Int(at.y + ring) + 12, 24, 2, 0xFF000000, .veil(140))
            s.box(180, Int(at.y + ring) + 12, Int(24 * (1 - b.load / Battle.reload)), 2, cream)
        }
        // Corners round whoever the gun is laid for, and where to point to hit them.
        if let t = b.target, let (q, w) = view.place(t.middle) {
            let half = max(5, t.make.body.x * w * view.camera.reach * 1.15), tall = half * 0.62
            for sx in [-1.0, 1] {
                for sy in [-1.0, 1] {
                    let c = Point(x: q.x + sx * half, y: q.y + sy * tall)
                    guard c.y < Double(top) - 4 else { continue }
                    for i in 0..<3 {
                        s.plot(Int(c.x - sx * Double(i)), Int(c.y), red)
                        s.plot(Int(c.x), Int(c.y - sy * Double(i)), red)
                    }
                }
            }
            if w > 0, q.y > 20 { s.write("\(Int(1 / w))", Int(q.x + half) + 4, Int(q.y) - 3, cream) }
            if b.level != .hard, t.velocity.length > 1, let lead = b.lead, let (l, _) = view.place(lead) {
                let blink: Ink = Int(clock * 8) % 2 == 0 ? 0xFFFFFFFF : green
                for i in -2...2 {
                    s.plot(Int(l.x) + i, Int(l.y), blink)
                    s.plot(Int(l.x), Int(l.y) + i, blink)
                }
            }
        }
        if b.zoom > 0.5 { scope(b, on: s) }
    }

    private static func scope(_ b: Battle, on s: Screen) {
        let r = 92.0 + (1 - b.zoom) * 160
        for y in 0..<top {
            let dy = Double(y) - Outlook.middle.y, half = Int(max(0, r * r - dy * dy).squareRoot() * 1.35)
            s.row(y, 0, 192 - half, 0xFF050406, .veil(225))
            s.row(y, 192 + half, 384, 0xFF050406, .veil(225))
        }
        for i in 1..<8 { for x in [192 - i * 14, 192 + i * 14] { s.box(x, Int(Outlook.middle.y) + 60, 1, i % 2 == 0 ? 5 : 3, cream, .veil(150)) } }
    }

    static func compass(_ b: Battle, on s: Screen) {
        s.box(112, 0, 160, 10, 0xFF000000, .veil(110))
        let names = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        for i in 0..<24 {
            let off = turn(Double(i) * .pi / 12 - b.you.heading) * 90
            guard abs(off) < 76 else { continue }
            if i % 3 == 0 {
                let name = names[i / 3]
                s.write(name, 192 + Int(off) - Screen.wide(name) / 2, 2, i % 6 == 0 ? cream : grey)
            } else { s.box(192 + Int(off), 3, 1, 4, grey) }
        }
        for e in b.enemies where !e.dead {
            let off = turn(bearing(Land.way(b.you.at, e.at)) - b.you.heading) * 90, x = 192 + Int(clamp(off, -78, 78))
            s.box(x - 1, 9, 3, 2, e.sees ? red : 0xFF9A3A34)
        }
        s.box(192, 0, 1, 2, amber)
        // Red at the side a shell came from.
        for wound in b.wounds {
            let off = turn(wound.from - b.you.heading), k = 1 - wound.age / 1.6
            let at = Point(x: 192 + sin(off) * 74, y: 88 - cos(off) * 56), side = Point(x: cos(off), y: sin(off)), out = Point(x: sin(off), y: -cos(off))
            s.fill([at + side * -15, at + out * 9, at + side * 15, at + out * 3], red, .veil(Int(230 * k)))
        }
    }

    // MARK: Instruments

    static func panel(_ b: Battle, clock: Double, on s: Screen) {
        for y in top..<Screen.height {
            let t = Double(y - top) / 38
            s.row(y, 0, Screen.width, ink(0.22 - t * 0.11, 0.23 - t * 0.11, 0.21 - t * 0.09))
        }
        s.row(top, 0, 384, 0xFF5E6052)
        s.row(top + 1, 0, 384, 0xFF101010)
        for x in [5, 122, 261, 378] { for y in [183, 211] { s.disc(Point(x: Double(x), y: Double(y)), 1.2, 0xFF6C6E60) } }
        levers(b, on: s)
        armour(b, clock: clock, on: s)
        radar(b, clock: clock, on: s)
        gauges(b, clock: clock, on: s)
    }

    /// How fast each tread is going, ahead or back.
    private static func levers(_ b: Battle, on s: Screen) {
        for (i, speed) in [b.you.left, b.you.right].enumerated() {
            let x = 12 + i * 15
            s.box(x, 184, 9, 27, dark)
            s.row(197, x, x + 9, 0xFF4A4A50)
            let long = Int(speed / 14 * 12)
            s.box(x + 2, long > 0 ? 197 - long : 197, 5, abs(long) + 1, long < 0 ? amber : green)
        }
    }

    private static func armour(_ b: Battle, clock: Double, on s: Screen) {
        s.write("ARMOUR", 46, 184, grey)
        let low = b.armour < 30, color: Ink = low ? red : b.armour < 60 ? amber : green
        s.box(46, 194, 66, 7, dark)
        if !low || Int(clock * 4) % 2 == 0 { s.box(47, 195, Int((b.armour * 0.64).rounded(.up)), 5, color) }
        if b.hullDown {
            s.box(45, 203, 73, 9, 0xFF1C5A2C)
            s.write("HULL DOWN", 46, 204, 0xFFB8FFC0)
        } else { s.write("HULL DOWN", 46, 204, 0xFF35363A) }
    }

    private static func radar(_ b: Battle, clock: Double, on s: Screen) {
        let at = Point(x: 192, y: 197), r = 18.0, reach = 300.0
        s.disc(at, r + 1.5, 0xFF6C6E60)
        s.disc(at, r, 0xFF07180C)
        s.ring(at, r * 0.5, 0xFF0E3A1A, .solid)
        let sweep = clock * 2.4
        for i in 0..<16 { s.line(at, at + Point(angle: sweep - Double(i) * 0.04, r - 1), ink(0, 0.034, 0.012), .light) }
        // What the view takes in.
        for side in [-0.65, 0.65] { s.line(at, at + Point(angle: side - .pi / 2, r - 1), 0xFF14522A) }
        func spot(_ p: Point) -> (Point, Bool) {
            let way = Land.way(b.you.at, p), a = bearing(way) - b.you.heading - .pi / 2, far = way.length / reach
            return (at + Point(angle: a, min(1, far) * (r - 1.5)), far > 1)
        }
        if let crate = b.crate {
            let (p, _) = spot(crate)
            for i in -1...1 {
                s.plot(Int(p.x.rounded()) + i, Int(p.y.rounded()), 0xFFFFFFFF)
                s.plot(Int(p.x.rounded()), Int(p.y.rounded()) + i, 0xFFFFFFFF)
            }
        }
        for e in b.enemies {
            let (p, out) = spot(e.at)
            if e.dead { s.plot(Int(p.x.rounded()), Int(p.y.rounded()), 0xFF3A5A40) } else {
                s.box(Int(p.x.rounded()), Int(p.y.rounded()), e.make == .heavy || e.make == .landship ? 3 : 2, 2, out ? 0xFF8A3028 : red)
            }
        }
        s.plot(192, 197, green)
        s.plot(192, 196, green)
    }

    private static func gauges(_ b: Battle, clock: Double, on s: Screen) {
        // The next shell, sliding into the breech.
        s.box(224, 184, 30, 11, dark)
        let slide = b.load > 0 ? Int(22 * (1 - b.load / Battle.reload)) : 26, x = 224 + slide - 24
        let brass: Ink = b.load == 0 ? amber : 0xFF8A6A34
        for y in 186..<193 { s.row(y, max(225, x), max(225, x + 16), brass) }
        for (i, long) in [3, 5, 7, 8, 7, 5, 3].enumerated() { s.row(186 + i, max(225, x + 17), max(225, min(253, x + 17 + long)), b.load == 0 ? cream : grey) }
        s.write(b.load == 0 ? "READY" : "WAIT", 223, 202, b.load == 0 ? green : grey)
        s.write("SCORE", 270, 184, grey)
        s.write(String(format: "%07d", b.score), 316, 184, cream)
        let shown = b.look.groups.count
        s.write("LEFT", 270, 202, grey)
        for i in 0..<b.left { s.box(306 + i * 7, 203, 5, 5, red) }
        for i in 0..<shown { s.box(338 + i * 7, 204, 5, 3, i < b.group ? 0xFF3E6A48 : 0xFF45464A) }
        if b.pay > 1 { s.write("X\(b.pay)", 316, 193, hue(clock)) }
    }
}

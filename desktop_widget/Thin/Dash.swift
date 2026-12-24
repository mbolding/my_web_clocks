// Dash — the cockpit: its window, the sight and the marks over the picture, and the panel, with
// the shield, the hull, the guns' heat and a scanner that shows who is above and below you. It uses
// only Foundation.

import Foundation

extension Screen {
    static let width = 384, height = 216
}

enum Dash {
    static let top = Lens.height
    static let cream: Ink = 0xFFFFF2DC, peach: Ink = 0xFFFFA468, rose: Ink = 0xFFFF4A62, mint: Ink = 0xFF78F0C0, sky: Ink = 0xFF80C8FF
    static let grey: Ink = 0xFF8C86AC, dark: Ink = 0xFF120E1C, gold: Ink = 0xFFFFD860

    // MARK: The cockpit

    /// The window's frame and the tops of the guns, which swing a little with the ship.
    static func cockpit(_ f: Fight, _ sway: Point, _ lit: Double, _ kick: Double, on s: Screen) {
        let light = f.mission.heaven.shade * 1.3 + f.mission.heaven.sunlight * (0.30 + lit * 0.5)
        func shade(_ c: Vec) -> Ink { ink(c * light) }
        let strut = shade(Vec(0.17, 0.16, 0.24)), edge = shade(Vec(0.52, 0.48, 0.58)), inner = shade(Vec(0.10, 0.09, 0.15))
        for side in [-1.0, 1.0] {
            func p(_ x: Double, _ y: Double) -> Point { Point(x: 192 + side * x + sway.x, y: y + sway.y) }
            // A long pane, bowed at the top.
            s.fill([p(96, -12), p(110, -12), p(205, 88), p(205, 112)], strut)
            s.fill([p(94, -12), p(96, -12), p(205, 112), p(205, 115)], edge)
            s.fill([p(172, 190), p(168, 176), p(205, 128), p(205, 190)], inner)
            s.fill([p(168, 176), p(166, 175), p(205, 124), p(205, 128)], edge)
            // The guns, out on the wings.
            let y = 150 + kick * 2
            s.fill([p(150, y + 34), p(118, y + 14), p(120, y + 11), p(168, y + 28)], shade(Vec(0.42, 0.40, 0.48)))
            s.fill([p(120, y + 11), p(116, y + 11), p(115, y + 15), p(119, y + 16)], shade(Vec(0.72, 0.68, 0.70)))
        }
        // The nose, and the coaming over the panel.
        func q(_ x: Double, _ y: Double) -> Point { Point(x: 192 + x + sway.x * 0.7, y: y + sway.y * 0.7) }
        s.fill([q(-58, 184), q(-22, 163), q(22, 163), q(58, 184)], shade(Vec(0.70, 0.66, 0.60)))
        s.fill([q(-22, 163), q(-17, 161), q(17, 161), q(22, 163)], shade(Vec(0.95, 0.90, 0.82)))
        s.fill([q(-6, 184), q(-3, 161), q(3, 161), q(6, 184)], shade(Vec(0.92, 0.40, 0.26)))
        s.fill([q(-210, 190), q(-150, 174), q(-70, 172), q(-44, 182), q(-44, 190)], strut)
        s.fill([q(210, 190), q(150, 174), q(70, 172), q(44, 182), q(44, 190)], strut)
        for side in [-1.0, 1] { s.fill([q(side * 150, 174), q(side * 150, 173), q(side * 70, 171), q(side * 70, 172)], edge) }
    }

    // MARK: The marks

    static func marks(_ f: Fight, _ lens: Lens, clock: Double, on s: Screen) {
        let y = f.you, mid = Lens.middle
        guard !f.over else { return }
        var on = false
        if let t = f.target {
            let far = size(t.at - y.at), seen = lens.place(t.at)
            let inside = seen.map { abs($0.0.x - mid.x) < 176 && $0.0.y > 6 && $0.0.y < 166 } ?? false
            if inside, let (p, w) = seen {
                bracket(p, max(7, t.kind.radius * 1.15 * w * lens.reach), rose, s)
                let half = max(7, t.kind.radius * 1.15 * w * lens.reach), x = Int(min(p.x + half + 4, 340)), top = Int(max(2, p.y - half))
                if half < 70 {
                    s.write("\(Int(far))", x, top, cream)
                    s.box(x, top + 9, 24, 3, dark)
                    s.box(x, top + 9, Int((24 * max(0, t.life / t.kind.life)).rounded(.up)), 3, rose)
                }
                // Put the sight on the ring, and shoot.
                if let lead = f.lead(t), let (l, _) = lens.place(lead), far < Bolt.reach + 80 {
                    on = acos(clamp(dot(unit(lead - y.at), y.way.f), -1, 1)) < f.level.help
                    let color = on ? mint : gold
                    s.line(p, l, dim(color, 110), .light)
                    s.ring(l, 6, color, .solid)
                    s.ring(l, 7, dim(color, 120), .light)
                }
                if f.lock > 0 {
                    // A diamond that closes on whoever the missile is getting hold of.
                    let r = 11 + (1 - f.lock) * 34, held = f.lock >= 1
                    if !held || Int(clock * 10) % 3 > 0 {
                        let c = [Point(x: 0, y: -r), Point(x: r, y: 0), Point(x: 0, y: r), Point(x: -r, y: 0)].map { p + $0 }
                        for i in 0..<4 { s.line(c[i], c[(i + 1) % 4], held ? rose : peach, .veil(held ? 256 : 170)) }
                    }
                }
            } else {
                // Which way to turn for it.
                let v = y.way.into(t.at - y.at), way = Point(x: v.y, y: -v.z).unit, side = Point(x: -way.y, y: way.x)
                let tip = Point(x: mid.x + way.x * 74, y: mid.y + way.y * 56), pulse = 2 * sin(clock * 9)
                s.fill([tip + way * (9 + pulse), tip + side * 8 + way * pulse, tip + way * (3 + pulse), tip + side * -8 + way * pulse], rose)
                let line = "\(Int(far))", at = mid + way * 50
                s.write(line, Int(at.x) - Screen.wide(line) / 2, Int(at.y) - 3, rose)
            }
        }
        // Everybody else, with a small mark, and the missiles coming at you with a bigger one.
        for foe in f.foes where foe !== f.target {
            guard f.open(foe), let (p, _) = lens.place(foe.at), p.y < 168 else { continue }
            for i in -1...1 { s.plot(Int(p.x) + i, Int(p.y) - 9, 0xFFC04058) }
            s.plot(Int(p.x), Int(p.y) - 8, 0xFFC04058)
        }
        for r in f.rockets where !r.mine {
            guard Int(clock * 12) % 3 > 0, let (p, _) = lens.place(r.at), p.y < 166 else { continue }
            for d in [-1.0, 1] { s.line(p + Point(x: -5, y: 5 * d), p + Point(x: 5, y: -5 * d), r.atHulk ? gold : rose) }
        }
        // The sight.
        let color = y.jammed ? rose : on ? mint : cream, cx = Int(mid.x), cy = Int(mid.y)
        for i in 4..<9 { for (a, b) in [(i, 0), (-i, 0), (0, i)] { s.plot(cx + a, cy + b, color) } }
        s.plot(cx, cy, color)
        // The heat of the guns, round one side of it.
        if y.heat > 0.05 {
            for i in 0..<26 {
                let part = Double(i) / 25, a = (0.5 - part) * 2, q = mid + Point(x: cos(a) * 20, y: sin(a) * 20)
                s.plot(Int(q.x.rounded()), Int(q.y.rounded()), part <= y.heat ? (y.jammed || part > 0.75 ? rose : peach) : 0xFF3A3450)
            }
        }
        // Red at the side a hit came from.
        for wound in f.wounds {
            let v = y.way.into(wound.from), k = 1 - wound.age / 1.5
            let way = abs(v.y) + abs(v.z) < 0.25 ? Point(x: 0, y: -1) : Point(x: v.y, y: -v.z).unit, side = Point(x: -way.y, y: way.x)
            let at = Point(x: mid.x + way.x * 100, y: mid.y + way.y * 70)
            s.fill([at + side * -18, at + way * 7, at + side * 18, at + way * 2], rose, .veil(Int(220 * k)))
        }
    }

    private static func bracket(_ p: Point, _ half: Double, _ color: Ink, _ s: Screen) {
        let long = max(3, min(9, Int(half * 0.4)))
        for sx in [-1.0, 1] {
            for sy in [-1.0, 1] {
                for i in 0..<long {
                    s.plot(Int(p.x + sx * half - sx * Double(i)), Int(p.y + sy * half), color)
                    s.plot(Int(p.x + sx * half), Int(p.y + sy * half - sy * Double(i)), color)
                }
            }
        }
    }

    // MARK: The panel

    static func panel(_ f: Fight, clock: Double, on s: Screen) {
        for y in top..<Screen.height {
            let t = Double(y - top) / 36
            s.row(y, 0, Screen.width, ink(0.17 - t * 0.10, 0.13 - t * 0.08, 0.24 - t * 0.13))
        }
        s.row(top, 0, Screen.width, 0xFF7A6C9C)
        s.row(top + 1, 0, Screen.width, 0xFF0A0812)
        let y = f.you, blink = Int(clock * 7) % 2 == 0
        func bar(_ label: String, _ x: Int, _ line: Int, _ part: Double, _ color: Ink, _ word: Ink = grey) {
            let at = top + 5 + line * 10
            s.write(label, x, at, word)
            s.box(x + 53, at + 1, 62, 5, 0xFF2A2440)
            s.box(x + 53, at + 1, Int((62 * clamp(part, 0, 1)).rounded(.up)), 5, color)
            for i in 1..<4 { s.box(x + 53 + i * 62 / 4, at + 1, 1, 5, 0xFF171228) }
        }
        let shield = y.shield / You.shieldFull, hull = y.hull / You.hullFull
        bar("SHIELD", 6, 0, shield, sky, shield <= 0 && blink ? rose : grey)
        bar("HULL", 6, 1, hull, hull < 0.35 ? rose : hull < 0.7 ? peach : mint, hull < 0.35 && blink ? rose : grey)
        bar("GUNS", 6, 2, y.heat, y.jammed ? rose : y.heat > 0.75 ? peach : gold, y.jammed ? (blink ? rose : cream) : grey)
        scanner(f, blink, on: s)
        bar("BOOST", 262, 0, y.tank, y.dry ? rose : y.boosting ? cream : peach)
        for i in 0..<4 {
            let x = 263 + i * 13, have = i < y.missiles, color: Ink = have ? (f.lock >= 1 && blink ? rose : cream) : 0xFF2A2440
            s.box(x, top + 18, 7, 3, color)
            s.box(x + 7, top + 19, 2, 1, color)
            s.box(x - 1, top + 17, 2, 5, color)
        }
        for i in 0..<f.mission.groups.count { s.box(318 + i * 8, top + 17, 6, 4, i < f.group ? 0xFF3C9A78 : i == f.group ? (f.lull == nil ? rose : mint) : 0xFF2A2440) }
        s.write(String(format: "%07d", f.score), 262, top + 26, cream)
        if f.streak > 1 { s.write("X\(f.streak)", 326, top + 26, hue(clock)) }
    }

    /// The scanner: a dish seen from behind and above, with a stalk to show how high or low each one is.
    private static func scanner(_ f: Fight, _ blink: Bool, on s: Screen) {
        let mid = Point(x: 192, y: Double(top) + 18), wide = 58.0, tall = 14.0
        for y in -14...14 {
            let half = (1 - pow(Double(y) / tall, 2)).squareRoot() * wide
            s.row(Int(mid.y) + y, Int(mid.x - half), Int(mid.x + half), 0xFF0C1626)
        }
        for k in [1.0, 0.5] {
            for i in 0..<Int(200 * k) {
                let a = Double(i) / (200 * k) * 2 * .pi
                s.plot(Int((mid.x + cos(a) * wide * k).rounded()), Int((mid.y + sin(a) * tall * k).rounded()), k == 1 ? 0xFF4C6A94 : 0xFF223A58)
            }
        }
        // What you can see out of the window.
        s.line(mid, Point(x: mid.x - 38, y: mid.y - 10), 0xFF223A58)
        s.line(mid, Point(x: mid.x + 38, y: mid.y - 10), 0xFF223A58)
        func spot(_ p: Vec) -> (Point, Double) {
            let v = f.you.way.into(p - f.you.at), far = (v.x * v.x + v.y * v.y).squareRoot()
            // Closer in, there's more room for each metre.
            let k = far > 0 ? min(1, (far / 1000).squareRoot()) / far : 0
            return (Point(x: mid.x + v.y * k * wide, y: mid.y - v.x * k * tall), clamp(v.z / 28, -12, 12))
        }
        func pin(_ p: Vec, _ color: Ink, big: Bool = false) {
            let (q, up) = spot(p), x = Int(q.x.rounded()), y = Int(q.y.rounded()), tip = Int((q.y - up).rounded())
            for i in min(y, tip)...max(y, tip) where i > top + 1 { s.plot(x, i, dim(color, 130)) }
            s.box(x - 1, max(top + 2, tip - 1), big ? 4 : 3, big ? 3 : 2, color)
        }
        if let hulk = f.hulk, hulk.broke == nil { pin(hulk.at, hulk.kind == .mailBoat ? mint : 0xFFB060C0, big: true) }
        for foe in f.foes where foe.kind.flies || foe === f.target { pin(foe.at, foe === f.target ? (blink ? cream : rose) : 0xFFE04058) }
        for r in f.rockets where !r.mine && blink { pin(r.at, gold) }
        s.box(Int(mid.x) - 1, Int(mid.y), 3, 1, cream)
        s.plot(Int(mid.x), Int(mid.y) - 1, cream)
    }

    /// The mail boat's health, or how many of the carrier's guns are left, along the top.
    static func errand(_ f: Fight, clock: Double, on s: Screen) {
        guard let hulk = f.hulk, hulk.broke == nil, !f.over else { return }
        if hulk.kind == .mailBoat {
            let part = hulk.life / hulk.full, low = part < 0.4 || hulk.flash > 0.4
            s.write("MAIL BOAT", 128, 4, low && Int(clock * 7) % 2 == 0 ? rose : cream)
            s.box(204, 5, 54, 5, dark)
            s.box(204, 5, Int((54 * part).rounded(.up)), 5, part < 0.4 ? rose : mint)
        } else {
            let guns = f.foes.filter { $0.kind == .turret }.count, engines = f.foes.filter { $0.kind == .engine }.count
            s.centre(guns > 0 ? "GUNS LEFT \(guns)" : "ENGINES LEFT \(engines)", 4, guns > 0 ? cream : gold)
        }
    }
}

// Shop — the little souvenir stall on each city's street. Every city sells one keepsake for
// fish coins: a hat (or something worn on the head) or something worn round the neck. The cat
// wears one of each at most, everywhere it is drawn, and the rest wait on the journal's
// Keepsakes page, where they can be swapped. Keepsakes are drawn in code; a painted
// `keepsake-<id>.png` or `stall.png` in Resources/Art would stand in for the stall's display.

import SwiftUI

struct Keepsake: Identifiable, Hashable {
    enum Slot { case head, neck }
    let id: String
    /// The city whose stall sells it.
    let city: String
    let name: String
    /// One line, said when it's bought.
    let line: String
    let price: Int
    let slot: Slot

    static let all: [Keepsake] = [
        k("bowler", "london", "Bowler hat", "a tiny bowler hat, worn very properly", 20, .head),
        k("beret", "paris", "Beret", "a red beret, worn at a jaunty angle", 18, .head),
        k("goggles", "rome", "Scooter goggles", "a pair of scooter goggles, pushed up for the view", 22, .head),
        k("nazar", "istanbul", "Evil-eye charm", "a blue glass evil-eye charm on a collar, for luck", 15, .neck),
        k("tassel", "marrakech", "Tassel collar", "a woven collar with a swishy orange tassel", 15, .neck),
        k("scarab", "cairo", "Scarab collar", "a gold collar with a turquoise scarab", 25, .neck),
        k("marigold", "mumbai", "Marigold garland", "a garland of marigolds, bright as a festival", 12, .neck),
        k("orchid", "bangkok", "Orchid", "a purple orchid to tuck behind one ear", 12, .head),
        k("bell", "tokyo", "Lucky-cat bell", "a red collar with a lucky golden bell that jingles", 20, .neck),
        k("sakura", "kyoto", "Blossom hairpin", "a hairpin of cherry blossoms", 18, .head),
        k("surfcap", "sydney", "Surf cap", "a red and yellow surf lifesaver's cap", 20, .head),
        k("beanie", "newyork", "Bobble beanie", "a cosy knitted beanie with a bobble on top", 22, .head),
        k("flowers", "mexicocity", "Flower crown", "a crown of bright paper flowers", 18, .head),
        k("alpaca", "lima", "Alpaca scarf", "a soft striped scarf of alpaca wool", 25, .neck),
        k("bandana", "delhi", "Mirrorwork bandana", "a pink bandana stitched with tiny mirrors", 18, .neck),
        k("norigae", "seoul", "Norigae tassel", "a knotted norigae tassel, red, blue and gold", 22, .neck),
        k("boater", "atlanta", "Peach straw hat", "a straw hat with a peach-coloured ribbon", 20, .head),
        k("neckerchief", "bordeaux", "Vintner's neckerchief", "a wine-red neckerchief, like the grape pickers wear", 18, .neck),
        k("vines", "mendoza", "Vine crown", "a crown of vine leaves with a little bunch of grapes", 20, .head),
    ]

    private static func k(_ id: String, _ city: String, _ name: String, _ line: String, _ price: Int, _ slot: Slot) -> Keepsake {
        Keepsake(id: id, city: city, name: name, line: line, price: price, slot: slot)
    }

    static func of(_ id: String) -> Keepsake? { all.first { $0.id == id } }
    static func sold(in city: String) -> Keepsake? { all.first { $0.city == city } }
}

// MARK: Buying and wearing

extension Trip {
    var wearing: [Keepsake] { saved.wearing.compactMap(Keepsake.of) }

    func owns(_ k: Keepsake) -> Bool { saved.keepsakes.contains(k.id) }
    func wears(_ k: Keepsake) -> Bool { saved.wearing.contains(k.id) }

    /// Puts a keepsake on, taking off whatever was in the same place, or takes it off.
    func toggleWear(_ k: Keepsake) {
        guard owns(k) else { return }
        if wears(k) {
            saved.wearing.removeAll { $0 == k.id }
        } else {
            saved.wearing = saved.wearing.filter { Keepsake.of($0)?.slot != k.slot } + [k.id]
        }
    }

    /// Clicking the stall: buy its keepsake, or put it on or take it off once it's yours.
    func shop() {
        guard let k = Keepsake.sold(in: here.id), canEat else { return }
        if owns(k) {
            toggleWear(k)
            sounds.play(.tap)
            say(wears(k) ? "\(saved.name) puts on the \(k.name.lowercased()) again." : "\(saved.name) takes off the \(k.name.lowercased()) and tucks it in the satchel's side pocket.")
        } else if saved.coins < k.price {
            sounds.play(.tap)
            say("The \(k.name.lowercased()) is \(k.price) fish coins and \(saved.name) has \(saved.coins). A café shift or a delivered treat will earn the rest.")
        } else {
            saved.coins -= k.price
            saved.keepsakes.append(k.id)
            toggleWear(k)
            moment = Moment(kind: .keepsake(k.id), start: clock, first: true)
            sounds.play(.clink)
            var line = "\(saved.name) buys \(k.line). It goes in the journal's keepsakes."
            if saved.keepsakes.count == Keepsake.all.count { line += " That's a keepsake from every city!" }
            say(line)
        }
    }
}

// MARK: Drawing

extension Paint {
    /// Draws what's worn in one place. Head things are in `head`'s space (the head centred at
    /// the origin, ears up to y = -38); neck things in `cat`'s (the chin at about y = -48).
    static func wear(_ items: [Keepsake], _ slot: Keepsake.Slot, in c: GraphicsContext) {
        for k in items where k.slot == slot { keepsake(k, in: c) }
    }

    /// The keepsake on its own, centred at the origin and about 60 wide, for the stall and the journal.
    static func keepsakeAlone(_ k: Keepsake, in context: GraphicsContext) {
        var c = context
        // The flowers are worn to one side, so they're brought back to the middle.
        let side = k.id == "orchid" ? -19.0 : k.id == "sakura" ? 21 : 0
        c.translateBy(x: side, y: k.slot == .head ? 24 : 44)
        keepsake(k, in: c)
    }

    private static func hex(_ h: UInt32) -> Color { RGB(hex: h).color }

    /// The collar's curve under the chin, in `cat`'s space.
    private static var collar: Path {
        Path { p in
            p.move(to: CGPoint(x: -21, y: -52))
            p.addQuadCurve(to: CGPoint(x: 21, y: -52), control: CGPoint(x: 0, y: -40))
        }
    }

    private static func flower(at x: Double, _ y: Double, r: Double, petal: Color, middle: Color, petals: Int = 5, in c: GraphicsContext) {
        for i in 0..<petals {
            let a = Double(i) / Double(petals) * 2 * .pi
            c.fill(disc(x + cos(a) * r * 0.6, y + sin(a) * r * 0.6, r * 0.55), with: .color(petal))
        }
        c.fill(disc(x, y, r * 0.35), with: .color(middle))
    }

    private static func leaf(at x: Double, _ y: Double, angle: Double, size s: Double, color: Color, in context: GraphicsContext) {
        var c = context
        c.translateBy(x: x, y: y)
        c.rotate(by: .radians(angle))
        c.fill(Path { p in
            p.move(to: CGPoint(x: -s, y: 0))
            p.addQuadCurve(to: CGPoint(x: s, y: 0), control: CGPoint(x: 0, y: -s * 0.8))
            p.addQuadCurve(to: CGPoint(x: -s, y: 0), control: CGPoint(x: 0, y: s * 0.8))
        }, with: .color(color))
    }

    static func keepsake(_ k: Keepsake, in c: GraphicsContext) {
        let line = ink.opacity(0.75)
        switch k.id {
        // On the head.
        case "bowler":
            let felt = hex(0x2E2A30)
            c.fill(oval(0, -24, 58, 11), with: .color(felt))
            var crown = Path()
            crown.addArc(center: CGPoint(x: 0, y: -26), radius: 17, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            crown.closeSubpath()
            c.fill(crown, with: .color(felt))
            c.fill(rect(-17, -31, 34, 4), with: .color(hex(0x8A2D3B)))
            c.fill(oval(-6, -38, 8, 4), with: .color(.white.opacity(0.18)))
        case "beret":
            var b = c
            b.translateBy(x: 4, y: -27)
            b.rotate(by: .degrees(-10))
            b.fill(oval(0, 0, 54, 18), with: .color(hex(0xC23B3B)))
            b.fill(oval(0, 4, 46, 6), with: .color(hex(0x9E2C2E)))
            b.fill(round(-1.5, -14, 3, 7, 1.5), with: .color(hex(0x9E2C2E)))
        case "goggles":
            c.stroke(Path { p in p.move(to: CGPoint(x: -30, y: -16)); p.addQuadCurve(to: CGPoint(x: 30, y: -16), control: CGPoint(x: 0, y: -26)) },
                     with: .color(hex(0x7A4E2E)), lineWidth: 4)
            for x in [-11.0, 11] {
                c.fill(disc(x, -21, 9), with: .color(hex(0xB8873A)))
                c.fill(disc(x, -21, 6.5), with: .color(hex(0x9FD3E6)))
                c.fill(disc(x - 2, -23, 2), with: .color(.white.opacity(0.8)))
            }
        case "orchid":
            flower(at: 21, -24, r: 11, petal: hex(0xB560C8), middle: hex(0xF2D04A), in: c)
            leaf(at: 12, -16, angle: 0.5, size: 7, color: hex(0x6FA35A), in: c)
        case "sakura":
            c.stroke(Path { p in p.move(to: CGPoint(x: -8, y: -14)); p.addLine(to: CGPoint(x: -30, y: -28)) }, with: .color(hex(0x6B3A2A)), lineWidth: 2.5)
            for (x, y) in [(-24.0, -26.0), (-16, -31), (-29, -18)] {
                flower(at: x, y, r: 6.5, petal: hex(0xF6B8C8), middle: hex(0xE0607E), in: c)
            }
        case "surfcap":
            var cap = Path()
            cap.addArc(center: CGPoint(x: 0, y: -11), radius: 30, startAngle: .degrees(195), endAngle: .degrees(345), clockwise: false)
            cap.closeSubpath()
            var q = c
            q.clip(to: cap)
            q.fill(rect(-30, -46, 30, 40), with: .color(hex(0xD8352E)))
            q.fill(rect(0, -46, 30, 40), with: .color(hex(0xF2C63A)))
            q.fill(rect(-30, -29, 30, 20), with: .color(hex(0xF2C63A)))
            q.fill(rect(0, -29, 30, 20), with: .color(hex(0xD8352E)))
            c.stroke(cap, with: .color(line), lineWidth: 1.5)
        case "beanie":
            var hat = Path()
            hat.addArc(center: CGPoint(x: 0, y: -14), radius: 29, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            hat.closeSubpath()
            c.fill(hat, with: .color(hex(0xE9B23A)))
            for x in stride(from: -22.0, through: 22, by: 7) {
                c.stroke(Path { p in p.move(to: CGPoint(x: x * 0.8, y: -40)); p.addLine(to: CGPoint(x: x, y: -18)) }, with: .color(hex(0xC98F22)), lineWidth: 1.5)
            }
            c.fill(round(-31, -20, 62, 10, 5), with: .color(hex(0xD39A26)))
            c.fill(disc(0, -45, 7.5), with: .color(hex(0xFFF6E4)))
            c.stroke(disc(0, -45, 7.5), with: .color(hex(0xC98F22)), lineWidth: 1)
        case "flowers":
            for (i, x) in [-24.0, -15, -5, 5, 15, 24].enumerated() {
                let y = -20 - (1 - pow(x / 26, 2)) * 8
                let petal = [hex(0xE8456A), hex(0xF2A33D), hex(0x8E5BC6), hex(0xF2D04A), hex(0x3DA9C8), hex(0xE8456A)][i]
                flower(at: x, y, r: i % 2 == 0 ? 8 : 6.5, petal: petal, middle: hex(0xFFF2C8), in: c)
            }
        case "boater":
            let straw = hex(0xE9CF8A)
            c.fill(oval(0, -24, 70, 12), with: .color(straw))
            c.stroke(oval(0, -24, 70, 12), with: .color(hex(0xC9A85A)), lineWidth: 1)
            c.fill(round(-19, -40, 38, 16, 4), with: .color(straw))
            c.fill(rect(-19, -31, 38, 5), with: .color(hex(0xF4A27A)))
            c.fill(disc(21, -29, 5), with: .color(hex(0xF4956A)))
            leaf(at: 25, -34, angle: -0.6, size: 4, color: hex(0x6FA35A), in: c)
        case "vines":
            for (i, x) in stride(from: -26.0, through: 26, by: 7.5).enumerated() {
                let y = -20 - (1 - pow(x / 28, 2)) * 7
                leaf(at: x, y, angle: Double(i % 2 == 0 ? -0.5 : 0.5), size: 6.5, color: i % 2 == 0 ? hex(0x6FA35A) : hex(0x8DB654), in: c)
            }
            for (x, y) in [(22.0, -14.0), (27, -14), (24.5, -9), (24.5, -19)] {
                c.fill(disc(x, y, 3.2), with: .color(hex(0x6B3A7A)))
            }

        // Round the neck.
        case "nazar":
            c.stroke(collar, with: .color(hex(0x2F6FB5)), lineWidth: 4)
            for (r, h) in [(7.0, 0x1E4FA0), (5.0, 0xFFFFFF), (3.3, 0x6EC1E8), (1.6, 0x1C191E)] as [(Double, UInt32)] {
                c.fill(disc(0, -40, r), with: .color(hex(h)))
            }
        case "tassel":
            c.stroke(collar, with: .color(hex(0xB8332E)), lineWidth: 4.5)
            c.stroke(collar, with: .color(hex(0xF2C63A)), style: StrokeStyle(lineWidth: 4.5, dash: [3, 5]))
            c.fill(disc(0, -45, 3), with: .color(hex(0xF2A33D)))
            c.fill(poly([(-4, -43), (4, -43), (6, -30), (-6, -30)]), with: .color(hex(0xF2A33D)))
        case "scarab":
            c.stroke(collar, with: .color(hex(0xD9A93A)), lineWidth: 4)
            c.fill(oval(0, -40, 11, 14), with: .color(hex(0xD9A93A)))
            c.fill(oval(0, -40, 7.5, 10.5), with: .color(hex(0x3DB3A8)))
            c.stroke(Path { p in p.move(to: CGPoint(x: 0, y: -45)); p.addLine(to: CGPoint(x: 0, y: -35)) }, with: .color(hex(0x1F7A72)), lineWidth: 1)
        case "marigold":
            for i in 0...10 {
                let t = Double(i) / 10
                let x = -24 + 48 * t
                let y = -54 + 4 * t * (1 - t) * 18
                c.fill(disc(x, y, 4.6), with: .color(i % 2 == 0 ? hex(0xF29B2E) : hex(0xF7C93A)))
                c.fill(disc(x, y, 1.6), with: .color(hex(0xC9661E)))
            }
        case "bell":
            c.stroke(collar, with: .color(hex(0xD8352E)), lineWidth: 4.5)
            c.fill(disc(0, -40, 6.5), with: .color(hex(0xE9BE3A)))
            c.fill(disc(-2, -42, 2), with: .color(.white.opacity(0.7)))
            c.stroke(Path { p in p.move(to: CGPoint(x: -4, y: -38)); p.addLine(to: CGPoint(x: 4, y: -38)) }, with: .color(hex(0x8A6A1E)), lineWidth: 1.2)
        case "alpaca":
            var scarf = c
            scarf.clip(to: collar.strokedPath(StrokeStyle(lineWidth: 11, lineCap: .round)))
            for (i, x) in stride(from: -28.0, through: 28, by: 5).enumerated() {
                scarf.fill(rect(x, -60, 5, 24), with: .color([hex(0xC8463A), hex(0xF2C63A), hex(0x2F8F8A), hex(0xF5EFE3)][i % 4]))
            }
            var end = c
            end.translateBy(x: 14, y: -44)
            end.rotate(by: .degrees(-8))
            for (i, y) in stride(from: 0.0, to: 20, by: 5).enumerated() {
                end.fill(rect(-5, y, 10, 5), with: .color([hex(0xC8463A), hex(0xF2C63A), hex(0x2F8F8A), hex(0xF5EFE3)][i % 4]))
            }
            for x in stride(from: -4.0, through: 4, by: 2.5) {
                end.stroke(Path { p in p.move(to: CGPoint(x: x, y: 20)); p.addLine(to: CGPoint(x: x, y: 25)) }, with: .color(hex(0xC8463A)), lineWidth: 1)
            }
        case "bandana":
            let pink = hex(0xD9408A)
            c.fill(poly([(-22, -53), (22, -53), (0, -30)]), with: .color(pink))
            c.stroke(collar, with: .color(pink), lineWidth: 5)
            for (x, y) in [(-10.0, -48.0), (0, -48), (10, -48), (-5, -41), (5, -41), (0, -35)] {
                c.fill(disc(x, y, 1.8), with: .color(.white.opacity(0.9)))
            }
        case "norigae":
            c.stroke(collar, with: .color(hex(0x2F5FA8)), lineWidth: 3)
            c.fill(round(-4, -46, 8, 8, 2), with: .color(hex(0xD8352E)))
            c.fill(disc(0, -36, 3), with: .color(hex(0xE9BE3A)))
            for (dx, h) in [(-2.5, 0xD8352E), (0, 0x2F5FA8), (2.5, 0xE9BE3A)] as [(Double, UInt32)] {
                c.stroke(Path { p in p.move(to: CGPoint(x: dx * 0.4, y: -33)); p.addLine(to: CGPoint(x: dx, y: -20)) }, with: .color(hex(h)), lineWidth: 2)
            }
        case "neckerchief":
            let wine = hex(0x8A2D3B)
            c.fill(poly([(-20, -53), (20, -53), (2, -33)]), with: .color(wine))
            c.stroke(collar, with: .color(wine), lineWidth: 5)
            c.fill(disc(-12, -49, 4), with: .color(hex(0x6E2230)))
            c.fill(poly([(-13, -48), (-20, -40), (-15, -39)]), with: .color(wine))
        default:
            break
        }
    }
}

// MARK: The stall

extension CityArt {
    static let stall = CGPoint(x: 300, y: 398)

    /// A little striped market stall on the street, with this city's keepsake on the counter.
    static func drawStall(trip: Trip, accent: Color, in c: GraphicsContext) {
        guard let k = Keepsake.sold(in: trip.here.id) else { return }
        let lit = trip.hover == AnyHashable(CityItem.shop) || trip.focus == AnyHashable(CityItem.shop)
        var s = c
        s.translateBy(x: stall.x, y: stall.y - (lit ? 4 : 0))
        let wood = Color(red: 0.55, green: 0.36, blue: 0.24)
        if let art = Art.image("stall") {
            s.draw(art, in: Art.place("stall", in: CGRect(x: -64, y: -140, width: 128, height: 140)))
        } else {
            for x in [-50.0, 50] { s.fill(Paint.rect(x - 3, -128, 6, 128), with: .color(wood)) }
            // The awning: stripes in the accent colour and cream, with a scalloped edge.
            for i in 0..<6 {
                let x = -60 + Double(i) * 20
                s.fill(Paint.rect(x, -138, 20, 22), with: .color(i % 2 == 0 ? accent : Color(red: 1, green: 0.97, blue: 0.9)))
                s.fill(Paint.disc(x + 10, -116, 10), with: .color(i % 2 == 0 ? accent : Color(red: 1, green: 0.97, blue: 0.9)))
            }
            s.fill(Paint.round(-62, -142, 124, 6, 3), with: .color(wood))
            // The counter.
            s.fill(Paint.round(-56, -52, 112, 52, 4), with: .color(Color(red: 0.6, green: 0.41, blue: 0.28)))
            s.fill(Paint.round(-60, -56, 120, 8, 3), with: .color(Color(red: 0.68, green: 0.47, blue: 0.32)))
        }
        // The keepsake on a little stand.
        s.fill(Paint.oval(0, -58, 40, 8), with: .color(.black.opacity(0.12)))
        let painted = Art.image("keepsake-" + k.id)
        if k.slot == .neck, painted == nil {
            // Neck things hang on a little cream display bust.
            let bust = Path { p in
                p.move(to: CGPoint(x: -22, y: -92))
                p.addQuadCurve(to: CGPoint(x: -29, y: -57), control: CGPoint(x: -23, y: -70))
                p.addLine(to: CGPoint(x: 29, y: -57))
                p.addQuadCurve(to: CGPoint(x: 22, y: -92), control: CGPoint(x: 23, y: -70))
                p.closeSubpath()
            }
            s.fill(bust, with: .color(Color(red: 0.96, green: 0.91, blue: 0.82)))
            s.fill(Paint.oval(0, -92, 44, 9), with: .color(Color(red: 0.88, green: 0.8, blue: 0.69)))
        }
        // Hats sit on the counter, the flat-brimmed ones a little lower to reach it.
        let rest = k.slot == .neck ? -80.0 : ["bowler", "surfcap", "boater"].contains(k.id) ? -63 : -68
        var item = s
        item.translateBy(x: 0, y: rest + (lit && k.slot == .head ? -2 : 0))
        item.scaleBy(x: 1.05, y: 1.05)
        if let art = painted {
            item.draw(art, in: Art.place("keepsake-" + k.id, in: CGRect(x: -32, y: -28, width: 64, height: 50), centred: true))
        } else {
            Paint.keepsakeAlone(k, in: item)
        }
        // The focus ring goes under the price tag, which can be wider than the stall.
        if trip.focus == AnyHashable(CityItem.shop) { focusRing(Table.frame(.shop), accent: accent, in: c) }
        // The price tag.
        let owned = trip.owns(k), worn = trip.wears(k)
        let text = owned ? (worn ? "✓ Wearing" : "Wear it") : "\(k.name) · \(k.price) 🐟"
        let label = s.resolve(Text(text).font(.system(size: 11.5, weight: .bold, design: .rounded)).foregroundStyle(owned ? accent : Color.white))
        let w = label.measure(in: CGSize(width: 300, height: 30)).width + 20
        let tag = CGRect(x: -w / 2, y: -34, width: w, height: 22)
        s.fill(Path(roundedRect: tag, cornerRadius: 11), with: .color(owned ? Color.white.opacity(0.92) : Color(red: 0.36, green: 0.24, blue: 0.16)))
        s.draw(label, at: CGPoint(x: tag.midX, y: tag.midY))
    }
}

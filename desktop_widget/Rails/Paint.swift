// Paint — the cats, the landmarks and the train and plane, drawn from shapes in a SwiftUI
// canvas. The cats are kept apart from the rest of the trip so another game can use them.

import SwiftUI

extension RGB {
    var color: Color { Color(red: r, green: g, blue: b) }
    func mixed(_ o: RGB, _ t: Double) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    func darker(_ t: Double) -> RGB { mixed(RGB(0.15, 0.1, 0.12), t) }
    func lighter(_ t: Double) -> RGB { mixed(RGB(1, 1, 1), t) }
}

/// A cat's fur: its colours and how they're laid out.
enum Coat: String, Codable, CaseIterable, Identifiable {
    case orange, ginger, tabby, grey, black, white, cream, brown, tuxedo, calico, tortie, siamese, spotted

    var id: Self { self }

    /// The ones offered for your own cat, in the order shown.
    static let choices: [Coat] = [.orange, .tabby, .grey, .black, .tuxedo, .calico, .white, .siamese, .tortie, .cream]

    var name: String {
        switch self {
        case .orange: "Orange tabby"
        case .ginger: "Ginger"
        case .tabby: "Brown tabby"
        case .grey: "Grey"
        case .black: "Black"
        case .white: "White"
        case .cream: "Cream"
        case .brown: "Chocolate"
        case .tuxedo: "Tuxedo"
        case .calico: "Calico"
        case .tortie: "Tortoiseshell"
        case .siamese: "Siamese"
        case .spotted: "Spotted"
        }
    }

    enum Pattern { case plain, stripes, patches, points, tuxedo, spots, mottled }

    var pattern: Pattern {
        switch self {
        case .orange, .tabby, .ginger, .grey: .stripes
        case .calico: .patches
        case .tortie: .mottled
        case .siamese: .points
        case .tuxedo: .tuxedo
        case .spotted: .spots
        default: .plain
        }
    }

    /// The main fur, the markings, and the lighter belly and muzzle.
    var fur: (RGB, RGB, RGB) {
        switch self {
        case .orange: (RGB(hex: 0xF0A04B), RGB(hex: 0xC8702A), RGB(hex: 0xFBE3C2))
        case .ginger: (RGB(hex: 0xE38A3C), RGB(hex: 0xB95E22), RGB(hex: 0xF7D2A8))
        case .tabby: (RGB(hex: 0x9C7B5A), RGB(hex: 0x4F3A2A), RGB(hex: 0xE9D9C2))
        case .grey: (RGB(hex: 0x9AA1AB), RGB(hex: 0x6A717C), RGB(hex: 0xDADDE2))
        case .black: (RGB(hex: 0x2E2A30), RGB(hex: 0x1C191E), RGB(hex: 0x3E3940))
        case .white: (RGB(hex: 0xFAF6F0), RGB(hex: 0xE6DFD6), RGB(hex: 0xFFFFFF))
        case .cream: (RGB(hex: 0xF2DDB8), RGB(hex: 0xDDBF8E), RGB(hex: 0xFCF3E2))
        case .brown: (RGB(hex: 0x7A5238), RGB(hex: 0x5A3A26), RGB(hex: 0xB78C6C))
        case .tuxedo: (RGB(hex: 0x2B282E), RGB(hex: 0x1C191E), RGB(hex: 0xFFFFFF))
        case .calico: (RGB(hex: 0xFFFFFF), RGB(hex: 0xE98E3A), RGB(hex: 0x2E2A30))
        case .tortie: (RGB(hex: 0x3A2C26), RGB(hex: 0xC8702A), RGB(hex: 0x8A5230))
        case .siamese: (RGB(hex: 0xF4E6CF), RGB(hex: 0x5A4034), RGB(hex: 0xFBF3E6))
        case .spotted: (RGB(hex: 0xC9B79A), RGB(hex: 0x4F4238), RGB(hex: 0xEDE3D2))
        }
    }

    var eyes: RGB {
        switch self {
        case .siamese, .white: RGB(hex: 0x5AA0E0)
        case .black, .tuxedo: RGB(hex: 0xE8C23A)
        case .grey, .spotted: RGB(hex: 0x8CC05A)
        default: RGB(hex: 0xD9A03A)
        }
    }
}

/// How a cat looks at the moment.
enum Mood: Equatable {
    case calm, happy, love, wow, spicy, cozy, tidy, eating, sleepy
}

enum Paint {
    static func disc(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
    static func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
    }
    static func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path {
        Path(CGRect(x: x, y: y, width: w, height: h))
    }
    static func round(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
    }
    static func poly(_ points: [(Double, Double)]) -> Path {
        var p = Path()
        p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        p.closeSubpath()
        return p
    }
    static let ink = Color(red: 0.24, green: 0.17, blue: 0.16)

    // MARK: Cats

    /// A sitting cat, facing you, about 100 wide and 110 tall with its feet at the origin.
    /// `clock` runs in seconds and moves the tail and the blinks; `lean` tips the head
    /// forward, for eating.
    static func cat(_ coat: Coat, mood: Mood, clock: Double, lean: Double = 0, wearing: [Keepsake] = [], in context: GraphicsContext) {
        let (fur, mark, belly) = coat.fur
        let outline = fur.darker(0.55).color
        var c = context

        // The tail, curling round from behind.
        let wag = sin(clock * 2.2) * 8
        var tail = Path()
        tail.move(to: CGPoint(x: 22, y: -8))
        tail.addCurve(to: CGPoint(x: 48 + wag * 0.4, y: -58 + wag * 0.3),
                      control1: CGPoint(x: 52, y: -4), control2: CGPoint(x: 58, y: -36))
        let tailColor = coat.pattern == .points ? mark : (coat == .calico ? mark : fur)
        c.stroke(tail, with: .color(outline), style: StrokeStyle(lineWidth: 13, lineCap: .round))
        c.stroke(tail, with: .color(tailColor.color), style: StrokeStyle(lineWidth: 9.5, lineCap: .round))
        if coat.pattern == .stripes {
            c.stroke(tail, with: .color(mark.color), style: StrokeStyle(lineWidth: 9.5, lineCap: .butt, dash: [4, 6]))
        }

        // The body.
        let body = oval(0, -30, 62, 64)
        c.fill(body, with: .color(outline))
        c.fill(oval(0, -30, 58, 60), with: .color(fur.color))
        var furred = c
        furred.clip(to: oval(0, -30, 58, 60))
        switch coat.pattern {
        case .stripes:
            for y in stride(from: -52.0, through: -14, by: 9) {
                furred.stroke(Path { p in
                    p.move(to: CGPoint(x: -30, y: y)); p.addQuadCurve(to: CGPoint(x: -14, y: y + 4), control: CGPoint(x: -22, y: y - 3))
                    p.move(to: CGPoint(x: 30, y: y)); p.addQuadCurve(to: CGPoint(x: 14, y: y + 4), control: CGPoint(x: 22, y: y - 3))
                }, with: .color(mark.color), lineWidth: 3.5)
            }
        case .patches:
            furred.fill(oval(-18, -44, 30, 26), with: .color(mark.color))
            furred.fill(oval(20, -20, 26, 30), with: .color(belly.color))
        case .mottled:
            for (x, y, r) in [(-16.0, -46.0, 10.0), (14, -38, 12), (-8, -18, 9), (20, -14, 8)] {
                furred.fill(disc(x, y, r), with: .color(mark.color))
            }
        case .spots:
            for (x, y) in [(-18.0, -44.0), (16, -48), (-22, -26), (20, -24), (-10, -12), (12, -10)] {
                furred.fill(disc(x, y, 3.2), with: .color(mark.color))
            }
        default: break
        }
        if coat.pattern != .patches && coat.pattern != .mottled {
            furred.fill(oval(0, -26, 28, 44), with: .color(belly.color))
        }

        // Front paws.
        for x in [-11.0, 11] {
            let paw = coat.pattern == .points ? mark : (coat.pattern == .tuxedo ? belly : (coat == .calico ? fur : belly.mixed(fur, 0.4)))
            c.fill(oval(x, -4, 17, 11), with: .color(outline))
            c.fill(oval(x, -4.5, 14.5, 9), with: .color(paw.color))
        }
        if mood == .tidy {
            // One paw up by the mouth, being licked clean.
            c.fill(oval(-8, -66, 14, 12), with: .color(outline))
            c.fill(oval(-8, -66, 11.5, 9.5), with: .color(belly.mixed(fur, 0.3).color))
        }

        wear(wearing, .neck, in: c)

        // The head.
        var h = c
        h.translateBy(x: 0, y: -74 + lean * 10)
        h.rotate(by: .degrees(lean * 8 + (mood == .cozy ? sin(clock * 1.3) * 3 : 0)))
        head(coat, mood: mood, clock: clock, wearing: wearing, in: h)
    }

    /// A cat's head centred at the origin, about 64 wide.
    static func head(_ coat: Coat, mood: Mood, clock: Double, wearing: [Keepsake] = [], in c: GraphicsContext) {
        let (fur, mark, belly) = coat.fur
        let outline = fur.darker(0.55).color
        let pink = Color(red: 0.96, green: 0.65, blue: 0.7)
        let earColor = coat.pattern == .points ? mark : (coat == .calico ? mark : fur)

        for side in [-1.0, 1] {
            let ear = poly([(side * 30, -4), (side * 24, -38), (side * 6, -20)])
            c.fill(ear, with: .color(outline))
            c.fill(poly([(side * 26.5, -6), (side * 23, -33), (side * 9, -19)]), with: .color(earColor.color))
            c.fill(poly([(side * 23, -10), (side * 21.5, -27), (side * 12, -18)]), with: .color(pink.opacity(0.8)))
        }
        c.fill(oval(0, 0, 66, 56), with: .color(outline))
        c.fill(oval(0, 0, 62, 52), with: .color(fur.color))
        var f = c
        f.clip(to: oval(0, 0, 62, 52))
        switch coat.pattern {
        case .stripes:
            for x in [-7.0, 0, 7] {
                f.stroke(Path { p in p.move(to: CGPoint(x: x, y: -26)); p.addLine(to: CGPoint(x: x * 0.8, y: -15)) },
                         with: .color(mark.color), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            for side in [-1.0, 1] {
                f.stroke(Path { p in p.move(to: CGPoint(x: side * 31, y: 2)); p.addLine(to: CGPoint(x: side * 22, y: 4)) },
                         with: .color(mark.color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        case .patches:
            f.fill(oval(-18, -12, 30, 26), with: .color(mark.color))
            f.fill(oval(20, -14, 24, 22), with: .color(belly.color))
        case .mottled:
            f.fill(oval(-16, -10, 26, 30), with: .color(mark.color))
            f.fill(disc(18, 8, 7), with: .color(mark.color))
        case .points:
            f.fill(oval(0, 10, 34, 30), with: .color(mark.color.opacity(0.85)))
        case .tuxedo:
            f.fill(poly([(0, -6), (-16, 30), (16, 30)]), with: .color(belly.color))
        case .spots:
            for (x, y) in [(-12.0, -18.0), (12, -18), (0, -22)] { f.fill(disc(x, y, 2.5), with: .color(mark.color)) }
        default: break
        }
        // Muzzle.
        if coat.pattern != .points {
            let muzzle = coat.pattern == .tuxedo ? belly : belly.mixed(fur, coat == .black ? 0.6 : 0.25)
            f.fill(oval(-7, 11, 17, 13), with: .color(muzzle.color))
            f.fill(oval(7, 11, 17, 13), with: .color(muzzle.color))
        }
        // Cheeks.
        if mood != .calm {
            for side in [-1.0, 1] {
                f.fill(oval(side * 20, 9, 10, 6), with: .color(pink.opacity(mood == .spicy ? 0.9 : 0.5)))
            }
        }

        // Eyes.
        let blink = fmod(clock + Double(coat.rawValue.count), 4.3) < 0.13
        let eyeInk = Color(red: 0.13, green: 0.1, blue: 0.12)
        let closed = blink || mood == .cozy || mood == .eating || mood == .sleepy || mood == .happy || mood == .tidy
        for side in [-1.0, 1] {
            let x = side * 12, y = -2.0
            if mood == .love {
                heart(at: CGPoint(x: x, y: y), size: 11, color: Color(red: 0.9, green: 0.25, blue: 0.4), in: c)
            } else if closed {
                // Happy closed eyes, curved like little upside-down Us.
                c.stroke(Path { p in
                    p.move(to: CGPoint(x: x - 5, y: y + 1)); p.addQuadCurve(to: CGPoint(x: x + 5, y: y + 1), control: CGPoint(x: x, y: y - 5))
                }, with: .color(eyeInk), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            } else if mood == .spicy {
                // Squeezed shut: > <
                c.stroke(Path { p in
                    p.move(to: CGPoint(x: x - side * 4, y: y - 4)); p.addLine(to: CGPoint(x: x + side * 3, y: y))
                    p.addLine(to: CGPoint(x: x - side * 4, y: y + 4))
                }, with: .color(eyeInk), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            } else {
                let big = mood == .wow ? 1.3 : 1.0
                c.fill(oval(x, y, 11 * big, 12 * big), with: .color(eyeInk))
                c.fill(oval(x, y, 9 * big, 10 * big), with: .color(coat.eyes.color))
                c.fill(oval(x, y + 0.5, 4.5 * big, 8 * big), with: .color(eyeInk))
                c.fill(disc(x + 1.8, y - 2.4, 1.8 * big), with: .color(.white))
            }
        }

        // Nose, mouth and whiskers.
        c.fill(poly([(-3.5, 7), (3.5, 7), (0, 10.5)]), with: .color(Color(red: 0.88, green: 0.5, blue: 0.56)))
        var mouth = Path()
        mouth.move(to: CGPoint(x: 0, y: 10.5)); mouth.addLine(to: CGPoint(x: 0, y: 13))
        if mood == .wow {
            c.fill(oval(0, 17, 7, 7), with: .color(Color(red: 0.55, green: 0.2, blue: 0.25)))
        } else if mood == .spicy {
            c.fill(oval(0, 17, 9, 8), with: .color(Color(red: 0.55, green: 0.2, blue: 0.25)))
            // A little tongue out.
            c.fill(oval(0, 20, 5, 5), with: .color(pink))
        } else if mood == .eating {
            let chew = abs(sin(clock * 9)) * 3
            c.fill(oval(0, 16, 6, 2 + chew), with: .color(Color(red: 0.55, green: 0.2, blue: 0.25)))
        } else {
            mouth.addQuadCurve(to: CGPoint(x: -6, y: 13), control: CGPoint(x: -3, y: 16))
            mouth.move(to: CGPoint(x: 0, y: 13)); mouth.addQuadCurve(to: CGPoint(x: 6, y: 13), control: CGPoint(x: 3, y: 16))
        }
        if mood == .tidy {
            c.fill(oval(-1, 17, 5, 5), with: .color(pink))
        }
        c.stroke(mouth, with: .color(eyeInk), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        let puff = mood == .spicy ? 6.0 : 0
        let whisker = (coat == .black || coat == .tuxedo || coat == .tortie) ? Color.white.opacity(0.8) : eyeInk.opacity(0.55)
        for side in [-1.0, 1] {
            for (dy, tilt) in [(8.0, -4.0 - puff), (11.5, 0.0), (15.0, 4.0 + puff)] {
                c.stroke(Path { p in
                    p.move(to: CGPoint(x: side * 14, y: dy)); p.addLine(to: CGPoint(x: side * 38, y: dy + tilt))
                }, with: .color(whisker), lineWidth: 1.1)
            }
        }
        wear(wearing, .head, in: c)
    }

    static func heart(at p: CGPoint, size s: Double, color: Color, in c: GraphicsContext) {
        var h = Path()
        h.move(to: CGPoint(x: p.x, y: p.y + s * 0.45))
        h.addCurve(to: CGPoint(x: p.x - s * 0.5, y: p.y - s * 0.15), control1: CGPoint(x: p.x - s * 0.2, y: p.y + s * 0.25),
                   control2: CGPoint(x: p.x - s * 0.5, y: p.y + s * 0.1))
        h.addArc(center: CGPoint(x: p.x - s * 0.25, y: p.y - s * 0.2), radius: s * 0.26, startAngle: .degrees(170),
                 endAngle: .degrees(-20), clockwise: false)
        h.addArc(center: CGPoint(x: p.x + s * 0.25, y: p.y - s * 0.2), radius: s * 0.26, startAngle: .degrees(200),
                 endAngle: .degrees(10), clockwise: false)
        h.addCurve(to: CGPoint(x: p.x, y: p.y + s * 0.45), control1: CGPoint(x: p.x + s * 0.5, y: p.y + s * 0.1),
                   control2: CGPoint(x: p.x + s * 0.2, y: p.y + s * 0.25))
        c.fill(h, with: .color(color))
    }

    static func sparkle(at p: CGPoint, size s: Double, color: Color, in c: GraphicsContext) {
        var star = Path()
        for i in 0..<8 {
            let a = Double(i) * .pi / 4
            let r = i % 2 == 0 ? s : s * 0.3
            let pt = CGPoint(x: p.x + cos(a) * r, y: p.y + sin(a) * r)
            if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
        }
        star.closeSubpath()
        c.fill(star, with: .color(color))
    }

    /// A little red chilli, about `s` long, pointing down and to the left.
    static func chilli(at p: CGPoint, size s: Double, lit: Bool, in c: GraphicsContext) {
        var body = Path()
        body.move(to: CGPoint(x: p.x + s * 0.3, y: p.y - s * 0.35))
        body.addQuadCurve(to: CGPoint(x: p.x - s * 0.45, y: p.y + s * 0.45), control: CGPoint(x: p.x + s * 0.35, y: p.y + s * 0.3))
        body.addQuadCurve(to: CGPoint(x: p.x + s * 0.12, y: p.y - s * 0.4), control: CGPoint(x: p.x - s * 0.05, y: p.y - s * 0.05))
        body.closeSubpath()
        c.fill(body, with: .color(lit ? Color(red: 0.86, green: 0.16, blue: 0.12) : Color.black.opacity(0.12)))
        c.stroke(Path { q in
            q.move(to: CGPoint(x: p.x + s * 0.22, y: p.y - s * 0.38)); q.addLine(to: CGPoint(x: p.x + s * 0.38, y: p.y - s * 0.55))
        }, with: .color(lit ? Color(red: 0.3, green: 0.55, blue: 0.2) : Color.black.opacity(0.12)),
                 style: StrokeStyle(lineWidth: s * 0.12, lineCap: .round))
    }

    // MARK: Landmarks

    /// A city's landmark, in a box 300 wide with its foot at y = 0 and its top near -170,
    /// in a colour a shade darker than the sky behind it.
    static func landmark(_ kind: Landmark, tint: RGB, in c: GraphicsContext) {
        let main = tint.color
        let shade = tint.darker(0.25).color
        let light = tint.lighter(0.35).color
        switch kind {
        case .clockTower:
            c.fill(rect(-22, -150, 44, 150), with: .color(main))
            c.fill(rect(-27, -150, 54, 10), with: .color(shade))
            c.fill(poly([(-22, -150), (0, -200), (22, -150)]), with: .color(shade))
            c.fill(disc(0, -122, 15), with: .color(light))
            c.stroke(Path { p in
                p.move(to: CGPoint(x: 0, y: -122)); p.addLine(to: CGPoint(x: 0, y: -132))
                p.move(to: CGPoint(x: 0, y: -122)); p.addLine(to: CGPoint(x: 7, y: -122))
            }, with: .color(shade), lineWidth: 2)
            for y in stride(from: -95.0, to: -10, by: 18) {
                c.fill(rect(-10, y, 6, 11), with: .color(shade)); c.fill(rect(4, y, 6, 11), with: .color(shade))
            }
            c.fill(rect(-140, -40, 280, 40), with: .color(shade))
        case .ironTower:
            var legs = Path()
            legs.move(to: CGPoint(x: -55, y: 0))
            legs.addQuadCurve(to: CGPoint(x: -6, y: -150), control: CGPoint(x: -18, y: -60))
            legs.addLine(to: CGPoint(x: -3, y: -205)); legs.addLine(to: CGPoint(x: 3, y: -205)); legs.addLine(to: CGPoint(x: 6, y: -150))
            legs.addQuadCurve(to: CGPoint(x: 55, y: 0), control: CGPoint(x: 18, y: -60))
            legs.addLine(to: CGPoint(x: 32, y: 0))
            legs.addQuadCurve(to: CGPoint(x: -32, y: 0), control: CGPoint(x: 0, y: -45))
            legs.closeSubpath()
            c.fill(legs, with: .color(main))
            c.fill(rect(-30, -62, 60, 7), with: .color(shade))
            c.fill(rect(-15, -120, 30, 5), with: .color(shade))
        case .arena:
            var wall = Path()
            wall.move(to: CGPoint(x: -130, y: 0)); wall.addLine(to: CGPoint(x: -120, y: -110))
            wall.addQuadCurve(to: CGPoint(x: 110, y: -95), control: CGPoint(x: 0, y: -130))
            wall.addLine(to: CGPoint(x: 70, y: -40)); wall.addLine(to: CGPoint(x: 120, y: 0)); wall.closeSubpath()
            c.fill(wall, with: .color(main))
            for row in 0..<3 {
                for i in 0..<8 {
                    let x = -110 + Double(i) * 24 + Double(row) * 2
                    let y = -28 - Double(row) * 30
                    if x < 70 || row == 0 { c.fill(Path(roundedRect: CGRect(x: x, y: y - 16, width: 13, height: 20), cornerRadius: 6), with: .color(shade)) }
                }
            }
        case .domes:
            c.fill(rect(-80, -60, 160, 60), with: .color(main))
            c.fill(Path { p in p.addArc(center: CGPoint(x: 0, y: -60), radius: 55, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false) }, with: .color(main))
            for x in [-55.0, 55] {
                c.fill(Path { p in p.addArc(center: CGPoint(x: x, y: -60), radius: 24, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false) }, with: .color(shade))
            }
            c.fill(rect(-2, -128, 4, 14), with: .color(shade))
            for x in [-120.0, -100, 100, 120] {
                c.fill(rect(x - 4, -170, 8, 170), with: .color(main))
                c.fill(poly([(x - 5, -170), (x, -195), (x + 5, -170)]), with: .color(shade))
                c.fill(rect(x - 6, -120, 12, 4), with: .color(shade))
            }
        case .minaret:
            c.fill(rect(-26, -170, 52, 170), with: .color(main))
            c.fill(rect(-30, -180, 60, 14), with: .color(shade))
            c.fill(rect(-12, -205, 24, 25), with: .color(main))
            c.fill(rect(-1.5, -225, 3, 20), with: .color(shade))
            for y in [-140.0, -95, -50] {
                c.fill(Path(roundedRect: CGRect(x: -9, y: y, width: 18, height: 26), cornerRadius: 9), with: .color(shade))
            }
            for x in stride(from: -140.0, to: 140, by: 40) where abs(x) > 50 {
                c.fill(rect(x, -30, 30, 30), with: .color(shade))
            }
        case .pyramids:
            c.fill(poly([(-150, 0), (-50, -130), (50, 0)]), with: .color(main))
            c.fill(poly([(-50, -130), (50, 0), (-10, 0)]), with: .color(shade))
            c.fill(poly([(10, 0), (85, -100), (160, 0)]), with: .color(main))
            c.fill(poly([(85, -100), (160, 0), (120, 0)]), with: .color(shade))
            c.fill(poly([(-160, 0), (-125, -45), (-90, 0)]), with: .color(shade))
        case .gateway:
            c.fill(rect(-90, -130, 180, 130), with: .color(main))
            c.fill(Path { p in
                p.move(to: CGPoint(x: -32, y: 0)); p.addLine(to: CGPoint(x: -32, y: -70))
                p.addQuadCurve(to: CGPoint(x: 32, y: -70), control: CGPoint(x: 0, y: -115))
                p.addLine(to: CGPoint(x: 32, y: 0)); p.closeSubpath()
            }, with: .color(light))
            for x in [-90.0, 64] {
                c.fill(rect(x, -165, 26, 35), with: .color(main))
                c.fill(Path { p in p.addArc(center: CGPoint(x: x + 13, y: -165), radius: 13, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false) }, with: .color(shade))
            }
            c.fill(Path { p in p.addArc(center: CGPoint(x: 0, y: -130), radius: 30, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false) }, with: .color(shade))
            c.fill(rect(-90, -134, 180, 6), with: .color(shade))
        case .temple:
            var spire = Path()
            spire.move(to: CGPoint(x: -60, y: 0)); spire.addLine(to: CGPoint(x: -38, y: -90))
            spire.addLine(to: CGPoint(x: -14, y: -175)); spire.addLine(to: CGPoint(x: 0, y: -225)); spire.addLine(to: CGPoint(x: 14, y: -175))
            spire.addLine(to: CGPoint(x: 38, y: -90)); spire.addLine(to: CGPoint(x: 60, y: 0)); spire.closeSubpath()
            c.fill(spire, with: .color(main))
            for y in [-40.0, -90, -135, -175] { c.fill(rect(-50 + abs(y) * 0.22, y, 100 - abs(y) * 0.44, 5), with: .color(shade)) }
            for x in [-110.0, 110] {
                c.fill(poly([(x - 28, 0), (x - 10, -60), (x, -110), (x + 10, -60), (x + 28, 0)]), with: .color(shade))
            }
        case .redTower:
            var t = Path()
            t.move(to: CGPoint(x: -50, y: 0)); t.addLine(to: CGPoint(x: -6, y: -190)); t.addLine(to: CGPoint(x: -2, y: -230))
            t.addLine(to: CGPoint(x: 2, y: -230)); t.addLine(to: CGPoint(x: 6, y: -190)); t.addLine(to: CGPoint(x: 50, y: 0))
            t.addLine(to: CGPoint(x: 30, y: 0)); t.addLine(to: CGPoint(x: 0, y: -60)); t.addLine(to: CGPoint(x: -30, y: 0)); t.closeSubpath()
            let red = Color(red: 0.86, green: 0.33, blue: 0.27)
            c.fill(t, with: .color(red))
            var bands = c
            bands.clip(to: t)
            for y in stride(from: -200.0, to: 0, by: 40) { bands.fill(rect(-60, y, 120, 18), with: .color(.white.opacity(0.85))) }
            c.fill(rect(-24, -110, 48, 12), with: .color(red))
            c.fill(rect(-14, -165, 28, 9), with: .color(red))
        case .pagoda:
            c.fill(rect(-6, -215, 12, 30), with: .color(shade))
            for i in 0..<5 {
                let w = 120 - Double(i) * 16
                let y = -Double(i) * 38
                c.fill(rect(-w * 0.32, y - 32, w * 0.64, 32), with: .color(main))
                c.fill(Path { p in
                    p.move(to: CGPoint(x: -w / 2 - 10, y: y - 30)); p.addQuadCurve(to: CGPoint(x: 0, y: y - 44), control: CGPoint(x: -w / 4, y: y - 34))
                    p.addQuadCurve(to: CGPoint(x: w / 2 + 10, y: y - 30), control: CGPoint(x: w / 4, y: y - 34))
                    p.addLine(to: CGPoint(x: w / 2 - 4, y: y - 24)); p.addLine(to: CGPoint(x: -w / 2 + 4, y: y - 24)); p.closeSubpath()
                }, with: .color(shade))
            }
            // A torii gate to one side.
            let red = Color(red: 0.88, green: 0.32, blue: 0.24)
            c.fill(rect(98, -70, 7, 70), with: .color(red)); c.fill(rect(142, -70, 7, 70), with: .color(red))
            c.fill(rect(88, -78, 71, 8), with: .color(red)); c.fill(rect(94, -60, 59, 5), with: .color(red))
        case .sails:
            c.fill(rect(-150, -18, 300, 18), with: .color(shade))
            for (x, h, w) in [(-90.0, 90.0, 70.0), (-35, 120, 80), (25, 100, 70), (75, 70, 55)] {
                c.fill(Path { p in
                    p.move(to: CGPoint(x: x, y: -18)); p.addQuadCurve(to: CGPoint(x: x + w * 0.35, y: -18 - h), control: CGPoint(x: x - w * 0.1, y: -18 - h * 0.7))
                    p.addQuadCurve(to: CGPoint(x: x + w, y: -18), control: CGPoint(x: x + w * 0.4, y: -18 - h * 0.4))
                    p.closeSubpath()
                }, with: .color(light))
                c.stroke(Path { p in
                    p.move(to: CGPoint(x: x + w * 0.35, y: -18 - h)); p.addQuadCurve(to: CGPoint(x: x + w, y: -18), control: CGPoint(x: x + w * 0.4, y: -18 - h * 0.4))
                }, with: .color(shade), lineWidth: 2)
            }
        case .skyline:
            for (x, w, h) in [(-150.0, 30.0, 90.0), (-115, 26, 130), (-84, 34, 105), (-45, 28, 170), (-12, 30, 120),
                              (24, 36, 150), (64, 26, 95), (94, 34, 125), (132, 24, 80)] {
                c.fill(rect(x, -h, w, h), with: .color(main))
                for wy in stride(from: -h + 10, to: -8, by: 14) {
                    for wx in stride(from: x + 5, to: x + w - 6, by: 8) {
                        c.fill(rect(wx, wy, 4, 6), with: .color(light.opacity(0.6)))
                    }
                }
            }
            c.fill(poly([(-45, -170), (-31, -205), (-17, -170)]), with: .color(main))
            c.fill(rect(-32, -225, 2, 22), with: .color(shade))
        case .angel:
            c.fill(rect(-50, -30, 100, 30), with: .color(shade))
            c.fill(rect(-12, -175, 24, 145), with: .color(main))
            c.fill(rect(-18, -180, 36, 8), with: .color(shade))
            let gold = Color(red: 0.95, green: 0.75, blue: 0.25)
            c.fill(oval(0, -195, 12, 26), with: .color(gold))
            c.fill(disc(0, -213, 5), with: .color(gold))
            for side in [-1.0, 1] {
                c.fill(Path { p in
                    p.move(to: CGPoint(x: 0, y: -200)); p.addQuadCurve(to: CGPoint(x: side * 26, y: -222), control: CGPoint(x: side * 20, y: -200))
                    p.addQuadCurve(to: CGPoint(x: side * 4, y: -192), control: CGPoint(x: side * 14, y: -205)); p.closeSubpath()
                }, with: .color(gold))
            }
        case .cathedral:
            c.fill(rect(-70, -100, 140, 100), with: .color(main))
            c.fill(poly([(-70, -100), (0, -140), (70, -100)]), with: .color(shade))
            for x in [-100.0, 70] {
                c.fill(rect(x, -165, 30, 165), with: .color(main))
                c.fill(Path { p in p.addArc(center: CGPoint(x: x + 15, y: -165), radius: 15, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false) }, with: .color(shade))
                c.fill(Path(roundedRect: CGRect(x: x + 9, y: -140, width: 12, height: 22), cornerRadius: 6), with: .color(shade))
            }
            c.fill(Path(roundedRect: CGRect(x: -16, y: -60, width: 32, height: 60), cornerRadius: 16), with: .color(shade))
        case .palace:
            // A gate house with a sweeping tiled roof, and mountains behind.
            c.fill(poly([(-160, 0), (-90, -120), (-20, -40), (40, -150), (160, 0)]), with: .color(tint.lighter(0.2).color))
            c.fill(rect(-90, -70, 180, 70), with: .color(main))
            for x in [-60.0, 0, 60] {
                c.fill(Path(roundedRect: CGRect(x: x - 16, y: -50, width: 32, height: 50), cornerRadius: 14), with: .color(shade))
            }
            for (w, y) in [(220.0, -70.0), (150, -112)] {
                c.fill(Path { p in
                    p.move(to: CGPoint(x: -w / 2, y: y)); p.addQuadCurve(to: CGPoint(x: -w / 2 + 30, y: y - 26), control: CGPoint(x: -w / 2 + 18, y: y - 8))
                    p.addLine(to: CGPoint(x: w / 2 - 30, y: y - 26)); p.addQuadCurve(to: CGPoint(x: w / 2, y: y), control: CGPoint(x: w / 2 - 18, y: y - 8))
                    p.closeSubpath()
                }, with: .color(shade))
            }
            c.fill(rect(-55, -100, 110, 14), with: .color(Color(red: 0.75, green: 0.3, blue: 0.25)))
        case .porch:
            // A house with a deep porch and a peach tree.
            c.fill(rect(-110, -100, 170, 100), with: .color(main))
            c.fill(poly([(-125, -100), (-25, -160), (75, -100)]), with: .color(shade))
            c.fill(rect(-120, -60, 190, 8), with: .color(shade))
            for x in stride(from: -115.0, through: 60, by: 35) { c.fill(rect(x, -60, 6, 60), with: .color(light)) }
            c.fill(rect(-80, -45, 40, 4), with: .color(shade))
            c.fill(rect(110, -70, 10, 70), with: .color(shade))
            c.fill(disc(115, -95, 40), with: .color(Color(red: 0.42, green: 0.6, blue: 0.32)))
            for (x, y) in [(100.0, -100.0), (128, -85), (112, -118), (135, -108), (95, -78)] {
                c.fill(disc(x, y, 5), with: .color(Color(red: 0.98, green: 0.6, blue: 0.35)))
            }
        case .chateau:
            vines(c, tint: tint)
            c.fill(rect(-60, -110, 120, 70), with: .color(main))
            for x in [-78.0, 52] {
                c.fill(rect(x, -135, 26, 95), with: .color(main))
                c.fill(poly([(x - 4, -135), (x + 13, -170), (x + 30, -135)]), with: .color(shade))
            }
            c.fill(poly([(-60, -110), (0, -140), (60, -110)]), with: .color(shade))
            for x in [-40.0, -12, 16] { c.fill(Path(roundedRect: CGRect(x: x, y: -95, width: 14, height: 22), cornerRadius: 7), with: .color(shade)) }
        case .vineyard:
            c.fill(poly([(-170, -40), (-110, -150), (-70, -110), (-10, -185), (60, -120), (100, -155), (170, -40)]), with: .color(tint.lighter(0.15).color))
            for (x, y) in [(-110.0, -150.0), (-10, -185), (100, -155)] {
                c.fill(poly([(x - 22, y + 30), (x, y), (x + 22, y + 30), (x + 8, y + 24), (x - 6, y + 32)]), with: .color(.white))
            }
            vines(c, tint: tint)
        }
    }

    /// Rows of vines across the foot of a landmark, with bunches of grapes.
    private static func vines(_ c: GraphicsContext, tint: RGB) {
        let green = Color(red: 0.36, green: 0.55, blue: 0.3), grape = Color(red: 0.42, green: 0.18, blue: 0.38)
        for row in 0..<3 {
            let y = -38.0 + Double(row) * 14
            c.fill(rect(-160, y, 320, 9), with: .color(green.opacity(0.75 + Double(row) * 0.08)))
            for x in stride(from: -150.0 + Double(row) * 9, to: 150, by: 26) {
                c.fill(disc(x, y + 6, 3), with: .color(grape))
                c.fill(disc(x + 3, y + 8, 2.6), with: .color(grape))
            }
        }
    }

    /// A glass of something, about 60 tall with its foot at y = 20, filled to `full`.
    static func pour(_ pour: Pour, full: Double, in c: GraphicsContext) {
        if let art = Art.glass(pour.id) {
            var g = c
            g.opacity = full > 0 ? 1 : 0.35
            // Every picture is drawn to one scale, so a sake cup stays smaller than a wine glass.
            let part = Art.content("glass-" + pour.id)
            let place = CGRect(x: -32 + (0.5 - part.midX) * 64, y: 24 - part.maxY * 85, width: 64, height: 85)
            g.fill(oval(0, 23, part.width * 64 * 0.9, 7), with: .color(.black.opacity(0.1)))
            g.draw(art, in: place)
            return
        }
        let glassLine = Color(red: 0.55, green: 0.6, blue: 0.68).opacity(0.8)
        c.fill(oval(0, 22, 40, 8), with: .color(Color.black.opacity(0.1)))
        var bowl = Path()
        let tall = pour.kind == .sparkling
        if pour.isWine {
            if tall {
                bowl.move(to: CGPoint(x: -9, y: -40)); bowl.addLine(to: CGPoint(x: 9, y: -40))
                bowl.addQuadCurve(to: CGPoint(x: 0, y: -2), control: CGPoint(x: 10, y: -6))
                bowl.addQuadCurve(to: CGPoint(x: -9, y: -40), control: CGPoint(x: -10, y: -6))
            } else {
                bowl.move(to: CGPoint(x: -13, y: -38)); bowl.addLine(to: CGPoint(x: 13, y: -38))
                bowl.addCurve(to: CGPoint(x: 0, y: -4), control1: CGPoint(x: 20, y: -18), control2: CGPoint(x: 12, y: -4))
                bowl.addCurve(to: CGPoint(x: -13, y: -38), control1: CGPoint(x: -12, y: -4), control2: CGPoint(x: -20, y: -18))
            }
            c.fill(rect(-1.2, -4, 2.4, 22), with: .color(glassLine))
            c.fill(oval(0, 19, 26, 6), with: .color(glassLine))
        } else {
            bowl.move(to: CGPoint(x: -15, y: -34)); bowl.addLine(to: CGPoint(x: 15, y: -34))
            bowl.addLine(to: CGPoint(x: 12, y: 18)); bowl.addLine(to: CGPoint(x: -12, y: 18)); bowl.closeSubpath()
        }
        var inside = c
        inside.clip(to: bowl)
        let top = pour.isWine ? (tall ? -34.0 : -24.0) : -26.0
        let bottom = pour.isWine ? -2.0 : 18.0
        let level = bottom - (bottom - top) * max(0, min(1, full))
        inside.fill(rect(-30, level, 60, 60), with: .color(pour.color.color.opacity(0.92)))
        if tall && full > 0 {
            for i in 0..<5 { inside.fill(disc(-3 + Double(i % 3) * 3, level + 4 + Double(i) * 5, 0.9), with: .color(.white.opacity(0.8))) }
        }
        c.fill(bowl, with: .color(.white.opacity(0.18)))
        c.stroke(bowl, with: .color(glassLine), lineWidth: 1.6)
        c.stroke(Path { p in p.move(to: CGPoint(x: pour.isWine ? -8 : -10, y: -30)); p.addLine(to: CGPoint(x: pour.isWine ? -6 : -8, y: -16)) },
                 with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
    }

    // MARK: Vehicles

    /// A little steam train facing right, about 46 long with its wheels at y = 0.
    static func train(clock: Double, in c: GraphicsContext) {
        let red = Color(red: 0.82, green: 0.27, blue: 0.24), cream = Color(red: 1, green: 0.95, blue: 0.85)
        let dark = Color(red: 0.25, green: 0.2, blue: 0.22)
        // Carriage.
        c.fill(round(-24, -12, 20, 10, 2), with: .color(cream))
        c.fill(rect(-21, -10, 5, 4), with: .color(Color(red: 0.55, green: 0.75, blue: 0.9)))
        c.fill(rect(-13, -10, 5, 4), with: .color(Color(red: 0.55, green: 0.75, blue: 0.9)))
        // Engine.
        c.fill(round(-2, -11, 18, 9, 3), with: .color(red))
        c.fill(rect(-2, -16, 8, 8), with: .color(red))
        c.fill(rect(-0.5, -14.5, 4, 3), with: .color(cream))
        c.fill(rect(10, -16, 3, 5), with: .color(dark))
        for x in [-20.0, -9, 2, 11] { c.fill(disc(x, -1.5, 2.2), with: .color(dark)) }
        steam(at: CGPoint(x: 11.5, y: -17), clock: clock, in: c)
    }

    /// Puffs of steam from a chimney at `p`, drifting back.
    static func steam(at p: CGPoint, clock: Double, in c: GraphicsContext) {
        for i in 0..<3 {
            let t = fmod(clock * 1.4 + Double(i) / 3, 1)
            c.fill(disc(p.x - t * 18, p.y - 2 - t * 8, 1.5 + t * 3), with: .color(.white.opacity(0.85 * (1 - t))))
        }
    }

    /// A small plane pointing right, about 30 long, centred at the origin.
    static func plane(in c: GraphicsContext) {
        let body = Color(white: 0.98), trim = Color(red: 0.25, green: 0.55, blue: 0.85)
        c.fill(poly([(-2, -2), (-8, -14), (-4, -14), (6, -2)]), with: .color(trim))
        c.fill(poly([(-2, 2), (-8, 14), (-4, 14), (6, 2)]), with: .color(trim))
        c.fill(oval(0, 0, 30, 7), with: .color(body))
        c.fill(poly([(-15, -1), (-18, -7), (-14, -7), (-10, -1)]), with: .color(trim))
        c.fill(poly([(-15, 1), (-18, 7), (-14, 7), (-10, 1)]), with: .color(trim))
        c.stroke(oval(0, 0, 30, 7), with: .color(Color.black.opacity(0.25)), lineWidth: 0.6)
        c.fill(oval(11, -0.8, 4, 2.4), with: .color(Color(red: 0.45, green: 0.65, blue: 0.85)))
    }
}

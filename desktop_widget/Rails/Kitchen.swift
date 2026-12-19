// Kitchen — draws the dishes. Each is one of a few shapes (a bowl, a plate, a pastry, a cake
// and so on) in the dish's own colours, so a new dish needs only a line in World.swift.

import SwiftUI

extension Paint {
    /// A painted dish, standing on its own soft shadow. Bites leave clean china behind them.
    private static func painted(_ dish: Dish, art: Image, eaten: Double, in c: GraphicsContext) {
        let name = "dish-" + dish.id
        let place = Art.place(name, in: CGRect(x: -49, y: -47, width: 98, height: 75))
        let part = Art.content(name)
        let seen = CGRect(x: place.minX + part.minX * place.width, y: place.minY + part.minY * place.height,
                          width: part.width * place.width, height: part.height * place.height)
        c.fill(oval(0, seen.maxY - 5, seen.width * 0.8, 12), with: .color(.black.opacity(0.1)))
        guard eaten > 0 else { c.draw(art, in: place); return }
        c.drawLayer { layer in
            layer.draw(art, in: place)
            layer.blendMode = .sourceAtop
            // Round bites from right to left, kept inside the rim of the plate or bowl.
            let well = CGRect(x: seen.midX - seen.width * 0.36, y: seen.minY + seen.height * 0.12, width: seen.width * 0.72, height: seen.height * 0.58)
            layer.clip(to: Path(ellipseIn: well))
            let bites = Int((min(1, eaten) * 9).rounded(.down))
            for i in 0..<bites {
                let x = well.maxX - 6 - Double(i) * well.width / 8.5
                for j in 0..<3 {
                    let y = well.minY + (Double(j) + 0.5) * well.height / 3 + sin(Double(i) * 1.7 + Double(j)) * 4
                    layer.fill(oval(x, y, 22, 22), with: .color(Color(red: 0.95, green: 0.92, blue: 0.85)))
                }
            }
        }
    }

    /// A dish about 90 wide, centred at the origin. `eaten` from 0 to 1 takes it away bite by bite.
    static func dish(_ dish: Dish, eaten: Double = 0, in context: GraphicsContext) {
        let c0 = dish.colors[0], c1 = dish.colors.count > 1 ? dish.colors[1] : c0, c2 = dish.colors.count > 2 ? dish.colors[2] : c1
        let left = max(0, 1 - eaten)
        let china = Color(red: 0.99, green: 0.98, blue: 0.95)
        let rim = Color(red: 0.55, green: 0.72, blue: 0.85)
        let shadow = Color.black.opacity(0.12)
        var c = context
        if let art = Art.dish(dish.id) {
            painted(dish, art: art, eaten: eaten, in: c)
            return
        }
        c.fill(oval(0, 22, 92, 16), with: .color(shadow))
        // Food sits in its own layer so bites can be cut out of it.
        func food(_ draw: (GraphicsContext) -> Void) {
            var f = c
            if eaten > 0 {
                var keep = Path(CGRect(x: -60, y: -70, width: 120, height: 120))
                // Bites come out of the right-hand side, round and scalloped.
                let n = Int(eaten * 6)
                for i in 0..<n {
                    let a = Double(i) * 0.9
                    keep.addEllipse(in: CGRect(x: 30 - Double(i) * 9 - 14, y: -10 + sin(a) * 14 - 14, width: 28, height: 28))
                }
                f.clip(to: keep, style: FillStyle(eoFill: true))
            }
            if left > 0 { draw(f) }
        }

        switch dish.shape {
        case .bowl:
            c.fill(oval(0, -2, 84, 22), with: .color(c0.darker(0.15).color))
            food { f in
                f.fill(oval(0, -3, 78, 18), with: .color(c0.color))
                for (x, y, w) in [(-18.0, -5.0, 16.0), (10, -1, 14), (22, -6, 10), (-4, -6, 9)] {
                    f.fill(oval(x, y, w, w * 0.6), with: .color(c1.color))
                }
                for (x, y) in [(-26.0, -2.0), (0, 1), (16, -9), (-10, -10), (28, 0)] { f.fill(disc(x, y, 2.6), with: .color(c2.color)) }
            }
            var bowl = Path()
            bowl.move(to: CGPoint(x: -44, y: -2))
            bowl.addQuadCurve(to: CGPoint(x: 44, y: -2), control: CGPoint(x: 0, y: 52))
            bowl.closeSubpath()
            c.fill(bowl, with: .color(china))
            c.stroke(Path { p in p.move(to: CGPoint(x: -36, y: 10)); p.addQuadCurve(to: CGPoint(x: 36, y: 10), control: CGPoint(x: 0, y: 30)) },
                     with: .color(rim), lineWidth: 3)
            c.fill(oval(0, 22, 30, 6), with: .color(china.opacity(0.9)))
        case .plate:
            plate(c, china: china, rim: rim)
            food { f in
                f.fill(oval(-10, 2, 46, 22), with: .color(c0.color))
                f.fill(oval(16, 0, 30, 16), with: .color(c1.color))
                for (x, y) in [(-24.0, -2.0), (4, -4), (24, 4), (-6, 8)] { f.fill(oval(x, y, 9, 6), with: .color(c2.color)) }
            }
        case .pastry:
            plate(c, china: china, rim: rim)
            food { f in
                var cres = Path()
                cres.move(to: CGPoint(x: -36, y: 6))
                cres.addQuadCurve(to: CGPoint(x: 36, y: 6), control: CGPoint(x: 0, y: -40))
                cres.addQuadCurve(to: CGPoint(x: -36, y: 6), control: CGPoint(x: 0, y: -6))
                f.fill(cres, with: .color(c0.color))
                for x in [-16.0, 0, 16] {
                    f.stroke(Path { p in p.move(to: CGPoint(x: x, y: -14)); p.addLine(to: CGPoint(x: x * 1.3, y: 0)) },
                             with: .color(c1.color), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
                f.fill(oval(22, -12, 10, 6), with: .color(c2.color))
            }
        case .cup:
            c.fill(oval(0, 18, 70, 14), with: .color(china))
            food { f in f.fill(oval(0, -10, 50, 12), with: .color(c0.color)); f.fill(oval(-4, -11, 26, 6), with: .color(c1.color)) }
            var cup = Path()
            cup.move(to: CGPoint(x: -26, y: -10)); cup.addLine(to: CGPoint(x: 26, y: -10))
            cup.addQuadCurve(to: CGPoint(x: 0, y: 18), control: CGPoint(x: 26, y: 16))
            cup.addQuadCurve(to: CGPoint(x: -26, y: -10), control: CGPoint(x: -26, y: 16))
            c.fill(cup, with: .color(c2.darker(0.35).color))
            c.fill(oval(28, 6, 10, 6), with: .color(c2.lighter(0.4).color))
        case .glass:
            c.fill(oval(-28, 18, 30, 8), with: .color(shadow))
            var glass = Path()
            glass.move(to: CGPoint(x: -16, y: -26)); glass.addLine(to: CGPoint(x: 16, y: -26))
            glass.addLine(to: CGPoint(x: 12, y: 18)); glass.addLine(to: CGPoint(x: -12, y: 18)); glass.closeSubpath()
            food { f in
                var tea = f
                tea.clip(to: glass)
                tea.fill(rect(-20, -16 + eaten * 30, 40, 40), with: .color(c0.color.opacity(0.9)))
                for (x, y) in [(-5.0, -20.0), (4, -24), (0, -18)] { f.fill(oval(x, y, 9, 5), with: .color(c1.color)) }
            }
            c.stroke(glass, with: .color(Color(red: 0.85, green: 0.65, blue: 0.3)), lineWidth: 2.5)
            c.fill(rect(-14, 2, 28, 3), with: .color(Color(red: 0.85, green: 0.65, blue: 0.3).opacity(0.8)))
            // A little teapot beside it.
            c.fill(oval(30, 6, 34, 26), with: .color(Color(red: 0.8, green: 0.78, blue: 0.75)))
            c.fill(poly([(44, 2), (56, -8), (54, -4), (46, 8)]), with: .color(Color(red: 0.8, green: 0.78, blue: 0.75)))
            c.fill(poly([(24, -8), (30, -20), (36, -8)]), with: .color(Color(red: 0.7, green: 0.68, blue: 0.65)))
        case .skewer:
            plate(c, china: china, rim: rim)
            c.stroke(Path { p in p.move(to: CGPoint(x: -40, y: 10)); p.addLine(to: CGPoint(x: 40, y: -4)) },
                     with: .color(Color(red: 0.8, green: 0.62, blue: 0.38)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            food { f in
                if dish.colors[0] == dish.colors[0] && dish.id == "churros" {
                    for i in 0..<3 {
                        f.fill(round(-34 + Double(i) * 6, -10 + Double(i) * 9, 64, 9, 4.5), with: .color(c0.color))
                    }
                    f.fill(round(18, -26, 22, 28, 4), with: .color(c1.color))
                } else {
                    for (i, col) in [c0, c1, c2].enumerated() {
                        f.fill(disc(-18 + Double(i) * 19, 6 - Double(i) * 3.4, 10), with: .color(col.color))
                    }
                    f.stroke(Path { p in p.move(to: CGPoint(x: -26, y: 2)); p.addLine(to: CGPoint(x: 26, y: -8)) },
                             with: .color(Color(red: 0.6, green: 0.35, blue: 0.2).opacity(0.5)), lineWidth: 4)
                }
            }
        case .bun:
            plate(c, china: china, rim: rim)
            food { f in
                if dish.id == "simitbread" || dish.id == "bagel" {
                    f.fill(oval(0, 0, 66, 34), with: .color(c0.color))
                    f.fill(oval(0, -2, 22, 10), with: .color(dish.id == "bagel" ? c1.color : china))
                    if dish.id == "bagel" { f.fill(oval(14, 2, 14, 7), with: .color(c2.color)) }
                    for i in 0..<14 {
                        let a = Double(i) * 0.45
                        f.fill(oval(cos(a) * 24, sin(a) * 11 - 2, 3, 1.6), with: .color(c2.color.opacity(dish.id == "bagel" ? 0.0 : 1)))
                    }
                } else {
                    f.fill(oval(0, 6, 60, 16), with: .color(c0.color))
                    f.fill(oval(0, 0, 54, 10), with: .color(c1.color))
                    f.fill(Path { p in p.addArc(center: CGPoint(x: 0, y: -2), radius: 28, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false) }, with: .color(c0.color))
                    f.fill(oval(30, -8, 16, 5), with: .color(c2.color))
                }
            }
        case .slice:
            plate(c, china: china, rim: rim)
            food { f in
                f.fill(poly([(-34, 10), (34, 10), (0, -28)]), with: .color(c0.color))
                f.fill(rect(-34, 6, 68, 6), with: .color(c0.darker(0.2).color))
                for (x, y) in [(-10.0, 0.0), (8, -6), (2, 4), (16, 4)] { f.fill(disc(x, y, 3.4), with: .color(c1.color)) }
                f.fill(Path { p in p.move(to: CGPoint(x: -34, y: 10)); p.addLine(to: CGPoint(x: 34, y: 10)) }.strokedPath(StrokeStyle(lineWidth: 4)), with: .color(c2.color))
            }
        case .balls:
            plate(c, china: china, rim: rim)
            food { f in
                for (x, y) in [(-18.0, 2.0), (2, 4), (20, 0), (-8, -10), (12, -12)] {
                    f.fill(disc(x, y, 11), with: .color(c0.color))
                    f.fill(disc(x - 3, y - 4, 4), with: .color(c1.color.opacity(0.6)))
                }
                f.fill(oval(-28, -8, 12, 6), with: .color(c2.color))
            }
        case .flat:
            plate(c, china: china, rim: rim)
            food { f in
                f.fill(poly([(-34, 8), (30, 10), (22, -18), (-26, -16)]), with: .color(c0.color))
                f.fill(poly([(-34, 8), (30, 10), (4, -2)]), with: .color(c0.darker(0.12).color))
                f.stroke(Path { p in
                    p.move(to: CGPoint(x: -18, y: -10)); p.addQuadCurve(to: CGPoint(x: 18, y: -8), control: CGPoint(x: 0, y: -2))
                }, with: .color(c1.color), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                f.fill(disc(-6, -12, 3), with: .color(c2.color))
            }
        case .cone:
            c.fill(oval(0, 20, 40, 8), with: .color(shadow))
            food { f in
                f.fill(disc(-5, -24, 14), with: .color(c0.color))
                f.fill(disc(7, -36, 12), with: .color(c1.color))
                f.fill(disc(1, -30, 4), with: .color(c0.lighter(0.4).color))
            }
            if dish.id == "kulfi" {
                c.fill(round(-2, -14, 4, 34, 2), with: .color(Color(red: 0.85, green: 0.7, blue: 0.5)))
            } else {
                c.fill(poly([(-18, -16), (14, -16), (-2, 22)]), with: .color(c2.color))
                for i in 0..<3 {
                    c.stroke(Path { p in p.move(to: CGPoint(x: -14 + Double(i) * 8, y: -14)); p.addLine(to: CGPoint(x: -4 + Double(i) * 4, y: 8)) },
                             with: .color(c2.darker(0.25).color), lineWidth: 1)
                }
            }
        case .roll:
            plate(c, china: china, rim: rim)
            food { f in
                f.fill(Path { p in
                    p.move(to: CGPoint(x: -40, y: 4)); p.addQuadCurve(to: CGPoint(x: 40, y: 0), control: CGPoint(x: 0, y: -26))
                    p.addQuadCurve(to: CGPoint(x: -40, y: 4), control: CGPoint(x: 0, y: 20))
                }, with: .color(c1.color))
                f.fill(oval(0, -1, 54, 16), with: .color(c0.color))
                f.fill(oval(6, -2, 20, 8), with: .color(c2.color))
            }
        case .wrap:
            plate(c, china: china, rim: rim)
            food { f in
                if dish.id == "onigiri" {
                    f.fill(Path(roundedRect: CGRect(x: -24, y: -26, width: 48, height: 42), cornerRadius: 14), with: .color(.clear))
                    f.fill(poly([(-26, 14), (26, 14), (0, -30)]).strokedPath(StrokeStyle(lineWidth: 10, lineJoin: .round)), with: .color(c0.color))
                    f.fill(poly([(-26, 14), (26, 14), (0, -30)]), with: .color(c0.color))
                    f.fill(rect(-13, 0, 26, 18), with: .color(c1.color))
                    f.fill(disc(0, -6, 4), with: .color(c2.color))
                } else {
                    for x in [-18.0, 18] {
                        f.fill(Path { p in
                            p.move(to: CGPoint(x: x - 20, y: 8)); p.addQuadCurve(to: CGPoint(x: x + 20, y: 8), control: CGPoint(x: x, y: -30))
                            p.closeSubpath()
                        }, with: .color(c0.color))
                        f.fill(oval(x, -2, 26, 8), with: .color(c1.color))
                        f.fill(disc(x - 6, -6, 3), with: .color(c2.color))
                        f.fill(disc(x + 5, -7, 2.5), with: .color(Color(red: 0.4, green: 0.65, blue: 0.3)))
                    }
                }
            }
        case .cake:
            plate(c, china: china, rim: rim)
            food { f in
                f.fill(round(-28, -22, 56, 32, 4), with: .color(c0.color))
                f.fill(rect(-28, -2, 56, 6), with: .color(c0.darker(0.15).color))
                f.fill(Path { p in
                    p.move(to: CGPoint(x: -30, y: -20)); p.addQuadCurve(to: CGPoint(x: 30, y: -20), control: CGPoint(x: 0, y: -32))
                    p.addLine(to: CGPoint(x: 30, y: -16))
                    for i in 0..<6 { p.addQuadCurve(to: CGPoint(x: 30 - Double(i + 1) * 10, y: -16), control: CGPoint(x: 25 - Double(i) * 10, y: -8)) }
                    p.closeSubpath()
                }, with: .color(c1.color))
                f.fill(disc(0, -30, 5), with: .color(c2.color))
            }
        }

        if dish.spice > 0 && eaten < 1 {
            // A wisp of heat over the spicy ones.
            for i in 0..<dish.spice {
                let x = -12 + Double(i) * 12
                c.stroke(Path { p in
                    p.move(to: CGPoint(x: x, y: -34)); p.addCurve(to: CGPoint(x: x, y: -56), control1: CGPoint(x: x + 6, y: -40), control2: CGPoint(x: x - 6, y: -50))
                }, with: .color(Color(red: 0.9, green: 0.35, blue: 0.25).opacity(0.45)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }
    }

    private static func plate(_ c: GraphicsContext, china: Color, rim: Color) {
        c.fill(oval(0, 10, 96, 30), with: .color(china))
        c.stroke(oval(0, 10, 86, 24), with: .color(rim.opacity(0.6)), lineWidth: 1.5)
        c.stroke(oval(0, 10, 96, 30), with: .color(Color.black.opacity(0.1)), lineWidth: 1)
    }
}

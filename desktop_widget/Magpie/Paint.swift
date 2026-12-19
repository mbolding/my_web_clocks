// Paint — draws the garden, the magpie and the owls with a SwiftUI canvas, all from shapes.

import SwiftUI

enum Paint {
    /// The strip of sky above the garden, where the moon crosses as the night goes by.
    static let sky = 40.0
    static let size = CGSize(width: Garden.width, height: Garden.height + sky)

    private static func cg(_ p: Point) -> CGPoint { CGPoint(x: p.x, y: p.y) }
    private static func disc(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
    private static func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
    }
    private static func mix(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double) -> Color {
        Color(red: a.0 + (b.0 - a.0) * t, green: a.1 + (b.1 - a.1) * t, blue: a.2 + (b.2 - a.2) * t)
    }

    /// The whole picture, in a space `size` big.
    static func scene(_ garden: Garden, sparks: [Flight.Spark], clock: Double, accent: Color,
                      in context: GraphicsContext) {
        let past = 1 - garden.timeLeft / Garden.nightLength
        // Night until the last quarter, then light comes up.
        let dawn = max(0, (past - 0.7) / 0.3)
        drawSky(past: past, dawn: dawn, in: context)

        var ground = context
        ground.translateBy(x: 0, y: sky)
        ground.clip(to: Path(CGRect(x: 0, y: 0, width: Garden.width, height: Garden.height)))
        ground.fill(Path(CGRect(x: 0, y: 0, width: Garden.width, height: Garden.height)),
                    with: .color(mix((0.09, 0.17, 0.17), (0.25, 0.35, 0.27), dawn)))
        // Tufts of grass, in the same places every time.
        for i in 0..<90 {
            let x = Double((i * 197) % 480), y = Double((i * 131 + i * i * 7) % 300)
            var tuft = Path()
            tuft.move(to: CGPoint(x: x - 2, y: y - 4))
            tuft.addLine(to: CGPoint(x: x, y: y))
            tuft.addLine(to: CGPoint(x: x + 2, y: y - 5))
            ground.stroke(tuft, with: .color(.white.opacity(0.07)), lineWidth: 1)
        }

        ground.fill(disc(Garden.nest.x, Garden.nest.y, Garden.haven), with: .color(accent.opacity(0.09)))
        ground.stroke(disc(Garden.nest.x, Garden.nest.y, Garden.haven), with: .color(accent.opacity(0.3)),
                      style: StrokeStyle(lineWidth: 1, dash: [3, 5]))
        nest(filled: garden.banked, in: ground)

        for shiny in garden.shinies {
            var c = ground
            c.translateBy(x: shiny.at.x, y: shiny.at.y)
            if shiny.lure > 0 {
                let r = 8 + 14 * (clock * 1.5).truncatingRemainder(dividingBy: 1)
                c.stroke(disc(0, 0, r), with: .color(accent.opacity(1 - (r - 8) / 14)), lineWidth: 1)
            }
            Paint.shiny(shiny.kind, twinkle: clock + Double(shiny.id) * 0.7, in: c)
        }

        for owl in garden.owls where isLow(owl) { drawOwl(owl, clock: clock, in: ground) }

        // Blinks while nothing can catch it.
        if garden.safeTime == 0 || Int(clock * 10) % 2 == 0 {
            var c = ground
            c.opacity = garden.hidden ? 0.55 : 1
            c.translateBy(x: garden.bird.x, y: garden.bird.y)
            c.rotate(by: .radians(atan2(garden.heading.y, garden.heading.x)))
            magpie(flap: garden.moving || garden.dashTime > 0 ? sin(clock * 22) : 0.15, streak: garden.dashTime > 0, in: c)
            for (i, kind) in garden.carried.enumerated() {
                var t = c
                t.translateBy(x: -17 - Double(i) * 6, y: sin(clock * 6 + Double(i)) * 1.5)
                t.scaleBy(x: 0.7, y: 0.7)
                Paint.shiny(kind, twinkle: clock + Double(i), in: t)
            }
        }

        for bush in garden.bushes { drawBush(bush, dawn: dawn, seeThrough: garden.hidden, in: ground) }
        for owl in garden.owls where !isLow(owl) { drawOwl(owl, clock: clock, in: ground) }

        for spark in sparks {
            var c = ground
            c.opacity = 1 - spark.age
            c.translateBy(x: spark.at.x, y: spark.at.y - spark.age * 18)
            if let text = spark.text {
                c.draw(Text(text).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(accent), at: .zero)
            } else {
                for i in 0..<6 {
                    let a = Double(i) / 6 * 2 * .pi, r = 5 + spark.age * 18
                    c.fill(disc(cos(a) * r, sin(a) * r, 1.2), with: .color(.yellow))
                }
            }
        }
    }

    private static func isLow(_ owl: Owl) -> Bool {
        if case .busy = owl.mood { return true }
        return false
    }

    private static func drawSky(past: Double, dawn: Double, in context: GraphicsContext) {
        let rect = CGRect(x: 0, y: 0, width: Garden.width, height: sky)
        context.fill(Path(rect), with: .linearGradient(
            Gradient(colors: [mix((0.04, 0.05, 0.14), (0.36, 0.42, 0.62), dawn),
                              mix((0.10, 0.13, 0.26), (0.95, 0.62, 0.45), dawn)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: sky)))
        for i in 0..<34 {
            let x = Double((i * 149 + 31) % 480), y = Double((i * 53) % 34) + 2
            context.fill(disc(x, y, i % 5 == 0 ? 1 : 0.6), with: .color(.white.opacity(0.7 * (1 - dawn))))
        }
        // Between the score on the left and the nest's count on the right.
        let x = 110 + past * 205, y = 30 - 18 * sin(past * .pi)
        context.fill(disc(x, y, 13), with: .color(.white.opacity(0.08)))
        context.fill(disc(x, y, 8), with: .color(Color(red: 0.98, green: 0.95, blue: 0.82)))
        context.fill(disc(x - 2.5, y - 1.5, 1.7), with: .color(.black.opacity(0.1)))
        context.fill(disc(x + 2.5, y + 2, 2.2), with: .color(.black.opacity(0.1)))
    }

    private static func nest(filled: Int, in context: GraphicsContext) {
        var c = context
        c.translateBy(x: Garden.nest.x, y: Garden.nest.y)
        c.fill(disc(0, 0, 19), with: .color(Color(red: 0.36, green: 0.25, blue: 0.16)))
        c.fill(disc(0, 0, 12), with: .color(Color(red: 0.2, green: 0.13, blue: 0.09)))
        for i in 0..<26 {
            let a = Double(i) * 2.4, r = 13 + Double(i % 4) * 1.6
            var twig = Path()
            twig.move(to: CGPoint(x: cos(a) * r, y: sin(a) * r))
            twig.addLine(to: CGPoint(x: cos(a + 0.75) * (r + 2), y: sin(a + 0.75) * (r + 2)))
            c.stroke(twig, with: .color(Color(red: 0.62, green: 0.46, blue: 0.3)), lineWidth: 1.3)
        }
        for i in 0..<min(filled, 20) {
            var t = c
            let a = Double(i) * 2.4, r = 2.3 * Double(i).squareRoot()
            t.translateBy(x: cos(a) * r, y: sin(a) * r)
            t.scaleBy(x: 0.6, y: 0.6)
            shiny(i, twinkle: Double(i), in: t)
        }
    }

    private static func drawBush(_ bush: Bush, dawn: Double, seeThrough: Bool, in context: GraphicsContext) {
        var c = context
        c.translateBy(x: bush.at.x, y: bush.at.y)
        c.opacity = seeThrough ? 0.65 : 0.94
        let dark = mix((0.07, 0.27, 0.19), (0.17, 0.42, 0.24), dawn), light = mix((0.12, 0.38, 0.25), (0.28, 0.55, 0.31), dawn)
        // One layer, so see-through leaves don't show their overlaps.
        c.drawLayer { layer in
            for i in 0..<7 {
                let a = Double(i) / 7 * 2 * .pi
                layer.fill(disc(cos(a) * bush.radius * 0.6, sin(a) * bush.radius * 0.6, bush.radius * 0.5), with: .color(dark))
            }
            layer.fill(disc(0, 0, bush.radius * 0.7), with: .color(dark))
            for i in 0..<6 {
                let a = Double(i) * 2.4 + 1, r = bush.radius * 0.28 * Double(i).squareRoot()
                layer.fill(disc(cos(a) * r, sin(a) * r - 2, bush.radius * 0.2), with: .color(light))
            }
        }
    }

    /// A shiny thing about 10 across: coin, ring, key, gem, button or bottle top.
    static func shiny(_ kind: Int, twinkle: Double, in context: GraphicsContext) {
        let gold = Color(red: 1, green: 0.8, blue: 0.3), silver = Color(red: 0.82, green: 0.88, blue: 0.95)
        switch kind % 6 {
        case 0:
            context.fill(disc(0, 0, 5), with: .color(gold))
            context.stroke(disc(0, 0, 3.2), with: .color(.black.opacity(0.3)), lineWidth: 0.8)
        case 1:
            context.stroke(disc(0, 1.5, 3.8), with: .color(gold), lineWidth: 1.7)
            context.fill(disc(0, -3.5, 2), with: .color(Color(red: 0.5, green: 0.9, blue: 1)))
        case 2:
            context.stroke(disc(-3, 0, 2.6), with: .color(silver), lineWidth: 1.6)
            var key = Path()
            key.addLines([CGPoint(x: 0, y: 0), CGPoint(x: 6, y: 0), CGPoint(x: 6, y: 2.6)])
            key.move(to: CGPoint(x: 3.6, y: 0))
            key.addLine(to: CGPoint(x: 3.6, y: 2.2))
            context.stroke(key, with: .color(silver), lineWidth: 1.5)
        case 3:
            var gem = Path()
            gem.addLines([CGPoint(x: -5, y: -1.5), CGPoint(x: -2.5, y: -4.5), CGPoint(x: 2.5, y: -4.5),
                          CGPoint(x: 5, y: -1.5), CGPoint(x: 0, y: 5)])
            gem.closeSubpath()
            context.fill(gem, with: .color(Color(red: 1, green: 0.42, blue: 0.6)))
            context.stroke(Path { $0.move(to: CGPoint(x: -5, y: -1.5)); $0.addLine(to: CGPoint(x: 5, y: -1.5)) },
                           with: .color(.white.opacity(0.6)), lineWidth: 0.7)
        case 4:
            context.fill(disc(0, 0, 4.8), with: .color(Color(red: 0.45, green: 0.85, blue: 0.78)))
            for (x, y) in [(-1.4, -1.4), (1.4, -1.4), (-1.4, 1.4), (1.4, 1.4)] {
                context.fill(disc(x, y, 0.8), with: .color(.black.opacity(0.55)))
            }
        default:
            context.stroke(disc(0, 0, 4.4), with: .color(silver), style: StrokeStyle(lineWidth: 1.8, dash: [1.6, 1.1]))
            context.fill(disc(0, 0, 4), with: .color(silver))
            context.fill(disc(0, 0, 2.3), with: .color(Color(red: 0.85, green: 0.3, blue: 0.28)))
        }
        // A glint that comes and goes.
        let glint = max(0, sin(twinkle * 2.4)) * 4.5
        if glint > 0.3 {
            var star = Path()
            star.move(to: CGPoint(x: 3 - glint, y: -3))
            star.addLine(to: CGPoint(x: 3 + glint, y: -3))
            star.move(to: CGPoint(x: 3, y: -3 - glint))
            star.addLine(to: CGPoint(x: 3, y: -3 + glint))
            context.stroke(star, with: .color(.white.opacity(0.9)), lineWidth: 0.9)
        }
    }

    /// The magpie from above, facing right, about 30 long. `flap` is -1 to 1.
    static func magpie(flap: Double, streak: Bool = false, in context: GraphicsContext) {
        let black = Color(red: 0.1, green: 0.11, blue: 0.17), edge = Color(red: 0.42, green: 0.5, blue: 0.72)
        if streak {
            for y in [-6.0, 0, 6] {
                context.fill(oval(-26, y, 22, 1.4), with: .color(.white.opacity(0.45)))
            }
        }
        var tail = Path()
        tail.addLines([CGPoint(x: -4, y: -2), CGPoint(x: -19, y: -3.4), CGPoint(x: -22, y: 0),
                       CGPoint(x: -19, y: 3.4), CGPoint(x: -4, y: 2)])
        tail.closeSubpath()
        context.fill(tail, with: .color(Color(red: 0.1, green: 0.27, blue: 0.33)))
        context.stroke(tail, with: .color(edge), lineWidth: 0.6)
        let reach = 13 + 3 * flap
        for side in [-1.0, 1] {
            var wing = Path()
            wing.move(to: CGPoint(x: 4, y: side * 2))
            wing.addQuadCurve(to: CGPoint(x: -3, y: side * reach), control: CGPoint(x: 7, y: side * reach * 0.8))
            wing.addQuadCurve(to: CGPoint(x: -5, y: side * 2), control: CGPoint(x: -9, y: side * reach * 0.6))
            wing.closeSubpath()
            context.fill(wing, with: .color(black))
            context.stroke(wing, with: .color(edge), lineWidth: 0.7)
            context.fill(oval(0, side * reach * 0.45, 6, 4), with: .color(.white))
        }
        context.fill(oval(0, 0, 15, 8), with: .color(black))
        context.stroke(oval(0, 0, 15, 8), with: .color(edge), lineWidth: 0.6)
        context.fill(oval(-1, 0, 6, 5), with: .color(.white))
        context.fill(disc(8, 0, 3.9), with: .color(black))
        context.stroke(disc(8, 0, 3.9), with: .color(edge), lineWidth: 0.6)
        var beak = Path()
        beak.addLines([CGPoint(x: 11, y: -1.5), CGPoint(x: 15.5, y: 0), CGPoint(x: 11, y: 1.5)])
        beak.closeSubpath()
        context.fill(beak, with: .color(Color(white: 0.72)))
        for side in [-1.0, 1] { context.fill(disc(9, side * 2, 0.8), with: .color(.white)) }
    }

    private static func drawOwl(_ owl: Owl, clock: Double, in context: GraphicsContext) {
        var c = context
        c.translateBy(x: owl.at.x, y: owl.at.y)
        var mark: String?
        var flap = sin(clock * 7), hunting = false
        switch owl.mood {
        case .patrol: break
        case .startled: mark = "!"; hunting = true
        case .chase: flap = sin(clock * 16); hunting = true
        case .curious: mark = "?"
        case .busy: flap = -1.6
        }
        if let mark {
            c.draw(Text(mark).font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(mark == "!" ? Color.red : Color.yellow), at: CGPoint(x: 0, y: -24))
        }
        c.rotate(by: .radians(atan2(owl.heading.y, owl.heading.x)))
        Paint.owl(flap: flap, hunting: hunting, in: c)
    }

    /// An owl from above, facing right, about 40 across the wings.
    static func owl(flap: Double, hunting: Bool, in context: GraphicsContext) {
        let brown = Color(red: 0.55, green: 0.42, blue: 0.3), pale = Color(red: 0.78, green: 0.66, blue: 0.5)
        let dark = Color(red: 0.3, green: 0.21, blue: 0.15)
        let reach = 18 + 3 * flap
        for side in [-1.0, 1] {
            var wing = Path()
            wing.move(to: CGPoint(x: 5, y: side * 3))
            wing.addQuadCurve(to: CGPoint(x: -1, y: side * reach), control: CGPoint(x: 9, y: side * reach * 0.9))
            wing.addQuadCurve(to: CGPoint(x: -8, y: side * 3), control: CGPoint(x: -13, y: side * reach * 0.7))
            wing.closeSubpath()
            context.fill(wing, with: .color(brown))
            context.stroke(wing, with: .color(dark), lineWidth: 0.8)
            context.fill(oval(-2, side * reach * 0.55, 7, 2), with: .color(pale.opacity(0.7)))
        }
        context.fill(oval(-9, 0, 9, 9), with: .color(dark))
        context.fill(oval(-1, 0, 17, 12), with: .color(brown))
        context.fill(disc(6, 0, 7), with: .color(pale))
        context.stroke(disc(6, 0, 7), with: .color(dark), lineWidth: 0.8)
        for side in [-1.0, 1] {
            context.fill(disc(8, side * 3, 2.5), with: .color(hunting ? Color(red: 1, green: 0.3, blue: 0.2) : .yellow))
            context.fill(disc(8.7, side * 3, 1.2), with: .color(.black))
        }
        var beak = Path()
        beak.addLines([CGPoint(x: 10.5, y: -1.2), CGPoint(x: 14, y: 0), CGPoint(x: 10.5, y: 1.2)])
        beak.closeSubpath()
        context.fill(beak, with: .color(dark))
    }
}

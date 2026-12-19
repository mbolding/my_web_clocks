// Paint — draws the cellar with a SwiftUI canvas: the stonework once for each floor as a
// picture, then whoever is about, then the dark over the top of it all, and the glow on that.

import SwiftUI

enum Paint {
    /// How much of the cellar shows at once.
    static let size = CGSize(width: 400, height: 250)
    static let flame = Color(red: 1, green: 0.68, blue: 0.28)
    static let water = Color(red: 0.45, green: 0.8, blue: 0.95)
    static let clay = Color(red: 0.75, green: 0.47, blue: 0.25)
    static let gold = Color(red: 0.98, green: 0.82, blue: 0.35)

    static func color(of kind: Foe.Kind) -> Color {
        switch kind {
        case .moth: Color(red: 0.9, green: 0.86, blue: 0.78)
        case .rat: Color(red: 0.6, green: 0.55, blue: 0.6)
        case .shade: Color(red: 0.5, green: 0.45, blue: 0.75)
        case .damp: water
        case .snuffer: clay
        }
    }

    private static func cg(_ p: Point) -> CGPoint { CGPoint(x: p.x, y: p.y) }
    private static func disc(_ p: Point, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
    }

    // MARK: Sprites

    /// Draws a sprite centred on the origin, a dot to a unit.
    static func sprite(_ sprite: Sprite, flipped: Bool = false, in context: GraphicsContext) {
        var c = context
        if flipped { c.scaleBy(x: -1, y: 1) }
        let image = sprite.image
        let w = Double(image.width), h = Double(image.height)
        c.draw(Image(decorative: image, scale: 1).interpolation(.none), in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    }

    private static func put(_ what: Sprite, at p: Point, flipped: Bool = false, white: Bool = false, in context: GraphicsContext) {
        var c = context
        c.translateBy(x: p.x, y: p.y)
        if white { c.addFilter(.brightness(0.6)) }
        sprite(what, flipped: flipped, in: c)
    }

    static func lantern(in c: GraphicsContext) {
        c.fill(Path(CGRect(x: -2, y: -3, width: 4, height: 6)), with: .color(Color(red: 0.2, green: 0.14, blue: 0.16)))
        c.fill(Path(CGRect(x: -1.2, y: -2, width: 2.4, height: 4)), with: .color(Color(red: 1, green: 0.93, blue: 0.6)))
        c.stroke(Path(ellipseIn: CGRect(x: -1.5, y: -5.5, width: 3, height: 3)), with: .color(Color(red: 0.6, green: 0.45, blue: 0.3)), lineWidth: 0.7)
    }

    private static func shadow(at p: Point, _ width: Double, in c: GraphicsContext) {
        c.fill(Path(ellipseIn: CGRect(x: p.x - width / 2, y: p.y - 2, width: width, height: 4)), with: .color(.black.opacity(0.35)))
    }

    private static func fire(at p: Point, _ size: Double, _ clock: Double, in c: GraphicsContext) {
        for (n, color) in [Color(red: 0.95, green: 0.4, blue: 0.15), flame, Color(red: 1, green: 0.95, blue: 0.7)].enumerated() {
            let w = size * (1 - Double(n) * 0.28), h = w * (1.6 + 0.25 * sin(clock * 13 + Double(n) * 2 + p.x))
            let lean = sin(clock * 9 + p.x) * size * 0.12
            var tongue = Path()
            tongue.move(to: CGPoint(x: p.x - w / 2, y: p.y))
            tongue.addQuadCurve(to: CGPoint(x: p.x + lean, y: p.y - h), control: CGPoint(x: p.x - w / 2, y: p.y - h / 2))
            tongue.addQuadCurve(to: CGPoint(x: p.x + w / 2, y: p.y), control: CGPoint(x: p.x + w / 2, y: p.y - h / 2))
            tongue.addQuadCurve(to: CGPoint(x: p.x - w / 2, y: p.y), control: CGPoint(x: p.x, y: p.y + w / 2))
            c.fill(tongue, with: .color(color))
        }
    }

    // MARK: The whole picture

    /// Draws what the hero can see, in a space `size` big.
    static func scene(_ delve: Delve, accent: Color, in context: GraphicsContext) {
        let cellar = delve.cellar, clock = delve.clock, lamp = delve.lamp
        let all = Path(CGRect(origin: .zero, size: size))
        context.fill(all, with: .color(Color(red: 0.03, green: 0.025, blue: 0.06)))

        // The hero in the middle, but never showing past the edge of the map.
        let map = CGSize(width: Double(Grid.across) * Grid.tile, height: Double(Grid.down) * Grid.tile)
        let jolt = delve.shake * delve.shake * 4
        let left = min(max(cellar.hero.x - size.width / 2, 0), map.width - size.width) + sin(clock * 71) * jolt
        let top = min(max(cellar.hero.y - size.height / 2, 0), map.height - size.height) + cos(clock * 83) * jolt
        var c = context
        c.translateBy(x: -left, y: -top)
        let whole = CGRect(origin: .zero, size: map)
        c.draw(Image(decorative: stonework(cellar), scale: 1).interpolation(.none), in: whole)

        if !cellar.last { drawStairs(cellar, clock, in: c) }
        for pot in cellar.pots { put(.pot, at: pot.middle, in: c) }
        if let chest = cellar.chest { put(cellar.chestOpen ? .chestOpen : .chest, at: chest.middle, in: c) }
        for brazier in cellar.braziers {
            put(.brazier, at: brazier.at.middle + Point(x: 0, y: 2), in: c)
            if brazier.lit { fire(at: brazier.at.middle + Point(x: 0, y: -2), cellar.last ? 16 : 10, clock, in: c) }
        }
        for thing in cellar.pickups {
            let hop = abs(sin(min(thing.age, 0.6) / 0.6 * .pi * 2)) * 6 * max(0, 1 - thing.age / 0.6)
            put(thing.kind == .coin ? .coin : thing.kind == .oil ? .oil : .bread,
                at: thing.at + Point(x: 0, y: sin(clock * 4 + thing.at.x) - hop), in: c)
        }
        for foe in cellar.foes.sorted(by: { $0.at.y < $1.at.y }) where lamp.shows(foe.at) && foe.at.y < cellar.hero.y {
            draw(foe, clock, in: c)
        }
        drawHero(cellar, clock, dead: delve.phase == .died, in: c)
        for foe in cellar.foes.sorted(by: { $0.at.y < $1.at.y }) where lamp.shows(foe.at) && foe.at.y >= cellar.hero.y {
            draw(foe, clock, in: c)
        }

        // The dark, a dot to a square, blurred by being stretched.
        var dark = Pixels(Grid.across, Grid.down)
        for i in lamp.glow.indices { dark.darken(i, 1 - lamp.glow[i]) }
        c.draw(Image(decorative: dark.image, scale: 1).interpolation(.high), in: whole)

        drawGlow(cellar, clock, in: c)
        // A shade's eyes show in the dark.
        for foe in cellar.foes where foe.kind == .shade && !lamp.shows(foe.at) && foe.at.distance(to: cellar.hero) < 150 {
            for x in [-2.0, 1] {
                c.fill(Path(CGRect(x: foe.at.x + x, y: foe.at.y - 3, width: 1.5, height: 1.5)), with: .color(Color(red: 1, green: 0.35, blue: 0.25)))
            }
        }
        for shot in cellar.shots {
            if shot.fire {
                fire(at: shot.at + Point(x: 0, y: 3), 7, clock * 2, in: c)
            } else {
                c.fill(disc(shot.at, 3.2), with: .color(water))
                c.fill(disc(shot.at + Point(x: -1, y: -1), 1.1), with: .color(.white))
            }
        }
        for spark in delve.sparks {
            c.fill(Path(CGRect(x: spark.at.x - 1, y: spark.at.y - 1, width: 2, height: 2)),
                   with: .color(spark.color.opacity(1 - spark.age / spark.life)))
        }

        if delve.phase != .title { drawMap(cellar, lamp, big: delve.bigMap, accent: accent, in: context) }
        if cellar.safe > 0.85 && cellar.floor >= 1 && delve.arrived > 1 && cellar.health < cellar.maxHealth {
            context.fill(all, with: .color(.red.opacity((cellar.safe - 0.85) * 0.9)))
        }
        // Coming down the stairs into the dark.
        if delve.arrived < 0.6 && delve.phase != .title { context.fill(all, with: .color(.black.opacity(1 - delve.arrived / 0.6))) }
    }

    private static func drawStairs(_ cellar: Cellar, _ clock: Double, in c: GraphicsContext) {
        let p = cellar.stairs.middle, open = cellar.stairsOpen
        c.fill(Path(CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)), with: .color(Color(red: 0.06, green: 0.05, blue: 0.09)))
        for n in 0..<4 {
            let y = p.y - 7 + Double(n) * 3.7
            c.fill(Path(CGRect(x: p.x - 7, y: y, width: 14, height: 2.4)), with: .color(.white.opacity(0.42 - Double(n) * 0.1)))
        }
        if !open {
            // A grating over it.
            for n in 0..<4 {
                c.fill(Path(CGRect(x: p.x - 6.5 + Double(n) * 3.8, y: p.y - 8, width: 1.6, height: 16)), with: .color(Color(white: 0.5)))
            }
            c.stroke(Path(CGRect(x: p.x - 7.5, y: p.y - 7.5, width: 15, height: 15)), with: .color(Color(white: 0.5)), lineWidth: 1.5)
        } else {
            c.stroke(Path(CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)),
                     with: .color(flame.opacity(0.6 + 0.4 * sin(clock * 4))), lineWidth: 1.2)
        }
    }

    private static func drawHero(_ cellar: Cellar, _ clock: Double, dead: Bool, in context: GraphicsContext) {
        // Blinks while nothing can hurt it.
        if cellar.safe > 0 && !dead && cellar.health < cellar.maxHealth && Int(clock * 14) % 2 == 0 { return }
        let p = cellar.hero, left = cellar.facing.x < -0.1
        shadow(at: p + Point(x: 0, y: 6), 11, in: context)
        var c = context
        c.translateBy(x: p.x, y: p.y - 2 + (cellar.walking && !dead ? -abs(sin(clock * 11)) * 1.3 : 0))
        if dead { c.rotate(by: .degrees(90)) }
        if cellar.dodge > 0 {
            c.opacity = 0.75
            c.scaleBy(x: 1.15, y: 0.8)
        }
        sprite(cellar.walking && Int(clock * 7) % 2 == 0 ? .heroStep : .hero, flipped: left, in: c)
        guard !dead else { return }
        var hand = c
        hand.translateBy(x: left ? 6 : -6, y: 2 - 9 * cellar.glare)
        lantern(in: hand)

        guard cellar.swing > 0 else { return }
        let past = 1 - cellar.swing / Cellar.swingTime
        let from = cellar.facing.angle - 1.15, now = from + 2.3 * past
        var arc = Path()
        arc.addArc(center: .zero, radius: Cellar.reach - 2, startAngle: .radians(from), endAngle: .radians(now), clockwise: false)
        arc.addArc(center: .zero, radius: Cellar.reach - 11, startAngle: .radians(now), endAngle: .radians(from), clockwise: true)
        c.fill(arc, with: .color(.white.opacity(0.45 * (1 - past * 0.6))))
        var blade = Path()
        blade.move(to: cg(.heading(now) * 6))
        blade.addLine(to: cg(.heading(now) * (Cellar.reach - 1)))
        c.stroke(blade, with: .color(cellar.blade > 1 ? Color(red: 0.75, green: 0.95, blue: 1) : Color(white: 0.92)), lineWidth: 2.2)
    }

    private static func draw(_ foe: Foe, _ clock: Double, in context: GraphicsContext) {
        let beat = clock + Double(foe.id) * 0.37, left = foe.heading.x < 0
        var c = context
        var p = foe.at
        // Trembles as it takes aim.
        if foe.mood == .aiming || foe.mood == .spitting { p.x += sin(clock * 60) * 1.2 }
        switch foe.kind {
        case .moth:
            shadow(at: p + Point(x: 0, y: 9), 7, in: c)
            put(Int(beat * 12) % 2 == 0 ? .moth : .mothDown, at: p + Point(x: 0, y: sin(beat * 8) * 2), white: foe.hurt > 0, in: c)
        case .rat:
            shadow(at: p + Point(x: 0, y: 4), 12, in: c)
            put(.rat, at: p + Point(x: 0, y: foe.mood == .charging ? -abs(sin(beat * 25)) * 2 : 0), flipped: left, white: foe.hurt > 0, in: c)
            if foe.mood == .aiming {
                c.fill(Path(CGRect(x: p.x - 1, y: p.y - 15, width: 2, height: 5)), with: .color(.red))
                c.fill(Path(CGRect(x: p.x - 1, y: p.y - 9, width: 2, height: 2)), with: .color(.red))
            }
        case .shade:
            c.opacity = foe.held ? 1 : 0.4
            put(.shade, at: p + Point(x: 0, y: foe.held ? 0 : sin(beat * 3) * 2), white: foe.hurt > 0, in: c)
        case .damp:
            shadow(at: p + Point(x: 0, y: 5), 14, in: c)
            c.translateBy(x: p.x, y: p.y + 5)
            let squash = foe.mood == .aiming ? 0.25 : sin(beat * 4) * 0.07
            c.scaleBy(x: 1 + squash, y: 1 - squash)
            put(.damp, at: Point(x: 0, y: -5), white: foe.hurt > 0, in: c)
        case .snuffer:
            shadow(at: p + Point(x: 0, y: 13), 26, in: c)
            c.translateBy(x: p.x, y: p.y - 4 + sin(beat * 3) * 1.5)
            c.scaleBy(x: 1.5, y: 1.5)
            if foe.mood == .charging { c.rotate(by: .degrees(left ? -14 : 14)) }
            put(.snuffer, at: Point(), white: foe.hurt > 0, in: c)
        }
    }

    /// Warm light laid over the dark: the lantern, the braziers and any fire in the air.
    private static func drawGlow(_ cellar: Cellar, _ clock: Double, in context: GraphicsContext) {
        var c = context
        c.blendMode = .plusLighter
        func glow(_ p: Point, _ r: Double, _ strength: Double) {
            let gradient = Gradient(colors: [flame.opacity(strength), flame.opacity(strength * 0.35), .clear])
            c.fill(disc(p, r), with: .radialGradient(gradient, center: cg(p), startRadius: 0, endRadius: r))
        }
        let flicker = 1 + 0.04 * sin(clock * 11) + 0.03 * sin(clock * 17.3)
        glow(cellar.hero, cellar.light * 0.8 * flicker, 0.16 + 0.2 * cellar.glare)
        for (n, brazier) in cellar.braziers.enumerated() where brazier.lit {
            glow(brazier.at.middle, (cellar.last ? 150 : 75) * (1 + 0.05 * sin(clock * 10 + Double(n) * 2)), 0.4)
        }
        if cellar.stairsOpen { glow(cellar.stairs.middle, 30, 0.4 + 0.15 * sin(clock * 4)) }
        for shot in cellar.shots where shot.fire { glow(shot.at, 34, 0.45) }
    }

    // MARK: The map

    /// The floor as far as it's known, in the corner, or large over the middle.
    private static func drawMap(_ cellar: Cellar, _ lamp: Lamp, big: Bool, accent: Color, in context: GraphicsContext) {
        let dot = big ? 5.0 : 1.25
        let w = Double(Grid.across) * dot, h = Double(Grid.down) * dot
        var c = context
        c.translateBy(x: big ? (size.width - w) / 2 : size.width - w - 8, y: big ? (size.height - h) / 2 + 8 : 26)
        c.fill(Path(roundedRect: CGRect(x: -3, y: -3, width: w + 6, height: h + 6), cornerRadius: 3), with: .color(.black.opacity(big ? 0.75 : 0.4)))
        var floor = Path()
        for y in 0..<Grid.down {
            for x in 0..<Grid.across where cellar.grid.isOpen(Spot(x, y)) && lamp.seen[y * Grid.across + x] {
                floor.addRect(CGRect(x: Double(x) * dot, y: Double(y) * dot, width: dot, height: dot))
            }
        }
        c.fill(floor, with: .color(.white.opacity(0.35)))
        func mark(_ s: Spot, _ color: Color, always: Bool = false) {
            guard always || Grid.index(s).map({ lamp.seen[$0] }) == true else { return }
            let r = big ? 4.0 : 1.7
            c.fill(Path(ellipseIn: CGRect(x: (Double(s.x) + 0.5) * dot - r, y: (Double(s.y) + 0.5) * dot - r, width: 2 * r, height: 2 * r)), with: .color(color))
        }
        for brazier in cellar.braziers { mark(brazier.at, brazier.lit ? flame : Color(white: 0.75)) }
        if let chest = cellar.chest, !cellar.chestOpen { mark(chest, clay) }
        // Once they open you're told where the stairs are.
        if !cellar.last { mark(cellar.stairs, cellar.stairsOpen ? .green : Color(red: 0.5, green: 0.6, blue: 0.9), always: cellar.stairsOpen) }
        mark(Spot(cellar.hero), accent, always: true)
    }

    // MARK: Stone

    private static var laid: (grid: [Bool], floor: Int, image: CGImage)?

    /// The floor and walls, drawn dot by dot the first time each floor is seen.
    private static func stonework(_ cellar: Cellar) -> CGImage {
        if let laid, laid.floor == cellar.floor, laid.grid == cellar.grid.open { return laid.image }
        // Flagstones and brick for each floor, warmer, then greener, colder, and ashen.
        let stones: [(UInt32, UInt32)] = [(0x6e5a4c, 0x8a6a54), (0x55614e, 0x66785c), (0x4c5870, 0x5f7090), (0x5f4d70, 0x7a6090), (0x6a4844, 0x8c5048)]
        let (flag, brick) = stones[min(cellar.floor, stones.count) - 1]
        let t = Int(Grid.tile)
        var pixels = Pixels(Grid.across * t, Grid.down * t)
        func noise(_ x: Int, _ y: Int) -> Double {
            var dice = Dice(state: UInt64(truncatingIfNeeded: x &* 73856093 ^ y &* 19349663 ^ cellar.floor &* 83492791))
            return Double(dice.next() % 1000) / 1000
        }
        for sy in 0..<Grid.down {
            for sx in 0..<Grid.across {
                let open = cellar.grid.isOpen(Spot(sx, sy))
                let face = !open && cellar.grid.isOpen(Spot(sx, sy + 1))
                let edge = !open && Spot(sx, sy).beside.contains { cellar.grid.isOpen($0) }
                let tone = 0.88 + 0.2 * noise(sx, sy), worn = noise(sx + 900, sy) < 0.12
                for y in 0..<t {
                    for x in 0..<t {
                        let grain = 0.94 + 0.12 * noise(sx * t + x, sy * t + y)
                        let dot = (sx * t + x, sy * t + y)
                        if open {
                            var shade = tone * grain
                            if x == 0 || y == 0 { shade *= 0.72 } else if x == 1 || y == 1 { shade *= 1.1 }
                            // A crack across some of the flags.
                            if worn && x == 3 + (y * 5 / 8 + Int(noise(sx, y / 3) * 3)) % 12 { shade *= 0.65 }
                            if !cellar.grid.isOpen(Spot(sx, sy - 1)) && y < 5 { shade *= 0.6 + Double(y) * 0.08 }
                            pixels.set(dot.0, dot.1, flag, shade: shade)
                        } else if face {
                            let row = y / 4, along = x + (row % 2 == 0 ? 0 : 4)
                            let mortar = y % 4 == 3 || along % 8 == 7
                            pixels.set(dot.0, dot.1, brick, shade: (mortar ? 0.6 : 1.12) * grain * (y < 2 ? 1.3 : 1))
                        } else {
                            pixels.set(dot.0, dot.1, brick, shade: (edge ? 0.42 : 0.22) * grain)
                        }
                    }
                }
            }
        }
        let image = pixels.image
        laid = (cellar.grid.open, cellar.floor, image)
        return image
    }
}

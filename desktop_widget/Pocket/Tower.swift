// Tower — Topping Out: drop each floor square on the last. What hangs over is cut off.

import Foundation

final class Tower: Toy {
    struct Floor { var middle: Double, wide: Double, ink: Int, perfect = false }
    /// A piece on its way down to the street.
    struct Rubble { var middle: Double, y: Double, wide: Double, going: Point, ink: Int }
    static let tall = 11.0

    private(set) var floors: [Floor] = [Floor(middle: 120, wide: 70, ink: 0)]
    private var rubble: [Rubble] = []
    /// Where the crane has the next floor, which way it's going, and how far it has dropped.
    private var hook = 30.0, way = 1.0
    private var fallen: Double?
    private var wait = 0.0, streak = 0, eye = 0.0
    private var glow = 0.0
    /// How far out a fair player's timing is, for the bot.
    private var slip = 0.0
    private static let drop = 26.0

    override var note: String { streak > 1 ? "\(streak) PERFECT" : "" }

    private var wide: Double { floors.last!.wide }
    private var pace: Double { min(205, 88 + Double(floors.count) * 1.7) }

    override func move(_ held: Held) {
        let dt = Toy.step
        glow = max(0, glow - dt * 3)
        for i in rubble.indices {
            rubble[i].going.y += 420 * dt
            rubble[i].middle += rubble[i].going.x * dt
            rubble[i].y -= rubble[i].going.y * dt
        }
        rubble.removeAll { $0.y < eye - 60 }
        eye += (Double(floors.count) * Tower.tall - eye) * min(1, 8 * dt)
        if wait > 0 { return wait -= dt }

        if let far = fallen {
            fallen = far + 420 * dt
            if fallen! >= Tower.drop { land() }
            return
        }
        hook += way * pace * dt
        if hook > 208 { (hook, way) = (208, -1) }
        if hook < 32 { (hook, way) = (32, 1) }
        if pressed {
            fallen = 0
            cues.append(.drop)
        }
    }

    private func land() {
        fallen = nil
        let under = floors.last!, off = hook - under.middle, ink = floors.count % 6, top = Double(floors.count) * Tower.tall
        defer {
            // The next one comes in from alternate sides.
            way = floors.count % 2 == 0 ? 1 : -1
            hook = way > 0 ? 32 : 208
            slip = dice.roll(-1...1) * dice.roll(0...1)
            score = floors.count - 1
        }
        if abs(off) <= 2.5 {
            // Square on: it counts as two floors, and a run of them wins back some width.
            streak += 1
            let grown = streak >= 3 ? min(70, under.wide + 5) : under.wide
            floors.append(Floor(middle: under.middle, wide: grown, ink: ink, perfect: true))
            floors.append(Floor(middle: under.middle, wide: grown, ink: ink, perfect: true))
            glow = 1
            cues.append(.chime(min(9, streak - 1)))
            cues.append(.place)
            shouts = []
            shout("PERFECT", Point(x: under.middle, y: -top - 20), Hue.yellow)
            for side in [-0.5, 0.5] { burst(Point(x: under.middle + side * grown, y: -top), 8, 70, [Hue.yellow, Hue.white], life: 0.4) }
        } else if abs(off) < under.wide - 3 {
            streak = 0
            let left = under.wide - abs(off)
            floors.append(Floor(middle: under.middle + off / 2, wide: left, ink: ink))
            let edge = off > 0 ? 1.0 : -1.0
            rubble.append(Rubble(middle: under.middle + off / 2 + edge * (left + abs(off)) / 2, y: top, wide: abs(off),
                                 going: Point(x: edge * 30, y: -20), ink: ink))
            cues.append(.place)
            burst(Point(x: under.middle + edge * under.wide / 2, y: -top), 6, 50, [Hue.white, Hue.silver], life: 0.4)
        } else {
            // A clean miss brings down the top three floors, or as many as it takes to find
            // one wide enough to build on.
            streak = 0
            rubble.append(Rubble(middle: hook, y: top, wide: under.wide, going: Point(x: way * 40), ink: ink))
            var lost = 0
            while floors.count > 1, lost < 3 || floors.last!.wide < 22 {
                let floor = floors.removeLast()
                rubble.append(Rubble(middle: floor.middle, y: Double(floors.count) * Tower.tall, wide: floor.wide,
                                     going: Point(x: (off > 0 ? 1 : -1) * dice.roll(20...80), y: dice.roll(-90...0)), ink: floor.ink))
                lost += 1
            }
            wait = 0.7
            shake = 6
            cues.append(.topple)
            shout("-\(lost)", Point(x: under.middle, y: -top - 10), Hue.red)
        }
    }

    override func bot() -> Held {
        guard fallen == nil, wait <= 0 else { return Held() }
        // It drops when the floor comes over the last one, give or take.
        let off = (hook - floors.last!.middle) * way - slip * pace * 0.055
        return Held(button: off > -1.2 && off < 6)
    }

    // MARK: Drawing

    private static let walls: [Ink] = [Hue.red, Hue.orange, Hue.yellow, Hue.green, Hue.sky, 0xFFB56CC8]

    /// The sky's colour at a height, from morning at the street up to night.
    private static func sky(_ y: Double) -> Ink {
        let stops: [(Double, Ink)] = [(0, 0xFFFFD9A0), (150, 0xFFF6B48E), (330, 0xFF7CC4F0), (620, 0xFF3F7FDC),
                                      (850, 0xFF29366F), (1050, 0xFF1A1C2C), (99999, 0xFF101220)]
        for i in 1..<stops.count where y < stops[i].0 {
            let (a, b) = (stops[i - 1], stops[i])
            return mix(a.1, b.1, Int((y - a.0) / (b.0 - a.0) * 256))
        }
        return stops.last!.1
    }

    override func draw(on screen: Screen) {
        // The height at the bottom row of the picture; the top of the tower stays put.
        let base = max(-14, eye - 58), foot = Screen.height
        for y in stride(from: 0, to: Screen.height, by: 4) { screen.box(0, y, Screen.width, 4, Tower.sky(max(0, base + Double(foot - y)))) }
        func high(_ y: Double) -> Double { Double(foot) - (y - base) }
        for i in 0..<70 {
            let y = high(700 + Double(i) * 14 + (base - 700) * 0.4)
            screen.plot(Int(grain(i, 3) * 240), Int(y), Hue.white, .veil(Int((base - 550) / 1.2)))
        }
        for i in 0..<34 {
            // Clouds, drifting, nearer ones faster.
            let h = 130 + Double(i) * 27, y = high(h + (base - h) * 0.45), size = 6 + grain(i, 4) * 8
            guard y > -20, y < 180, h < 900 else { continue }
            let x = (grain(i, 5) * 300 + time * (3 + size / 2)).truncatingRemainder(dividingBy: 300) - 30
            let ink = mix(Tower.sky(max(0, base + Double(foot) - y)), Hue.white, 170)
            for (dx, r) in [(-1.3, 0.6), (0, 1), (1.2, 0.7)] { screen.disc(Point(x: x + dx * size, y: y - r * size * 0.3), size * r, ink) }
        }
        // The town behind, sinking away.
        for i in 0..<13 {
            let h = 24 + grain(i, 6) * 50, y = high(0) + base * 0.25
            let top = Int(y - h)
            screen.box(i * 20 - 6, top, 20, 200, i % 2 == 0 ? 0xFFC98B7C : 0xFFB87A78)
            for wy in 0..<6 { for wx in 0..<3 { screen.box(i * 20 - 3 + wx * 5, top + 4 + wy * 9, 2, 4, 0xFFE8B08E) } }
        }
        screen.box(0, Int(high(0)), Screen.width, 40, Hue.coal)
        screen.box(0, Int(high(0)), Screen.width, 2, Hue.slate)

        for (i, floor) in floors.enumerated() {
            let y = high(Double(i + 1) * Tower.tall)
            guard y < 170 else { continue }
            block(floor.middle, y, floor.wide, floor.ink, seed: i, screen)
        }
        for bit in rubble { block(bit.middle, high(bit.y + Tower.tall), bit.wide, bit.ink, seed: 3, screen) }
        let top = high(Double(floors.count) * Tower.tall), under = floors.last!
        if glow > 0 {
            for floor in floors.suffix(2).enumerated() {
                screen.box(Int(under.middle - under.wide / 2), Int(top) + floor.offset * 11, Int(under.wide), 11, Hue.white, .veil(Int(glow * 200)))
            }
        }
        if wait <= 0 {
            let y = top - Tower.drop - Tower.tall + (fallen ?? 0), hang = Int(top - Tower.drop - Tower.tall)
            // The crane's trolley and its cable.
            screen.box(0, Screen.strip + 4, Screen.width, 3, Hue.black)
            for x in stride(from: 0, to: Screen.width, by: 8) { screen.box(x, Screen.strip + 1, 1, 4, Hue.black) }
            screen.box(0, Screen.strip, Screen.width, 1, Hue.black)
            screen.box(Int(hook) - 6, Screen.strip + 3, 13, 5, Hue.yellow)
            screen.box(Int(hook), Screen.strip + 8, 1, max(0, hang - Screen.strip - 14), Hue.slate)
            screen.box(Int(hook) - 2, hang - 7, 5, 4, Hue.yellow)
            if fallen == nil {
                screen.line(Point(x: hook, y: Double(hang) - 4), Point(x: hook - wide / 2 + 2, y: Double(hang)), Hue.slate)
                screen.line(Point(x: hook, y: Double(hang) - 4), Point(x: hook + wide / 2 - 2, y: Double(hang)), Hue.slate)
            }
            block(hook, y, wide, floors.count % 6, seed: floors.count, screen)
        }
        trimmings(Point(y: -(base + Double(foot))), on: screen)
    }

    private func block(_ middle: Double, _ y: Double, _ wide: Double, _ ink: Int, seed: Int, _ screen: Screen) {
        let left = Int((middle - wide / 2).rounded()), w = max(1, Int(wide.rounded())), top = Int(y.rounded()), wall = Tower.walls[ink]
        screen.box(left, top, w, 11, Hue.black)
        guard w > 2 else { return }
        screen.box(left + 1, top, w - 2, 10, wall)
        screen.box(left + 1, top, w - 2, 1, mix(wall, 0xFFFFFFFF, 130))
        screen.box(left + 1, top + 9, w - 2, 1, mix(wall, Hue.black, 90))
        let count = (w - 4) / 8, from = left + (w - count * 8) / 2 + 1
        for i in 0..<max(0, count) {
            let lit = grain(seed * 31 + i, 8) < 0.45
            screen.box(from + i * 8, top + 3, 5, 5, Hue.black)
            screen.box(from + i * 8 + 1, top + 3, 4, 4, lit ? 0xFFFFF0B0 : Hue.navy)
        }
    }
}

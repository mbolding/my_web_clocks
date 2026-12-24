// Lamps — Lamplighter: swing from street lamp to street lamp. A lamp lights as you swing through
// under it, so a quick tap does nothing, and each in a run pays one more than the last.

import Foundation

final class Lamps: Toy {
    struct Lamp { var at: Point, lit = false, missed = false }
    static let reach = 90.0, street = 148.0

    private(set) var lamps: [Lamp] = []
    private var at = Point(x: 20, y: 70), going = Point(x: 120, y: -60)
    /// The lamp being swung from, and how much rope is out.
    private var on: Int?, rope = 0.0
    /// The last lamp let go of, by its number from the start: each gives one swing.
    private var spent: Int?
    private var bonus = 0, streak = 0
    private var eye = 0.0
    private var scarf: [Point] = []
    private var dropped = 0   // lamps taken off the front of the list, so a lamp keeps its look

    override init(seed: UInt64) {
        super.init(seed: seed)
        lamps = [Lamp(at: Point(x: 70, y: 40))]
        plant()
    }

    override var note: String { streak > 1 ? "\(streak) IN A ROW" : "" }

    private func plant() {
        while lamps.last!.at.x < at.x + 400 {
            let last = lamps.last!.at, far = min(1, last.x / 9000)
            lamps.append(Lamp(at: Point(x: last.x + dice.roll((58 + 14 * far)...(80 + 22 * far)), y: dice.roll(32...68))))
        }
        while lamps[1].at.x < at.x - 200, on != 0 {
            lamps.removeFirst()
            dropped += 1
            on = on.map { $0 - 1 }
        }
    }

    /// Whether letting go now would throw the lamplighter on: well past the lamp and rising.
    private var ripe: Bool {
        guard let on else { return false }
        let way = at - lamps[on].at
        return way.x > rope * 0.45 && going.y < 0 && going.x > 20
    }

    /// The lamp the rope would catch from here: one above, and up ahead to swing under.
    private var target: Int? {
        let aim = at + Point(x: 42, y: -40)
        return lamps.indices.filter { i in
            let way = lamps[i].at - at
            return i + dropped != spent && way.y < -8 && way.x > 6 && way.length < Lamps.reach
        }.min { (lamps[$0].at - aim).length < (lamps[$1].at - aim).length }
    }

    override func move(_ held: Held) {
        let dt = Toy.step
        if let lamp = on, !held.button { letGo(lamp) }
        if on == nil, held.button, let lamp = target { hook(lamp) }

        going.y += 240 * dt
        if let lamp = on {
            // Leaning along the swing, and winding the rope in or out.
            let out = (at - lamps[lamp].at).unit, along = Point(x: out.y, y: -out.x)
            going += along * (Double(held.x) * 130 * dt)
            rope = max(24, min(Lamps.reach, rope + (Double(held.y) * 60 - 16) * dt))
        } else {
            going.x += Double(held.x) * 60 * dt
        }
        if going.length > 225 { going = going.unit * 225 }
        at += going * dt
        if let lamp = on {
            let hub = lamps[lamp].at, out = at - hub
            if out.length > rope {
                let way = out.unit, pull = going.x * way.x + going.y * way.y
                at = hub + way * rope
                if pull > 0 { going += way * -pull }
            }
            if !lamps[lamp].lit, at.x > hub.x + 3 { light(lamp) }
        }
        if at.y > Lamps.street - 7 {
            // The street: a hard bounce, slower, and the run is over.
            at.y = Lamps.street - 7
            going = Point(x: max(50, going.x * 0.45), y: -205)
            (on, spent, streak) = (nil, nil, 0)
            shake = 3
            cues.append(.bounce)
            burst(at + Point(y: 6), 14, 80, [Hue.silver, Hue.slate, Hue.white], life: 0.5)
        }
        if at.y < 22 { at.y = 22; going.y = max(0, going.y) }
        if at.x < 8 { (at.x, going.x) = (8, abs(going.x)) }

        if Int(time * 120) % 3 == 0 {
            scarf.insert(at + Point(x: -1, y: -2), at: 0)
            if scarf.count > 9 { scarf.removeLast() }
        }
        let want = max(0, at.x - 78 + going.x * 0.08)
        eye += (want - eye) * min(1, 6 * dt)
        for i in lamps.indices where !lamps[i].lit && !lamps[i].missed && i != on && at.x > lamps[i].at.x + 12 {
            lamps[i].missed = true
            if streak > 1 {
                cues.append(.miss)
                shout("MISSED", lamps[i].at + Point(y: -8), Hue.red)
            }
            // A miss halves the run; only the street ends it.
            streak /= 2
        }
        score = bonus
        plant()
    }

    private func hook(_ lamp: Int) {
        on = lamp
        rope = (at - lamps[lamp].at).length
        cues.append(.hook)
    }

    private func light(_ lamp: Int) {
        lamps[lamp].lit = true
        streak += 1
        // Each pays one more than the last, until the street ends the run.
        let pay = min(10, streak)
        bonus += pay
        cues.append(.chime(min(9, streak - 1)))
        shout("+\(pay)", lamps[lamp].at + Point(y: -8))
        burst(lamps[lamp].at, 12, 70, [Hue.yellow, Hue.orange, Hue.white], life: 0.5, heavy: 40)
    }

    private func letGo(_ lamp: Int) {
        // Let go of well, the rope gives a good push; let go of badly, it only drags.
        if ripe {
            going = going * 1.12 + Point(x: 12, y: -30)
            cues.append(.letGo)
            burst(at, 8, 60, [Hue.lime, Hue.white], life: 0.35, heavy: 0)
        } else {
            going = going * 0.9
        }
        (on, spent) = (nil, lamp + dropped)
    }

    override func bot() -> Held {
        var held = Held(x: 1)
        if let lamp = on {
            // Let go on the way up, once the rope is green.
            held.button = !ripe && !(at.x > lamps[lamp].at.x + rope * 0.3 && going.x < 10)
        } else if let lamp = target {
            held.button = going.y > 0 || at.y > 90 || lamps[lamp].at.x < at.x + 30
        }
        return held
    }

    // MARK: Drawing

    private static let body = Sprite("""
    ...kkkk...
    ...kkkk...
    .kkkkkkkk.
    ...ffff...
    ...ffkf...
    ..rrrrr...
    ..nnnnnn..
    .nnnyynnn.
    .f.nnnn.f.
    ...nnnn...
    ...n..n...
    ..kk..kk..
    """)
    private static let swinging = Sprite("""
    ...kkkk..f
    ...kkkk.nn
    .kkkkkkkkn
    ...ffffnn.
    ...ffkfn..
    ..rrrrr...
    ..nnnnnn..
    .nnnyynn..
    f..nnnn...
    ..nnnn....
    .nn..nn...
    kk....kk..
    """)

    override func draw(on screen: Screen) {
        let left = Int(eye.rounded())
        // Dusk going down into the lights of the town.
        let bands: [Ink] = [0xFF1A1C2C, 0xFF1F2238, 0xFF252A4A, 0xFF29366F, 0xFF3A3A78, 0xFF5D3A78]
        for y in 0..<Screen.height { screen.row(y, 0, Screen.width, bands[min(5, y / 24)]) }
        for i in 0..<40 {
            let x = Int(grain(i, 1) * 260) - (left / 30) % 260
            screen.plot((x + 520) % 260, Int(grain(i, 2) * 80), grain(i, Int(time * 2)) > 0.1 ? Hue.silver : Hue.white)
        }
        screen.disc(Point(x: 196 - Double(left % 6000) / 60, y: 36), 13, Hue.yellow)
        screen.disc(Point(x: 191 - Double(left % 6000) / 60, y: 33), 11, bands[1])
        houses(left / 6, 40, 34, 0xFF232847, 0xFF3B4376, 3, screen)
        houses(left / 3, 28, 30, 0xFF1E2140, 0xFF8A6A50, 4, screen)
        houses(left * 2 / 3, 14, 36, 0xFF171930, 0xFFD9A45A, 5, screen)

        screen.box(0, Int(Lamps.street), Screen.width, 12, Hue.coal)
        screen.row(Int(Lamps.street), 0, Screen.width, Hue.slate)
        for i in 0..<18 {
            let x = i * 16 - left % 16
            screen.box(x, Int(Lamps.street) + 4, 14, 3, 0xFF3D4766)
            screen.box(x + 7, Int(Lamps.street) + 8, 14, 3, 0xFF3D4766)
        }
        let next = on == nil ? target : nil
        for (i, lamp) in lamps.enumerated() {
            let p = Point(x: lamp.at.x - Double(left), y: lamp.at.y)
            guard p.x > -40, p.x < 280 else { continue }
            post(lamp, p, ready: i == next, screen)
        }
        let p = Point(x: at.x - Double(left), y: at.y)
        if let on {
            let hub = lamps[on].at - Point(x: Double(left))
            screen.line(hub + Point(y: 3), p + Point(x: 4, y: -6), ripe ? Hue.lime : Hue.yellow)
            if ripe { screen.line(hub + Point(x: 1, y: 3), p + Point(x: 5, y: -6), Hue.lime) }
        }
        // The scarf, trailing where the neck has been.
        for i in 1..<max(1, scarf.count) {
            let a = scarf[i - 1] - Point(x: Double(left)), b = scarf[i] - Point(x: Double(left))
            for off in 0...(i < 5 ? 1 : 0) {
                screen.line(a + Point(y: Double(off + i / 3)), b + Point(y: Double(off + i / 3) + sin(time * 20 + Double(i))), Hue.red)
            }
        }
        let pose = on != nil ? Lamps.swinging : Lamps.body
        screen.draw(going.x < -30 ? pose.mirrored : pose, p)
        // For the first few lamps, says when.
        if bonus < 6 {
            let say = ripe ? "LET GO" : on == nil && target != nil && going.y > 0 ? "HOLD" : ""
            screen.write(say, Int(p.x) - Screen.wide(say) / 2, Int(p.y) + 12, ripe ? Hue.lime : Hue.ice)
        }
        trimmings(Point(x: Double(left)), on: screen)
    }

    private func houses(_ left: Int, _ low: Int, _ tall: Int, _ wall: Ink, _ light: Ink, _ row: Int, _ screen: Screen) {
        for i in (left / 26 - 1)...((left + Screen.width) / 26 + 1) {
            let high = low + Int(grain(i, row) * Double(tall)), x = i * 26 - left, top = Int(Lamps.street) - high
            screen.box(x, top, 26, high, wall)
            switch Int(grain(i, row + 10) * 4) {
            case 0: for step in 0..<9 { screen.row(top - 9 + step, x + 13 - step - 4, x + 13 + step + 4, wall) }
            case 1: screen.box(x + 5, top - 6, 5, 6, wall)
            case 2: screen.box(x + 12, top - 13, 1, 13, wall); screen.box(x + 8, top - 4, 9, 4, wall)
            default: break
            }
            for wy in 0..<(high / 9) {
                for wx in 0..<3 where grain(i * 7 + wx, wy * 5 + row) < 0.3 { screen.box(x + 4 + wx * 7, top + 4 + wy * 9, 3, 4, light) }
            }
        }
    }

    private func post(_ lamp: Lamp, _ p: Point, ready: Bool, _ screen: Screen) {
        let x = Int(p.x.rounded()), y = Int(p.y.rounded())
        if lamp.lit {
            let flick = sin(time * 9 + lamp.at.x) * 1.5
            screen.disc(p, 26 + flick, 0xFF1C1408, .light)
            screen.disc(p, 18 + flick, 0xFF2C2010, .light)
            screen.disc(p, 11 + flick, 0xFF402C14, .light)
        }
        screen.box(x - 1, y + 5, 3, Int(Lamps.street) - y - 5, Hue.black)
        screen.box(x, y + 5, 1, Int(Lamps.street) - y - 5, Hue.slate)
        screen.box(x - 3, Int(Lamps.street) - 8, 7, 8, Hue.black)
        screen.box(x - 6, y + 12, 13, 1, Hue.slate)
        screen.box(x - 5, y - 6, 11, 2, Hue.black)
        screen.box(x - 2, y - 8, 5, 2, Hue.black)
        screen.box(x - 4, y - 4, 9, 9, Hue.black)
        screen.box(x - 3, y - 4, 7, 8, lamp.lit ? Hue.yellow : Hue.coal)
        screen.box(x - 1, y - 2, 3, 5, lamp.lit ? Hue.white : Hue.slate)
        if ready { screen.ring(p, 11 + sin(time * 14), lamp.lit ? Hue.slate : Hue.ice, .solid) }
    }
}

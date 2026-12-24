// Slope — Fall Line: ski down as far as you can in a minute, through as many gates as you can.

import Foundation

final class Slope: Toy {
    struct Gate { var at: Point, half: Double, state = 0 }   // 0 to come, 1 through it, 2 missed
    enum Kind { case tree, rock, log, ramp }
    struct Thing { var kind: Kind, at: Point, hit = false }

    private(set) var at = Point(x: 120, y: 0)
    private(set) var gates: [Gate] = []
    private(set) var things: [Thing] = []
    /// Which way the skis point, in radians from straight down.
    private var heading = 0.0
    private var speed = 40.0
    private var height = 0.0, rise = 0.0
    /// Time left lying in the snow, and the moment after when nothing can be hit.
    private var down = 0.0, safe = 0.0
    private var streak = 0, bonus = 0, flips = 0.0
    private var tucked = false
    private var tracks: [(Point, Bool)] = []
    private var laid = 120.0

    override init(seed: UInt64) {
        super.init(seed: seed)
        gates = [Gate(at: Point(x: 120, y: 120), half: 20)]
        layCourse()
    }

    override var note: String { streak > 1 ? "\(streak) IN A ROW" : "" }

    /// Lays gates and what stands between them, well past the bottom of the picture.
    private func layCourse() {
        while laid < at.y + 400 {
            let last = gates.last!.at, far = min(1, laid / 7000)
            let gap = dice.roll(92...112), swing = 40 + 45 * far
            var x = last.x + dice.roll(-swing...swing)
            if x < 42 || x > 198 { x = 2 * last.x - x }
            let next = Point(x: max(42, min(198, x)), y: last.y + gap)
            gates.append(Gate(at: next, half: 20 - 5 * far))
            let way = next - last
            // Now and then something to jump, right across the way.
            let odds = dice.roll(0...1)
            if laid > 300, odds < 0.2 { things.append(Thing(kind: .log, at: last + way * 0.55)) }
            else if laid > 300, odds < 0.3 { things.append(Thing(kind: .ramp, at: last + way * 0.4)) }
            // Trees and rocks keep off the straight line from gate to gate.
            for _ in 0..<(3 + Int(5 * far)) {
                let y = dice.roll(0.05...0.95), spot = Point(x: dice.roll(18...222), y: last.y + gap * y)
                let line = last.x + way.x * y
                guard abs(spot.x - line) > 24, !things.contains(where: { ($0.at - spot).length < 15 }) else { continue }
                things.append(Thing(kind: dice.chance(0.72) ? .tree : .rock, at: spot))
            }
            laid = next.y
        }
        things.removeAll { $0.at.y < at.y - 80 }
        gates.removeAll { $0.at.y < at.y - 80 }
        things.sort { $0.at.y < $1.at.y }
    }

    override func move(_ held: Held) {
        let dt = Toy.step
        safe = max(0, safe - dt)
        if down > 0 {
            down -= dt
            at.y += speed * dt
            speed *= 1 - 5 * dt
            if down <= 0 { (safe, speed, heading) = (1, 30, 0) }
            return
        }
        let flying = height > 0 || rise > 0
        tucked = held.y > 0
        if !flying {
            if held.x != 0 { heading += Double(held.x) * (tucked ? 2.6 : 4.2) * dt } else { heading -= heading * min(1, 5 * dt) }
            heading = max(-1.1, min(1.1, heading))
            let top = held.y < 0 ? 55 : tucked ? 178 : 132.0
            speed += (top * max(0.35, cos(heading)) - speed) * (held.y < 0 ? 3 : 1.5) * dt
            if abs(heading) > 0.7, speed > 80, Int(time * 60) % 3 == 0 {
                burst(at + Point(x: -8 * heading, y: 5), 1, 40, [Hue.white, Hue.silver], life: 0.3, heavy: 0)
            }
        }
        let before = at.y
        at += Point(x: sin(heading), y: cos(heading)) * speed * dt
        if at.x < 14 || at.x > 226 { (at.x, heading) = (max(14, min(226, at.x)), 0) }

        if pressed, !flying { leap(88) }
        if flying {
            height += rise * dt
            rise -= 250 * dt
            if height <= 0 {
                (height, rise) = (0, 0)
                cues.append(.land)
                burst(at + Point(y: 5), 10, 50, [Hue.white, Hue.silver], life: 0.35, heavy: 60)
            }
        }
        if Int(at.y / 3) != Int(before / 3) {
            tracks.append((at, height > 0))
            if tracks.count > 40 { tracks.removeFirst() }
        }
        for i in gates.indices where before < gates[i].at.y && at.y >= gates[i].at.y { pass(i) }
        for i in things.indices where !things[i].hit && abs(things[i].at.y - at.y) < 8 { meet(i) }
        score = Int(at.y / 10) + bonus
        layCourse()
    }

    private func leap(_ how: Double) {
        rise = how
        cues.append(.jump)
    }

    private func pass(_ i: Int) {
        if abs(at.x - gates[i].at.x) <= gates[i].half + 2 {
            gates[i].state = 1
            streak += 1
            let pay = min(10, streak)
            bonus += pay
            cues.append(.chime(min(9, streak - 1)))
            shout("+\(pay)", at + Point(y: -8))
        } else {
            gates[i].state = 2
            if streak > 1 { cues.append(.miss) }
            streak = 0
        }
    }

    private func meet(_ i: Int) {
        let thing = things[i], dx = abs(thing.at.x - at.x), dy = thing.at.y - at.y
        switch thing.kind {
        case .ramp:
            guard dx < 14, abs(dy) < 5, height <= 0, rise <= 0 else { return }
            things[i].hit = true
            leap(150)
            bonus += 5
            shout("AIR +5", at + Point(y: -8), Hue.sky)
            return
        case .tree: guard dx < 7, abs(dy) < 5, height < 24 else { return }
        case .rock: guard dx < 8, abs(dy) < 5, height < 5 else { return }
        case .log: guard dx < 22, abs(dy) < 4, height < 4 else { return }
        }
        guard safe <= 0 else { return }
        things[i].hit = true
        (down, height, rise, streak) = (1.1, 0, 0, 0)
        shake = 5
        cues.append(.crash)
        burst(at, 30, 110, [Hue.white, Hue.silver, Hue.red], life: 0.8, heavy: 120)
    }

    override func bot() -> Held {
        var held = Held()
        guard down <= 0, let gate = gates.first(where: { $0.at.y > at.y + 6 }) else { return held }
        var want = atan2(gate.at.x - at.x, max(20, gate.at.y - at.y))
        for thing in things where !thing.hit && thing.at.y > at.y - 4 && thing.at.y < at.y + 50 {
            let ahead = thing.at.y - at.y, side = thing.at.x - (at.x + tan(heading) * max(0, ahead))
            switch thing.kind {
            case .log: if abs(side) < 26, ahead < 34 { held.button = true }
            case .rock, .tree: if abs(side) < 13 { want += (side > 0 ? -1 : 1) * 0.9 }
            case .ramp: break
            }
        }
        if abs(want - heading) > 0.12 { held.x = want > heading ? 1 : -1 }
        if abs(want) < 0.35 { held.y = 1 }
        return held
    }

    // MARK: Drawing

    private static let tree = Sprite("""
    ......kk......
    .....kttk.....
    .....kgtk.....
    ....kggttk....
    ....kgwttk....
    ...kwwgtttk...
    ...kggttttk...
    ..kkgggttkkk..
    ...kggwttttk..
    ..kgwwggttttk.
    ..kggggtttttk.
    .kkkgggttttkkk
    ..kgggwwtttttk
    .kgwwggggttttk
    kggggggtttttttk
    .kkkkkkkkkkkkk.
    .....kMMk.....
    .....kMMk.....
    """)
    private static let rock = Sprite("""
    ....kkkkk....
    ..kkwwweek...
    .kwwweeeddk..
    .kweeeedddkk.
    kweeeeddddcck
    keeeddddcccck
    .kkkkkkkkkkk.
    """)
    private static let straight = Sprite("""
    ....yyyy....
    ...yyyyyy...
    ...kffffk...
    ....ffff....
    ..rrrrrrrr..
    .rr.rrrr.rr.
    .f..rrrr..f.
    k...nnnn...k
    k...n..n...k
    ....nn.nn...
    ....kk.kk...
    ....kk.kk...
    ....kk.kk...
    ....k...k...
    """)
    private static let tuck = Sprite("""
    ............
    ............
    ............
    ....yyyy....
    ...yyyyyy...
    ...kffffk...
    ..rrrrrrrr..
    .krrrrrrrrk.
    .kfrrrrrrfk.
    k..nnnnnn..k
    ....nn.nn...
    ....kk.kk...
    ....kk.kk...
    ....k...k...
    """)
    private static let turning = Sprite("""
    .....yyyy...
    ....yyyyyy..
    ....kffffk..
    .....ffff...
    ...rrrrrrr..
    ..rrrrrr.rr.
    .f..rrrr..f.
    k..nnnn....k
    ..nnnn......
    ..nn.nn.....
    kkk.nn......
    ..kkk.k.....
    ....kkkk....
    ......kkk...
    """)
    private static let leaping = Sprite("""
    f...yyyy...f
    rr.yyyyyy.rr
    .rrkffffkrr.
    ..rrffffrr..
    ...rrrrrr...
    ....rrrr....
    ....rrrr....
    ....nnnn....
    ...nnnnnn...
    ..nn....nn..
    .kk......kk.
    .kk......kk.
    ..kk....kk..
    ............
    """)
    private static let fallen = Sprite("""
    .k........k...
    ..k..yy..k....
    ...kyyyyk.....
    f..kffffk..f..
    .rrrffffrrr...
    ...rrrrrr..k..
    ..nnrrrr..k...
    .nn.nnnn.k....
    kk...nnnk.....
    .kk....nn.....
    ..kk..........
    """)

    override func draw(on screen: Screen) {
        let ahead = 52.0, corner = Point(y: at.y - ahead)
        let top = Int(corner.y.rounded())
        for y in 0..<Screen.height {
            let line = y + top, bank = (line / 64) & 1 == 0
            screen.row(y, 0, Screen.width, bank ? 0xFFEEF4FA : 0xFFE4EDF6)
        }
        // Soft hummocks in the snow.
        for cell in (top / 20 - 1)...((top + Screen.height) / 20 + 1) {
            for n in 0..<3 {
                let x = Int(grain(cell, n) * 240), y = cell * 20 + Int(grain(cell, n + 9) * 20) - top, w = 5 + Int(grain(cell, n + 20) * 12)
                screen.row(y, x, x + w, 0xFFCFDDEB)
                screen.row(y + 1, x + 2, x + w - 3, 0xFFDBE6F1)
            }
        }
        for (spot, air) in tracks where !air {
            let y = Int(spot.y.rounded()) + 6 - top
            for off in [-3, 2] { screen.box(Int(spot.x) + off, y, 2, 3, 0xFFB9CBDD) }
        }
        let next = gates.first { $0.at.y > at.y }?.at.y
        for gate in gates { flags(gate, next: gate.at.y == next, top, screen) }
        var drawn = false
        for thing in things {
            if !drawn, thing.at.y > at.y + 1 { skier(top, screen); drawn = true }
            let x = thing.at.x, y = thing.at.y - Double(top)
            guard y > -20, y < 190 else { continue }
            switch thing.kind {
            case .tree:
                screen.fill([Point(x: x - 4, y: y + 2), Point(x: x + 4, y: y + 4), Point(x: x + 24, y: y + 12), Point(x: x + 12, y: y + 12)], 0xFFB4C8DE)
                screen.draw(Slope.tree, Point(x: x, y: y - 6))
            case .rock:
                screen.box(Int(x) - 4, Int(y) + 2, 14, 3, 0xFFB4C8DE)
                screen.draw(Slope.rock, Point(x: x, y: y))
            case .log:
                let left = Int(x) - 22, line = Int(y) - 3
                screen.box(left + 2, line + 6, 46, 3, 0xFFB4C8DE)
                screen.box(left, line, 44, 7, Hue.black)
                screen.box(left + 1, line + 1, 42, 5, Hue.brown)
                screen.box(left + 1, line + 1, 42, 1, Hue.orange)
                for i in 0..<5 { screen.box(left + 6 + i * 8, line + 3 + i % 2, 4, 1, Hue.bark) }
                screen.box(left, line + 1, 4, 5, Hue.yellow)
            case .ramp:
                screen.fill([Point(x: x - 12, y: y - 5), Point(x: x + 12, y: y - 5), Point(x: x + 14, y: y + 4), Point(x: x - 14, y: y + 4)], Hue.sky)
                screen.box(Int(x) - 14, Int(y) + 4, 29, 4, Hue.blue)
                for i in [-6, 0, 6] { screen.line(Point(x: x + Double(i), y: y - 3), Point(x: x + Double(i), y: y + 2), Hue.white) }
            }
        }
        if !drawn { skier(top, screen) }
        for y in 0..<(Screen.height / 12 + 2) {
            // Trees thick along both edges.
            let line = (top / 12 + y), spot = Double(line * 12 - top)
            screen.draw(Slope.tree, Point(x: grain(line, 50) * 7 - 3, y: spot))
            screen.draw(Slope.tree, Point(x: 243 - grain(line, 51) * 7, y: spot))
        }
        trimmings(corner, on: screen)
    }

    private func flags(_ gate: Gate, next: Bool, _ top: Int, _ screen: Screen) {
        let y = Int(gate.at.y.rounded()) - top
        let ink = gate.state == 1 ? Hue.green : gate.state == 2 ? Hue.silver : next ? Hue.red : Hue.blue
        if gate.state == 0 {
            for x in stride(from: Int(gate.at.x - gate.half) + 2, to: Int(gate.at.x + gate.half), by: 4) { screen.row(y + 3, x, x + 2, ink, .veil(110)) }
        }
        let wave = Int(time * 6) % 2
        for side in [-1.0, 1.0] {
            let x = Int(gate.at.x + side * gate.half)
            screen.box(x + 1, y + 3, 6, 1, 0xFFB4C8DE)
            screen.box(x, y - 13, 1, 17, Hue.black)
            let from = side < 0 ? x - 9 : x + 1
            screen.box(from, y - 13 + wave, 9, 7, ink)
            screen.box(from, y - 13 + wave, 9, 1, mix(ink, 0xFFFFFFFF, 110))
        }
    }

    private func skier(_ top: Int, _ screen: Screen) {
        let y = at.y - Double(top)
        if down > 0 { return screen.draw(Slope.fallen, Point(x: at.x, y: y + sin(down * 30) * down)) }
        if safe > 0, Int(time * 16) % 2 == 0 { return }
        let lift = height
        if lift > 0 {
            let half = Int(6 - min(3, lift / 14))
            screen.box(Int(at.x) - half + Int(lift / 3), Int(y) + 5 + Int(lift / 5), half * 2, 3, 0xFFA8BED6)
        }
        let pose = lift > 0 ? Slope.leaping : abs(heading) > 0.3 ? (heading > 0 ? Slope.turning : Slope.turning.mirrored) : tucked ? Slope.tuck : Slope.straight
        screen.draw(pose, Point(x: at.x, y: y - lift))
    }
}

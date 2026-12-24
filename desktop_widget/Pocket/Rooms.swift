// Rooms — Wet Paint: a blob of paint slides until something stops it. Cover the floor.

import Foundation

final class Rooms: Toy {
    static let wide = 15, tall = 9, tile = 16
    private static let ways = [(1, 0), (-1, 0), (0, 1), (0, -1)]

    /// The room, a row at a time: whether each square is floor, and when it was painted.
    private(set) var floor = [Bool](repeating: false, count: Rooms.wide * Rooms.tall)
    private var painted = [Double?](repeating: nil, count: Rooms.wide * Rooms.tall)
    private var left = 0
    private(set) var rooms = 0
    private var spot = 0
    /// The slide under way: which way, and how far across the square it has got.
    private var way: (Int, Int)?, part = 0.0
    private var asked: (Int, Int)?
    private var squash = 0.0
    private var done = 0.0, opened = 0.0, was = (0, 0)
    private var plan: [Int] = []

    override init(seed: UInt64) {
        super.init(seed: seed)
        build()
    }

    override var note: String { "ROOM \(rooms + 1)" }

    private static func inside(_ i: Int) -> Bool {
        let x = i % wide, y = i / wide
        return x > 0 && x < wide - 1 && y > 0 && y < tall - 1
    }

    /// Where a slide from a square ends, and the squares it covers.
    private static func slide(_ floor: [Bool], _ from: Int, _ way: (Int, Int)) -> [Int] {
        var path: [Int] = [], at = from
        while floor[at + way.0 + way.1 * wide] {
            at += way.0 + way.1 * wide
            path.append(at)
        }
        return path
    }

    // MARK: Building rooms

    /// Cuts a room by sliding about in solid wall, then keeps it only if no slide can ever
    /// leave the blob somewhere it can't finish from.
    private func build() {
        let turns = min(16, 4 + rooms), big = min(1, Double(rooms) / 5)
        let halfX = 3 + Int(3 * big), halfY = 2 + Int(1.4 * big), least = min(46, 12 + rooms * 5)
        var best: (floor: [Bool], start: Int)?
        for attempt in 0..<400 {
            let start = Rooms.wide * (4 + dice.pick(3) - 1) + 7 + dice.pick(5) - 2
            var cut = [Bool](repeating: false, count: floor.count), wall = cut
            cut[start] = true
            var at = start, last = -1
            for _ in 0..<turns {
                let choices = Rooms.ways.indices.filter { last < 0 || $0 / 2 != last / 2 }
                let pick = choices[dice.pick(choices.count)], way = Rooms.ways[pick], hop = way.0 + way.1 * Rooms.wide
                var room = 0, probe = at + hop
                while Rooms.inside(probe), !wall[probe], abs(probe % Rooms.wide - 7) <= halfX, abs(probe / Rooms.wide - 4) <= halfY { room += 1; probe += hop }
                // It can only stop where the square beyond isn't floor already.
                let stops = (0..<max(0, room)).map { $0 + 1 }.filter { !cut[at + hop * ($0 + 1)] }
                guard !stops.isEmpty else { continue }
                let far = stops[dice.pick(stops.count)]
                for i in 1...far { cut[at + hop * i] = true }
                at += hop * far
                wall[at + hop] = true
                last = pick
            }
            let size = cut.filter { $0 }.count
            guard size >= (attempt < 300 ? least : 8), Rooms.fair(cut, start) else { continue }
            if best == nil || size > best!.floor.filter({ $0 }).count { best = (cut, start) }
            if attempt > 60 { break }
        }
        // There has always been one; a plain corridor would do if there weren't.
        if best == nil {
            var cut = [Bool](repeating: false, count: floor.count)
            for x in 3...11 { cut[4 * Rooms.wide + x] = true }
            best = (cut, 4 * Rooms.wide + 3)
        }
        floor = best!.floor
        spot = best!.start
        painted = painted.map { _ in nil }
        left = floor.filter { $0 }.count
        (way, asked, part, plan) = (nil, nil, 0, [])
        opened = time
        cover(spot)
    }

    /// Whether every square can be painted, whatever is done first: from each place the blob
    /// can stop, it must be able to get back to the start.
    static func fair(_ floor: [Bool], _ start: Int) -> Bool {
        var next: [Int: [Int]] = [:], seen: Set<Int> = [start], queue = [start]
        while let at = queue.popLast() {
            for way in ways {
                let path = slide(floor, at, way)
                guard let end = path.last else { continue }
                next[at, default: []].append(end)
                seen.formUnion(path)
                if next[end] == nil, !queue.contains(end) { queue.append(end) }
            }
            if next[at] == nil { next[at] = [] }
        }
        guard seen.count == floor.filter({ $0 }).count else { return false }
        var back: Set<Int> = [start], more = true
        while more {
            more = false
            for (at, ends) in next where !back.contains(at) && ends.contains(where: back.contains) { back.insert(at); more = true }
        }
        return next.keys.allSatisfy(back.contains)
    }

    // MARK: Playing

    private func cover(_ i: Int) {
        guard painted[i] == nil else { return }
        painted[i] = time
        left -= 1
        score += 1
    }

    override func move(_ held: Held) {
        squash = max(0, squash - Toy.step * 5)
        if done > 0 {
            done -= Toy.step
            if done <= 0 { rooms += 1; build() }
            return
        }
        // A push is remembered until the blob has stopped and can take it.
        let now = (held.x, held.y)
        if now != was {
            if held.x != 0, held.x != was.0 { asked = (held.x, 0) } else if held.y != 0, held.y != was.1 { asked = (0, held.y) }
        }
        was = now
        if pressed, time - opened > 0.4 {
            // A room can be changed for another, for whatever has been painted so far.
            cues.append(.miss)
            return build()
        }
        if way == nil {
            let want = asked ?? (held.x != 0 && held.y == 0 ? (held.x, 0) : held.y != 0 && held.x == 0 ? (0, held.y) : nil)
            asked = nil
            guard let want, floor[spot + want.0 + want.1 * Rooms.wide] else { return }
            way = want
        }
        guard let way else { return }
        part += 27 * Toy.step
        while part >= 1 {
            part -= 1
            spot += way.0 + way.1 * Rooms.wide
            cover(spot)
            if !floor[spot + way.0 + way.1 * Rooms.wide] {
                (self.way, part, squash) = (nil, 0, 1)
                cues.append(.stop)
                let at = middle(spot) + Point(x: Double(way.0) * 7, y: Double(way.1) * 7)
                burst(at, 6, 60, [ink, mix(ink, 0xFFFFFFFF, 90)], life: 0.3)
                break
            }
        }
        if left == 0, self.way == nil {
            score += 10
            done = 0.45
            cues.append(.room)
            shout("+10", Point(x: 120, y: 90))
            for _ in 0..<4 { burst(Point(x: .random(in: 60...180), y: .random(in: 50...120)), 14, 110, [ink, Hue.white, Hue.yellow]) }
        }
    }

    override func bot() -> Held {
        // One push at a time, with a moment's thought between.
        guard way == nil, done <= 0, time - opened > 0.7, Int(time * 7) % 2 == 0, was == (0, 0) else { return Held() }
        if plan.isEmpty {
            // The nearest stop, counted in slides, whose way there covers something new.
            var from: [Int: (Int, Int)] = [:], queue = [spot], goal: (Int, Int)?
            search: while !queue.isEmpty {
                let at = queue.removeFirst()
                for (i, way) in Rooms.ways.enumerated() {
                    let path = Rooms.slide(floor, at, way)
                    guard let end = path.last else { continue }
                    if path.contains(where: { painted[$0] == nil }) { goal = (at, i); break search }
                    if from[end] == nil, end != spot { from[end] = (at, i); queue.append(end) }
                }
            }
            guard let goal else { return Held() }
            plan = [goal.1]
            var at = goal.0
            while at != spot, let step = from[at] { plan.insert(step.1, at: 0); at = step.0 }
        }
        let way = Rooms.ways[plan.removeFirst()]
        return Held(x: way.0, y: way.1)
    }

    // MARK: Drawing

    private static let paints: [Ink] = [Hue.red, Hue.sky, Hue.orange, Hue.green, 0xFFB56CC8, Hue.yellow, Hue.teal, Hue.blue]
    private var ink: Ink { Rooms.paints[rooms % Rooms.paints.count] }

    private func middle(_ i: Int) -> Point {
        Point(x: Double(i % Rooms.wide * 16 + 8), y: Double(i / Rooms.wide * 16 + 8 + 15))
    }

    override func draw(on screen: Screen) {
        let wall: Ink = 0xFF3A3F63, face: Ink = 0xFF262B4A, cap: Ink = 0xFF4A5080
        screen.box(0, 0, Screen.width, Screen.height, wall)
        for y in 0..<11 { for x in 0..<16 where (x + y) % 2 == 0 { screen.box(x * 16 - 1, y * 16 - 1, 2, 2, cap) } }
        let age = time - opened
        for i in floor.indices where floor[i] {
            let x = i % Rooms.wide * 16, y = i / Rooms.wide * 16 + 15
            // The squares of a new room open one after another.
            let wait = Double(abs(i % Rooms.wide - 7) + abs(i / Rooms.wide - 4)) * 0.02
            let open = min(1, max(0, (age - wait) / 0.12)), inset = Int((1 - open) * 8)
            guard open > 0 else { continue }
            screen.box(x + inset, y + inset, 16 - inset * 2, 16 - inset * 2, (i % Rooms.wide + i / Rooms.wide) % 2 == 0 ? 0xFFF1E9DA : 0xFFE7DDCB)
            if let when = painted[i], open >= 1 {
                let wet = min(1, (time - when) * 6), size = Int(wet * 16)
                screen.box(x + (16 - size) / 2, y + (16 - size) / 2, size, size, ink)
                for n in 0..<3 { screen.row(y + 2 + n * 5 + Int(grain(i, n) * 3), x + Int(grain(i, n + 5) * 7), x + 9 + Int(grain(i, n + 9) * 7), mix(ink, 0xFFFFFFFF, 50)) }
                if done > 0 { screen.box(x, y, 16, 16, Hue.white, .veil(Int(done / 0.45 * 150))) }
            }
            if open >= 1 {
                if !floor[i - Rooms.wide] {
                    screen.box(x, y - 1, 16, 5, face)
                    screen.box(x, y - 2, 16, 1, cap)
                    screen.box(x, y + 4, 16, 2, Hue.black, .veil(60))
                }
                if !floor[i - 1] { screen.box(x, y, 1, 16, face) }
                if !floor[i + 1] { screen.box(x + 15, y, 1, 16, face) }
                if !floor[i + Rooms.wide] { screen.box(x, y + 15, 16, 1, cap) }
            }
        }
        blob(screen)
        trimmings(Point(), on: screen)
    }

    private func blob(_ screen: Screen) {
        let way = self.way ?? (0, 0)
        let at = middle(spot) + Point(x: Double(way.0) * part * 16, y: Double(way.1) * part * 16)
        let wobble = squash * sin(squash * 12) * 2 + sin(time * 5) * 0.4
        var rx = 6.5 + wobble, ry = 6.5 - wobble
        if way.0 != 0 { (rx, ry) = (9, 5) }
        if way.1 != 0 { (rx, ry) = (5, 9) }
        for (grow, tint) in [(1.4, Hue.black), (0, mix(ink, 0xFFFFFFFF, 70))] {
            for y in Int(-ry - 2)...Int(ry + 2) {
                let d = Double(y) / (ry + grow)
                guard abs(d) < 1 else { continue }
                let half = Int(((1 - d * d).squareRoot() * (rx + grow)).rounded())
                screen.row(Int(at.y.rounded()) + y, Int(at.x.rounded()) - half, Int(at.x.rounded()) + half + 1, tint)
            }
        }
        let x = Int(at.x.rounded()) + way.0 * 2, y = Int(at.y.rounded()) + way.1 * 2 - 1
        for side in [-3, 2] {
            screen.box(x + side, y - 1, 2, Int(time * 10) % 31 == 0 ? 1 : 3, Hue.black)
            screen.plot(x + side, y - 1, Hue.white)
        }
    }
}

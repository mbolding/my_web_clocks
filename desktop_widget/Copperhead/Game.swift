// Game — a sitting: which screen is up, the flight in play, the best scores, the sparks, and
// what goes over the picture. Give it what's held and the time gone by, and it draws a frame.

import Foundation

final class Game {
    enum Phase { case title, playing, paused, over, won }

    /// Which music should be playing.
    enum Song: Hashable { case title, stage(Int), boss(Int), none }

    private(set) var phase = Phase.title
    private(set) var flight = Flight(level: .easy)
    private(set) var level: Level
    private(set) var best: [Int]
    /// What happened since the last frame, for the sounds and the rumble.
    private(set) var events: [Event] = []
    /// Set by a move in the menu, for its tick.
    private(set) var ticked = false
    /// Whether there's a controller, which changes what the instructions call things.
    var hasPad = false

    private let picture = Picture()
    private var sparks: [Spark] = []
    private var clock = 0.0, shown = 0.0, owed = 0.0
    private var shake = 0.0, flash = 0.0
    private var before = Held()
    private var newBest = false
    private var learned: Bool
    private var bossName = ""
    private let store = UserDefaults.standard

    init() {
        level = Level(rawValue: UserDefaults.standard.object(forKey: "level") as? Int ?? 1) ?? .normal
        best = Level.allCases.map { UserDefaults.standard.integer(forKey: "best\($0.rawValue)") }
        learned = UserDefaults.standard.bool(forKey: "learned")
    }

    var song: Song {
        switch phase {
        case .title: return .title
        case .over: return .none
        case .won: return .title
        case .playing, .paused:
            if flight.clear != nil { return .none }
            return flight.boss != nil ? .boss(flight.stage) : .stage(flight.stage)
        }
    }

    func start(stage: Int = 0) {
        flight = Flight(level: level, stage: stage)
        (sparks, newBest, owed) = ([], false, 0)
        go(.playing)
    }
    func skipToBoss() { if phase == .playing { flight.skipToBoss() } }
    func pause() { if phase == .playing { go(.paused) } }
    func togglePause() { phase == .paused ? go(.playing) : pause() }
    func giveUp() { go(.title) }
    private func go(_ next: Phase) { (phase, shown) = (next, 0) }

    // MARK: Time

    func update(_ dt: Double, _ held: Held) {
        let was = before
        before = held
        (events, ticked) = ([], false)
        clock += dt
        shown += dt
        let press = (held.fire && !was.fire) || (held.start && !was.start)
        let start = held.start && !was.start, back = held.back && !was.back
        switch phase {
        case .title:
            let side = held.move.x.rounded(), last = was.move.x.rounded()
            if side != 0, side != last {
                level = Level(rawValue: (level.rawValue + Int(side) + 3) % 3)!
                store.set(level.rawValue, forKey: "level")
                ticked = true
            }
            if press, shown > 0.3 { self.start() }
        case .playing:
            if start || back { return go(.paused) }
            owed = min(owed + dt, 0.1)
            while owed >= Flight.step, phase == .playing {
                owed -= Flight.step
                flight.update(held)
                follow()
            }
        case .paused:
            if start || (held.fire && !was.fire) { go(.playing) } else if back { go(.title) }
        case .over:
            // A moment's grace, since you were most likely still firing.
            if shown > 1.2 {
                if press { self.start(stage: flight.stage) } else if back { go(.title) }
            }
        case .won:
            if shown > 2, press || back { go(.title) }
        }
        shake = max(0, shake - dt * 14)
        flash = max(0, flash - dt * 2.5)
        if phase != .paused {
            for i in sparks.indices {
                sparks[i].at += sparks[i].going * dt
                sparks[i].going = sparks[i].going * (1 - 1.6 * dt)
                sparks[i].age += dt
            }
            sparks.removeAll { $0.age >= $0.life }
        }
    }

    /// Takes in what the last step of the flight brought.
    private func follow() {
        for event in flight.events {
            events.append(event)
            switch event {
            case .hit(let p): burst(p, 2, 60, 0.12, life: 0.2)
            case .killed(let p, let kind):
                let big = kind == .cube || kind == .eye
                burst(p, big ? 60 : 22, big ? 170 : 110, 0.03, life: big ? 0.9 : 0.55)
                if big { shake = max(shake, 3) }
            case .lost(let p):
                burst(p, 120, 220, 0.05, life: 1.2)
                (shake, flash) = (7, 0.7)
            case .broke(let p):
                burst(p, 40, 160, 0.6, life: 0.8)
                shake = max(shake, 3)
            case .bossDied(let p):
                burst(p, 260, 300, 0.04, life: 2)
                burst(p, 160, 120, 0.1, life: 2.6)
                (shake, flash) = (10, 1)
            case .disk(let p): burst(p, 24, 90, 0.6, life: 0.5)
            case .warning: bossName = flight.boss?.name ?? ""
            case .beam:
                if !learned {
                    learned = true
                    store.set(true, forKey: "learned")
                }
            default: break
            }
        }
        if let left = flight.clear, left < 2.6, let boss = flight.boss, Int(left * 60) % 9 == 0 {
            let p = boss.at + Point(angle: left * 40, 40 * abs(sin(left * 17)))
            burst(p, 26, 150, 0.03, life: 0.8)
            events.append(.killed(p, .cube))
            shake = max(shake, 4)
        }
        if flight.over || flight.won {
            if flight.score > best[level.rawValue] {
                best[level.rawValue] = flight.score
                newBest = true
                store.set(flight.score, forKey: "best\(level.rawValue)")
            }
            go(flight.won ? .won : .over)
        }
    }

    private func burst(_ at: Point, _ count: Int, _ speed: Double, _ hue: Double, life: Double) {
        for _ in 0..<count where sparks.count < 900 {
            sparks.append(Spark(at: at, going: Point(angle: .random(in: 0..<2 * .pi), speed * .random(in: 0.15...1)),
                                hue: hue + .random(in: -0.05...0.09), life: life * .random(in: 0.5...1)))
        }
    }

    // MARK: Drawing

    func draw(on screen: Screen) {
        switch phase {
        case .title: title(screen)
        case .won: ending(screen)
        case .playing, .paused, .over:
            picture.draw(flight, sparks: sparks, clock: clock, on: screen)
            if flash > 0 { screen.box(0, 0, Screen.width, Screen.height, 0xFFFFFFFF, .veil(Int(flash * 150))) }
            picture.readings(flight, best: best[level.rawValue], clock: clock, on: screen)
            if phase == .playing { words(screen) } else { card(screen) }
        }
        if shake > 0.5, phase == .playing { jolt(screen) }
    }

    /// Shakes the finished picture by moving its rows.
    private func jolt(_ screen: Screen) {
        let dx = Int((sin(clock * 71) * shake).rounded())
        guard dx != 0 else { return }
        let w = Screen.width, bytes = MemoryLayout<Ink>.stride
        for y in 0..<Screen.height {
            let row = screen.pixels + y * w
            if dx > 0 { memmove(row + dx, row, (w - dx) * bytes) } else { memmove(row, row - dx, (w + dx) * bytes) }
        }
    }

    /// Lettering whose letters ride a wave.
    private func wavy(_ text: String, _ x: Double, _ y: Double, size: Int, swing: Double, _ screen: Screen, _ ink: (Int) -> Ink) {
        for (i, letter) in text.enumerated() {
            let at = x + Double(i * 8 * size)
            guard at > -60, at < 400 else { continue }
            screen.write(String(letter), Int(at), Int((y + sin(at * 0.024 + clock * 3) * swing).rounded()), size: size, ink)
        }
    }

    private func words(_ screen: Screen) {
        let t = flight.time
        if t < 3.4 {
            // In from the right, a pause, and out to the left.
            let slide = pow(max(0, 1 - t / 0.6), 2) * 400 - pow(max(0, (t - 2.8) / 0.6), 2) * 420
            let stage = "STAGE \(flight.stage + 1)", name = flight.look.name
            screen.write(stage, (Screen.width - Screen.wide(stage)) / 2 + Int(slide), 78, hue(clock * 0.5))
            wavy(name, Double(Screen.width - Screen.wide(name, 2)) / 2 - slide, 94, size: 2, swing: 3, screen, Picture.chrome)
        }
        if let boss = flight.boss, boss.age < 2.6, !boss.dead, Int(boss.age * 5) % 3 != 0 {
            screen.centre("WARNING", 78, size: 2, 0xFFFF4050)
            screen.centre(bossName, 100)
        }
        if let left = flight.clear, left > 1.2 {
            screen.centre(flight.stage == 2 ? "THE DISK IS YOURS" : "STAGE CLEAR", 84, size: 2, hue(clock * 0.6))
            screen.centre("BONUS \((5000 * (flight.stage + 1) + flight.ships * 1000) * level.pay)", 108)
        }
        if !learned, flight.stage == 0, flight.boss == nil, t > 6 {
            if flight.charge >= 0.6 {
                screen.centre(hasPad ? "SQUEEZE R FOR THE RASTER BEAM" : "HOLD X FOR THE RASTER BEAM", 190, hue(clock))
            } else if t < 16 {
                screen.centre("FLY INSIDE A COPPER BAR TO CHARGE", 190, 0xFFFFE0A0)
            }
        }
    }

    private func card(_ screen: Screen) {
        screen.box(0, 0, Screen.width, Screen.height, 0xFF080414, .veil(150))
        if phase == .paused {
            screen.centre("PAUSED", 40, size: 3, 0xFFFFFFFF)
            controls(78, screen)
            screen.centre(hasPad ? "START TO CARRY ON, SELECT TO GIVE UP" : "RETURN TO CARRY ON, ESC TO GIVE UP", 170, 0xFFFFE0A0)
        } else {
            screen.centre("GAME OVER", 50, size: 3, 0xFFFF6050)
            screen.centre("SCORE \(flight.score)", 92)
            screen.centre(newBest ? "YOUR BEST YET ON \(level.name)" : "BEST \(best[level.rawValue])", 108, newBest ? hue(clock) : 0xFFA0A0C0)
            if shown > 1.2 {
                screen.centre("FIRE TO TRY STAGE \(flight.stage + 1) AGAIN", 142, 0xFFFFE0A0)
                screen.centre(hasPad ? "SELECT FOR THE TITLE" : "ESC FOR THE TITLE", 158, 0xFFA0A0C0)
            }
        }
    }

    private func controls(_ top: Int, _ screen: Screen) {
        let rows = hasPad
            ? [("D-PAD", "FLY"), ("A B X Y", "FIRE, KEEP IT HELD"), ("L", "SLOW, BOBS CLOSE IN"), ("R", "RASTER BEAM")]
            : [("ARROWS", "FLY"), ("SPACE", "FIRE, KEEP IT HELD"), ("SHIFT", "SLOW, BOBS CLOSE IN"), ("X", "RASTER BEAM")]
        for (i, row) in rows.enumerated() {
            screen.write(row.0, 90, top + i * 14, 0xFFFFB060)
            screen.write(row.1, 160, top + i * 14)
        }
    }

    private static let scroller = "WELCOME TO COPPERHEAD! * THREE STAGES, THREE BOSSES, ONE SCREEN OF MEMORY AND NOT A SINGLE "
        + "PICTURE FILE... * THE COPPER BARS ARE NOT JUST FOR SHOW: FLY INSIDE ONE AND IT FILLS YOUR CHARGE, THEN SQUEEZE THE "
        + "TRIGGER AND LET THE RASTER BEAM DO THE TALKING * KILLS MADE INSIDE A BAR PAY DOUBLE * SHOOT THE RINGED ONES, THEY "
        + "CARRY DISKS * GREETINGS TO THE MAGPIE, TO THE KEEPER OF THE RUSHLIGHT, TO THE CAT ON THE RAILS, AND TO EVERYONE "
        + "STILL WAITING FOR DISK TWO...          "

    private func title(_ screen: Screen) {
        picture.backdrop.draw(nil, clock, 0, on: screen)
        // Nine bars on a loop, the far half drawn before the near.
        for pass in 0..<2 {
            for i in 0..<9 {
                let a = clock * 1.1 + Double(i) * 0.34, near = cos(a)
                guard (near > 0) == (pass == 1) else { continue }
                let y = 52 + sin(a) * (30 + 12 * sin(clock * 0.37)), half = 7 + 2 * near
                for line in Int(y - half)...Int(y + half) {
                    let x = max(0, 1 - abs(Double(line) - y) / half), b = x * (2 - x), white = pow(b, 6) * 0.4
                    screen.row(line, 0, Screen.width, dim(add(hue(Double(i) / 9 + clock * 0.03, b), ink(white, white, white)), Int(120 + 50 * near)))
                }
            }
        }
        let name = "COPPERHEAD", come = pow(max(0, 1 - clock / 1.2), 2) * 420
        wavy(name, Double(Screen.width - Screen.wide(name, 4)) / 2 + come, 40, size: 4, swing: 5, screen, Picture.chrome)

        screen.write("<", 140, 98, hue(clock, 1))
        screen.write(">", 237, 98, hue(clock, 1))
        screen.centre(level.name, 98)
        if Int(clock * 2) % 3 != 0 { screen.centre(hasPad ? "PRESS FIRE" : "PRESS SPACE", 114, 0xFFFFE0A0) }
        if Int(clock / 7) % 2 == 0 {
            screen.centre("BEST \(best[level.rawValue])", 134, 0xFFA0B0E0)
        } else {
            screen.centre(hasPad ? "HOLD A FIRE   L SLOW   R BEAM" : "SPACE FIRE   SHIFT SLOW   X BEAM", 134, 0xFFA0B0E0)
        }
        let long = Double(Game.scroller.count * 16)
        let x = 384 - (clock * 95).truncatingRemainder(dividingBy: long + 384)
        wavy(Game.scroller, x, 157, size: 2, swing: 7, screen) { hue(0.02 + Double($0) * 0.045 - self.clock * 0.12, 1) }
        picture.backdrop.water(clock, screen, from: 184)
    }

    private func ending(_ screen: Screen) {
        picture.backdrop.draw(nil, clock, 0, on: screen)
        // The snake's copper, free of the snake: a ring of balls turning in the air.
        let balls = (0..<20).map { i -> (Double, Point) in
            let a = Double(i) / 20 * 2 * .pi + clock * 0.8, tilt = clock * 0.5
            let p = Spot3(cos(a), sin(a) * cos(tilt), sin(a) * sin(tilt))
            return (p.z, Point(x: 192 + p.x * 130, y: 100 + p.y * 70))
        }.sorted { $0.0 < $1.0 }
        for (near, at) in balls { screen.draw(picture.models.balls[Int(5 + near * 5)], at) }
        let lines = ["YOU DID IT", "THE COPPER IS FREE", "", "SCORE \(flight.score)", newBest ? "YOUR BEST ON \(level.name)" : "BEST \(best[level.rawValue])"]
        for (i, line) in lines.enumerated() {
            screen.centre(line, 66 + i * 15, size: i == 0 ? 2 : 1, i == 0 ? hue(clock * 0.4) : 0xFFFFFFFF)
        }
        if level != .hard, shown > 3 { screen.centre("NOW TRY IT ON \(Level(rawValue: level.rawValue + 1)!.name)", 196, 0xFFFFE0A0) }
    }
}

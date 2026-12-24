// Flight — the rules: the ship, what it shoots at, what shoots back, and the copper bars.
//
// The bars that weave over the screen are not only scenery. Holding the ship inside one fills
// the charge, and a squeeze of the trigger spends it on a raster beam, which burns whatever is
// level with the ship and wipes the bullets there. The bars wander, so following one is a risk.
//
// It moves in steps of a sixtieth of a second and knows nothing of drawing, sound or pads, so
// a bot can play it to check the balance.

import Foundation

/// What the player is holding at this moment.
struct Held: Equatable {
    var move = Point()
    var fire = false, focus = false
    /// How far the beam's trigger is squeezed, 0 to 1.
    var beam = 0.0
    var start = false, back = false
}

enum Level: Int, CaseIterable {
    case easy, normal, hard
    var name: String { ["EASY", "NORMAL", "HARD"][rawValue] }
    var ships: Int { [6, 4, 3][rawValue] }
    /// How fast bullets fly, how often they come, and how much is paid.
    var speed: Double { [0.72, 1, 1.22][rawValue] }
    var rate: Double { [0.65, 1, 1.35][rawValue] }
    var pay: Int { rawValue + 1 }
}

enum Event {
    case shot, hit(Point), killed(Point, Foe.Kind), beam, full, disk(Point), lost(Point), extra
    case stage, warning, broke(Point), bossDied(Point), cleared, over
}

struct Foe {
    enum Kind: Hashable {
        case dart, ring, eye, cube, mine
        var health: Double { switch self { case .dart: 1; case .ring: 4; case .eye: 22; case .cube: 34; case .mine: 5 } }
        var radius: Double { switch self { case .dart: 8; case .ring: 10; case .eye: 12; case .cube: 15; case .mine: 8 } }
        var worth: Int { switch self { case .dart: 50; case .ring: 100; case .eye: 400; case .cube: 500; case .mine: 150 } }
    }
    let kind: Kind
    let path: Wave.Path
    let step: Point
    let disk: Bool
    var health: Double
    var at = Point(x: 420, y: 108)
    var age = 0.0
    /// Seconds until it next fires.
    var wait: Double
    /// Counts down after a hit, for the flash.
    var hurt = 0.0
    var gone = false
}

struct Shot { var at: Point, going: Point, bite: Double, gone = false }
struct Bullet { var at: Point, going: Point, needle = false, age = 0.0, gone = false }
struct Disk { var at: Point, age = 0.0, gone = false }

/// One of the copper bars: where its middle is, half its height, and its colour round the wheel.
struct Bar { var y: Double, half: Double, hue: Double }

final class Flight {
    static let step = 1.0 / 60
    static let maxPower = 5

    let level: Level
    private(set) var ships: Int
    private(set) var score = 0
    private(set) var power = 0
    private(set) var charge = 0.0
    /// Kills in a row; every eight of them add one to what each pays.
    private(set) var chain = 0
    private var chainLeft = 0.0
    var times: Int { min(8, 1 + chain / 8) }

    private(set) var at = Point(x: 60, y: 108)
    /// Where the ship has been, for the bobs that follow it, the latest last.
    private(set) var trail: [Point] = []
    /// From -1, climbing, to 1, diving.
    private(set) var bank = 0.0
    /// 1 with the bobs drawn in close, 0 spread out.
    private(set) var focus = 0.0
    /// Seconds left in which nothing can hurt the ship.
    private(set) var safe = 2.0
    /// Seconds until a lost ship is replaced, or nil while there is one.
    private(set) var away: Double?
    /// Half the height of the raster beam, 0 when it is off.
    private(set) var beam = 0.0
    /// The bar the ship is inside, if any, and the last one it was.
    private(set) var riding: Bar?
    private(set) var beamHue = 0.05

    private(set) var stage = 0
    /// Seconds into the stage, which is also where its music is.
    private(set) var time = 0.0
    /// Seconds since the stage's boss died, if it has.
    private(set) var clear: Double?
    private(set) var over = false, won = false
    private(set) var foes: [Foe] = []
    private(set) var shots: [Shot] = []
    private(set) var bullets: [Bullet] = []
    private(set) var disks: [Disk] = []
    private(set) var boss: Boss?
    private(set) var events: [Event] = []

    private var waiting: [(time: Double, foe: Foe)] = []
    private var reload = 0.0
    private var nextShip = 30_000
    private var dice: Dice
    var look: Stage { Stage.all[stage] }

    init(level: Level = .normal, stage: Int = 0, seed: UInt64 = .random(in: 0 ... .max)) {
        self.level = level
        ships = level.ships
        dice = Dice(state: seed)
        // Starting further in, with something to shoot with.
        power = stage * 2
        begin(stage)
    }

    private func begin(_ number: Int) {
        stage = number
        (time, clear, boss) = (0, nil, nil)
        (foes, bullets, shots, disks) = ([], [], [], [])
        events.append(.stage)
        waiting = look.waves.flatMap { wave in
            (0..<wave.count).map { i in
                let first = [Foe.Kind.dart: 1.2, .ring: 1.4, .eye: 1.6, .cube: 2, .mine: 3.2][wave.kind]!
                let foe = Foe(kind: wave.kind, path: wave.path, step: wave.step * Double(i), disk: wave.disk && i == wave.count - 1,
                              health: wave.kind.health, wait: first + dice.roll(0...0.8))
                return (wave.bar * look.bar + Double(i) * wave.gap, foe)
            }
        }.sorted { $0.0 < $1.0 }
    }

    /// Straight to the stage's boss, for trying one out.
    func skipToBoss() {
        time = max(time, look.bossBar * look.bar - 3)
        waiting = []
    }

    // MARK: Copper

    /// Where a stage's bars are at a moment. They come in after the first bar of the music.
    static func bars(_ stage: Stage, _ time: Double) -> [Bar] {
        let come = min(1, max(0, (time - stage.bar) / 2))
        guard come > 0 else { return [] }
        return (0..<stage.copper).map { i in
            let n = Double(i), pace = 0.42 + 0.07 * n
            let y = 108 + sin(time * pace + n * 2.3) * 62 + sin(time * pace * 2.3 + n) * 24
            return Bar(y: y, half: 11 * come, hue: 0.02 + n * 0.31 + time * 0.01)
        }
    }
    var bars: [Bar] { Flight.bars(look, time) }

    // MARK: A step

    func update(_ held: Held) {
        events = []
        guard !over, !won else { return }
        let dt = Flight.step
        time += dt
        if let left = clear {
            clear = left + dt
            if left < 1.2, left + dt >= 1.2 { events.append(.cleared) }
            if left > 4.5 {
                if stage + 1 < Stage.all.count { begin(stage + 1) } else { won = true }
                return
            }
        }
        moveShip(held, dt)
        fire(held, dt)
        while let next = waiting.first, next.time <= time {
            foes.append(next.foe)
            waiting.removeFirst()
        }
        for i in foes.indices { move(&foes[i], dt) }
        if boss == nil, clear == nil, time >= look.bossBar * look.bar {
            boss = [Glenz.init, Twister.init, Snake.init][stage](level)
            events.append(.warning)
        }
        boss?.move(self, dt)
        moveRest(dt)
        strike(dt)
        shots.removeAll(where: \.gone)
        bullets.removeAll(where: \.gone)
        foes.removeAll(where: \.gone)
        disks.removeAll(where: \.gone)
        if chainLeft > 0 { chainLeft -= dt } else { chain = 0 }
    }

    private func moveShip(_ held: Held, _ dt: Double) {
        safe = max(0, safe - dt)
        if let left = away {
            away = left - dt
            beam = 0
            riding = nil
            if left - dt <= 0 {
                if ships <= 0 {
                    over = true
                    events.append(.over)
                } else {
                    away = nil
                    safe = 2.8
                    at = Point(x: 40, y: 108)
                    trail = []
                }
            }
            return
        }
        focus += ((held.focus ? 1 : 0) - focus) * min(1, dt * 12)
        let push = held.move.length > 1 ? held.move.unit : held.move
        let speed = beam > 0 ? 70.0 : 150 - 75 * focus
        at += push * (speed * dt)
        at = Point(x: max(14, min(330, at.x)), y: max(20, min(206, at.y)))
        bank += (push.y - bank) * min(1, dt * 9)
        if trail.last.map({ ($0 - at).length > 0.4 }) ?? true { trail.append(at) }
        if trail.count > 40 { trail.removeFirst(trail.count - 40) }

        let was = charge
        riding = bars.first { abs($0.y - at.y) < $0.half }
        if let riding {
            beamHue = riding.hue
            if beam == 0 { charge = min(1, charge + dt / 5.5) }
        }
        if was < 1 && charge == 1 { events.append(.full) }

        // It takes a quarter of a charge to light, and burns faster the harder it is squeezed.
        if held.beam > 0.05, clear == nil, beam > 0 || charge >= 0.25 {
            if beam == 0 { events.append(.beam) }
            beam = 5 + 14 * min(1, held.beam)
            charge -= dt * (0.2 + 0.24 * held.beam)
            if charge <= 0 { (charge, beam) = (0, 0) }
        } else {
            beam = 0
        }
    }

    /// The bobs: none, two, or four of them, trailing wide or drawn in ahead of the ship.
    var bobs: [Point] {
        guard away == nil else { return [] }
        let count = power >= 4 ? 4 : power >= 2 ? 2 : 0
        return (0..<count).map { i in
            let side = i % 2 == 0 ? -1.0 : 1.0, far = Double(i / 2)
            let back = trail.isEmpty ? at : trail[max(0, trail.count - 6 - Int(far) * 6)]
            let wide = back + Point(x: -6 - far * 9, y: side * (19 + far * 15))
            let close = at + Point(x: 13 - far * 9, y: side * (7 + far * 5))
            return wide + (close - wide) * focus
        }
    }

    private func fire(_ held: Held, _ dt: Double) {
        reload -= dt
        guard held.fire, away == nil, beam == 0, reload <= 0, clear == nil else { return }
        reload = power >= 5 ? 0.075 : 0.095
        let nose = at + Point(x: 15)
        func shoot(_ from: Point, _ slope: Double = 0, _ bite: Double = 1) {
            shots.append(Shot(at: from, going: Point(x: 430, y: slope), bite: bite))
        }
        if power == 0 {
            shoot(nose, 0, 1.4)
        } else {
            shoot(nose + Point(y: -3))
            shoot(nose + Point(y: 3))
        }
        if power >= 3 {
            let spread = 75 * (1 - focus * 0.75)
            shoot(nose + Point(y: -4), -spread, 0.8)
            shoot(nose + Point(y: 4), spread, 0.8)
        }
        for bob in bobs { shoot(bob + Point(x: 4), 0, 0.6) }
        events.append(.shot)
    }

    private func move(_ foe: inout Foe, _ dt: Double) {
        foe.age += dt
        foe.hurt = max(0, foe.hurt - dt)
        let t = foe.age
        switch foe.path {
        case .sine(let y, let swing, let speed):
            foe.at = Point(x: 404 - speed * t, y: y + sin(t * 2.1) * swing)
        case .loop(let y, let up, let speed):
            let run = 404 - 140.0, way = speed * t, r = 36.0
            let a = min(max(0, way - run) / r, 2 * .pi)
            foe.at = Point(x: 404 - way + a * r - sin(a) * r, y: y + (up ? -1 : 1) * (1 - cos(a)) * r)
        case .hover(let x, let y, let stay):
            if t < stay {
                let come = 1 - pow(1 - min(1, t / 1.4), 3)
                foe.at = Point(x: 410 + (x - 410) * come, y: y + sin(t * 1.3) * 12)
            } else {
                foe.at.x -= min(130, (t - stay) * 80) * dt
            }
        case .drop(let x, let up, let speed):
            foe.at = Point(x: x - 26 * t + sin(t * 2) * 10, y: up ? 230 - speed * t : speed * t - 14)
        case .hunt(let y, let speed):
            if foe.age <= dt { foe.at = Point(x: 404, y: y) }
            let toward = max(-55, min(55, (at.y - foe.step.y - foe.at.y) * 1.4))
            foe.at += Point(x: -speed * dt, y: (foe.at.x > at.x ? toward : 0) * dt)
        }
        // The path is worked out without its place in the line, which is added on where it's used.
        let spot = foe.at + foe.step
        if t > 1 && (spot.x < -24 || spot.x > 430 || spot.y < -40 || spot.y > 256) { foe.gone = true }

        foe.wait -= dt * level.rate
        guard foe.wait <= 0, spot.x < 380, spot.x > 90, away == nil else { return }
        switch foe.kind {
        case .dart: foe.wait = 99
            if level == .hard { aim(from: spot, speed: 85) }
        case .ring: foe.wait = 2.6
            aim(from: spot, speed: 78)
        case .eye: foe.wait = 1.9
            fan(from: spot, count: 5, spread: 0.24, speed: 82)
        case .cube: foe.wait = 2.2
            aim(from: spot, speed: 95, needle: true)
        case .mine:
            burst(from: spot, count: 8, speed: 62)
            foe.gone = true
            events.append(.killed(spot, .mine))
        }
    }

    // MARK: Bullets, which the bosses fire too

    func bullet(from: Point, angle: Double, speed: Double, needle: Bool = false) {
        guard clear == nil else { return }
        bullets.append(Bullet(at: from, going: Point(angle: angle, speed * level.speed), needle: needle))
    }

    func aim(from: Point, speed: Double, off: Double = 0, needle: Bool = false) {
        bullet(from: from, angle: (at - from).angle + off, speed: speed, needle: needle)
    }

    func fan(from: Point, count: Int, spread: Double, speed: Double, needle: Bool = false) {
        for i in 0..<count { aim(from: from, speed: speed, off: (Double(i) - Double(count - 1) / 2) * spread, needle: needle) }
    }

    func burst(from: Point, count: Int, speed: Double, turned: Double = 0) {
        for i in 0..<count { bullet(from: from, angle: turned + Double(i) / Double(count) * 2 * .pi, speed: speed) }
    }

    /// More darts, for a boss to send.
    func call(_ kind: Foe.Kind, _ path: Wave.Path, disk: Bool = false) {
        foes.append(Foe(kind: kind, path: path, step: Point(), disk: disk, health: kind.health, wait: 1.4))
    }

    func note(_ event: Event) { events.append(event) }

    private func moveRest(_ dt: Double) {
        for i in shots.indices {
            shots[i].at += shots[i].going * dt
            if shots[i].at.x > 396 || shots[i].at.y < 0 || shots[i].at.y > 220 { shots[i].gone = true }
        }
        for i in bullets.indices {
            bullets[i].at += bullets[i].going * dt
            bullets[i].age += dt
            let p = bullets[i].at
            if p.x < -8 || p.x > 392 || p.y < -8 || p.y > 224 { bullets[i].gone = true }
        }
        for i in disks.indices {
            disks[i].age += dt
            // Drifts left, bobbing, and comes to a ship that is near.
            let to = at - disks[i].at, pull = away == nil && to.length < 60 ? to.unit * 130 : Point(x: -28, y: cos(disks[i].age * 2.5) * 22)
            disks[i].at += pull * dt
            if disks[i].at.x < -14 { disks[i].gone = true }
        }
    }

    // MARK: Hits

    private func pay(_ points: Int) {
        score += points * level.pay
        if score >= nextShip {
            nextShip += 60_000
            ships += 1
            events.append(.extra)
        }
    }

    private func harm(_ i: Int, _ bite: Double) {
        foes[i].health -= bite
        foes[i].hurt = 0.07
        guard foes[i].health <= 0, !foes[i].gone else { return }
        foes[i].gone = true
        let spot = foes[i].at + foes[i].step, kind = foes[i].kind
        chain += 1
        chainLeft = 3
        // Riding a bar doubles it.
        pay(kind.worth * times * (riding != nil ? 2 : 1))
        events.append(.killed(spot, kind))
        if foes[i].disk { disks.append(Disk(at: spot)) }
        if kind == .cube { burst(from: spot, count: 10, speed: 60, turned: dice.roll(0...0.6)) }
    }

    private func strike(_ dt: Double) {
        for i in shots.indices {
            let p = shots[i].at
            for j in foes.indices where !foes[j].gone && ((foes[j].at + foes[j].step) - p).length < foes[j].kind.radius + 4 {
                harm(j, shots[i].bite)
                events.append(.hit(p))
                shots[i].gone = true
                break
            }
            if !shots[i].gone, let boss, !boss.dead, boss.shot(at: p, bite: shots[i].bite, self) {
                events.append(.hit(p))
                shots[i].gone = true
            }
        }
        if beam > 0 {
            for j in foes.indices {
                let p = foes[j].at + foes[j].step
                if p.x > at.x && p.x < 396 && abs(p.y - at.y) < beam + foes[j].kind.radius { harm(j, 110 * dt) }
            }
            for i in bullets.indices where bullets[i].at.x > at.x && abs(bullets[i].at.y - at.y) < beam + 3 {
                bullets[i].gone = true
                pay(10)
            }
            if let boss, !boss.dead { boss.burnt(y: at.y, half: beam, bite: (60 + beam * 4) * dt, self) }
        }
        if let boss, boss.dead, clear == nil {
            clear = 0
            for i in bullets.indices { bullets[i].gone = true }
            for i in foes.indices where !foes[i].gone { harm(i, 999) }
            pay(5000 * (stage + 1) + ships * 1000)
            events.append(.bossDied(boss.at))
        }

        guard away == nil else { return }
        for i in disks.indices where (disks[i].at - at).length < 17 {
            disks[i].gone = true
            events.append(.disk(disks[i].at))
            if power < Flight.maxPower { power += 1 } else { charge = min(1, charge + 0.35) }
            pay(200)
        }
        guard safe <= 0, clear == nil else { return }
        // Only the cockpit counts, so a near miss is a miss.
        let hit = bullets.contains { !$0.gone && ($0.at - at).length < 4.6 }
            || foes.contains { !$0.gone && ($0.at + $0.step - at).length < $0.kind.radius * 0.75 + 4 }
            || (boss.map { !$0.dead && $0.touches(at, 4) } ?? false)
        if hit { lose() }
    }

    private func lose() {
        ships -= 1
        away = 1.3
        beam = 0
        chain = 0
        events.append(.lost(at))
        if power > 0 {
            power -= 1
            // Half the time what was lost comes back round for you.
            if dice.roll(0...1) < 0.5 { disks.append(Disk(at: Point(x: min(360, at.x + 170), y: at.y))) }
        }
        for i in bullets.indices { bullets[i].gone = true }
    }
}

/// Dice that fall the same way every time from the same seed.
struct Dice {
    var state: UInt64
    mutating func roll(_ range: ClosedRange<Double>) -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return range.lowerBound + Double((z ^ (z >> 31)) >> 11) / Double(1 << 53) * (range.upperBound - range.lowerBound)
    }
}

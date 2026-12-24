// Fight — the rules: flying, guns that heat, missiles, shields, rocks, the big ships and who turns
// up when. No drawing and no input, so a bot can play it to check the balance. It uses only
// Foundation. How the raiders think is in Minds.swift.

import Foundation

enum Level: Int, CaseIterable {
    case easy, normal, hard
    var name: String { ["EASY", "NORMAL", "HARD"][rawValue] }
    /// How much of a hit gets through.
    var hurt: Double { [0.5, 0.9, 1.3][rawValue] }
    /// How many come at you at once.
    var attackers: Int { [1, 2, 3][rawValue] }
    /// How far off the mark your guns will still find it, in radians.
    var help: Double { [0.095, 0.065, 0.03][rawValue] }
    /// How far off the mark theirs are.
    var slop: Double { [0.050, 0.026, 0.014][rawValue] }
    var pay: Double { [0.6, 1, 1.5][rawValue] }
}

/// The raiders, small to large, and the parts of their carrier that can be shot off.
enum Kind: CaseIterable {
    case gust, squall, gale, mistral, turret, engine

    var name: String { ["GUST", "SQUALL", "GALE", "MISTRAL", "GUN", "ENGINE"][Kind.allCases.firstIndex(of: self)!] }
    var life: Double { [.gust: 24, .squall: 52, .gale: 96, .mistral: 190, .turret: 32, .engine: 110][self]! }
    var radius: Double { [.gust: 11, .squall: 13, .gale: 17, .mistral: 14, .turret: 9, .engine: 14][self]! }
    var speed: Double { [.gust: 60, .squall: 64, .gale: 42, .mistral: 74, .turret: 0, .engine: 0][self]! }
    /// How fast it comes round, in radians a second.
    var turn: Double { [.gust: 0.85, .squall: 0.75, .gale: 0.40, .mistral: 1.10, .turret: 0, .engine: 0][self]! }
    var pay: Int { [.gust: 200, .squall: 400, .gale: 500, .mistral: 2500, .turret: 300, .engine: 1000][self]! }
    /// How hard each of its shots hits, and how many come together.
    var bite: Double { [.gust: 7, .squall: 8, .gale: 6, .mistral: 9, .turret: 8, .engine: 0][self]! }
    var burst: Int { [.gust: 4, .squall: 5, .gale: 2, .mistral: 7, .turret: 3, .engine: 0][self]! }
    var flies: Bool { self != .turret && self != .engine }
}

/// What you're asking of your ship.
struct Drive {
    /// Right and up, as you see it.
    var steer = Point()
    /// From 1 for all the speed there is to -1 for the brakes.
    var throttle = 0.0
    /// A shove to one side, -1 or 1.
    var dodge = 0
    var fire = false, missile = false, next = false
}

/// Things that happened, for the sound, the rumble and the picture.
enum Event {
    case shot, theirShot(Vec), launched, theirLaunch, noLock, locked, warned
    case struck(Vec), glanced(Vec), killed(Vec, Kind, Int), hurt(shield: Bool, much: Double), shieldGone, shieldBack
    case crash, dodged, boost, jammed, cooled, chipped(Vec), burst(Vec), hulkHit(Vec), bared, breaking(Vec), group, cleared, lost, mended
}

struct Bolt {
    var at: Vec, going: Vec, mine: Bool, hurt: Double, age = 0.0
    static let speed = 620.0, theirs = 290.0, reach = 560.0
}

final class Rocket {
    var at: Vec, way: Vec, speed: Double, age = 0.0, gone = false
    let mine: Bool, foe: Foe?, atHulk: Bool
    init(_ at: Vec, _ way: Vec, mine: Bool, foe: Foe?, atHulk: Bool = false) {
        (self.at, self.way, self.mine, self.foe, self.atHulk) = (at, way, mine, foe, atHulk)
        speed = mine ? 160 : 60
    }
    var most: Double { mine ? 300 : atHulk ? 85 : 150 }
    var turn: Double { mine ? 2.6 : atHulk ? 0.8 : 1.05 }
}

struct Rock { var at: Vec, radius: Double, shape: Int, stance: Stance, spin: Double }

/// The mail boat or the carrier: big, slow and always the same way up.
final class Hulk {
    enum Kind { case mailBoat, tempest }
    let kind: Kind, full: Double
    var at: Vec, stance: Stance, life: Double, flash = 0.0
    /// When it started to break up.
    var broke: Double?
    let speed: Double
    /// The boxes it's made of, as the middle and half the size of each.
    let boxes: [(Vec, Vec)]

    init(_ kind: Kind, at: Vec, heading: Vec) {
        (self.kind, self.at, stance) = (kind, at, Stance(heading))
        switch kind {
        case .mailBoat:
            (full, speed) = (100, 14)
            boxes = [(Vec(-6, 0, 0), Vec(79, 11, 10))]
        case .tempest:
            (full, speed) = (1, 6)
            boxes = [(Vec(-45, 0, -1), Vec(105, 30, 16)), (Vec(118, 0, -1), Vec(57, 17, 10)), (Vec(-75, 0, -2), Vec(65, 46, 6)), (Vec(-86, 0, 28), Vec(26, 15, 13))]
        }
        life = full
    }

    /// Where the guns and the engines go on the carrier, and which side of it each is on.
    static let mounts: [(gun: Bool, at: Vec, up: Vec)] = [
        (true, Vec(30, 0, 15.5), Vec(0, 0, 1)), (true, Vec(-20, 0, 16.5), Vec(0, 0, 1)), (true, Vec(-125, 0, 17), Vec(0, 0, 1)),
        (true, Vec(40, 0, -17.5), Vec(0, 0, -1)), (true, Vec(-60, 0, -19), Vec(0, 0, -1)), (true, Vec(118, 0, 9), Vec(0, 0, 1)),
        (false, Vec(-152, -17, -1), Vec(-1, 0, 0)), (false, Vec(-152, 17, -1), Vec(-1, 0, 0)),
    ]

    func out(_ p: Vec) -> Vec { at + stance.out(p) }

    /// The shortest way out for something that far inside it, if it is.
    func push(_ p: Vec, _ pad: Double) -> Vec? {
        let q = stance.into(p - at)
        var best: Vec?
        for (middle, half) in boxes {
            let d = q - middle, room = half + Vec(repeating: pad)
            let deep = Vec(room.x - abs(d.x), room.y - abs(d.y), room.z - abs(d.z))
            guard deep.x > 0, deep.y > 0, deep.z > 0 else { continue }
            let out = deep.x < deep.y && deep.x < deep.z ? Vec(d.x < 0 ? -deep.x : deep.x, 0, 0)
                : deep.y < deep.z ? Vec(0, d.y < 0 ? -deep.y : deep.y, 0) : Vec(0, 0, d.z < 0 ? -deep.z : deep.z)
            if best == nil || size(out) > size(best!) { best = out }
        }
        return best.map(stance.out)
    }
}

final class Foe {
    enum Mood { case attack, away, loiter, evade, bomb }
    let kind: Kind
    var at: Vec, way: Stance, speed: Double, life: Double
    var flash = 0.0, mood = Mood.attack, clock = 0.0, goal = Vec()
    /// Until it can shoot again, how many it has left to shoot, and until the first of them.
    var load: Double, burst = 0, windup = 0.0, missile: Double
    /// How long you've had it in your sights, and until it can slip away again.
    var seen = 0.0, slip = 0.0
    var born = 0.0
    /// Where it is on the carrier, for the parts of one.
    let mount: Int?

    init(_ kind: Kind, at: Vec, way: Stance, mount: Int? = nil, load: Double = 1.5) {
        (self.kind, self.at, self.way, self.mount, self.load) = (kind, at, way, mount, load)
        (life, speed, missile) = (kind.life, kind.speed * 1.6, load + 5)
    }
    var velocity: Vec { way.f * speed }
}

final class You {
    static let shieldFull = 60.0, hullFull = 100.0, radius = 6.0
    var at = Vec(), way = Stance(), speed = 80.0
    /// How fast it's turning, right and up, and how far it leans into it.
    var rate = Point(), lean = 0.0
    var shield = You.shieldFull, hull = You.hullFull
    /// Since the last hit, for the shield to start coming back.
    var quiet = 99.0
    var heat = 0.0, jammed = false
    /// What's left to go faster with, and whether it has to fill up again first.
    var tank = 1.0, dry = false, boosting = false, braking = false
    /// A shove to the side: which way, and how long since.
    var dodge = 0, dodged = 9.0
    var missiles = 4
    var shove = Vec()
    var velocity: Vec { way.f * speed + shove }
}

final class Fight {
    static let step = 1.0 / 60, edge = 1900.0

    let level: Level, number: Int, mission: Mission
    let you = You()
    private(set) var foes: [Foe] = [], bolts: [Bolt] = [], rockets: [Rocket] = [], rocks: [Rock] = []
    private(set) var hulk: Hulk?
    private(set) var target: Foe?
    /// How near the missile is to having hold of the target, from 0 to 1.
    private(set) var lock = 0.0
    private(set) var time = 0.0, group = -1
    /// Until the next group arrives.
    private(set) var lull: Double? = 4.0
    /// Since the mission was won, and since it was lost.
    private(set) var won: Double?, lost: Double?
    /// Whether it was the mail boat that was lost.
    private(set) var boatLost = false
    private(set) var score: Int, shots = 0, hits = 0, kills = 0, streak = 1
    private(set) var events: [Event] = []
    /// Which way each recent hit came from.
    private(set) var wounds: [(from: Vec, age: Double)] = []
    var dice: Dice
    private var reload = 0.0, side = 1.0, since = 99.0, held = false, missileHeld = false, nextHeld = false, crashed = 0.0, idle = 0.0

    init(level: Level, mission number: Int, score: Int = 0, seed: UInt64 = .random(in: 0...9999)) {
        (self.level, self.number, self.score) = (level, number, score)
        mission = Mission.all[number]
        dice = Dice(state: seed)
        switch mission.hulk {
        case .mailBoat: hulk = Hulk(.mailBoat, at: Vec(70, 260, -30), heading: Vec(-0.35, 1, 0.02))
        case .tempest:
            hulk = Hulk(.tempest, at: Vec(-120, 950, -40), heading: Vec(1, -0.25, 0))
            for (i, m) in Hulk.mounts.enumerated() {
                foes.append(Foe(m.gun ? .turret : .engine, at: hulk!.out(m.at), way: hulk!.stance, mount: i, load: 2 + Double(i) * 0.4))
            }
        case nil: break
        }
        while rocks.count < mission.rocks {
            let p = Vec(dice.roll(-1300...1300), dice.roll(-1300...1300), dice.roll(-1...1) * dice.roll(0...420))
            let r = 10 + pow(dice.roll(0...1), 2.5) * 52
            // Room to start in, and to get between them.
            guard size(p) > 170 + r, !(abs(p.x) < 60 + r && p.y > 0 && p.y < 500 && abs(p.z) < 50 + r),
                  !rocks.contains(where: { size($0.at - p) < $0.radius + r + 45 }) else { continue }
            let way = Stance(unit(Vec(dice.roll(-1...1), dice.roll(-1...1), dice.roll(-0.9...0.9))))
            rocks.append(Rock(at: p, radius: r, shape: rocks.count, stance: way, spin: dice.roll(-0.12...0.12)))
        }
    }

    var fighters: [Foe] { foes.filter { $0.kind.flies } }
    var dead: Bool { lost != nil }
    var over: Bool { lost != nil || won != nil }
    /// The carrier's engines can't be hurt while it has guns.
    var guarded: Bool { foes.contains { $0.kind == .turret } }
    func open(_ foe: Foe) -> Bool { foe.kind != .engine || !guarded }
    /// Whether it's on the far side of the carrier.
    func hidden(_ foe: Foe) -> Bool {
        guard let mount = foe.mount, let hulk else { return false }
        return dot(unit(you.at - foe.at), hulk.stance.out(Hulk.mounts[mount].up)) < 0.05
    }
    func say(_ event: Event) { events.append(event) }

    // MARK: Time

    func update(_ drive: Drive) {
        let dt = Fight.step
        events = []
        time += dt
        since += dt
        if lost != nil { lost! += dt }
        if won != nil { won! += dt }
        for i in wounds.indices { wounds[i].age += dt }
        wounds.removeAll { $0.age > 1.5 }
        fly(lost == nil ? drive : Drive(throttle: -0.4), dt)
        choose(drive)
        if !over { shoot(drive, dt) }
        if let hulk {
            hulk.at += hulk.stance.f * (hulk.speed * dt * (hulk.broke == nil ? 1 : 0.4))
            hulk.flash = max(0, hulk.flash - dt * 6)
        }
        for i in rocks.indices { rocks[i].stance.turn(right: rocks[i].spin * dt, up: rocks[i].spin * dt * 0.6) }
        for foe in foes { think(foe, dt) }
        move(dt)
        if !over { knock(dt) }
        foes.removeAll { $0.life <= 0 }
        if !over { arrive(dt) }
    }

    // MARK: Flying

    private func fly(_ drive: Drive, _ dt: Double) {
        let y = you
        // Speed: easy to get and lose, and matched to whoever you're close behind.
        if drive.throttle > 0.4, !y.dry, y.tank > 0 {
            if !y.boosting { say(.boost) }
            y.boosting = true
            y.tank -= dt * 0.30
            if y.tank <= 0 { (y.tank, y.dry) = (0, true) }
        } else {
            y.boosting = false
            y.tank = min(1, y.tank + dt * 0.17)
            if y.tank > 0.3 { y.dry = false }
        }
        y.braking = drive.throttle < -0.4
        var want = y.boosting ? 175.0 : y.braking ? 36 : 82
        if !y.boosting, !y.braking, let t = target, t.kind.flies {
            let way = t.at - y.at, far = size(way)
            if far < 190, dot(way, y.way.f) > far * 0.93, dot(t.way.f, y.way.f) > 0.3 { want = clamp(t.speed + (far - 85) * 0.5, 36, 82) }
        }
        y.speed += (want - y.speed) * min(1, dt * (want > y.speed ? 2.2 : 2.8))

        // Turning: tighter with the brakes on, wider going fast, and a little slower with somebody
        // in the sight, so that the last bit of aiming is easy.
        var best = y.boosting ? 0.85 : y.braking ? 1.75 : 1.25
        if let t = target, let p = lead(t) {
            let off = acos(clamp(dot(unit(p - y.at), y.way.f), -1, 1))
            best *= 1 - 0.40 * ease(0.16, 0.05, off)
        }
        var steer = drive.steer
        if steer.length > 1 { steer = steer.unit }
        // The edge of the fight turns you back by itself.
        let out = size(y.at), home = y.way.into(y.at * -1 / max(1, out))
        if out > Fight.edge + 150 {
            let pull = min(1, (out - Fight.edge - 150) / 150), to = Point(x: home.y, y: home.z).unit
            if home.x < 0.9 { steer = steer * (1 - pull) + to * pull }
        }
        let quick = min(1, dt * 9)
        y.rate += (steer * best - y.rate) * quick
        y.way.turn(right: y.rate.x * dt, up: y.rate.y * dt)
        // Comes level by itself, unless you're going over the top.
        let tilt = atan2(y.way.r.z, y.way.u.z), flat = 1 - y.way.f.z * y.way.f.z
        y.way.turn(over: clamp(tilt, -1, 1) * flat * (1 - 0.9 * min(1, abs(steer.y))) * 1.3 * dt)
        y.lean += (y.rate.x * 0.24 - y.lean) * min(1, dt * 5)

        // A shove to one side.
        y.dodged += dt
        if drive.dodge != 0, y.dodged > 0.85 {
            (y.dodge, y.dodged) = (drive.dodge, 0)
            say(.dodged)
        }
        let push = y.dodged < 0.42 ? sin(y.dodged / 0.42 * .pi) * 135 * Double(y.dodge) : 0
        y.shove = y.way.r * push
        y.at += y.velocity * dt
        y.quiet += dt
        if y.quiet > 4, y.shield < You.shieldFull, lost == nil {
            if y.shield <= 0 { say(.shieldBack) }
            y.shield = min(You.shieldFull, y.shield + dt * 14)
        }
    }

    // MARK: Aiming

    /// Where to shoot for a shot to meet somebody.
    func lead(_ foe: Foe) -> Vec? {
        let going = foe.mount == nil ? foe.velocity : hulk.map { $0.stance.f * $0.speed } ?? Vec()
        return Fight.meet(you.at, foe.at, going, Bolt.speed)
    }

    static func meet(_ from: Vec, _ at: Vec, _ going: Vec, _ speed: Double) -> Vec? {
        let d = at - from, a = dot(going, going) - speed * speed, b = 2 * dot(d, going), c = dot(d, d), inside = b * b - 4 * a * c
        guard inside >= 0, abs(a) > 1e-9 else { return nil }
        let t = (-b - inside.squareRoot()) / (2 * a)
        return t > 0 ? at + going * t : nil
    }

    private func off(_ foe: Foe) -> Double { acos(clamp(dot(unit(foe.at - you.at), you.way.f), -1, 1)) }

    /// Stays with whoever you're after, until somebody else is right in front of you or you ask.
    private func choose(_ drive: Drive) {
        let asked = drive.next && !nextHeld
        nextHeld = drive.next
        let all = foes.filter { $0.life > 0 && open($0) }
        if let t = target, t.life <= 0 || !all.contains(where: { $0 === t }) { target = nil }
        func worth(_ f: Foe) -> Double { off(f) * 500 + size(f.at - you.at) * (f.kind.flies ? 1 : 1.6) + (hidden(f) ? 900 : 0) - (mission.hulk == .mailBoat && f.kind == .gale ? 700 : 0) }
        let was = target
        if asked, all.count > 1 {
            let order = all.sorted { off($0) < off($1) }
            target = order[((order.firstIndex { $0 === was } ?? -1) + 1) % order.count]
        } else if target == nil || (hidden(target!) && all.contains { $0.mount != nil && !hidden($0) }) {
            target = all.min { worth($0) < worth($1) }
        } else if let t = target, off(t) > 0.45, let near = all.min(by: { off($0) < off($1) }), off(near) < 0.10, size(near.at - you.at) < 700 {
            target = near
        }
        if target !== was { lock = 0 }
    }

    private func shoot(_ drive: Drive, _ dt: Double) {
        let y = you
        reload -= dt
        y.heat = max(0, y.heat - dt * (y.jammed ? 0.45 : 0.34))
        if y.jammed, y.heat < 0.25 {
            y.jammed = false
            say(.cooled)
        }
        if drive.fire, !y.jammed, reload <= 0 {
            reload = 0.105
            side = -side
            let muzzle = y.at + y.way.out(Vec(6, 6.4 * side, -2.2))
            // Towards a point ahead, or the target when it's as good as in the sight.
            var spot = y.at + y.way.f * (target.map { max(120, size($0.at - y.at)) } ?? 500)
            if let t = target, size(t.at - y.at) < Bolt.reach + 40, let p = lead(t), acos(clamp(dot(unit(p - y.at), y.way.f), -1, 1)) < level.help { spot = p }
            let way = unit(spot - muzzle) + Vec(dice.roll(-1...1), dice.roll(-1...1), dice.roll(-1...1)) * 0.0035
            bolts.append(Bolt(at: muzzle, going: way * Bolt.speed, mine: true, hurt: 8))
            shots += 1
            y.heat += 0.068
            say(.shot)
            if y.heat >= 1 {
                y.jammed = true
                say(.jammed)
            }
        }
        // The missile takes hold of whoever stays near the middle.
        let was = lock
        if let t = target, y.missiles > 0, size(t.at - y.at) < 620, off(t) < 0.22 { lock = min(1, lock + dt / 1.1) } else { lock = max(0, lock - dt * 1.5) }
        if lock >= 1, was < 1 { say(.locked) }
        if drive.missile, !missileHeld {
            if lock >= 1, let t = target, y.missiles > 0 {
                y.missiles -= 1
                lock = 0
                rockets.append(Rocket(y.at + y.way.out(Vec(2, 0, -3)), y.way.f, mine: true, foe: t))
                say(.launched)
            } else { say(.noLock) }
        }
        missileHeld = drive.missile
    }

    func theyShoot(_ from: Vec, _ way: Vec, _ hurt: Double) {
        let s = level.slop
        let off = Vec(dice.roll(-s...s), dice.roll(-s...s), dice.roll(-s...s))
        bolts.append(Bolt(at: from, going: unit(way + off) * Bolt.theirs, mine: false, hurt: hurt))
        say(.theirShot(from))
    }
    func theyLaunch(_ foe: Foe, atHulk: Bool = false) {
        rockets.append(Rocket(foe.at + foe.way.out(Vec(0, 0, -3)), foe.way.f, mine: false, foe: nil, atHulk: atHulk))
        say(.theirLaunch)
    }

    // MARK: Hitting

    /// How near a straight line comes to a place.
    private func miss(_ a: Vec, _ b: Vec, _ p: Vec) -> Double {
        let d = b - a, t = clamp(dot(p - a, d) / max(1e-9, dot(d, d)), 0, 1)
        return size(a + d * t - p)
    }

    private func move(_ dt: Double) {
        for i in bolts.indices {
            let a = bolts[i].at, b = a + bolts[i].going * dt
            bolts[i].at = b
            bolts[i].age += dt
            var spent = bolts[i].age > (bolts[i].mine ? Bolt.reach / Bolt.speed : 2.4)
            if bolts[i].mine {
                if let foe = foes.first(where: { $0.life > 0 && miss(a, b, $0.at) < $0.kind.radius }) {
                    spent = true
                    if open(foe) {
                        hits += 1
                        hit(foe, bolts[i].hurt, b)
                    } else { say(.glanced(b)) }
                } else if let rocket = rockets.first(where: { !$0.mine && !$0.gone && miss(a, b, $0.at) < 7 }) {
                    (rocket.gone, spent) = (true, true)
                    hits += 1
                    score += Int(50 * level.pay)
                    say(.burst(rocket.at))
                }
            } else if !over, miss(a - you.velocity * dt, b, you.at) < You.radius {
                spent = true
                hurt(bolts[i].hurt, from: bolts[i].going * -1)
            }
            if !spent, let hulk, hulk.push(b, 0) != nil {
                spent = true
                hulk.flash = max(hulk.flash, 0.25)
                say(.hulkHit(b))
            }
            if !spent, rocks.contains(where: { abs($0.at.x - b.x) < $0.radius + 12 && miss(a, b, $0.at) < $0.radius * 0.92 }) {
                spent = true
                say(.chipped(b))
            }
            if spent { bolts[i].age = 99 }
        }
        bolts.removeAll { $0.age >= 99 }

        for r in rockets where !r.gone {
            r.age += dt
            r.speed += (r.most - r.speed) * min(1, dt * 1.8)
            let goal: Vec? = r.mine ? (r.foe!.life > 0 ? r.foe!.at : nil) : r.atHulk ? hulk?.at : over ? nil : you.at
            if let goal {
                let to = goal - r.at, far = size(to)
                // Aims ahead of whoever it's after, but a dodge close by leaves it behind.
                let going = r.mine ? r.foe!.velocity : r.atHulk ? Vec() : you.way.f * you.speed
                let want = unit(to + going * min(1.5, far / r.speed) * 0.8)
                let slipped = !r.mine && !r.atHulk && you.dodged < 0.5 && far < 170
                if !slipped { r.way = Fight.toward(r.way, want, r.turn * dt) }
                if far < (r.mine ? r.foe!.kind.radius + 6 : r.atHulk ? 0 : 9) {
                    r.gone = true
                    say(.burst(r.at))
                    if r.mine { hit(r.foe!, 70, r.at) } else { hurt(26, from: r.way * -1) }
                }
            }
            r.at += r.way * (r.speed * dt)
            if let hulk, hulk.push(r.at, 1) != nil {
                r.gone = true
                say(.burst(r.at))
                if r.atHulk, !over { wreck(8 * level.hurt) }
            }
            if r.age > (r.mine ? 5 : r.atHulk ? 14 : 7) || rocks.contains(where: { size($0.at - r.at) < $0.radius }) {
                if !r.gone { say(.burst(r.at)) }
                r.gone = true
            }
        }
        rockets.removeAll { $0.gone }
    }

    /// Turns one way towards another, but no further than `most`.
    static func toward(_ a: Vec, _ b: Vec, _ most: Double) -> Vec {
        let angle = acos(clamp(dot(a, b), -1, 1))
        guard angle > most else { return b }
        var side = b - a * dot(a, b)
        if size(side) < 1e-6 { side = Stance(a).r }
        return unit(a * cos(most) + unit(side) * sin(most))
    }

    private func hit(_ foe: Foe, _ much: Double, _ at: Vec) {
        guard foe.life > 0 else { return }
        foe.life -= much
        foe.flash = 1
        say(.struck(at))
        guard foe.life <= 0 else { return }
        kills += 1
        streak = since < 14 ? min(5, streak + 1) : 1
        since = 0
        let paid = Int(Double(foe.kind.pay * streak) * level.pay)
        score += paid
        say(.killed(foe.at, foe.kind, paid))
        if foe.kind == .turret, !foes.contains(where: { $0.kind == .turret && $0.life > 0 }) { say(.bared) }
        if foe.kind == .engine, !foes.contains(where: { $0.kind == .engine && $0.life > 0 }), let hulk {
            hulk.broke = time
            score += Int(3000 * level.pay)
            say(.breaking(hulk.at))
        }
    }

    private func hurt(_ base: Double, from: Vec) {
        guard !over else { return }
        let much = base * level.hurt
        let held = you.shield > 0
        you.quiet = 0
        wounds.append((unit(from), 0))
        if held {
            you.shield -= much
            if you.shield <= 0 {
                // The shield takes the whole of the hit that breaks it.
                you.shield = 0
                say(.shieldGone)
            }
        } else { you.hull -= much }
        say(.hurt(shield: held, much: much))
        if you.hull <= 0 {
            (you.hull, lost) = (0, 0)
            say(.lost)
        }
    }

    private func wreck(_ much: Double) {
        guard let hulk, !over else { return }
        hulk.life -= much
        hulk.flash = 1
        if hulk.life <= 0 {
            (hulk.life, hulk.broke, lost, boatLost) = (0, time, 0, true)
            say(.breaking(hulk.at))
            say(.lost)
        }
    }

    /// Bumping into things.
    private func knock(_ dt: Double) {
        crashed = max(0, crashed - dt)
        func bump(_ out: Vec, _ much: Double) {
            you.at += out
            // Off it, not into it again.
            let n = unit(out), into = dot(you.way.f, n)
            if into < 0.2 { you.way = Stance(unit(you.way.f - n * (into - 0.45)), up: you.way.u) }
            you.speed *= 0.6
            guard crashed == 0 else { return }
            crashed = 0.7
            say(.crash)
            hurt(much, from: n * -1)
        }
        if let hulk, let out = hulk.push(you.at, 5) { bump(out, 16) }
        for rock in rocks {
            let d = you.at - rock.at, room = rock.radius * 0.95 + 5
            if dot(d, d) < room * room { bump(unit(d) * (room - size(d)), 18) }
        }
        for foe in foes where foe.life > 0 && foe.kind.flies {
            let d = you.at - foe.at, room = 6 + foe.kind.radius * 0.6
            guard dot(d, d) < room * room else { continue }
            bump(unit(d) * (room - size(d)), 14)
            hit(foe, 20, foe.at)
        }
        for foe in foes where foe.kind.flies && foe.life > 0 {
            if let hulk, let out = hulk.push(foe.at, 4) { foe.at += out }
            for rock in rocks where size(foe.at - rock.at) < rock.radius + 4 { foe.at = rock.at + unit(foe.at - rock.at) * (rock.radius + 4) }
        }
    }

    // MARK: Who comes

    private func arrive(_ dt: Double) {
        if let left = lull {
            lull = left - dt
            if left <= dt {
                lull = nil
                group += 1
                bring(mission.groups[group])
                say(.group)
            }
            return
        }
        guard !foes.contains(where: { $0.kind.flies }) else { return idle = 0 }
        if group + 1 < mission.groups.count {
            lull = 3.2
            mend()
        } else if let hulk, hulk.kind == .tempest, hulk.broke == nil {
            // The carrier sends out more for as long as it can.
            idle += dt
            if idle > 18 {
                idle = 0
                bring([.gust, .gust])
            }
        } else {
            won = 0
            bolts.removeAll { !$0.mine }
            rockets.removeAll { !$0.mine }
            score += Int((1000 + Double(shots > 0 ? 2000 * hits / shots : 0) + you.hull * 5) * level.pay)
            if let hulk, hulk.kind == .mailBoat { score += Int(hulk.life * 20 * level.pay) }
            say(.cleared)
        }
    }

    /// Between groups there's time to patch things up.
    private func mend() {
        you.hull = min(You.hullFull, you.hull + 25)
        you.missiles = min(4, you.missiles + 1)
        say(.mended)
    }

    private func bring(_ kinds: [Kind]) {
        // From in front of you, so you see them come, or out of the carrier.
        let y = you
        var way = unit(Vec(y.way.f.x, y.way.f.y, y.way.f.z * 0.3))
        if size(y.at + way * 800) > Fight.edge { way = unit(y.at * -1) }
        let side = unit(cross(way, Vec(0, 0, 1)))
        for (i, kind) in kinds.enumerated() {
            let wide = (Double(i) - Double(kinds.count - 1) / 2) * 60
            var at = y.at + way * dice.roll(640...760) + side * (wide + dice.roll(-15...15)) + Vec(0, 0, dice.roll(-40...60))
            var to = unit(y.at - at)
            if let hulk, hulk.kind == .tempest, hulk.broke == nil {
                let door = i % 2 == 0 ? 1.0 : -1.0
                at = hulk.out(Vec(40 - Double(i) * 14, door * 42, -2))
                to = hulk.stance.r * door
            } else if let hulk, hulk.kind == .mailBoat, kind == .gale {
                // The ones after the mail boat have a longer way to come.
                at = hulk.at + unit(way + side * dice.roll(-0.7...0.7) + Vec(0, 0, dice.roll(-0.1...0.35))) * 900
                to = unit(hulk.at - at)
            }
            for rock in rocks where size(at - rock.at) < rock.radius + 20 { at = rock.at + unit(at - rock.at) * (rock.radius + 20) }
            let foe = Foe(kind, at: at, way: Stance(to), load: dice.roll(1.0...2.5))
            foe.born = time
            foe.mood = kind == .gale && hulk != nil ? .bomb : foes.filter { $0.mood == .attack && $0.kind.flies }.count < level.attackers ? .attack : .loiter
            foe.clock = foe.mood == .attack ? 14 : 3
            foe.goal = y.at + way * 380 + side * (wide * 3) + Vec(0, 0, 50)
            foes.append(foe)
        }
    }

    /// On to the last group, for trying things out.
    func skip() {
        for foe in foes where foe.kind.flies { foe.life = 0 }
        foes.removeAll { $0.life <= 0 }
        (group, lull) = (mission.groups.count - 2, 0.5)
    }
}

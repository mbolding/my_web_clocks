// Battle — the rules: the tanks, how they move on two treads, their shells, and the enemies'
// wits. It knows nothing of drawing, sound or controllers, so a bot can fight a battle too.
//
// A tank's armour is thick in front and thin behind, for you and for them, and the ground
// stops shells. So the skill is in where you stand: hull down behind a ridge with only the
// turret over it, or round at somebody's side.

import Foundation

enum Level: Int, CaseIterable {
    case easy, normal, hard
    var name: String { ["EASY", "NORMAL", "HARD"][rawValue] }
    /// How much a hit takes off you, how far off the enemies aim, how long they take to load, and what is paid.
    var hurt: Double { [0.6, 1, 1.45][rawValue] }
    var miss: Double { [1.7, 1, 0.6][rawValue] }
    var wait: Double { [1.35, 1, 0.8][rawValue] }
    var pay: Int { [1, 2, 3][rawValue] }
}

/// What the driver is doing: each tread from -1 (full back) to 1, the trigger, and how far the sight is zoomed.
struct Drive {
    var left = 0.0, right = 0.0
    var fire = false
    var zoom = 0.0

    /// One stick's worth: ahead with y, round with x.
    static func mixed(_ x: Double, _ y: Double) -> (Double, Double) {
        let bend = x * abs(x) * 0.35 + x * 0.35
        return (clamp(y + bend, -1, 1), clamp(y - bend, -1, 1))
    }
}

enum Make {
    case scout, medium, heavy, landship

    var speed: Double { switch self { case .scout: 15; case .medium: 9; case .heavy: 6; case .landship: 4.5 } }
    var spin: Double { switch self { case .scout: 1.3; case .medium: 0.8; case .heavy: 0.38; case .landship: 0.22 } }
    var life: Int { switch self { case .scout: 1; case .medium: 2; case .heavy: 5; case .landship: 14 } }
    /// Half its length and width, and its height.
    var body: Vec {
        switch self {
        case .scout: Vec(3.2, 2.0, 2.8)
        case .medium: Vec(4.0, 2.4, 3.5)
        case .heavy: Vec(4.8, 3.0, 4.0)
        case .landship: Vec(10, 4.6, 7.5)
        }
    }
    var load: Double { switch self { case .scout: 3.4; case .medium: 3.2; case .heavy: 4.6; case .landship: 2.1 } }
    /// What its shell takes off a tank's side.
    var punch: Double { switch self { case .scout: 9; case .medium: 15; case .heavy: 25; case .landship: 18 } }
    var worth: Int { switch self { case .scout: 200; case .medium: 300; case .heavy: 700; case .landship: 4000 } }

    /// What one of your shells does to it.
    func damage(_ face: Face) -> Int {
        switch (self, face) {
        case (.scout, _): 1
        case (_, .front): 1
        case (.medium, _): 2
        case (.heavy, .side): 3
        case (.heavy, .rear): 5
        case (.landship, .side): 2
        case (.landship, .rear): 4
        }
    }
}

enum Face { case front, side, rear }

enum Event {
    case fired, enemyFired(Vec), loaded
    /// One of yours glanced off, or went in.
    case bounced(Vec), struck(Vec, Face)
    case killed(Vec, Make, Int), hurt(Face, Double), dug(Vec, Double), whizz, felled(Vec)
    /// An enemy has you in its sights.
    case aimed
    case crate, group(Int), cleared, lost
}

final class Tank {
    let make: Make
    var at: Point
    var z = 0.0
    var heading: Double
    /// How fast each tread is going, metres a second.
    var left = 0.0, right = 0.0
    var turret: Double
    /// How it sits on the ground: nose up, and right side down.
    var pitch = 0.0, roll = 0.0
    var life: Int
    var dead = false, age = 0.0, flash = 0.0
    var sees = false

    // What an enemy has in mind.
    fileprivate var goal: Point?
    fileprivate var clock = 0.0, load: Double, windup = 0.0, hand = 1.0, shots = 0, stuck = 0.0
    fileprivate var error = Point()

    init(_ make: Make, at: Point, heading: Double) {
        (self.make, self.at, self.heading, turret) = (make, at, heading, heading)
        life = make.life
        load = make.load
    }

    var forward: Point { headed(heading) }
    var speed: Double { (left + right) / 2 }
    var velocity: Point { forward * speed }
    var middle: Vec { Vec(at.x, at.y, z + make.body.z * 0.42) }
    var crown: Vec { Vec(at.x, at.y, z + make.body.z * 0.85) }
    /// About to fire, for the glint that gives it away.
    var glint: Double { windup }

    /// Moves on two treads, each heading for its wanted speed (-1 to 1 of the tank's best).
    func roll(_ wantLeft: Double, _ wantRight: Double, best: Double, spin: Double, _ dt: Double, on land: Land) {
        func toward(_ now: Double, _ want: Double) -> Double {
            let aim = want * best * (want < 0 ? 0.65 : 1)
            // Quicker to stop than to start.
            let rate = (abs(aim) < abs(now) || aim * now < 0 ? 24.0 : 11.0) * dt
            return now + clamp(aim - now, -rate, rate)
        }
        left = toward(left, wantLeft)
        right = toward(right, wantRight)
        heading = turn(heading + (left - right) / (2 * best) * spin * dt)
        let way = forward, going = speed
        // Uphill is slow, and a bank is too steep to climb.
        let rise = (land.height(at + way * (going < 0 ? -3 : 3)) - land.height(at)) / 3
        let grip = rise > 0 ? max(0, 1 - rise * 0.95) : min(1.25, 1 - rise * 0.35)
        at += way * (going * grip * dt)
        at = Point(x: at.x - 1024 * (at.x / 1024).rounded(.down), y: at.y - 1024 * (at.y / 1024).rounded(.down))
        settle(dt, on: land)
    }

    func settle(_ dt: Double, on land: Land) {
        let f = forward, r = Point(x: f.y, y: -f.x), l = make.body.x * 0.8, w = make.body.y * 0.8
        let front = land.height(at + f * l), back = land.height(at + f * -l)
        let starboard = land.height(at + r * w), port = land.height(at + r * -w)
        let pull = min(1, dt * 9)
        pitch += (atan2(front - back, 2 * l) - pitch) * pull
        roll += (atan2(port - starboard, 2 * w) - roll) * pull
        z += (max((front + back) / 2, (port + starboard) / 2, land.height(at) - 0.3) - z) * min(1, dt * 14)
    }

    /// Which side of it something going that way comes in at.
    func face(_ going: Vec) -> Face {
        let c = -Point(x: going.x, y: going.y).unit.along(forward)
        return c > 0.62 ? .front : c < -0.62 ? .rear : .side
    }

    /// Whether a place is inside it, give or take.
    func holds(_ p: Vec, _ extra: Double = 0) -> Bool {
        let way = Land.way(at, Point(x: p.x, y: p.y)), f = forward, up = p.z - z
        return abs(way.along(f)) < make.body.x + extra && abs(way.x * f.y - way.y * f.x) < make.body.y + extra
            && up > -0.5 && up < make.body.z + extra
    }
}

extension Point {
    func along(_ other: Point) -> Double { x * other.x + y * other.y }
}

struct Shell {
    var at: Vec, going: Vec
    /// Whose it is: nil for yours.
    var from: Make?
    var age = 0.0
    var passed = false
}

struct Plant {
    var at: Point, z: Double, size: Double
    /// When it was knocked down, and which way it fell.
    var fell: Double?
    var way = 0.0
}

final class Battle {
    static let step = 1.0 / 60
    static let gravity = 12.0, speed = 150.0, theirs = 92.0
    static let reload = 2.2
    /// How far your eye and your gun are above the ground.
    static let eye = 3.9, gun = 3.3

    let level: Level
    let field: Int
    let land: Land
    let you: Tank
    private(set) var enemies: [Tank] = []
    private(set) var shells: [Shell] = []
    private(set) var plants: [Plant] = []
    private(set) var crate: Point?
    private(set) var events: [Event] = []
    private(set) var time = 0.0
    /// Your armour, out of a hundred.
    private(set) var armour = 100.0
    private(set) var score: Int
    /// Hits without a miss in between, which pay more and more.
    private(set) var streak = 0
    private(set) var shots = 0, hits = 0
    /// How long until the gun is loaded.
    private(set) var load = 0.0
    /// How far, in radians, a shot can go astray: wide on the move, nothing standing still.
    private(set) var wander = 0.05
    private(set) var zoom = 0.0
    private(set) var group = 0
    /// Seconds until the next group comes, or since the field was won.
    private(set) var lull: Double? = 3
    private(set) var won: Double?
    /// Where the gun is laid: the place a shell would land.
    private(set) var aim = Vec()
    /// The enemy the gun is laid for, if there's one near the sight.
    private(set) var target: Tank?
    /// Where to point to hit it, given how it's moving.
    private(set) var lead: Vec?
    /// Hidden up to the turret from an enemy who can see you.
    private(set) var hullDown = false
    /// The way the last few hits came from, and how long ago.
    private(set) var wounds: [(from: Double, age: Double)] = []
    private var dice: Dice
    private var looked = 0.0, marked = Point(), whom = 0
    var dead: Bool { you.dead }
    var look: Field { land.look }
    var pay: Int { min(5, 1 + streak / 2) }
    var left: Int { enemies.filter { !$0.dead }.count }

    init(level: Level, field: Int, score: Int = 0, seed: UInt64 = .random(in: 0...9999)) {
        (self.level, self.field, self.score) = (level, field, score)
        dice = Dice(state: seed &* 31 &+ 5)
        let land = Land(Field.all[field], seed: seed &+ UInt64(field) &* 1000)
        self.land = land
        // Start somewhere fairly level.
        var best = Point(), least = Double.infinity
        for _ in 0..<60 {
            let p = Point(x: dice.roll(0...1023), y: dice.roll(0...1023)), h = land.height(p)
            let slope = (0..<8).map { abs(land.height(p + Point(angle: Double($0) * .pi / 4, 9)) - h) }.max()!
            if slope < least { (best, least) = (p, slope) }
        }
        you = Tank(.medium, at: best, heading: dice.roll(-3...3))
        you.z = land.height(best)
        for _ in 0..<land.look.plants {
            let p = Point(x: dice.roll(0...1023), y: dice.roll(0...1023))
            guard Land.way(p, best).length > 14 else { continue }
            plants.append(Plant(at: p, z: land.height(p), size: dice.roll(0.7...1.35), way: dice.roll(0...6)))
        }
        lay(Battle.step)
    }

    // MARK: Time

    func update(_ drive: Drive) {
        let dt = Battle.step
        events = []
        time += dt
        zoom += (clamp(drive.zoom, 0, 1) - zoom) * min(1, dt * 9)
        wounds = wounds.map { ($0.from, $0.age + dt) }.filter { $0.age < 1.6 }
        you.flash = max(0, you.flash - dt * 3)
        if !you.dead { move(drive, dt) }
        for i in enemies.indices { think(enemies[i], dt) }
        shove()
        fly(dt)
        lay(dt)
        looked -= dt
        if looked <= 0 {
            looked = 0.2
            look(around: ())
        }
        muster(dt)
    }

    private func move(_ drive: Drive, _ dt: Double) {
        // Slower in the hand while looking down the sight, or while it passes over somebody.
        var spin = 1.05 * (1 - 0.62 * zoom)
        if let target, level != .hard {
            let off = abs(turn(bearing(Land.way(you.at, target.at)) - you.heading))
            if off < 0.035 { spin *= 0.6 }
        }
        let was = you.heading
        you.roll(drive.left, drive.right, best: 14 * (1 - 0.4 * zoom), spin: spin, dt, on: land)
        let turning = abs(turn(you.heading - was)) / dt
        let steady = 0.0015 + min(0.05, abs(you.speed) * 0.0028 + turning * 0.022)
        wander += (steady - wander) * min(1, dt * (steady > wander ? 7 : 3.2))
        if load > 0 {
            load = max(0, load - dt)
            if load == 0 { events.append(.loaded) }
        }
        if drive.fire, load == 0 { fire() }
        // The prints of both treads.
        if Land.way(marked, you.at).length > 0.9 {
            marked = you.at
            let f = you.forward, side = Point(x: f.y, y: -f.x) * 1.9
            for s in [-1.0, 1] { land.mark(you.at + side * s + f * -3) }
        }
        for i in plants.indices where plants[i].fell == nil && look.growth != .rock {
            let way = Land.way(you.at, plants[i].at)
            if way.length < 3 { fell(i, bearing(way)) }
        }
        if let crate, Land.way(you.at, crate).length < 5 {
            self.crate = nil
            armour = min(100, armour + 40)
            events.append(.crate)
        }
    }

    private func fell(_ i: Int, _ way: Double) {
        (plants[i].fell, plants[i].way) = (time, way)
        events.append(.felled(Vec(plants[i].at.x, plants[i].at.y, plants[i].z)))
    }

    private var muzzle: Vec { Vec(you.at.x, you.at.y, you.z + Battle.gun) }
    var eye: Vec { Vec(you.at.x, you.at.y, you.z + Battle.eye) }

    /// The climb needed to land a shell that far off and that much higher, or nil if it's out of reach.
    static func climb(_ far: Double, _ up: Double, _ speed: Double) -> Double? {
        let v = speed * speed, g = gravity, inside = v * v - g * (g * far * far + 2 * up * v)
        guard inside >= 0, far > 0.1 else { return nil }
        return atan((v - inside.squareRoot()) / (g * far))
    }

    /// Lays the gun: at the range of whoever is near the sight, or else on the ground ahead.
    private func lay(_ dt: Double) {
        var least = 0.16, found: Tank?
        for enemy in enemies where !enemy.dead && enemy.sees {
            let way = Land.way(you.at, enemy.at), off = abs(turn(bearing(way) - you.heading))
            // Whoever was in the sight keeps it unless another is clearly nearer the middle.
            let score = off * (enemy === target ? 0.7 : 1) + way.length * 0.00005
            if way.length < 420, score < least { (least, found) = (score, enemy) }
        }
        target = found
        lead = nil
        let f = you.forward
        if let target {
            let way = Land.way(you.at, target.at), far = way.length
            // The lowest part of it that shows over the ground.
            var spot = target.middle
            if !land.clear(eye, spot) { spot = target.crown }
            let on = you.at + f * far
            aim = Vec(on.x, on.y, spot.z)
            let ahead = target.velocity * (far / Battle.speed)
            lead = Vec(target.at.x + ahead.x, target.at.y + ahead.y, spot.z)
        } else {
            let from = eye
            var far = 20.0
            while far < 260 {
                let p = you.at + f * far
                if land.height(p) > from.z - far * 0.012 { break }
                far += 2
            }
            let p = you.at + f * far
            aim = Vec(p.x, p.y, max(land.height(p), from.z - far * 0.012))
        }
    }

    private func fire() {
        load = Battle.reload
        shots += 1
        let way = Land.way(muzzle, aim), far = Point(x: way.x, y: way.y).length
        let stray = Point(angle: dice.roll(0...2 * .pi), wander * dice.roll(0...1))
        let flat = headed(you.heading + stray.x), up = (Battle.climb(far, way.z, Battle.speed) ?? 0.1) + stray.y * 0.4
        let going = Vec(flat.x * cos(up), flat.y * cos(up), sin(up))
        shells.append(Shell(at: muzzle + going * 4, going: going * Battle.speed))
        wander = min(0.06, wander + 0.03)
        events.append(.fired)
    }

    // MARK: Shells

    private func fly(_ dt: Double) {
        for i in shells.indices {
            for _ in 0..<4 {
                shells[i].at += shells[i].going * (dt / 4)
                shells[i].going.z -= Battle.gravity * dt / 4
                if lands(&shells[i]) {
                    shells[i].age = 99
                    break
                }
            }
            shells[i].age += dt
        }
        shells.removeAll { $0.age > 6 }
    }

    /// Whether a shell has hit something, and what came of it.
    private func lands(_ shell: inout Shell) -> Bool {
        let p = shell.at
        for enemy in enemies where enemy.holds(p, shell.from == nil ? 0.35 : 0) {
            if let from = shell.from, from == enemy.make, shell.age < 0.3 { continue }
            guard shell.from == nil, !enemy.dead else {
                burst(p, 1.5)
                return true
            }
            strike(enemy, shell)
            return true
        }
        if let from = shell.from, !you.dead {
            let way = Land.way(you.at, Point(x: p.x, y: p.y)).length
            if you.holds(p) {
                wound(shell, from)
                return true
            }
            if way < 9, !shell.passed, p.z < you.z + 9 {
                shell.passed = true
                events.append(.whizz)
            }
        }
        for i in plants.indices where plants[i].fell == nil {
            let way = Land.way(plants[i].at, Point(x: p.x, y: p.y))
            guard abs(way.x) < 1.6, abs(way.y) < 1.6, way.length < 0.9 * plants[i].size, p.z < plants[i].z + 5 * plants[i].size else { continue }
            if look.growth == .rock {
                miss(shell)
                burst(p, 1.6)
                return true
            }
            fell(i, bearing(Point(x: shell.going.x, y: shell.going.y)))
        }
        if land.height(p.x, p.y) > p.z {
            miss(shell)
            burst(p, shell.from == nil ? 3.4 : shell.from == .heavy || shell.from == .landship ? 3.8 : 2.8)
            return true
        }
        return false
    }

    private func miss(_ shell: Shell) { if shell.from == nil { streak = 0 } }

    private func burst(_ p: Vec, _ radius: Double) {
        let at = Point(x: p.x, y: p.y)
        if p.z < land.height(at) + 2 { land.crater(at, radius) }
        events.append(.dug(p, radius))
        guard look.growth != .rock else { return }
        for i in plants.indices where plants[i].fell == nil {
            let way = Land.way(at, plants[i].at)
            if way.length < radius * 2 { fell(i, bearing(way)) }
        }
    }

    private func strike(_ enemy: Tank, _ shell: Shell) {
        let face = enemy.face(shell.going), damage = enemy.make.damage(face)
        hits += 1
        enemy.flash = 1
        streak += 1
        enemy.life -= damage
        // Being hit puts them off their aim.
        enemy.windup = 0
        enemy.load = max(enemy.load, 1.2)
        guard enemy.life <= 0 else { return events.append(face == .front ? .bounced(shell.at) : .struck(shell.at, face)) }
        kill(enemy, far: Land.way(you.at, enemy.at).length, face)
    }

    private func kill(_ enemy: Tank, far: Double, _ face: Face) {
        enemy.dead = true
        enemy.age = 0
        let paid = (enemy.make.worth + (face == .front || enemy.make == .scout ? 0 : 100) + (far > 180 ? 200 : 0)) * pay * level.pay
        score += paid
        events.append(.killed(enemy.crown, enemy.make, paid))
    }

    private func wound(_ shell: Shell, _ from: Make) {
        let face = you.face(shell.going)
        // The front shrugs off half of it, and the turret, all there is to hit when hull down, is thicker yet.
        let share = (face == .front ? 0.5 : face == .side ? 1 : 1.5) * (shell.at.z > you.z + 2.4 ? 0.6 : 1)
        let hurt = from.punch * share * level.hurt
        armour -= hurt
        you.flash = 1
        wander = min(0.07, wander + 0.03)
        wounds.append((bearing(Point(x: -shell.going.x, y: -shell.going.y)), 0))
        events.append(.hurt(face, hurt))
        if armour <= 0 {
            armour = 0
            you.dead = true
            events.append(.lost)
        }
    }

    // MARK: Enemies

    /// Works out who can see whom, a few times a second.
    private func look(around: Void) {
        var hidden = false
        for enemy in enemies where !enemy.dead {
            let far = Land.way(you.at, enemy.at).length
            enemy.sees = far < 430 && land.clear(enemy.crown, eye)
            if enemy.sees, !land.clear(enemy.crown, Vec(you.at.x, you.at.y, you.z + 1.5)) { hidden = true }
            else if enemy.sees, far < 260 {
                hidden = false
                // One who sees all of you spoils it.
                for other in enemies where other !== enemy && !other.dead { other.sees = Land.way(you.at, other.at).length < 430 && land.clear(other.crown, eye) }
                break
            }
        }
        hullDown = hidden && !you.dead
    }

    private func think(_ e: Tank, _ dt: Double) {
        e.age += dt
        e.flash = max(0, e.flash - dt * 3)
        if e.dead {
            e.roll(0, 0, best: 5, spin: 0, dt, on: land)
            return
        }
        let way = Land.way(e.at, you.at), far = way.length, toYou = bearing(way)
        e.clock -= dt
        var want = e.heading, gas = 0.0

        switch e.make {
        case .scout:
            // Rounds you, near enough to be a nuisance.
            if e.clock <= 0 {
                e.clock = dice.roll(4...9)
                e.hand = dice.roll(0...1) < 0.5 ? -1 : 1
            }
            let near = 75.0
            want = far > 170 ? toYou + 0.25 * e.hand : toYou + e.hand * (.pi / 2 - clamp((far - near) / 60, -0.9, 0.9))
            gas = 1
        case .medium:
            // Goes to a place, stops to fire once or twice, and goes to another.
            if let goal = e.goal {
                let to = Land.way(e.at, goal)
                want = bearing(to)
                gas = 1
                if to.length < 9 || e.clock <= 0 && e.sees {
                    e.goal = nil
                    e.clock = 7
                    e.shots = dice.roll(0...1) < 0.5 ? 1 : 2
                }
            } else {
                want = toYou
                if e.shots <= 0 || (e.clock <= 0 && !e.sees) || e.clock < -6 { wander(e, far) }
            }
        case .heavy:
            want = toYou
            gas = !e.sees || far > 230 ? 1 : 0
        case .landship:
            want = far > 130 ? toYou : toYou + 0.9
            gas = far > 90 ? 1 : 0.5
        }

        // Keep out of the way of the others.
        for other in enemies where other !== e {
            let gap = Land.way(e.at, other.at)
            if gap.length < 18, gas > 0, abs(turn(bearing(gap) - want)) < 0.8 { want += turn(bearing(gap) - want) > 0 ? -0.9 : 0.9 }
        }
        // Held up by a bank: try round it.
        if gas > 0 {
            let ahead = (land.height(e.at + e.forward * 6) - land.height(e.at)) / 6
            e.stuck = ahead > 0.8 ? 1.4 : max(0, e.stuck - dt)
            if e.stuck > 0 { want = e.heading + 1.2 * e.hand }
        }
        let off = turn(want - e.heading), bend = clamp(off * 2.4, -1, 1)
        let push = gas * max(0, 1 - abs(off) * 0.8)
        e.roll(clamp(push + bend, -1, 1), clamp(push - bend, -1, 1), best: e.make.speed, spin: e.make.spin, dt, on: land)

        // The turret follows where you will be, more or less.
        let flight = far / Battle.theirs, ahead = you.dead ? Point() : you.velocity * flight
        let spot = way + ahead + e.error
        let swing = turn(bearing(spot) - e.turret), most = (e.make == .heavy ? 0.8 : 1.3) * dt
        e.turret = turn(e.turret + clamp(swing, -most, most))
        guard !you.dead, won == nil else { return e.windup = 0 }
        if e.windup > 0 {
            e.windup -= dt
            if e.windup <= 0 {
                e.windup = 0
                shoot(e, spot.length)
            }
            return
        }
        e.load -= dt * (e.sees ? 1 : 0.4)
        let still = e.make != .medium || e.goal == nil
        if e.load <= 0, e.sees, still, far < 300, abs(swing) < 0.04 {
            // Only so many at once, so that a crowd is a danger and not a wall.
            guard enemies.filter({ !$0.dead && $0.windup > 0 }).count < 2 else { return }
            e.windup = 0.85
            let astray = (1.2 + far * 0.022) * level.miss * (e.make == .scout ? 1.6 : 1)
            e.error = Point(angle: dice.roll(0...2 * .pi), astray * dice.roll(0...1))
            events.append(.aimed)
        }
    }

    private func wander(_ e: Tank, _ far: Double) {
        let from = bearing(Land.way(you.at, e.at)), reach = clamp(far * 0.8, 95, 165)
        // The best of a few places: one with a view of you.
        var best: Point?
        for _ in 0..<5 {
            let p = you.at + headed(from + dice.roll(-0.9...0.9)) * (reach * dice.roll(0.85...1.2))
            best = best ?? p
            if land.clear(Vec(p.x, p.y, land.height(p) + 3), eye) {
                best = p
                break
            }
        }
        e.goal = best
        e.clock = dice.roll(4...8)
    }

    private func shoot(_ e: Tank, _ far: Double) {
        e.load = e.make.load * level.wait * dice.roll(0.85...1.2)
        e.shots -= 1
        let flat = headed(e.turret), from = Vec(e.at.x, e.at.y, e.z + e.make.body.z * 0.8)
        let up = Battle.climb(far, you.z + 1.7 - from.z, Battle.theirs) ?? 0.2
        let going = Vec(flat.x * cos(up), flat.y * cos(up), sin(up)), start = from + going * (e.make.body.x + 1.5)
        shells.append(Shell(at: start, going: going * Battle.theirs, from: e.make))
        events.append(.enemyFired(start))
    }

    /// Tanks don't pass through each other, and a scout doesn't survive being driven over.
    private func shove() {
        let all = you.dead ? enemies : [you] + enemies
        for i in all.indices {
            for j in all.indices where j > i {
                let a = all[i], b = all[j], way = Land.way(a.at, b.at)
                let reach = (a.make.body.x + a.make.body.y + b.make.body.x + b.make.body.y) / 2
                guard way.length < reach, way.length > 0.01 else { continue }
                if a === you, b.make == .scout, !b.dead, abs(you.speed) > 6 { kill(b, far: 0, .side) }
                let push = way.unit * (reach - way.length), share = b.dead || b.make == .landship ? 1 : a.dead ? 0 : 0.5
                a.at += push * -share
                b.at += push * (1 - share)
            }
        }
    }

    // MARK: Groups

    private func muster(_ dt: Double) {
        if won != nil { return won! += dt }
        if let wait = lull {
            lull = wait - dt
            guard wait - dt <= 0 else { return }
            lull = nil
            // They come from ahead, more or less, so that there's something to see.
            let from = you.heading + dice.roll(-0.5...0.5)
            for (i, make) in look.groups[group].enumerated() {
                let side = Double(i) - Double(look.groups[group].count - 1) / 2
                let p = you.at + headed(from + side * 0.35) * dice.roll(215...270)
                let e = Tank(make, at: p, heading: from + side * 0.35 + .pi)
                e.z = land.height(p)
                e.load = make.load * dice.roll(0.8...1.5)
                enemies.append(e)
            }
            group += 1
            events.append(.group(group))
        } else if enemies.allSatisfy(\.dead), !you.dead {
            if group == look.groups.count {
                won = 0
                score += Int(armour) * 10 * level.pay
                events.append(.cleared)
            } else {
                lull = 5
                if armour < 85, crate == nil {
                    let p = you.at + headed(you.heading + dice.roll(-0.6...0.6)) * dice.roll(45...75)
                    crate = Point(x: Land.wrap(p.x), y: Land.wrap(p.y))
                }
            }
        }
    }

    /// Straight to the last group, for a look at it.
    func skip() {
        guard won == nil else { return }
        enemies.removeAll()
        (group, lull) = (look.groups.count - 1, 0.5)
    }
}

// Battle — the rules: your machine, its guns and its heat, the shells, the houses that hide you
// until they're knocked down, and who comes next. What the enemies decide is in Minds.swift. It
// knows nothing of drawing, sound or controllers, so a bot can fight a battle too.
//
// A walker is tall: it sees over the ridges and everyone sees it. Its plates wear out one at a
// time, on the side the torso shows, so twist to share out the hits; and its guns heat it until
// it stops. A tank is low, thick in front, and never too hot, but it has to stop to shoot well.

import Foundation

enum Level: Int, CaseIterable {
    case easy, normal, hard
    var name: String { ["EASY", "NORMAL", "HARD"][rawValue] }
    /// How much a hit takes off you, how far off the enemies aim, how long they wait, and what is paid.
    var hurt: Double { [0.6, 1, 1.4][rawValue] }
    var miss: Double { [1.6, 1, 0.65][rawValue] }
    var wait: Double { [1.35, 1, 0.8][rawValue] }
    var pay: Int { [1, 2, 3][rawValue] }
}

/// What the driver is doing. Everything runs from -1 to 1.
struct Drive {
    /// The legs or the treads: ahead with y, round with x.
    var walk = Point()
    /// Whether `walk` is taken from where you're looking, so that ahead is the way the sight points
    /// and the legs or the hull see to the rest, or from the legs or hull, with x steering them.
    var follow = false
    /// The torso or the turret: round with x, up with y.
    var twist = Point()
    var right = false, left = false, trick = false
    /// Turns the legs to face where the torso does.
    var square = false
    var zoom = 0.0
}

enum Event {
    case fired(Arm, Int), enemyFired(Vec, Arm), loaded
    case step(Double), landed(Double), jet
    /// One of yours went home: where, on which side, and whether it was the legs.
    case struck(Vec, Int, Bool), lamed(Vec), killed(Vec, Kind, Int), squashed
    case hurt(Int, Double), stripped(Int)
    case dug(Vec, Double), whizz, felled(Vec), collapsed(Vec, Double)
    case aimed, incoming, locked
    case hot, shutDown, restarted, coolant, smoke(Vec)
    case crate, group(Int), cleared, lost
    /// Something that did no harm: on your shield, or on the great plate a Ram has for a front.
    case blocked(Vec), shield, charge, boost, mended
    /// A part shot off the giant: where, which, and what it paid; and it has stopped, its armour is open, or it's at the gate.
    case torn(Vec, String, Int), halted, bared, fallen
}

struct Shell {
    var at: Vec, going: Vec
    var arm: Arm, mine: Bool
    var punch: Double
    /// Who a rocket is after: nobody, or how sharply it turns.
    weak var prey: Machine?
    var steer = 0.0
    /// Where one of their mortars is going to come down.
    var mark: Point?
    var age = 0.0, passed = false
}

/// A house, until it isn't.
struct Block {
    var at: Point, z: Double
    /// Half its width east and north, and its height.
    var half: Point, tall: Double
    var life: Double
    var style = 0
    var fell: Double?
    /// The style of the gate, which only the giant can bring down.
    static let fort = 9

    func holds(_ p: Vec) -> Bool {
        guard fell == nil, p.z < z + tall else { return false }
        let way = Land.way(at, Point(x: p.x, y: p.y))
        return abs(way.x) < half.x && abs(way.y) < half.y
    }
}

struct Beam { var from: Vec, to: Vec, mine: Bool, age = 0.0 }

final class Battle {
    static let step = 1.0 / 60
    static let gravity = 12.0, theirs = 95.0
    static let fuel = 1.0

    let level: Level, field: Int, ride: Ride, kit: Kit
    /// The machine's plates and what's under them when it's whole, as the hangar left it.
    let full: [Double], fullCore: Double, most: Int
    let land: Land
    let you: Machine
    var enemies: [Machine] = []
    var events: [Event] = []
    var shells: [Shell] = []
    private(set) var plants: [Plant] = []
    private(set) var blocks: [Block] = []
    private(set) var clouds: [(at: Vec, age: Double)] = []
    private(set) var beams: [Beam] = []
    private(set) var crate: Point?
    private(set) var time = 0.0

    /// What's left of your plates, in front, right, behind and left, and of what is under them.
    private(set) var plates: [Double]
    private(set) var core: Double
    /// How hot you are, out of a hundred, and how long until it starts again after stopping.
    private(set) var heat = 0.0, stopped = 0.0
    /// How long until each gun is ready.
    private(set) var loads = [0.0, 0.0]
    /// Rounds left in a tank's belt, fuel for the jets, and how many tricks are left.
    private(set) var belt: Int, fuel = Battle.fuel, tricks: Int
    /// How far, in radians, a shot can go astray.
    private(set) var wander = 0.01
    private(set) var zoom = 0.0
    /// Seconds of shield left, and whether the charge or the boost is on.
    private(set) var shield = 0.0, burning = false
    private var spent = false
    /// What has been won for the hangar.
    var salvage = 0
    /// How well they have found the range of you, from 0 to 1, by your staying in one place.
    private(set) var ranged = 0.0
    private var stood = Point()
    /// What the sight is on, the enemy nearest it, and how nearly the rockets have hold of them.
    private(set) var aim = Vec(), target: Machine?, lock = 0.0
    /// Where to point to hit the target, given how it's moving.
    private(set) var lead: Vec?

    var score: Int
    private(set) var streak = 0, shots = 0, hits = 0, squashed = 0
    private(set) var group = 0
    /// Seconds until the next group comes, or since the field was won.
    private(set) var lull: Double? = 3
    private(set) var won: Double?
    /// What there is to defend, the way out from it, and how long since it was lost.
    private(set) var gate: Point?, road = 0.0, fallen: Double?
    /// The way the last few hits came from, and how long ago.
    private(set) var wounds: [(from: Double, age: Double)] = []
    var dice: Dice
    private var looked = 0.0, marked = Point(), idle = 0.0, held = false, squaring = false, backing = false, streaked = 0.0

    var look: Field { land.look }
    var dead: Bool { you.dead }
    var pay: Int { min(5, 1 + streak / 4) }
    var left: Int { enemies.filter { !$0.dead }.count }
    /// All of your armour, from 0 to 1.
    var whole: Double { (plates.reduce(0, +) + core) / (full.reduce(0, +) + fullCore) }
    /// How far the torso is twisted from the legs.
    var twisted: Double { turn(you.turret - you.heading) }
    var eye: Vec { Vec(you.at.x, you.at.y, you.z + ride.eye - (you.kind.walks ? you.sunk * 2 : 0)) }
    /// The way the sight points.
    var sight: Vec { let f = headed(you.turret); return Vec(f.x * cos(you.tilt), f.y * cos(you.tilt), sin(you.tilt)) }

    init(level: Level, field: Int, ride: Ride, score: Int = 0, kit: Kit = Kit(), seed: UInt64 = .random(in: 0...9999)) {
        (self.level, self.field, self.ride, self.score, self.kit) = (level, field, ride, score, kit)
        (full, fullCore) = (ride.plates.map { $0 * kit.armour }, ride.core * kit.armour)
        most = ride.trick.burns ? 0 : ride.tricks + kit.tricks
        (plates, core, tricks, belt) = (full, fullCore, most, kit.belt)
        dice = Dice(state: seed &* 31 &+ 5)
        let land = Land(Field.all[field], seed: seed &+ UInt64(field) &* 1000 &+ 50)
        self.land = land
        // Start somewhere fairly level.
        var best = Point(), least = Double.infinity
        for _ in 0..<60 {
            let p = Point(x: dice.roll(0...1023), y: dice.roll(0...1023)), h = land.height(p)
            let slope = (0..<8).map { abs(land.height(p + Point(angle: Double($0) * .pi / 4, 9)) - h) }.max()!
            if slope < least { (best, least) = (p, slope) }
        }
        you = Machine(ride.kind, at: best, heading: dice.roll(-3...3))
        you.z = land.height(best)
        stood = best
        if land.look.gated {
            // The gate is behind you, and whatever is coming comes from ahead.
            (road, gate) = (you.heading, best - headed(you.heading) * 46)
            let at = gate!, low = (0..<8).map { land.height(at + Point(angle: Double($0) * .pi / 4, 8)) }.min()!
            blocks.append(Block(at: at, z: low - 0.5, half: Point(x: 12, y: 5), tall: 18, life: .infinity, style: Block.fort))
        }
        if let town = Town.all[field] {
            for _ in 0..<town.count {
                // On a grid of streets, with gaps.
                let p = Point(x: (dice.roll(0...1023) / town.street).rounded() * town.street, y: (dice.roll(0...1023) / town.street).rounded() * town.street)
                let half = Point(x: dice.roll(town.wide), y: dice.roll(town.wide)), tall = dice.roll(town.tall)
                guard Land.way(p, best).length > 28, gate.map({ Land.way($0, p).length > 40 }) ?? true, !blocks.contains(where: { Land.way($0.at, p).length < 1 }) else { continue }
                let low = [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)].map { land.height(p + Point(x: half.x * $0.0, y: half.y * $0.1)) }.min()!
                blocks.append(Block(at: p, z: low - 0.4, half: half, tall: tall + 0.4, life: 40 + tall * 9, style: Int(dice.roll(0...2.99))))
            }
        }
        for _ in 0..<land.look.plants {
            let p = Point(x: dice.roll(0...1023), y: dice.roll(0...1023))
            guard Land.way(p, best).length > 14, !blocks.contains(where: { Land.way($0.at, p).length < 12 }) else { continue }
            plants.append(Plant(at: p, z: land.height(p), size: dice.roll(0.8...1.6), way: dice.roll(0...6)))
        }
        lay(Battle.step, Drive())
    }

    // MARK: Time

    func update(_ drive: Drive) {
        let dt = Battle.step
        events = []
        time += dt
        zoom += (clamp(drive.zoom, 0, 1) - zoom) * min(1, dt * 9)
        wounds = wounds.map { ($0.from, $0.age + dt) }.filter { $0.age < 1.6 }
        for i in beams.indices { beams[i].age += dt }
        beams.removeAll { $0.age > 0.3 }
        for i in clouds.indices { clouds[i].age += dt }
        clouds.removeAll { $0.age > 9 }
        you.flash = max(0, you.flash - dt * 3)
        shield = max(0, shield - dt)
        you.age += dt
        cool(dt)
        var drive = drive
        if you.dead || stopped > 0 { drive = Drive(zoom: drive.zoom) }
        move(drive, dt)
        stood += Land.way(stood, you.at) * min(1, dt * 0.35)
        ranged = clamp(ranged + (Land.way(stood, you.at).length < 9 && group > 0 ? dt / 6 : -dt / 2), 0, 1)
        lay(dt, drive)
        shoot(drive, dt)
        for e in enemies { think(e, dt) }
        shove()
        fly(dt)
        looked -= dt
        if looked <= 0 {
            looked = 0.2
            for e in enemies where !e.dead { 
                e.sees = Land.way(you.at, e.at).length < 430 && open(e.crown, eye)
                if e.giant { survey(e) }
            }
        }
        muster(dt)
    }

    private func cool(_ dt: Double) {
        if you.dead { return }
        // Cold air helps, and hot ground doesn't.
        heat = max(0, heat - ride.cooling * kit.cooling * (look.weather == .snow ? 1.35 : look.weather == .ash ? 0.8 : 1) * dt * (stopped > 0 ? 1.6 : 1))
        guard stopped > 0 else { return }
        stopped -= dt
        if stopped <= 0 {
            stopped = 0
            events.append(.restarted)
        }
    }

    private func warm(_ by: Double) {
        guard you.kind.walks else { return }
        let was = heat
        heat = min(110, heat + by)
        if heat >= 100 {
            stopped = 2.6
            events.append(.shutDown)
        } else if heat > 78, was <= 78 { events.append(.hot) }
    }

    // MARK: Moving

    private func move(_ drive: Drive, _ dt: Double) {
        let calm = 1 - 0.35 * zoom, was = you.heading
        let best = ride.speed * kit.speed, spin = ride.spin * kit.speed
        burn(drive, dt)
        if you.kind.slides {
            slide(drive, best * calm * (burning ? 1.7 : 1), spin, dt)
        } else if burning, ride.trick == .charge {
            // Head down and straight on, the way you're looking.
            if you.walk(1, clamp(twisted * 3, -1, 1), best: best * 2.5, spin: spin * 2.5, dt, on: land, push: 5) { events.append(.step(1)) }
        } else if you.kind.walks {
            var drive = drive, round = drive.walk.x * abs(drive.walk.x) * 0.5 + drive.walk.x * 0.5
            let following = drive.follow && drive.walk.length > 0
            if following { (drive.walk, round) = follow(drive.walk) }
            if drive.square { squaring = true }
            if abs(round) > 0.2 || following || you.dead { squaring = false }
            // Pushing the torso past its stop brings the legs round after it.
            let past = abs(twisted) > ride.most - 0.03 && drive.twist.x * twisted > 0
            if squaring || (past && !following && abs(round) < 0.2) {
                round = clamp(twisted * 2.5, -1, 1)
                if squaring, abs(twisted) < 0.04 { squaring = false }
            }
            jump(drive, dt)
            let falling = you.lift, flying = you.aloft
            if you.walk(drive.walk.y, round, best: best * calm, spin: spin * (following ? 1.5 : 1), dt, on: land) { events.append(.step(you.pace)) }
            if flying, !you.aloft { land(falling) }
            // The torso rides on the legs, so it goes round with them, unless it's they who follow it.
            if !(squaring || past || following) { you.turret = turn(you.turret + turn(you.heading - was)) }
        } else {
            var (l, r) = Chassis.mixed(drive.walk.x, drive.walk.y)
            let following = drive.follow && drive.walk.length > 0
            if following {
                let (go, round) = follow(drive.walk)
                (l, r) = (clamp(go.y + round, -1, 1), clamp(go.y - round, -1, 1))
            }
            you.roll(l, r, best: best * calm, spin: spin * (following ? 2 : 1), dt, on: land)
            // A tank's turret stays on what it was on.
            let f = you.forward, side = Point(x: f.y, y: -f.x) * 1.9
            if Land.way(marked, you.at).length > 0.9 {
                marked = you.at
                for s in [-1.0, 1] { land.mark(you.at + side * s + f * -3) }
            }
        }
        for i in plants.indices where plants[i].fell == nil && look.growth != .rock && !you.aloft {
            let way = Land.way(you.at, plants[i].at)
            if way.length < 3 { fell(i, bearing(way)) }
        }
        if let crate, Land.way(you.at, crate).length < 6 {
            self.crate = nil
            mend(0.45)
            tricks = min(most, tricks + 1)
            events.append(.crate)
        }
    }

    private func mend(_ part: Double) {
        for i in plates.indices { plates[i] = min(full[i], plates[i] + full[i] * part) }
        core = min(fullCore, core + fullCore * part * 0.8)
    }

    /// The charge and the boost, for as long as the trick is held and the fuel lasts.
    private func burn(_ drive: Drive, _ dt: Double) {
        guard ride.trick == .charge || ride.trick == .boost else { return }
        // Once it runs dry it has to be let go of.
        if !drive.trick { spent = false }
        let on = drive.trick && !spent && fuel > (burning ? 0 : 0.2) && !you.dead
        if on, !burning { events.append(ride.trick == .charge ? .charge : .boost) }
        burning = on
        if on {
            fuel = max(0, fuel - (ride.trick == .charge ? 0.8 : 0.45) * kit.burn * dt)
            if fuel == 0 { (burning, spent) = (false, true) }
        } else { fuel = min(Battle.fuel, fuel + 0.2 * dt) }
        guard burning, ride.trick == .charge else { return }
        for e in enemies where !e.dead && !e.kind.flies && time - e.rammed > 0.8 {
            let way = Land.way(you.at, e.at)
            guard e.giant ? e.gap(you.at) < 5 : way.length < 4 + e.body.x, way.along(you.forward) > 0 else { continue }
            e.rammed = time
            events.append(.squashed)
            damage(e, 95 * kit.punch(0), at: e.giant ? e.near(you.at, 2.5) : e.middle, side: 1, legs: false)
        }
    }

    /// Goes the way the stick points at once, or with one stick, ahead with y and round with x.
    private func slide(_ drive: Drive, _ best: Double, _ spin: Double, _ dt: Double) {
        let was = you.heading, crawls = you.kind.walks
        var want = Point(), way = you.heading
        if drive.follow {
            let much = min(1, drive.walk.length)
            if much > 0 { want = headed(you.turret + atan2(drive.walk.x, drive.walk.y)) * (much * best) }
            // The legs square up to the torso, and a hull points where it's going.
            way = crawls ? you.turret : you.drift.length > 2 ? bearing(you.drift) : you.heading
        } else {
            way = you.heading + drive.walk.x * 0.5
            want = you.forward * (drive.walk.y * best)
        }
        if burning, want.length < 1 { want = you.forward * best }
        if you.dead { want = Point() }
        if you.slide(want, facing: way, grip: crawls ? 40 : burning ? 30 : 15, spin: spin, dt, on: land) { events.append(.step(you.pace * 0.4)) }
        if !drive.follow { you.turret = turn(you.turret + turn(you.heading - was)) }
    }

    /// What the legs or the hull do to go the way the stick points from where you're looking: how fast, and how
    /// hard they turn. The torso or turret stays where it is, and they go backwards for the half
    /// behind it.
    private func follow(_ stick: Point) -> (walk: Point, round: Double) {
        let much = min(1, stick.length)
        // Some slack, so that going straight sideways doesn't dither between the two.
        backing = stick.y < (backing ? -0.1 : -0.35) * much
        let way = backing ? stick * -1 : stick, most = min(ride.most - 0.1, .pi / 2)
        let bent = clamp(atan2(way.x, way.y), -most, most) + twisted
        // Legs can't pass behind the torso, but a hull goes whichever way round is shorter.
        let off = you.kind.walks ? bent : turn(bent)
        // They don't set off until they face more or less the right way.
        return (Point(x: 0, y: much * max(0, cos(off)) * (backing ? -1 : 1)), clamp(off * 3, -1, 1))
    }

    private func jump(_ drive: Drive, _ dt: Double) {
        guard ride.trick == .jets else { return }
        if drive.trick, fuel > (you.aloft ? 0 : 0.15), !you.dead {
            if !you.aloft {
                (you.aloft, you.lift) = (true, 5)
                events.append(.jet)
            }
            you.lift = min(13, you.lift + 34 * dt)
            fuel = max(0, fuel - 0.62 * kit.burn * dt)
            // Some say in where it goes while the jets are on.
            let best = ride.speed * 1.15, speed = you.speed + clamp(drive.walk.y * best - you.speed, -8 * dt, 8 * dt)
            (you.left, you.right) = (speed, speed)
        } else if !you.aloft { fuel = min(Battle.fuel, fuel + 0.24 * dt) }
    }

    /// Comes down, on somebody with any luck.
    private func land(_ speed: Double) {
        events.append(.landed(min(1, -speed / 22)))
        guard speed < -6 else { return }
        for e in enemies where !e.dead && (!e.kind.walks || e.kind == .walker(.tick)) && !e.kind.flies && Land.way(you.at, e.at).length < 3 + e.body.x {
            squashed += 1
            events.append(.squashed)
            damage(e, 60 - speed * 7, at: e.crown, side: 2, legs: false)
        }
    }

    func fell(_ i: Int, _ way: Double) {
        (plants[i].fell, plants[i].way) = (time, way)
        events.append(.felled(Vec(plants[i].at.x, plants[i].at.y, plants[i].z)))
    }

    /// Whether nothing but air lies between two places.
    func open(_ from: Vec, _ to: Vec) -> Bool {
        guard land.clear(from, to) else { return false }
        let way = Land.way(from, to), flat = Point(x: way.x, y: way.y), long = max(0.01, flat.length), f = flat.unit
        for b in blocks where b.fell == nil {
            let there = Land.way(Point(x: from.x, y: from.y), b.at), along = there.along(f), reach = max(b.half.x, b.half.y) * 1.42
            guard along > -reach, along < long + reach, abs(there.x * f.y - there.y * f.x) < reach else { continue }
            var t = max(0, along - reach)
            while t < min(long, along + reach) {
                if b.holds(from + way * (t / long)) { return false }
                t += 1
            }
        }
        for c in clouds where c.age > 0.4 {
            let there = Land.way(from, c.at), t = clamp(dot(there, way) / max(0.01, dot(way, way)), 0, 1)
            if size(there - way * t) < 11 { return false }
        }
        return true
    }

    // MARK: Aiming

    private func lay(_ dt: Double, _ drive: Drive) {
        // The target is whoever is nearest the sight.
        var least = 0.20, found: Machine?
        for e in enemies where !e.dead && (e.sees || ride == .mule) {
            let way = Land.way(you.at, e.at)
            // A mortar doesn't need to see them, but it only throws so far.
            guard e.sees || way.length < 260 else { continue }
            // Something as wide as a street is easy to be pointing at.
            let off = max(0, abs(turn(bearing(way) - you.turret)) - (e.giant ? atan2(12, way.length) : 0)) * (e === target ? 0.7 : 1) + way.length * 0.00005
            if off < least { (least, found) = (off, e) }
        }
        if found !== target { lock = 0 }
        target = found
        if let found, found.giant { pick(found) }

        // Slower in the hand down the sight, and while it passes over somebody.
        var slow = 1 - 0.62 * zoom
        if let target, level != .hard {
            let way = Land.way(you.at, target.markAt)
            if abs(turn(bearing(way) - you.turret)) < 0.02 + min(3, target.body.y) / way.length { slow *= 0.55 }
        }
        let was = you.turret
        you.turret = turn(you.turret + drive.twist.x * ride.twist * slow * dt)
        if you.kind.walks { you.turret = turn(you.heading + clamp(twisted, -ride.most, ride.most)) }
        idle = abs(drive.twist.y) > 0.1 ? 0 : idle + dt
        if idle == 0 { you.tilt = clamp(you.tilt + drive.twist.y * 0.75 * slow * dt, -0.45, 0.42) }
        else if idle > 0.45, !you.dead {
            // Left alone, it levels itself: on the target, or on the ground ahead.
            var to = Vec(0, 0, 0)
            if let target { to = Land.way(eye, target.mark) } else {
                let p = you.at + headed(you.turret) * 110
                to = Vec(110, 0, clamp(land.height(p) + 2 - eye.z, -14, 14))
            }
            let want = atan2(to.z, max(4, Point(x: to.x, y: to.y).length))
            you.tilt += (want - you.tilt) * min(1, dt * (target == nil ? 1.2 : 3.5))
        }

        // How steady it is: a walker is much the same on the move, and a tank is not.
        let turning = abs(turn(you.turret - was)) / dt, going = abs(you.speed)
        let steady = ride == .skate ? 0.004 + min(0.012, going * 0.0004) : you.kind.walks ? 0.0035 + 0.004 * you.pace + (you.aloft ? 0.012 : 0) : 0.0015 + min(0.05, going * 0.0026 + turning * 0.012)
        wander += (steady - wander) * min(1, dt * (steady > wander ? 7 : 3.6))

        // Where the sight falls.
        let from = eye, dir = sight
        var far = 5.0
        lead = nil
        march: while far < 420 {
            let p = from + dir * far
            if land.height(p.x, p.y) > p.z || blocks.contains(where: { $0.holds(p) }) { break }
            for e in enemies where !e.dead && e.holds(p, 0.4) { break march }
            far += far < 60 ? 1 : 1.6
        }
        if let target {
            // Near enough to somebody, it's laid for their range.
            let way = Land.way(you.at, target.markAt).length
            if far > way, abs(turn(bearing(Land.way(you.at, target.markAt)) - you.turret)) < 0.12 { far = way / max(0.3, cos(you.tilt)) }
            if let arm = ride.arms.first(where: { $0.speed > 0 || $0 == .mortar }) {
                let ahead = target.velocity * arm.flight(way)
                lead = target.mark + Vec(ahead.x, ahead.y, 0)
            }
            if ride.arms.contains(.rockets) {
                let off = abs(turn(bearing(Land.way(you.at, target.markAt)) - you.turret)), had = lock
                lock = off < 0.13 && way < 330 ? min(1, lock + dt / 0.9) : max(0, lock - dt * 2)
                if had < 1, lock == 1 { events.append(.locked) }
            }
        } else { lock = max(0, lock - dt * 2) }
        aim = from + dir * far
    }

    // MARK: Shooting

    /// Where each gun's muzzle is: on the right arm, the left arm, or a tank's barrel.
    func muzzle(_ gun: Int) -> Vec {
        let f = headed(you.turret), side = Vec(f.y, -f.x, 0), ahead = Vec(f.x, f.y, 0)
        guard ride.apart else { return eye + ahead * 5 + side * (gun == 0 ? 0 : -0.7) - Vec(0, 0, 0.6) }
        let out = ride == .skate ? 2.0 : 2.6
        return eye + ahead * 3.2 + side * (gun == 0 ? out : -out) - Vec(0, 0, ride == .skate ? 0.8 : 1.5)
    }

    private func shoot(_ drive: Drive, _ dt: Double) {
        for gun in 0...1 where loads[gun] > 0 {
            loads[gun] = max(0, loads[gun] - dt)
            if loads[gun] == 0 {
                if ride.arms[gun] != .repeater { events.append(.loaded) }
                if ride.arms[gun] == .repeater, belt == 0 { belt = kit.belt }
            }
        }
        // The tricks that are done once to a press.
        if drive.trick, !held, tricks > 0 {
            switch ride.trick {
            case .jets, .charge, .boost: break
            case .shield:
                tricks -= 1
                shield = 4
                events.append(.shield)
            case .mend where whole < 0.95:
                tricks -= 1
                mend(0.35)
                events.append(.mended)
            case .mend: break
            case .coolant where heat > 15:
                tricks -= 1
                heat = max(0, heat - 65)
                events.append(.coolant)
            case .coolant: break
            case .smoke:
                tricks -= 1
                let f = headed(you.turret), p = you.at + f * 13, at = Vec(p.x, p.y, land.height(p) + 4)
                clouds.append((at, 0))
                events.append(.smoke(at))
            }
        }
        held = drive.trick
        // Nobody can shoot with their head down.
        if burning, ride.trick == .charge { return }
        if drive.right, loads[0] == 0 { fire(0) }
        if drive.left, loads[1] == 0, stopped == 0 { fire(1) }
    }

    private func fire(_ gun: Int) {
        let arm = ride.arms[gun], from = muzzle(gun)
        loads[gun] = arm.load * kit.load(gun)
        let punch = arm.punch * kit.punch(gun)
        if arm != .repeater { shots += 1 }
        let way = Land.way(from, aim), far = Point(x: way.x, y: way.y).length, heading = bearing(Point(x: way.x, y: way.y))
        let stray = Point(angle: dice.roll(0...2 * .pi), wander * dice.roll(0...1))
        func going(_ up: Double, _ aside: Double = 0) -> Vec {
            let flat = headed(heading + stray.x + aside)
            return Vec(flat.x * cos(up), flat.y * cos(up), sin(up))
        }
        switch arm {
        case .lance:
            let hit = ray(from, going(atan2(way.z, far) + stray.y * 0.4), punch)
            beams.append(Beam(from: from, to: hit, mine: true))
        case .rockets:
            for i in 0..<6 {
                let fan = (Double(i) - 2.5) * 0.05
                let dir = going(atan2(way.z, far) + 0.10 + abs(fan) * 0.5, fan)
                shells.append(Shell(at: from + Vec(0, 0, 1.6) + dir * (1 + Double(i) * 0.8), going: dir * arm.speed, arm: arm, mine: true, punch: punch,
                                    prey: lock >= 1 ? target : nil, steer: lock >= 1 ? 2.6 : 0))
            }
        case .scatter:
            for _ in 0..<9 {
                let fan = Point(angle: dice.roll(0...2 * .pi), 0.034 * dice.roll(0...1)), up = (Chassis.climb(far, way.z, arm.speed, Battle.gravity) ?? 0.05) + fan.y
                shells.append(Shell(at: from, going: going(up, fan.x) * arm.speed, arm: arm, mine: true, punch: punch))
            }
        case .mortar:
            shells.append(Shell(at: from, going: lob(from, headed(heading + stray.x) * clamp(far, 25, 270), way.z), arm: arm, mine: true, punch: punch))
        default:
            let up = (Chassis.climb(far, way.z, arm.speed, Battle.gravity) ?? 0.1) + stray.y * 0.4
            shells.append(Shell(at: from, going: going(up) * arm.speed, arm: arm, mine: true, punch: punch))
        }
        wander = min(0.06, wander + (arm == .repeater ? 0.0016 : arm == .cannon ? 0.03 : 0.008))
        if !you.kind.walks, arm == .repeater {
            belt -= 1
            if belt == 0 { loads[gun] = kit.change }
        }
        events.append(.fired(arm, gun))
        warm(arm.heat)
    }

    /// How a mortar's shell has to leave to come down that far off, and that much higher.
    func lob(_ from: Vec, _ way: Point, _ up: Double) -> Vec {
        let time = Arm.mortar.flight(way.length)
        return Vec(way.x / time, way.y / time, Arm.mortar.gravity * time / 2 + up / time)
    }

    /// Follows your lance to whatever it meets, and burns it.
    private func ray(_ from: Vec, _ dir: Vec, _ punch: Double) -> Vec {
        var far = 1.0
        while far < 360 {
            let p = from + dir * far
            for e in enemies where !e.dead && e.holds(p, 0.35) {
                strike(e, punch, at: p, going: dir)
                return p
            }
            if let i = blocks.firstIndex(where: { $0.holds(p) }) {
                streak = 0
                batter(i, punch, p)
                return p
            }
            if land.height(p.x, p.y) > p.z {
                streak = 0
                burst(p, Arm.lance.hole)
                return p
            }
            far += 0.8
        }
        return from + dir * far
    }

    // MARK: Shells

    private func fly(_ dt: Double) {
        for i in shells.indices {
            if let prey = shells[i].prey, !prey.dead, shells[i].age > 0.25 {
                // Round towards its prey, but only so fast.
                let speed = size(shells[i].going), want = unit(Land.way(shells[i].at, prey.mark)) * speed
                let gap = want - shells[i].going, most = shells[i].steer * speed * dt, by = size(gap)
                shells[i].going = unit(shells[i].going + (by > most ? gap * (most / by) : gap)) * speed
            }
            for _ in 0..<4 {
                shells[i].at += shells[i].going * (dt / 4)
                shells[i].going.z -= shells[i].arm.gravity * dt / 4
                if lands(&shells[i]) {
                    shells[i].age = 99
                    break
                }
            }
            shells[i].age += dt
        }
        shells.removeAll { $0.age > ($0.arm == .rockets ? 4.5 : $0.arm == .scatter ? 0.85 : 6) }
    }

    /// Whether a shell has hit something, and what came of it.
    private func lands(_ s: inout Shell) -> Bool {
        let p = s.at
        if s.mine {
            for e in enemies where e.holds(p, 0.35) {
                if e.dead { burst(p, 1) } else if s.arm == .mortar { blast(s, p) } else { strike(e, s.punch, at: p, going: s.going) }
                return true
            }
        } else if !you.dead {
            if you.holds(p) {
                if s.arm == .mortar { blast(s, p) } else { wound(s.punch, going: s.going) }
                return true
            }
            if !s.passed, s.arm != .repeater, Land.way(you.at, Point(x: p.x, y: p.y)).length < 10, abs(p.z - eye.z) < 9 {
                s.passed = true
                events.append(.whizz)
            }
        }
        if let i = blocks.firstIndex(where: { $0.holds(p) }) {
            if s.mine, s.arm != .repeater, s.arm != .scatter { streak = 0 }
            batter(i, s.punch, p)
            if s.arm == .mortar { blast(s, p) }
            return true
        }
        for i in plants.indices where plants[i].fell == nil {
            let way = Land.way(plants[i].at, Point(x: p.x, y: p.y))
            guard abs(way.x) < 1.6, abs(way.y) < 1.6, way.length < 0.9 * plants[i].size, p.z < plants[i].z + 5 * plants[i].size else { continue }
            if look.growth == .rock {
                burst(p, s.arm.hole * 0.6)
                return true
            }
            if s.arm != .repeater, s.arm != .scatter { fell(i, bearing(Point(x: s.going.x, y: s.going.y))) }
        }
        if land.height(p.x, p.y) > p.z {
            if s.arm == .mortar {
                blast(s, p)
                return true
            }
            if s.mine, s.arm != .repeater, s.arm != .scatter { streak = 0 }
            burst(p, s.arm.hole)
            return true
        }
        return false
    }

    /// A mortar's shell going off, which hurts whoever is near it.
    private func blast(_ s: Shell, _ p: Vec) {
        burst(p, s.arm.hole)
        func share(_ m: Machine) -> Double {
            let far = m.giant ? m.gap(Point(x: p.x, y: p.y)) : size(Land.way(p, m.middle)) - m.body.y
            return far < Arm.splash ? 1 - max(0, far) / Arm.splash * 0.8 : 0
        }
        guard s.mine else {
            let part = share(you), way = Land.way(p, you.middle)
            if part > 0 { wound(s.punch * part, going: way) }
            return
        }
        var any = false
        for e in enemies where !e.dead {
            let part = share(e)
            guard part > 0 else { continue }
            any = true
            if e.giant { chip(e, s.punch * part, at: p, going: Land.way(p, e.middle), reach: 4) } else { strike(e, s.punch * part, at: e.middle, going: Land.way(p, e.middle)) }
        }
        if !any { streak = 0 }
    }

    private func burst(_ p: Vec, _ radius: Double) {
        let at = Point(x: p.x, y: p.y)
        if radius > 1, p.z < land.height(at) + 2 { land.crater(at, radius) }
        events.append(.dug(p, radius))
        guard look.growth != .rock, radius > 1 else { return }
        for i in plants.indices where plants[i].fell == nil {
            let way = Land.way(at, plants[i].at)
            if way.length < radius * 2 { fell(i, bearing(way)) }
        }
    }

    private func batter(_ i: Int, _ punch: Double, _ p: Vec) {
        blocks[i].life -= punch
        events.append(.dug(p, 1))
        if blocks[i].life <= 0 { topple(i) }
    }

    func topple(_ i: Int, _ gate: Bool = false) {
        guard gate || blocks[i].style != Block.fort else { return }
        blocks[i].fell = time
        events.append(.collapsed(Vec(blocks[i].at.x, blocks[i].at.y, blocks[i].z), max(blocks[i].half.x, blocks[i].half.y)))
    }

    private func strike(_ e: Machine, _ punch: Double, at p: Vec, going: Vec) {
        let side = e.side(going), legs = e.kind.walks && p.z < e.z + e.hip
        if punch > 10 {
            hits += 1
            streak += 1
        } else if time - streaked > 0.5 { (streak, streaked) = (streak + 1, time) }
        if e.giant { return chip(e, punch, at: p, going: going) }
        // Tanks are thick in front, a Ram is all but proof there, and anyone's back is thin.
        let ram = e.kind == .walker(.ram) && side == 0 && !legs
        if ram { events.append(.blocked(p)) }
        let share = side == 2 ? 1.6 : ram ? 0.2 : side == 0 && !e.kind.walks ? (e.kind.slides ? 1 : 0.6) : 1
        damage(e, punch * share, at: p, side: side, legs: legs)
    }

    private func damage(_ e: Machine, _ punch: Double, at p: Vec, side: Int, legs: Bool) {
        if e.giant { return chip(e, punch, at: p, going: Vec(e.forward.y, -e.forward.x, 0), reach: 2) }
        e.flash = min(1, e.flash + punch / 30)
        if legs {
            let could = !e.lame
            e.legs -= punch
            e.life -= punch * 0.45
            if could, e.lame, e.life > 0 { events.append(.lamed(p)) }
        } else { e.life -= punch }
        if punch > 25 {
            // Being hit hard puts them off their aim.
            e.windup = 0
            e.burst = 0
            e.load = max(e.load, 1)
        }
        guard e.life <= 0 else { return events.append(.struck(p, side, legs)) }
        finish(e, side)
    }

    func finish(_ e: Machine, _ side: Int) {
        (e.dead, e.age) = (true, 0)
        let paid = (e.kind.worth + (side == 2 ? 100 : 0)) * pay * level.pay
        score += paid
        salvage += e.kind.worth / 10
        events.append(.killed(e.crown, e.kind, paid))
        // Whoever came with the giant has had enough.
        if e.giant { for other in enemies where !other.dead { (other.dead, other.age) = (true, 0) } }
    }

    /// Takes a hit on whichever plate it came at, and what the plate can't hold goes through.
    func wound(_ punch: Double, going: Vec) {
        guard !you.dead else { return }
        let side = you.side(going)
        if shield > 0 { return events.append(.blocked(you.middle)) }
        // A Ram with its head down is all shield.
        var hurt = punch * level.hurt * (burning && ride.trick == .charge && side == 0 ? 0.3 : 1)
        let held = min(plates[side], hurt)
        if plates[side] > 0, held == plates[side] { events.append(.stripped(side)) }
        plates[side] -= held
        hurt -= held
        core -= hurt
        you.flash = min(1, you.flash + punch / 14)
        wander = min(0.07, wander + punch * 0.001)
        wounds.append((bearing(Point(x: -going.x, y: -going.y)), 0))
        if wounds.count > 4 { wounds.removeFirst() }
        events.append(.hurt(side, punch * level.hurt))
        if core <= 0 {
            core = 0
            you.dead = true
            events.append(.lost)
        }
    }

    /// An enemy's lance, which hits if it's pointing at you when it goes off.
    func burn(_ e: Machine, from: Vec, _ dir: Vec) {
        var far = 2.0, to = from + dir * 300
        while far < 300 {
            let p = from + dir * far
            if you.holds(p) {
                wound(e.kind.hurt(.lance), going: dir)
                to = p
                break
            }
            if let i = blocks.firstIndex(where: { $0.holds(p) }) {
                batter(i, 20, p)
                to = p
                break
            }
            if land.height(p.x, p.y) > p.z {
                burst(p, 1)
                to = p
                break
            }
            far += 0.9
        }
        beams.append(Beam(from: from, to: to, mine: false))
    }

    /// The gate is lost, and the field with it.
    func fall() {
        fallen = 0
        events.append(.fallen)
    }

    // MARK: Bumping

    /// Nobody walks through anybody else, or through a house, though a walker goes over small things.
    private func shove() {
        let all = you.dead ? enemies : [you] + enemies
        for i in all.indices {
            for j in all.indices where j > i {
                let a = all[i], b = all[j], way = Land.way(a.at, b.at)
                let reach = (a.body.x + a.body.y + b.body.x + b.body.y) / 2
                guard way.length < reach, way.length > 0.01, !a.aloft, !b.aloft, !a.kind.flies, !b.kind.flies, !a.giant, !b.giant else { continue }
                if a === you, !b.dead, abs(you.speed) > 3, ride != .skate, ride != .tick, b.kind.small || ((ride == .ox || ride == .ram) && b.kind == .tank(.medium)) {
                    squashed += 1
                    events.append(.squashed)
                    damage(b, 200, at: b.crown, side: 1, legs: false)
                }
                if a.kind.walks, b.dead { continue }
                let push = way.unit * (reach - way.length), share = b.dead || b.kind.scale > 1 || b.kind == .tank(.landship) ? 1 : a.dead ? 0 : 0.5
                a.at += push * -share
                b.at += push * (1 - share)
            }
            let m = all[i], r = m.body.y
            if m.kind.flies || m.giant { continue }
            for g in enemies where g.giant {
                // Out by the nearer side.
                let way = Land.way(g.at, m.at), f = g.forward, x = way.along(f), y = way.x * f.y - way.y * f.x
                let deep = Point(x: g.body.x + r - abs(x), y: g.body.y + r - abs(y))
                guard deep.x > 0, deep.y > 0 else { continue }
                if deep.x < deep.y { m.at += f * (x < 0 ? -deep.x : deep.x) } else { m.at += Point(x: f.y, y: -f.x) * (y < 0 ? -deep.y : deep.y) }
            }
            let bull = m === you && burning && ride.trick == .charge
            for k in blocks.indices where blocks[k].fell == nil {
                let way = Land.way(blocks[k].at, m.at), b = blocks[k]
                let deep = Point(x: b.half.x + r - abs(way.x), y: b.half.y + r - abs(way.y))
                guard deep.x > 0, deep.y > 0 else { continue }
                let top = b.z + b.tall
                if m.aloft || m.z > top - 1 {
                    // A Heron can't stand on a roof: it goes through it.
                    if m.z < top, m.lift < -4 { topple(k) }
                    if m.z > top - 1 { continue }
                }
                if m.kind.walks, !m.dead, b.tall < 6.5 && m.kind != .walker(.tick) || m.kind.scale > 1 || bull, abs(m.speed) > 2 {
                    topple(k)
                    continue
                }
                if deep.x < deep.y { m.at.x += way.x < 0 ? -deep.x : deep.x } else { m.at.y += way.y < 0 ? -deep.y : deep.y }
            }
        }
    }

    // MARK: Groups

    private func muster(_ dt: Double) {
        if won != nil { return won! += dt }
        if fallen != nil { return fallen! += dt }
        if let wait = lull {
            lull = wait - dt
            guard wait - dt <= 0 else { return }
            lull = nil
            // They come from ahead, more or less, so that there's something to see.
            let from = you.turret + dice.roll(-0.4...0.4)
            for (i, kind) in look.groups[group].enumerated() {
                if kind == .giant, let gate {
                    // From a long way down the road.
                    let e = Machine(kind, at: gate + headed(road) * 440, heading: road + .pi)
                    e.z = land.height(e.at)
                    for i in e.mounts.indices { e.mounts[i].load = dice.roll(2...8) }
                    enemies.append(e)
                } else { arrive(kind, from + (Double(i) - Double(look.groups[group].count - 1) / 2) * 0.32) }
            }
            group += 1
            events.append(.group(group))
        } else if enemies.allSatisfy(\.dead), !you.dead {
            if group == look.groups.count {
                won = 0
                score += Int(whole * 1000) * level.pay
                salvage += Int(whole * 60)
                events.append(.cleared)
            } else {
                lull = 5
                if whole < 0.85 { drop() }
            }
        }
    }

    /// Brings somebody on from that way.
    func arrive(_ kind: Kind, _ from: Double) {
        var p = you.at + headed(from) * dice.roll(155...200)
        for _ in 0..<20 where blocks.contains(where: { $0.fell == nil && Land.way($0.at, p).length < 16 }) {
            p = you.at + headed(from + dice.roll(-0.2...0.2)) * dice.roll(150...215)
        }
        let e = Machine(kind, at: p, heading: from + .pi)
        e.z = land.height(p) + (kind.flies ? 30 : 0)
        e.age = dice.roll(0...9)
        e.load = kind.wait * dice.roll(0.8...1.5)
        e.hand = dice.roll(0...1) < 0.5 ? -1 : 1
        enemies.append(e)
    }

    /// Leaves a crate somewhere ahead of you, if there isn't one already.
    func drop() {
        guard crate == nil else { return }
        let p = you.at + headed(you.turret + dice.roll(-0.5...0.5)) * dice.roll(40...70)
        crate = Point(x: p.x - 1024 * (p.x / 1024).rounded(.down), y: p.y - 1024 * (p.y / 1024).rounded(.down))
        // Not inside a house.
        for i in blocks.indices where blocks[i].fell == nil && Land.way(blocks[i].at, crate!).length < 14 { topple(i) }
    }

    /// Straight to the last group, for a look at it.
    func skip() {
        guard won == nil else { return }
        enemies.removeAll()
        (group, lull) = (look.groups.count - 1, 0.5)
    }
}

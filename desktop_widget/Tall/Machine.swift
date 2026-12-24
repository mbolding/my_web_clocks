// Machine — the walkers and the tanks: what each is made of, what it carries, how a walker walks,
// twists and jumps, how the ones that slide slide, and how hot its guns make it. The treads are in Shared/Voxel/Chassis.swift.

import Foundation

enum Arm {
    case repeater, lance, hammer, rockets, cannon, scatter, mortar

    var name: String {
        switch self { case .repeater: "REPEATER"; case .lance: "LANCE"; case .hammer: "HAMMER"; case .rockets: "ROCKETS"; case .cannon: "CANNON"; case .scatter: "SCATTER"; case .mortar: "MORTAR" }
    }
    /// Seconds between shots, what a shot adds to the heat, and what it takes off whoever it hits.
    var load: Double { switch self { case .repeater: 0.125; case .lance: 1.25; case .hammer: 2.1; case .rockets: 5; case .cannon: 2.2; case .scatter: 1.1; case .mortar: 1.9 } }
    var heat: Double { switch self { case .repeater: 1.9; case .lance: 19; case .hammer: 17; case .rockets: 22; case .cannon, .mortar: 0; case .scatter: 14 } }
    var punch: Double { switch self { case .repeater: 4.5; case .lance: 36; case .hammer: 62; case .rockets: 15; case .cannon: 80; case .scatter: 9.5; case .mortar: 88 } }
    /// Metres a second. A lance is there at once, and a mortar takes as long as `flight` says.
    var speed: Double { switch self { case .repeater: 240; case .lance: 0; case .hammer: 150; case .rockets: 85; case .cannon: 190; case .scatter: 170; case .mortar: 0 } }
    /// The size of the hole it makes.
    var hole: Double { switch self { case .repeater: 0.7; case .lance: 1.0; case .hammer: 3.2; case .rockets: 2.0; case .cannon: 3.6; case .scatter: 0.7; case .mortar: 4.4 } }
    /// What pulls its shells down. A mortar's fall harder, so that they go up steeply.
    var gravity: Double { self == .mortar ? 26 : self == .rockets ? 0 : Battle.gravity }
    /// How long a shell takes to get that far.
    func flight(_ far: Double) -> Double { self == .mortar ? 1.6 + far / 150 : speed > 0 ? far / speed : 0 }
    /// How near a burst has to be to hurt.
    static let splash = 10.0
}

/// The walkers: three on two legs, one with a great shield for a front, and one that scuttles on four.
enum Frame { case heron, ox, colossus, ram, tick }

/// What goes on neither legs nor treads: a hovercraft, a mortar on wheels, and something with rotors.
enum Car { case skate, mule, gunship }

enum Kind: Hashable {
    case walker(Frame), tank(Make), car(Car)
    /// The crawler at the end, which is in Behemoth.swift.
    case giant

    var name: String {
        switch self {
        case .walker(.heron): "HERON"
        case .walker(.ox): "OX"
        case .walker(.colossus): "COLOSSUS"
        case .walker(.ram): "RAM"
        case .walker(.tick): "TICK"
        case .car(.skate): "SKATE"
        case .car(.mule): "MULE"
        case .car(.gunship): "GUNSHIP"
        case .tank(.scout): "SCOUT"
        case .tank(.medium): "TANK"
        case .tank(.heavy): "HEAVY TANK"
        case .tank(.landship): "LANDSHIP"
        case .giant: "BEHEMOTH"
        }
    }
    var walks: Bool { if case .walker = self { true } else { false } }
    /// Whether it goes any way it likes, whichever way it's facing, and takes a while to stop.
    var slides: Bool { self == .walker(.tick) || self == .car(.skate) || flies }
    var flies: Bool { self == .car(.gunship) }
    /// Whether something heavy can tread on it.
    var small: Bool { self == .tank(.scout) || self == .car(.skate) }
    /// How many times bigger than its drawing it is.
    var scale: Double { self == .walker(.colossus) ? 1.9 : 1 }
    /// Half its length and width, and its height.
    var body: Vec {
        switch self {
        case .walker(.heron): Vec(2.0, 2.3, 8.4)
        case .walker(.ox): Vec(2.4, 3.2, 10.2)
        case .walker(.colossus): Vec(4.6, 6.0, 19.4)
        case .walker(.ram): Vec(2.7, 3.2, 9.0)
        case .walker(.tick): Vec(2.5, 2.5, 5.4)
        case .car(.skate): Vec(3.6, 2.3, 2.8)
        case .car(.mule): Vec(4.2, 2.1, 3.8)
        case .car(.gunship): Vec(3.4, 1.9, 3.2)
        case .tank(let make): make.body
        case .giant: Vec(16.4, 9, 15)
        }
    }
    /// How high its hips are: anything lower hits the legs.
    var hip: Double { switch self { case .walker(.heron): 4.5; case .walker(.ox): 5.0; case .walker(.colossus): 9.5; case .walker(.ram): 4.6; case .walker(.tick): 2.9; case .tank, .car, .giant: 0 } }
    var speed: Double {
        switch self {
        case .walker(.heron): 13
        case .walker(.ox): 6.5
        case .walker(.colossus): 5
        case .walker(.ram): 8
        case .walker(.tick): 11
        case .car(.skate): 18
        case .car(.mule): 9
        case .car(.gunship): 14
        case .tank(.scout): 15
        case .tank(.medium): 9
        case .tank(.heavy): 6
        case .tank(.landship): 4.5
        case .giant: 3.4
        }
    }
    var spin: Double {
        switch self {
        case .walker(.heron): 1.3
        case .walker(.ox): 0.7
        case .walker(.colossus): 0.4
        case .walker(.ram): 0.75
        case .walker(.tick): 1.6
        case .car(.skate): 1.8
        case .car(.mule): 0.9
        case .car(.gunship): 1.4
        case .tank(.scout): 1.3
        case .tank(.medium): 0.8
        case .tank(.heavy): 0.38
        case .tank(.landship): 0.22
        case .giant: 0.1
        }
    }
    /// How much an enemy one takes before it's done for.
    var life: Double {
        switch self {
        case .walker(.heron): 105
        case .walker(.ox): 230
        case .walker(.colossus): 760
        case .walker(.ram): 170
        case .walker(.tick): 70
        case .car(.skate): 34
        case .car(.mule): 60
        case .car(.gunship): 50
        case .tank(.scout): 26
        case .tank(.medium): 85
        case .tank(.heavy): 170
        case .tank(.landship): 520
        case .giant: 650
        }
    }
    var worth: Int {
        switch self {
        case .walker(.heron): 500
        case .walker(.ox): 900
        case .walker(.colossus): 5000
        case .walker(.ram): 900
        case .walker(.tick): 400
        case .car(.skate): 300
        case .car(.mule): 400
        case .car(.gunship): 500
        case .tank(.scout): 200
        case .tank(.medium): 300
        case .tank(.heavy): 600
        case .tank(.landship): 3000
        case .giant: 8000
        }
    }
    /// What an enemy one shoots with, turn about.
    var arms: [Arm] {
        switch self {
        case .walker(.heron): [.lance, .repeater]
        case .walker(.ox): [.hammer, .rockets]
        case .walker(.colossus): [.rockets, .lance, .hammer]
        case .walker(.ram): [.hammer]
        case .walker(.tick): [.scatter]
        case .car(.skate): [.repeater]
        case .car(.mule): [.mortar]
        case .car(.gunship): [.repeater, .rockets]
        case .tank(.scout): [.repeater]
        case .tank(.landship): [.hammer, .hammer, .rockets]
        case .giant: [.hammer]
        case .tank: [.hammer]
        }
    }
    /// Seconds between an enemy one's shots, and what one takes off you.
    var wait: Double {
        switch self {
        case .walker(.heron): 3.4
        case .walker(.ox): 3.9
        case .walker(.colossus): 2.3
        case .walker(.ram): 3.6
        case .walker(.tick): 2.8
        case .car(.skate): 3.4
        case .car(.mule): 5
        case .car(.gunship): 4
        case .tank(.scout): 3.6
        case .tank(.medium): 3.4
        case .tank(.heavy): 4.4
        case .tank(.landship): 2.2
        case .giant: 5
        }
    }
    func hurt(_ arm: Arm) -> Double {
        switch arm {
        case .repeater: 3
        case .lance: self == .walker(.colossus) ? 20 : 12
        case .rockets: 5
        case .scatter: 4
        case .mortar: 24
        case .hammer, .cannon: self == .tank(.heavy) ? 24 : self == .tank(.medium) ? 14 : 19
        }
    }
}

/// What you can go out in.
enum Ride: Int, CaseIterable {
    case heron, ox, terrapin, tick, ram, skate, mule

    var kind: Kind { switch self { case .heron: .walker(.heron); case .ox: .walker(.ox); case .terrapin: .tank(.medium); case .tick: .walker(.tick); case .ram: .walker(.ram); case .skate: .car(.skate); case .mule: .car(.mule) } }
    var name: String { ["HERON", "OX", "TERRAPIN", "TICK", "RAM", "SKATE", "MULE"][rawValue] }
    var about: String { ["LIGHT, AND JUMPS", "HEAVY, HITS HARD", "TANK, THICK IN FRONT", "FOUR LEGS, SCUTTLES", "CHARGES THROUGH", "HOVERS, FAST, SLIDES", "LOBS OVER HOUSES"][rawValue] }
    /// What the right and the left trigger fire.
    var arms: [Arm] { [[.lance, .repeater], [.hammer, .rockets], [.cannon, .repeater], [.scatter, .lance], [.hammer, .scatter], [.repeater, .rockets], [.mortar, .repeater]][rawValue] }
    /// Whether its guns are out on either side, or both in the middle.
    var apart: Bool { kind.walks || self == .skate }
    enum Trick {
        case jets, coolant, smoke, shield, charge, boost, mend
        /// Whether it runs on fuel, which fills up again, rather than being done a few times.
        var burns: Bool { self == .jets || self == .charge || self == .boost }
    }
    var trick: Trick { [.jets, .coolant, .smoke, .shield, .charge, .boost, .mend][rawValue] }
    var trickName: String { ["JETS", "COOLANT", "SMOKE", "SHIELD", "CHARGE", "BOOST", "MEND"][rawValue] }
    /// How many times the trick can be done on a field; what burns fuel fills up again by itself.
    var tricks: Int { [0, 3, 3, 3, 0, 0, 2][rawValue] }
    /// Its plates, in front, to the right, behind and to the left, and what is under them.
    var plates: [Double] { [[50, 46, 32, 46], [85, 70, 45, 70], [120, 52, 28, 52], [58, 54, 46, 54], [125, 55, 32, 55], [60, 54, 42, 54], [90, 66, 48, 66]][rawValue] }
    var core: Double { [55, 85, 60, 60, 75, 62, 80][rawValue] }
    /// How high the eye is over the ground.
    var eye: Double { [7.3, 8.9, 3.9, 4.9, 7.8, 3.1, 4.2][rawValue] }
    var speed: Double { [17, 9, 14, 14, 11, 23, 13][rawValue] }
    var spin: Double { [1.5, 0.85, 1.25, 2, 1, 2.4, 1.3][rawValue] }
    /// How fast the torso or the turret goes round, and how far from straight ahead.
    var twist: Double { [2.0, 1.35, 1.15, 2.1, 1.5, 1.8, 1.3][rawValue] }
    var most: Double { [1.9, 1.5, 9, 9, 1.6, 9, 9][rawValue] }
    /// How much heat it sheds in a second.
    var cooling: Double { [12, 12, 0, 12, 12, 0, 0][rawValue] }
}

final class Machine: Chassis {
    let kind: Kind
    /// Which way the turret or the torso points, and how far up.
    var turret: Double, tilt = 0.0
    var life: Double
    /// What its legs can still take. With none left it's down on its knees.
    var legs: Double
    var dead = false, age = 0.0, flash = 0.0
    var sees = false

    // Walking.
    /// Where it is in its walk, a whole one being a step with each foot, and how briskly, 0 to 1.
    private(set) var gait = 0.0, pace = 0.0
    /// How fast it's going up, and whether it's off the ground.
    var lift = 0.0, aloft = false
    /// How far down on its knees it is, or how far over it has fallen.
    private(set) var sunk = 0.0

    // What an enemy has in mind.
    var goal: Point?
    var clock = 0.0, load: Double, windup = 0.0, hand = 1.0, shots = 0, stuck = 0.0
    var error = Point(), burst = 0, turnAbout = 0

    /// Which way it's really going, for those that slide.
    private(set) var drift = Point()
    /// The parts of a giant, and the one your sight has picked out.
    var mounts: [Mount] = [], focus: Int?
    /// When it was last charged into.
    var rammed = -9.0

    init(_ kind: Kind, at: Point, heading: Double) {
        self.kind = kind
        (turret, life, legs, load) = (heading, kind.life, kind.life * 0.42, kind.wait)
        super.init(kind.body, at: at, heading: heading)
        if giant { mounts = Mount.all }
    }

    override var velocity: Point { kind.slides ? drift : super.velocity }
    var lame: Bool { kind.walks && legs <= 0 }
    var hip: Double { kind.hip * (1 - 0.42 * sunk) }
    var middle: Vec { Vec(at.x, at.y, z + (kind.walks ? hip + 1.4 * kind.scale : body.z * 0.42)) }
    var crown: Vec { Vec(at.x, at.y, z + body.z * (kind.walks ? 0.92 - 0.2 * sunk : 0.85)) }
    /// How long one of its steps is.
    var step: Double { kind.hip * 0.95 }

    /// Moves a walker: faster or slower towards `want` (-1 to 1 of its best), and round.
    /// Says whether a foot came down.
    func walk(_ want: Double, _ round: Double, best: Double, spin: Double, _ dt: Double, on land: Land, push: Double = 1) -> Bool {
        let light = kind == .walker(.heron)
        var speed = speed
        if !aloft {
            let aim = want * best * (want < 0 ? 0.6 : 1), rate = (abs(aim) < abs(speed) ? 1.6 : 1) * (light ? 13 : kind == .walker(.ram) ? 9 : 6) * push * dt
            speed += clamp(aim - speed, -rate, rate)
        }
        heading = turn(heading + round * spin * (1 - 0.35 * min(1, abs(speed) / best)) * dt)
        let way = forward
        // Legs step up what treads can't, but not a cliff.
        let rise = (land.height(at + way * (speed < 0 ? -4 : 4)) - land.height(at)) / 4
        let grip = aloft ? 1 : rise > 0.5 ? max(0, 1 - (rise - 0.5) * 0.9) : 1
        (left, right) = (speed, speed)
        at += way * (speed * grip * dt)
        at = Point(x: at.x - 1024 * (at.x / 1024).rounded(.down), y: at.y - 1024 * (at.y / 1024).rounded(.down))

        let brisk = min(1, max(abs(speed) / best, abs(round) * 0.45))
        pace += (brisk - pace) * min(1, dt * 6)
        sunk += ((lame || dead ? 1 : 0) - sunk) * min(1, dt * 3)
        let ground = land.height(at)
        if aloft {
            lift -= 15 * dt
            z += lift * dt
            if z <= ground { (z, aloft) = (ground, false) }
            return false
        }
        z += (ground - z) * min(1, dt * 9)
        let was = Int((gait * 2).rounded(.down))
        gait += (abs(speed) / (2 * step * (0.4 + 0.6 * min(1, abs(speed) / best))) + abs(round) * spin * 0.35) * dt * (speed < -0.1 ? -1 : 1)
        return Int((gait * 2).rounded(.down)) != was
    }

    /// Moves something that slides towards going `want` metres a second, whichever way it faces,
    /// and brings it round to face `way`. Says whether a foot came down.
    func slide(_ want: Point, facing way: Double, grip: Double, spin: Double, _ dt: Double, on land: Land) -> Bool {
        let gap = want - drift, most = grip * dt
        drift += gap.length > most ? gap.unit * most : gap
        heading = turn(heading + clamp(turn(way - heading) * 4, -1, 1) * spin * dt)
        let going = drift.length, brisk = min(1, going / kind.speed)
        var hold = 1.0
        if going > 0.1, !flying {
            let rise = (land.height(at + drift.unit * 4) - land.height(at)) / 4
            // Four legs go up nearly anything, and a cushion of air slips back down.
            if kind.walks { hold = clamp(1.6 - rise * 0.5, 0.25, 1) } else {
                hold = rise > 0 ? max(0, 1 - rise * 0.9) : 1
                drift += drift.unit * (-rise * 5 * dt)
            }
        }
        at += drift * (hold * dt)
        at = Point(x: at.x - 1024 * (at.x / 1024).rounded(.down), y: at.y - 1024 * (at.y / 1024).rounded(.down))
        (left, right) = (going, going)
        pace += (brisk - pace) * min(1, dt * 6)
        sunk += ((lame || dead ? 1 : 0) - sunk) * min(1, dt * 3)
        if kind.flies {
            let floor = land.height(at)
            if dead {
                // Down it comes.
                lift -= 13 * dt
                z = max(floor, z + lift * dt)
                roll += (z > floor ? 1.6 : 0) * dt
            } else {
                let high = max(floor, land.height(at + drift * 1.2)) + 15 + sin(age * 0.7) * 2.5
                z += (high - z) * min(1, dt * 1.6)
                (pitch, roll) = (-0.22 * drift.along(headed(turret)) / kind.speed, 0.25 * (drift.x * cos(turret) - drift.y * sin(turret)) / kind.speed)
            }
            return false
        }
        guard kind.walks else {
            settle(dt, on: land)
            return false
        }
        z += (land.height(at) - z) * min(1, dt * 10)
        let was = Int((gait * 2).rounded(.down))
        gait += going / 5.2 * dt
        return Int((gait * 2).rounded(.down)) != was
    }
    private var flying: Bool { kind.flies }

    /// Where a foot (0 or 1) is: how far ahead of the hips, and how far off the ground.
    func foot(_ i: Int) -> (ahead: Double, up: Double) {
        if aloft { return (i == 0 ? 0.5 : -0.9, 0) }
        var t = gait + Double(i) * 0.5
        t -= t.rounded(.down)
        let long = step * (0.4 + 0.6 * pace) * min(1, abs(speed) / 1.5) / 2
        // Half the time on the ground, going back under it, and half swinging forward.
        if t < 0.5 { return (long * (1 - t * 4), 0) }
        let s = (t - 0.5) * 2
        return (long * (2 * ease(0, 1, s) - 1), sin(s * .pi) * kind.hip * 0.26 * pace)
    }

    /// Which side of it something going that way comes in at.
    func side(_ going: Vec) -> Int {
        let off = turn(bearing(Point(x: -going.x, y: -going.y)) - (kind.walks ? turret : heading))
        return abs(off) < 0.80 ? 0 : abs(off) > 2.36 ? 2 : off > 0 ? 1 : 3
    }

    /// Whether a place is inside it, give or take.
    func holds(_ p: Vec, _ extra: Double = 0) -> Bool {
        if giant { return { solid($0, extra) || part($0, extra) != nil }(inside(p)) }
        let up = p.z - z
        guard up > -0.5, up < body.z * (1 - 0.25 * sunk) + extra else { return false }
        let way = Land.way(at, Point(x: p.x, y: p.y)), f = headed(kind.walks && up > hip ? turret : heading)
        // Narrower at the legs than at the shoulders.
        let wide = kind.walks && up < hip ? 0.72 : 1
        return abs(way.along(f)) < body.x + extra && abs(way.x * f.y - way.y * f.x) < body.y * wide + extra
    }
}

// Machine — the walkers and the tanks: what each is made of, what it carries, how a walker walks,
// twists and jumps, and how hot its guns make it. The treads are in Shared/Voxel/Chassis.swift.

import Foundation

enum Arm {
    case repeater, lance, hammer, rockets, cannon

    var name: String {
        switch self { case .repeater: "REPEATER"; case .lance: "LANCE"; case .hammer: "HAMMER"; case .rockets: "ROCKETS"; case .cannon: "CANNON" }
    }
    /// Seconds between shots, what a shot adds to the heat, and what it takes off whoever it hits.
    var load: Double { switch self { case .repeater: 0.125; case .lance: 1.25; case .hammer: 2.1; case .rockets: 5; case .cannon: 2.2 } }
    var heat: Double { switch self { case .repeater: 1.9; case .lance: 19; case .hammer: 17; case .rockets: 22; case .cannon: 0 } }
    var punch: Double { switch self { case .repeater: 4.5; case .lance: 36; case .hammer: 62; case .rockets: 15; case .cannon: 80 } }
    /// Metres a second. A lance is there at once.
    var speed: Double { switch self { case .repeater: 240; case .lance: 0; case .hammer: 150; case .rockets: 85; case .cannon: 190 } }
    /// The size of the hole it makes.
    var hole: Double { switch self { case .repeater: 0.7; case .lance: 1.0; case .hammer: 3.2; case .rockets: 2.0; case .cannon: 3.6 } }
}

enum Frame { case heron, ox, colossus }

enum Kind: Hashable {
    case walker(Frame), tank(Make)

    var name: String {
        switch self {
        case .walker(.heron): "HERON"
        case .walker(.ox): "OX"
        case .walker(.colossus): "COLOSSUS"
        case .tank(.scout): "SCOUT"
        case .tank(.medium): "TANK"
        case .tank(.heavy): "HEAVY TANK"
        case .tank(.landship): "LANDSHIP"
        }
    }
    var walks: Bool { if case .walker = self { true } else { false } }
    /// How many times bigger than its drawing it is.
    var scale: Double { self == .walker(.colossus) ? 1.9 : 1 }
    /// Half its length and width, and its height.
    var body: Vec {
        switch self {
        case .walker(.heron): Vec(2.0, 2.3, 8.4)
        case .walker(.ox): Vec(2.4, 3.2, 10.2)
        case .walker(.colossus): Vec(4.6, 6.0, 19.4)
        case .tank(let make): make.body
        }
    }
    /// How high its hips are: anything lower hits the legs.
    var hip: Double { switch self { case .walker(.heron): 4.5; case .walker(.ox): 5.0; case .walker(.colossus): 9.5; case .tank: 0 } }
    var speed: Double {
        switch self {
        case .walker(.heron): 13
        case .walker(.ox): 6.5
        case .walker(.colossus): 5
        case .tank(.scout): 15
        case .tank(.medium): 9
        case .tank(.heavy): 6
        case .tank(.landship): 4.5
        }
    }
    var spin: Double {
        switch self {
        case .walker(.heron): 1.3
        case .walker(.ox): 0.7
        case .walker(.colossus): 0.4
        case .tank(.scout): 1.3
        case .tank(.medium): 0.8
        case .tank(.heavy): 0.38
        case .tank(.landship): 0.22
        }
    }
    /// How much an enemy one takes before it's done for.
    var life: Double {
        switch self {
        case .walker(.heron): 105
        case .walker(.ox): 230
        case .walker(.colossus): 760
        case .tank(.scout): 26
        case .tank(.medium): 85
        case .tank(.heavy): 170
        case .tank(.landship): 520
        }
    }
    var worth: Int {
        switch self {
        case .walker(.heron): 500
        case .walker(.ox): 900
        case .walker(.colossus): 5000
        case .tank(.scout): 200
        case .tank(.medium): 300
        case .tank(.heavy): 600
        case .tank(.landship): 3000
        }
    }
    /// What an enemy one shoots with, turn about.
    var arms: [Arm] {
        switch self {
        case .walker(.heron): [.lance, .repeater]
        case .walker(.ox): [.hammer, .rockets]
        case .walker(.colossus): [.rockets, .lance, .hammer]
        case .tank(.scout): [.repeater]
        case .tank(.landship): [.hammer, .hammer, .rockets]
        case .tank: [.hammer]
        }
    }
    /// Seconds between an enemy one's shots, and what one takes off you.
    var wait: Double {
        switch self {
        case .walker(.heron): 3.4
        case .walker(.ox): 3.9
        case .walker(.colossus): 2.3
        case .tank(.scout): 3.6
        case .tank(.medium): 3.4
        case .tank(.heavy): 4.4
        case .tank(.landship): 2.2
        }
    }
    func hurt(_ arm: Arm) -> Double {
        switch arm {
        case .repeater: 3
        case .lance: self == .walker(.colossus) ? 20 : 12
        case .rockets: 5
        case .hammer, .cannon: self == .tank(.heavy) ? 24 : self == .tank(.medium) ? 14 : 19
        }
    }
}

/// What you can go out in.
enum Ride: Int, CaseIterable {
    case heron, ox, terrapin

    var kind: Kind { switch self { case .heron: .walker(.heron); case .ox: .walker(.ox); case .terrapin: .tank(.medium) } }
    var name: String { ["HERON", "OX", "TERRAPIN"][rawValue] }
    var about: String { ["LIGHT, AND JUMPS", "HEAVY, HITS HARD", "TANK, THICK IN FRONT"][rawValue] }
    /// What the right and the left trigger fire.
    var arms: [Arm] { [[.lance, .repeater], [.hammer, .rockets], [.cannon, .repeater]][rawValue] }
    enum Trick { case jets, coolant, smoke }
    var trick: Trick { [.jets, .coolant, .smoke][rawValue] }
    var trickName: String { ["JETS", "COOLANT", "SMOKE"][rawValue] }
    /// How many times the trick can be done on a field; the jets fill up again by themselves.
    var tricks: Int { [0, 3, 3][rawValue] }
    /// Its plates, in front, to the right, behind and to the left, and what is under them.
    var plates: [Double] { [[50, 46, 32, 46], [85, 70, 45, 70], [120, 52, 28, 52]][rawValue] }
    var core: Double { [55, 85, 60][rawValue] }
    /// How high the eye is over the ground.
    var eye: Double { [7.3, 8.9, 3.9][rawValue] }
    var speed: Double { [17, 9, 14][rawValue] }
    var spin: Double { [1.5, 0.85, 1.25][rawValue] }
    /// How fast the torso or the turret goes round, and how far from straight ahead.
    var twist: Double { [2.0, 1.35, 1.15][rawValue] }
    var most: Double { [1.9, 1.5, 9][rawValue] }
    /// How much heat it sheds in a second.
    var cooling: Double { [12, 12, 0][rawValue] }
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

    init(_ kind: Kind, at: Point, heading: Double) {
        self.kind = kind
        (turret, life, legs, load) = (heading, kind.life, kind.life * 0.42, kind.wait)
        super.init(kind.body, at: at, heading: heading)
    }

    var lame: Bool { kind.walks && legs <= 0 }
    var hip: Double { kind.hip * (1 - 0.42 * sunk) }
    var middle: Vec { Vec(at.x, at.y, z + (kind.walks ? hip + 1.4 * kind.scale : body.z * 0.42)) }
    var crown: Vec { Vec(at.x, at.y, z + body.z * (kind.walks ? 0.92 - 0.2 * sunk : 0.85)) }
    /// How long one of its steps is.
    var step: Double { kind.hip * 0.95 }

    /// Moves a walker: faster or slower towards `want` (-1 to 1 of its best), and round.
    /// Says whether a foot came down.
    func walk(_ want: Double, _ round: Double, best: Double, spin: Double, _ dt: Double, on land: Land) -> Bool {
        let light = kind == .walker(.heron)
        var speed = speed
        if !aloft {
            let aim = want * best * (want < 0 ? 0.6 : 1), rate = (abs(aim) < abs(speed) ? 1.6 : 1) * (light ? 13 : 6) * dt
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
        let up = p.z - z
        guard up > -0.5, up < body.z * (1 - 0.25 * sunk) + extra else { return false }
        let way = Land.way(at, Point(x: p.x, y: p.y)), f = headed(kind.walks && up > hip ? turret : heading)
        // Narrower at the legs than at the shoulders.
        let wide = kind.walks && up < hip ? 0.72 : 1
        return abs(way.along(f)) < body.x + extra && abs(way.x * f.y - way.y * f.x) < body.y * wide + extra
    }
}

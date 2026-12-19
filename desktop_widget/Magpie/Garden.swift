// Garden — the rules of Magpie, with nothing about drawing, sound or controllers, so a
// bot can play it from the command line to check the balance.
//
// You're a magpie. Shiny things lie about a garden at night; carry enough of them to the
// nest before dawn. Each one carried slows you down, but banking several at once is worth
// far more. Owls patrol, and chase what they see. A dash gets you clear, a dropped shiny
// draws an owl away, and bushes hide you.

import Foundation

struct Point: Equatable {
    var x = 0.0, y = 0.0
    static func + (a: Point, b: Point) -> Point { Point(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Point, b: Point) -> Point { Point(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Point, k: Double) -> Point { Point(x: a.x * k, y: a.y * k) }
    var length: Double { (x * x + y * y).squareRoot() }
    /// The same direction at length 1, or zero if it has none.
    var unit: Point { length > 0.0001 ? self * (1 / length) : Point() }
    func distance(to p: Point) -> Double { (self - p).length }
}

struct Shiny: Identifiable {
    let id: Int
    var at: Point
    /// Which of the drawn kinds it is: coin, ring, key, gem, button or bottle top.
    var kind: Int
    /// Seconds left of drawing owls to it, after being dropped.
    var lure = 0.0
    /// It can't be picked up again until the bird has moved off it.
    var underBird = false
}

struct Bush {
    var at: Point
    var radius: Double
}

struct Owl {
    enum Mood: Equatable {
        case patrol
        /// It has seen you, and takes a moment before it comes.
        case startled(Double)
        case chase
        /// Off to look at a dropped shiny, by id.
        case curious(Int)
        /// Sitting still, looking at a shiny or recovering from catching you.
        case busy(Double)
    }
    var at: Point
    var heading = Point(x: 1, y: 0)
    var mood = Mood.patrol
    var waypoint: Point
}

/// Something that happened in a step, for the sounds and the sparkles.
enum Event: Equatable {
    case picked(Point), dropped(Point), banked(Int, Int), dashed, spotted, caught(Point), nightOver, gameOver
}

/// SplitMix64, so a game can be replayed from its seed.
struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

struct Garden {
    static let width = 480.0, height = 300.0
    static let nest = Point(x: width / 2, y: height / 2)
    static let nestRadius = 20.0
    /// Owls keep this far from the nest, so it's a safe place to stop.
    static let haven = 44.0
    static let maxCarried = 6
    static let maxFeathers = 3
    static let nightLength = 60.0

    private(set) var night = 1
    private(set) var score = 0
    private(set) var feathers = maxFeathers
    private(set) var banked = 0
    private(set) var timeLeft = nightLength
    private(set) var bonus = 0

    private(set) var bird = Garden.nest
    private(set) var heading = Point(x: 1, y: 0)
    private(set) var moving = false
    private(set) var carried: [Int] = []
    private(set) var dashTime = 0.0
    private(set) var dashWait = 0.0
    private(set) var safeTime = 0.0

    private(set) var shinies: [Shiny] = []
    private(set) var owls: [Owl] = []
    private(set) var bushes: [Bush] = []

    private var random: Dice
    private var nextID = 0

    /// The same seed and the same moves give the same game.
    init(seed: UInt64 = .random(in: 0 ... .max)) {
        random = Dice(state: seed)
        layOut()
    }

    /// How many shinies have to reach the nest tonight.
    var quota: Int { min(6 + 2 * night, 20) }
    var owlCount: Int { min(1 + night / 2, 6) }
    var owlSpeed: Double { min(80 + 3 * Double(night), 104) }
    var birdSpeed: Double { 122 - 9 * Double(carried.count) }
    /// Out of the owls' sight, in a bush.
    var hidden: Bool { bushes.contains { $0.at.distance(to: bird) < $0.radius - 3 } }
    var home: Bool { bird.distance(to: Garden.nest) < Garden.nestRadius }
    static let sight = 78.0

    mutating func nextNight() {
        night += 1
        feathers = min(feathers + 1, Garden.maxFeathers)
        layOut()
    }

    private mutating func roll(_ range: ClosedRange<Double>) -> Double {
        Double.random(in: range, using: &random)
    }

    /// Somewhere in the garden at least `clear` from the nest.
    private mutating func spot(clear: Double, margin: Double = 18) -> Point {
        while true {
            let p = Point(x: roll(margin...(Garden.width - margin)), y: roll(margin...(Garden.height - margin)))
            if p.distance(to: Garden.nest) > clear { return p }
        }
    }

    private mutating func layOut() {
        banked = 0
        timeLeft = Garden.nightLength
        bonus = 0
        bird = Garden.nest
        carried = []
        dashTime = 0
        dashWait = 0
        safeTime = 0
        shinies = []
        bushes = []
        for _ in 0..<200 where bushes.count < 6 {
            let bush = Bush(at: spot(clear: 75, margin: 30), radius: roll(17...25))
            if bushes.allSatisfy({ $0.at.distance(to: bush.at) > 80 }) { bushes.append(bush) }
        }
        owls = []
        for _ in 0..<owlCount {
            owls.append(Owl(at: spot(clear: 130), waypoint: spot(clear: Garden.haven + 20)))
        }
        for _ in 0..<7 { scatterOne() }
    }

    /// Puts a new shiny somewhere in the open, away from the bird.
    private mutating func scatterOne() {
        for _ in 0..<60 {
            let p = spot(clear: 70)
            if p.distance(to: bird) > 60, bushes.allSatisfy({ $0.at.distance(to: p) > $0.radius + 8 }),
               shinies.allSatisfy({ $0.at.distance(to: p) > 30 }) {
                add(at: p, kind: Int.random(in: 0..<6, using: &random))
                return
            }
        }
    }

    private mutating func add(at p: Point, kind: Int, lure: Double = 0, underBird: Bool = false) {
        let inside = Point(x: min(max(p.x, 10), Garden.width - 10), y: min(max(p.y, 10), Garden.height - 10))
        shinies.append(Shiny(id: nextID, at: inside, kind: kind, lure: lure, underBird: underBird))
        nextID += 1
    }

    /// Moves the night on by `dt` seconds. `steer` is the D-pad, each axis -1, 0 or 1 with
    /// y downwards; `dash` and `drop` are true only on the step the button goes down.
    mutating func step(_ dt: Double, steer: Point, dash: Bool, drop: Bool) -> [Event] {
        var events: [Event] = []

        timeLeft -= dt
        if timeLeft <= 0 {
            timeLeft = 0
            return [.gameOver]
        }

        // The bird.
        dashTime = max(0, dashTime - dt)
        dashWait = max(0, dashWait - dt)
        safeTime = max(0, safeTime - dt)
        let way = steer.unit
        moving = way != Point()
        if moving { heading = way }
        if dash && dashWait == 0 {
            dashTime = 0.2
            dashWait = 1.2
            events.append(.dashed)
        }
        if dashTime > 0 {
            bird = bird + heading * (330 * dt)
        } else if moving {
            bird = bird + way * (birdSpeed * dt)
        }
        bird.x = min(max(bird.x, 8), Garden.width - 8)
        bird.y = min(max(bird.y, 8), Garden.height - 8)

        // Dropping one, picking up, and banking.
        if drop, !home, let kind = carried.popLast() {
            add(at: bird, kind: kind, lure: 4, underBird: true)
            events.append(.dropped(bird))
        }
        for i in shinies.indices.reversed() {
            shinies[i].lure = max(0, shinies[i].lure - dt)
            let near = shinies[i].at.distance(to: bird) < 13
            if !near { shinies[i].underBird = false }
            if near && !shinies[i].underBird && carried.count < Garden.maxCarried {
                carried.append(shinies[i].kind)
                events.append(.picked(shinies[i].at))
                shinies.remove(at: i)
            }
        }
        if home && !carried.isEmpty {
            let n = carried.count
            let points = 10 * n * (n + 1) / 2
            banked += n
            score += points
            carried = []
            events.append(.banked(n, points))
            while shinies.count < 7 {
                let before = shinies.count
                scatterOne()
                if shinies.count == before { break }
            }
            if banked >= quota {
                bonus = Int(timeLeft) * 2
                score += bonus
                events.append(.nightOver)
                return events
            }
        }

        for i in owls.indices { events += moveOwl(i, dt) }
        return events
    }

    private mutating func moveOwl(_ i: Int, _ dt: Double) -> [Event] {
        var events: [Event] = []
        var owl = owls[i]
        let gap = owl.at.distance(to: bird)
        let inHaven = bird.distance(to: Garden.nest) < Garden.haven
        // Very close, a bush doesn't help.
        let visible = !inHaven && safeTime == 0 && (!hidden || gap < 16)
        var target: Point?
        var speed = 46.0

        // A shiny dropped nearby beats everything but one it's already looking at.
        let lured = shinies.first { $0.lure > 0 && $0.at.distance(to: owl.at) < 130 }
        switch owl.mood {
        case .patrol, .startled, .chase:
            if let lured { owl.mood = .curious(lured.id) }
        case .curious, .busy:
            break
        }

        switch owl.mood {
        case .patrol:
            if visible && gap < Garden.sight {
                owl.mood = .startled(0.4)
                events.append(.spotted)
            } else {
                if owl.at.distance(to: owl.waypoint) < 8 { owl.waypoint = spot(clear: Garden.haven + 20) }
                target = owl.waypoint
            }
        case .startled(let t):
            owl.heading = (bird - owl.at).unit
            owl.mood = t > dt ? .startled(t - dt) : .chase
        case .chase:
            if !visible || gap > Garden.sight * 1.5 {
                owl.mood = .patrol
                owl.waypoint = spot(clear: Garden.haven + 20)
            } else {
                target = bird
                speed = owlSpeed
            }
        case .curious(let id):
            if let shiny = shinies.first(where: { $0.id == id }) {
                target = shiny.at
                speed = owlSpeed
                if owl.at.distance(to: shiny.at) < 8 { owl.mood = .busy(2.5) }
            } else {
                owl.mood = .patrol
            }
        case .busy(let t):
            owl.mood = t > dt ? .busy(t - dt) : .patrol
        }

        if let target {
            let way = (target - owl.at).unit
            owl.heading = (owl.heading + way * min(1, 8 * dt)).unit
            owl.at = owl.at + way * (speed * dt)
            // Owls keep off each other and out of the nest's clearing.
            for j in owls.indices where j != i {
                let apart = owl.at - owls[j].at
                if apart.length < 26 { owl.at = owl.at + apart.unit * (30 * dt) }
            }
            let out = owl.at - Garden.nest
            if out.length < Garden.haven {
                owl.at = Garden.nest + out.unit * Garden.haven
                if owl.mood == .patrol { owl.waypoint = spot(clear: Garden.haven + 20) }
            }
        }
        owls[i] = owl

        var asleepToIt = false
        if case .busy = owl.mood { asleepToIt = true }
        if safeTime == 0 && dashTime == 0 && !inHaven && !asleepToIt && owl.at.distance(to: bird) < 14 {
            events.append(contentsOf: caught(by: i))
        }
        return events
    }

    private mutating func caught(by i: Int) -> [Event] {
        let at = bird
        feathers -= 1
        // What you carried goes everywhere, and you start again from the nest.
        for (n, kind) in carried.enumerated() {
            let angle = Double(n) / Double(max(carried.count, 1)) * 2 * .pi + 0.4
            add(at: at + Point(x: cos(angle), y: sin(angle)) * 30, kind: kind)
        }
        carried = []
        bird = Garden.nest
        dashTime = 0
        safeTime = 2
        owls[i].mood = .busy(1.5)
        return feathers > 0 ? [.caught(at)] : [.caught(at), .gameOver]
    }
}

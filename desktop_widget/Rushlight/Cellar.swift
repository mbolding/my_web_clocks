// Cellar — the rules of Rushlight, with nothing about drawing, sound or controllers, so a
// bot can play it from the command line to check the balance.
//
// You carry a rushlight down through the cellars to light the old hearth at the bottom. On
// each floor the way down stays shut until its braziers are lit. Oil feeds the lantern,
// which can be raised to see further and to stop shades, and the fire you throw. The last
// floor belongs to the Snuffer.

import Foundation

struct Foe: Identifiable {
    enum Kind: CaseIterable {
        /// Flutters at the light, weak but quick.
        case moth
        /// Takes aim and charges in a straight line.
        case rat
        /// Comes through walls. Only raised light makes it solid, and stops it.
        case shade
        /// Sits and spits water, which hurts and puts out some oil.
        case damp
        /// The big one at the bottom.
        case snuffer

        var health: Int { [.moth: 1, .rat: 2, .shade: 2, .damp: 3, .snuffer: 34][self]! }
        var radius: Double { [.moth: 5, .rat: 6, .shade: 6, .damp: 7, .snuffer: 13][self]! }
        var worth: Int { [.moth: 10, .rat: 20, .shade: 30, .damp: 25, .snuffer: 300][self]! }
    }
    enum Mood: Equatable { case idle, aiming, charging, resting, spitting }

    let id: Int
    let kind: Kind
    var at: Point
    var health: Int
    var heading = Point(x: 1, y: 0)
    var mood = Mood.idle
    /// Seconds left in this mood, or until the next thing it does.
    var wait = 1.0
    /// Being knocked back.
    var push = Point()
    /// Seconds left of showing that it was hit.
    var hurt = 0.0
    /// The swing that last hit it, so one swing hits once.
    var swing = -1
    /// Held still by raised light. Only shades are.
    var held = false
    /// Recent hits, wearing off. Too many and the Snuffer lashes back.
    var stung = 0.0
}

struct Shot {
    var at: Point
    var going: Point
    /// Your fire, or else their water.
    var fire: Bool
    var age = 0.0
}

enum Prize: Equatable { case coin, oil, bread }

struct Pickup: Identifiable {
    let id: Int
    var kind: Prize
    var at: Point
    var age = 0.0
}

struct Brazier {
    var at: Spot
    var lit = false
}

/// What a chest holds: each game has one of each, in some order.
enum Gift: CaseIterable {
    case blade, wick, heart, boots
    var words: String {
        switch self {
        case .blade: "A keener blade, hits harder"
        case .wick: "A longer wick, sees further and burns less oil"
        case .heart: "A stout heart, one more life and all healed"
        case .boots: "Light boots, quicker on your feet"
        }
    }
}

/// What the player is doing this moment. The buttons are true only in the step they go down.
struct Moves {
    /// Which way to walk, up to length 1 for full speed.
    var walk = Point()
    /// Which way to face, if not the way you walk.
    var aim = Point()
    /// How far the lantern is raised, 0 to 1.
    var raise = 0.0
    var strike = false, dodge = false, fire = false, eat = false
}

/// Something that happened in a step, for the sounds, the rumble and the sparks.
enum Event: Equatable {
    case swung, dodged, threw, dry
    case struck(Point), killed(Point, Foe.Kind), burst(Point, fire: Bool), smashed(Point)
    case got(Prize, Point), ate, hurt(Point), noticed(Point)
    case lit(Point, left: Int), opened(Gift, Point), roared(Point)
    case descended, won, died
}

struct Cellar {
    static let floors = 5
    static let maxOil = 100.0, maxBread = 3
    static let heroRadius = 5.0
    static let reach = 25.0
    static let swingTime = 0.16

    private(set) var floor = 1
    private(set) var score = 0
    private(set) var time = 0.0

    private(set) var grid = Grid()
    private(set) var rooms: [Room] = []
    private(set) var stairs = Spot(0, 0)
    private(set) var braziers: [Brazier] = []
    private(set) var chest: Spot?
    private(set) var chestOpen = false
    private(set) var pots: Set<Spot> = []
    private(set) var foes: [Foe] = []
    private(set) var shots: [Shot] = []
    private(set) var pickups: [Pickup] = []

    private(set) var hero = Point()
    private(set) var facing = Point(x: 0, y: 1)
    private(set) var walking = false
    private(set) var maxHealth = 6
    private(set) var health = 6
    private(set) var oil = 60.0
    private(set) var bread = 1
    private(set) var gifts: [Gift] = []
    /// How brightly the lantern is raised, 0 when out of oil.
    private(set) var glare = 0.0
    /// Seconds left of the swing, the dodge, and not being hurt again.
    private(set) var swing = 0.0, dodge = 0.0, safe = 0.0
    /// Seconds left of the Snuffer's gloom, which shrinks the light.
    private(set) var gloom = 0.0

    private var swingWait = 0.0, dodgeWait = 0.0, fireWait = 0.0
    private var swings = 0
    /// A strike pressed a little early still counts.
    private var eager = 0.0
    private var dodging = Point()
    private var order: [Gift] = []
    private var random: Dice
    private var nextID = 0
    /// Steps from every square to you, for foes to follow.
    private var trail: [Int] = []
    private var trailFrom: Spot?

    /// The same seed and the same moves give the same game.
    init(seed: UInt64 = .random(in: 0 ... .max)) {
        random = Dice(state: seed)
        order = Gift.allCases.shuffled(using: &random)
        layOut()
    }

    var last: Bool { floor == Cellar.floors }
    var unlit: Int { braziers.filter { !$0.lit }.count }
    /// The stairs open when every brazier burns. The bottom floor has none.
    var stairsOpen: Bool { !last && unlit == 0 }
    var boss: Foe? { foes.first { $0.kind == .snuffer } }
    /// How far you see.
    var light: Double {
        (70 + (gifts.contains(.wick) ? 18 : 0)) * (gloom > 0 ? 0.5 : 1) + 85 * glare
    }
    var blade: Int { gifts.contains(.blade) ? 2 : 1 }
    private var speed: Double { gifts.contains(.boots) ? 108 : 94 }
    /// Squares nothing can walk through, besides rock.
    private var solid: Set<Spot> {
        var s = pots.union(braziers.map(\.at))
        if let chest { s.insert(chest) }
        return s
    }
    /// Steps from a place to every square, round the furniture.
    func steps(from p: Point) -> [Int] { grid.steps(from: Spot(p), around: solid) }
    /// In raised light, with nothing in between.
    func inGlare(_ p: Point) -> Bool {
        glare > 0.25 && p.distance(to: hero) < light * 0.9 && grid.clear(from: hero, to: p)
    }

    // MARK: Laying out a floor

    private mutating func id() -> Int { nextID += 1; return nextID }
    private mutating func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &random) < p }

    private mutating func layOut() {
        (foes, shots, pickups, pots, braziers) = ([], [], [], [], [])
        (chest, chestOpen, trailFrom, gloom) = (nil, false, nil, 0)
        if last { layOutHearth() } else { layOutCellar() }
        hero = rooms[0].middle.middle
        facing = Point(x: 0, y: 1)
        safe = 1
    }

    private mutating func layOutCellar() {
        let wanted = 5 + floor
        repeat {
            rooms = []
            for _ in 0..<400 where rooms.count < wanted {
                let w = Int.random(in: 6...10, using: &random), h = Int.random(in: 5...8, using: &random)
                let room = Room(x: .random(in: 2...(Grid.across - w - 3), using: &random),
                                y: .random(in: 2...(Grid.down - h - 3), using: &random), w: w, h: h)
                if !rooms.contains(where: { $0.crowds(room) }) { rooms.append(room) }
            }
        } while rooms.count < wanted

        grid = Grid()
        rooms.forEach { grid.dig($0) }
        // Join each room to the nearest one before it, then add a loop or two.
        func gap(_ a: Int, _ b: Int) -> Int {
            abs(rooms[a].middle.x - rooms[b].middle.x) + abs(rooms[a].middle.y - rooms[b].middle.y)
        }
        var links = (1..<rooms.count).map { i in (i, (0..<i).min { gap(i, $0) < gap(i, $1) }!) }
        for _ in 0..<2 {
            let a = Int.random(in: 0..<rooms.count, using: &random)
            let near = rooms.indices.filter { $0 != a }.sorted { gap(a, $0) < gap(a, $1) }
            links.append((a, near[1]))
        }
        for (a, b) in links {
            let across = Bool.random(using: &random)
            grid.dig(from: rooms[a].middle, to: rooms[b].middle, acrossFirst: across)
        }

        // The stairs go in the room furthest from the start, then braziers and the chest.
        let far = grid.steps(from: rooms[0].middle)
        func away(_ r: Room) -> Int { Grid.index(r.middle).map { far[$0] } ?? 0 }
        let bottom = rooms.indices.max { away(rooms[$0]) < away(rooms[$1]) }!
        stairs = rooms[bottom].middle
        var rest = rooms.indices.filter { $0 != 0 && $0 != bottom }.shuffled(using: &random)
        for _ in 0..<min(2 + floor / 2, 4) { braziers.append(Brazier(at: rooms[rest.removeLast()].middle)) }
        chest = rooms[rest.removeLast()].middle

        for (i, room) in rooms.enumerated() {
            for spot in corners(of: room) where chance(0.6) { pots.insert(spot) }
            guard i != 0 else { continue }
            for _ in 0..<Int.random(in: 1...(2 + floor / 2), using: &random) {
                add(kind(), at: place(in: room))
            }
        }
    }

    /// The bottom floor: a small room, a passage, and the hall with the cold hearth.
    private mutating func layOutHearth() {
        let hall = Room(x: 15, y: 5, w: 22, h: 14)
        rooms = [Room(x: 22, y: 26, w: 8, h: 6), hall]
        grid = Grid()
        rooms.forEach { grid.dig($0) }
        grid.dig(from: rooms[0].middle, to: hall.middle, acrossFirst: false)
        braziers = [Brazier(at: Spot(hall.middle.x, hall.y + 1))]
        for x in [0, 1, 20, 21] { for y in [0, 13] { pots.insert(Spot(hall.x + x, hall.y + y)) } }
        corners(of: rooms[0]).forEach { pots.insert($0) }
        pickups = [Pickup(id: id(), kind: .oil, at: Spot(24, 28).middle), Pickup(id: id(), kind: .bread, at: Spot(28, 28).middle)]
        add(.snuffer, at: hall.middle.middle)
    }

    private func corners(of r: Room) -> [Spot] {
        [Spot(r.x, r.y), Spot(r.x + r.w - 1, r.y), Spot(r.x, r.y + r.h - 1), Spot(r.x + r.w - 1, r.y + r.h - 1)]
    }
    private mutating func place(in r: Room) -> Point {
        let taken = solid
        while true {
            let s = Spot(.random(in: r.x..<r.x + r.w, using: &random), .random(in: r.y..<r.y + r.h, using: &random))
            if !taken.contains(s) { return s.middle }
        }
    }
    /// New kinds turn up one floor at a time.
    private mutating func kind() -> Foe.Kind {
        let kinds: [Foe.Kind] = [.moth, .rat, .shade, .damp]
        return kinds[0..<min(floor + 1, 4)].randomElement(using: &random)!
    }
    private mutating func add(_ kind: Foe.Kind, at p: Point) {
        foes.append(Foe(id: id(), kind: kind, at: p, health: kind.health,
                        heading: .heading(.random(in: 0..<2 * .pi, using: &random)),
                        wait: .random(in: 0.5...2, using: &random)))
    }

    // MARK: Moving

    /// Moves something round by `by`, sliding along whatever is in the way. Says if it hit.
    @discardableResult
    private func slide(_ p: inout Point, by: Point, radius r: Double, solid: Set<Spot>) -> Bool {
        func fits(_ q: Point) -> Bool {
            for (dx, dy) in [(-r, -r), (r, -r), (-r, r), (r, r)] {
                let s = Spot(Point(x: q.x + dx, y: q.y + dy))
                if !grid.isOpen(s) || solid.contains(s) { return false }
            }
            return true
        }
        var hit = false
        // In short hops, so nothing quick goes through a corner.
        let hops = Int(by.length / 6) + 1
        for _ in 0..<hops {
            let x = Point(x: p.x + by.x / Double(hops), y: p.y)
            if fits(x) { p = x } else { hit = true }
            let y = Point(x: p.x, y: p.y + by.y / Double(hops))
            if fits(y) { p = y } else { hit = true }
        }
        return hit
    }

    // MARK: A moment

    mutating func step(_ dt: Double, _ moves: Moves) -> [Event] {
        var events: [Event] = []
        guard health > 0 else { return [] }
        time += dt
        for wait in [\Cellar.swing, \.dodge, \.safe, \.gloom, \.swingWait, \.dodgeWait, \.fireWait, \.eager] {
            self[keyPath: wait] = max(0, self[keyPath: wait] - dt)
        }
        let solid = self.solid

        // The lantern.
        glare = oil > 0 ? min(max(moves.raise, 0), 1) : 0
        oil = max(0, oil - glare * (gifts.contains(.wick) ? 9 : 13) * dt)

        // Walking, and facing where you aim or else where you go.
        walking = moves.walk.length > 0.05
        if moves.aim.length > 0.3 { facing = moves.aim.unit } else if walking && swing == 0 { facing = moves.walk.unit }
        if moves.dodge && dodgeWait == 0 {
            (dodge, dodgeWait) = (0.2, 0.65)
            dodging = walking ? moves.walk.unit : facing
            events.append(.dodged)
        }
        if dodge > 0 {
            slide(&hero, by: dodging * (250 * dt), radius: Cellar.heroRadius, solid: solid)
        } else if walking {
            let pace = speed * (swing > 0 ? 0.5 : 1) * (1 - 0.3 * glare)
            slide(&hero, by: moves.walk * (pace * dt), radius: Cellar.heroRadius, solid: solid)
        }

        if moves.strike { eager = 0.15 }
        if eager > 0 && swingWait == 0 && dodge == 0 {
            (swing, swingWait, eager) = (Cellar.swingTime, 0.3, 0)
            swings += 1
            events.append(.swung)
        }
        if swing > 0 { cut(&events) }
        if moves.fire && fireWait == 0 { throwFire(&events) }
        if moves.eat && bread > 0 && health < maxHealth {
            bread -= 1
            health = min(maxHealth, health + 2)
            events.append(.ate)
        }

        touch(&events)
        fly(dt, &events)
        if trailFrom != Spot(hero) {
            trailFrom = Spot(hero)
            trail = steps(from: hero)
        }
        for i in foes.indices { act(i, dt, solid, &events) }
        foes.removeAll { $0.health <= 0 }

        if stairsOpen && hero.distance(to: stairs.middle) < 9 {
            score += 100
            floor += 1
            layOut()
            return events + [.descended]
        }
        return events
    }

    private mutating func cut(_ events: inout [Event]) {
        func within(_ p: Point, _ radius: Double) -> Bool {
            let way = p - hero
            return way.length < Cellar.reach + radius && (way.length < 10 + radius || way.turn(to: facing) < 1.15)
        }
        for i in foes.indices where foes[i].swing != swings && within(foes[i].at, foes[i].kind.radius) {
            // Steel goes straight through a shade in the dark.
            if foes[i].kind == .shade && !foes[i].held { continue }
            guard foes[i].kind == .shade || grid.clear(from: hero, to: foes[i].at) else { continue }
            foes[i].swing = swings
            harm(i, blade, from: hero, &events)
        }
        for pot in pots where within(pot.middle, 6) { smash(pot, &events) }
        // A well-timed swing knocks water out of the air.
        shots.removeAll { shot in
            guard !shot.fire && within(shot.at, 3) else { return false }
            events.append(.burst(shot.at, fire: false))
            return true
        }
    }

    private mutating func smash(_ pot: Spot, _ events: inout [Event]) {
        pots.remove(pot)
        trailFrom = nil
        events.append(.smashed(pot.middle))
        drop(at: pot.middle, coin: 0.4, oil: 0.3, bread: 0.1)
    }

    private mutating func drop(at p: Point, coin: Double, oil: Double, bread: Double) {
        let roll = Double.random(in: 0..<1, using: &random)
        let kind: Prize? = roll < coin ? .coin : roll < coin + oil ? .oil : roll < coin + oil + bread ? .bread : nil
        // What falls in a wall or on the furniture, off a shade or a moth, lands at your feet.
        let spot = Spot(p), reachable = grid.isOpen(spot) && !solid.contains(spot)
        if let kind { pickups.append(Pickup(id: id(), kind: kind, at: reachable ? p : hero)) }
    }

    private mutating func throwFire(_ events: inout [Event]) {
        guard oil >= 10 else { return events.append(.dry) }
        oil -= 10
        fireWait = 0.35
        // Bends a little toward whoever is nearly in front, for pads with no stick.
        var way = facing
        let near = foes.filter {
            ($0.at - hero).turn(to: facing) < 0.4 && $0.at.distance(to: hero) < 150 && grid.clear(from: hero, to: $0.at)
        }.min { $0.at.distance(to: hero) < $1.at.distance(to: hero) }
        if let near { way = (near.at - hero).unit }
        shots.append(Shot(at: hero + way * 6, going: way * 210, fire: true))
        events.append(.threw)
    }

    /// Things you walk up to: pickups, braziers and the chest.
    private mutating func touch(_ events: inout [Event]) {
        for i in pickups.indices.reversed() {
            let p = pickups[i]
            guard p.at.distance(to: hero) < 13, p.kind != .bread || bread < Cellar.maxBread else { continue }
            pickups.remove(at: i)
            switch p.kind {
            case .coin: score += 15
            case .oil: oil = min(Cellar.maxOil, oil + 30)
            case .bread: bread += 1
            }
            events.append(.got(p.kind, p.at))
        }
        for i in braziers.indices where braziers[i].at.middle.distance(to: hero) < 21 { light(i, &events) }
        if let chest, !chestOpen, chest.middle.distance(to: hero) < 21 {
            chestOpen = true
            let gift = order[floor - 1]
            gifts.append(gift)
            if gift == .heart {
                maxHealth += 1
                health = maxHealth
            }
            score += 50
            events.append(.opened(gift, chest.middle))
        }
    }

    private mutating func light(_ i: Int, _ events: inout [Event]) {
        // The hearth won't take while the Snuffer is about.
        guard !braziers[i].lit, boss == nil else { return }
        braziers[i].lit = true
        score += last ? 500 : 50
        oil = min(Cellar.maxOil, oil + 25)
        events.append(.lit(braziers[i].at.middle, left: unlit))
        if last {
            // Something for being quick, over the first ten minutes.
            score += max(0, 600 - Int(time))
            events.append(.won)
        }
    }

    private mutating func fly(_ dt: Double, _ events: inout [Event]) {
        for i in pickups.indices { pickups[i].age += dt }
        for i in shots.indices {
            shots[i].at += shots[i].going * dt
            shots[i].age += dt
        }
        var flying: [Shot] = []
        for shot in shots {
            let spot = Spot(shot.at)
            var gone = shot.age > 1.6 || !grid.isOpen(spot) || spot == chest
            if let i = braziers.firstIndex(where: { $0.at == spot }) {
                gone = true
                if shot.fire { light(i, &events) }
            }
            if pots.contains(spot) {
                gone = true
                smash(spot, &events)
            }
            if shot.fire, let i = foes.firstIndex(where: { $0.health > 0 && $0.at.distance(to: shot.at) < $0.kind.radius + 5 }) {
                gone = true
                harm(i, 2, from: shot.at - shot.going, &events)
            } else if !shot.fire && shot.at.distance(to: hero) < Cellar.heroRadius + 3 && dodge == 0 {
                gone = true
                if safe == 0 { oil = max(0, oil - 8) }
                hurt(&events)
            }
            if gone { events.append(.burst(shot.at, fire: shot.fire)) } else { flying.append(shot) }
        }
        shots = flying
    }

    private mutating func harm(_ i: Int, _ amount: Int, from p: Point, _ events: inout [Event]) {
        guard foes[i].health > 0 else { return }
        foes[i].health -= amount
        foes[i].hurt = 0.15
        let big = foes[i].kind == .snuffer
        // The Snuffer stands its ground, so it can't be pinned against a wall and beaten.
        if !big { foes[i].push = (foes[i].at - p).unit * 190 }
        if big && foes[i].health > 0 {
            // Three hits close together and it throws a ring of water at once.
            foes[i].stung += 1
            if foes[i].stung >= 3 && foes[i].mood != .charging {
                (foes[i].mood, foes[i].wait, foes[i].stung) = (.spitting, 0.2, 0)
                events.append(.roared(foes[i].at))
            }
        }
        if foes[i].health > 0 { return events.append(.struck(foes[i].at)) }
        score += foes[i].kind.worth
        events.append(.killed(foes[i].at, foes[i].kind))
        if big {
            // Its moths go with it.
            for j in foes.indices where foes[j].health > 0 {
                foes[j].health = 0
                events.append(.killed(foes[j].at, foes[j].kind))
            }
            shots.removeAll { !$0.fire }
            gloom = 0
        } else {
            drop(at: foes[i].at, coin: 0.4, oil: 0.25, bread: 0.08)
        }
    }

    private mutating func hurt(_ events: inout [Event]) {
        guard safe == 0, dodge == 0, health > 0 else { return }
        health -= 1
        safe = 1.1
        events.append(.hurt(hero))
        if health == 0 { events.append(.died) }
    }

    // MARK: Foes

    /// Which way to go to reach you: straight there, or along the trail round corners.
    private func way(from p: Point) -> Point {
        if grid.clear(from: p, to: hero) { return (hero - p).unit }
        let here = Spot(p)
        let next = here.beside.filter { Grid.index($0) != nil }
            .min { trail[Grid.index($0)!] < trail[Grid.index($1)!] }
        guard let next, trail[Grid.index(next)!] < .max else { return Point() }
        return (next.middle - p).unit
    }

    private mutating func act(_ i: Int, _ dt: Double, _ solid: Set<Spot>, _ events: inout [Event]) {
        guard foes[i].health > 0 else { return }
        var foe = foes[i]
        foe.hurt = max(0, foe.hurt - dt)
        foe.stung = max(0, foe.stung - dt * 0.6)
        foe.wait -= dt
        let gap = foe.at.distance(to: hero)
        let sees = gap < 190 && grid.clear(from: foe.at, to: hero)
        var go = Point()

        switch foe.kind {
        case .moth:
            // Raised light draws them from further off.
            if foe.wait <= 0 {
                foe.wait = .random(in: 0.15...0.4, using: &random)
                let drawn = sees && gap < 95 + 95 * glare
                let wobble = Double.random(in: -1...1, using: &random) * (drawn ? 1 : 3)
                foe.heading = .heading((drawn ? (hero - foe.at).angle : foe.heading.angle) + wobble)
            }
            go = foe.heading * (sees && gap < 95 + 95 * glare ? 74 : 32)
        case .rat:
            switch foe.mood {
            case .aiming:
                if foe.wait <= 0 { (foe.mood, foe.wait, foe.heading) = (.charging, 0.65, (hero - foe.at).unit) }
            case .charging:
                go = foe.heading * 145
                if foe.wait <= 0 { (foe.mood, foe.wait) = (.resting, 0.7) }
            case .resting:
                if foe.wait <= 0 { (foe.mood, foe.wait) = (.idle, 0.3) }
            default:
                if sees && gap < 115 && foe.wait <= 0 {
                    (foe.mood, foe.wait, foe.heading) = (.aiming, 0.55, (hero - foe.at).unit)
                    events.append(.noticed(foe.at))
                } else if sees && gap < 150 {
                    go = way(from: foe.at) * 45
                    foe.heading = go.unit
                } else {
                    if foe.wait <= 0 {
                        foe.wait = .random(in: 0.8...2, using: &random)
                        foe.heading = .heading(.random(in: 0..<2 * .pi, using: &random))
                    }
                    go = foe.heading * 28
                }
            }
        case .shade:
            foe.held = inGlare(foe.at)
            if !foe.held && gap < 150 {
                foe.heading = (hero - foe.at).unit
                go = foe.heading * 40
            }
        case .damp:
            foe.heading = (hero - foe.at).unit
            if foe.mood == .aiming {
                if foe.wait <= 0 {
                    shots.append(Shot(at: foe.at, going: foe.heading * 105, fire: false))
                    (foe.mood, foe.wait) = (.idle, .random(in: 1.5...2.4, using: &random))
                }
            } else if sees && gap < 150 {
                if foe.wait <= 0 { (foe.mood, foe.wait) = (.aiming, 0.4) }
                if gap < 55 { go = foe.heading * -22 }
            }
        case .snuffer:
            go = snuff(&foe, dt, gap, &events)
        }

        // Being knocked back wins over wherever it was going.
        if foe.push.length > 8 {
            go = foe.push + go * 0.2
            foe.push = foe.push * pow(0.0015, dt)
        } else {
            foe.push = Point()
        }
        if foe.kind == .shade {
            foe.at += go * dt
        } else {
            let walls = foe.kind == .moth ? [] : solid
            let hit = slide(&foe.at, by: go * dt, radius: min(foe.kind.radius, 7), solid: walls)
            if hit && foe.mood == .charging { foe.wait = min(foe.wait, 0) }
            if hit && foe.kind == .moth { foe.heading = foe.heading * -1 }
        }
        if foe.at.distance(to: hero) < foe.kind.radius + Cellar.heroRadius - 1 && !foe.held && (foe.hurt == 0 || foe.kind == .snuffer) {
            hurt(&events)
            if foe.kind != .snuffer { foe.push = (foe.at - hero).unit * 130 }
        }
        foes[i] = foe
    }

    /// The Snuffer stalks, then does one of its turns: a ring of water, a charge, or calling
    /// moths. Below half health it breathes gloom too, and waits less.
    private mutating func snuff(_ foe: inout Foe, _ dt: Double, _ gap: Double, _ events: inout [Event]) -> Point {
        let hall = rooms[1]
        // Asleep until you come in.
        guard hall.holds(Spot(hero)) || foe.health < Foe.Kind.snuffer.health else { foe.wait = 1.2; return Point() }
        let angry = foe.health * 2 <= Foe.Kind.snuffer.health
        switch foe.mood {
        case .idle:
            foe.heading = (hero - foe.at).unit
            if foe.wait <= 0 {
                let turn = Int.random(in: 0..<(angry ? 4 : 3), using: &random)
                let moths = foes.filter { $0.kind == .moth && $0.health > 0 }.count
                events.append(.roared(foe.at))
                if turn == 0 {
                    (foe.mood, foe.wait) = (.aiming, 0.6)
                } else if turn == 1 && moths < 4 {
                    for side in [-1.0, 1] { add(.moth, at: foe.at + Point(x: side * 18, y: 0)) }
                    foe.wait = 2
                } else if turn == 3 && gloom == 0 {
                    gloom = 4
                    foe.wait = 1.5
                } else {
                    (foe.mood, foe.wait) = (.spitting, 0.6)
                }
            }
            return way(from: foe.at) * (angry ? 52 : 40)
        case .aiming:
            foe.heading = (hero - foe.at).unit
            if foe.wait <= 0 { (foe.mood, foe.wait) = (.charging, 0.65) }
        case .charging:
            if foe.wait <= 0 { (foe.mood, foe.wait) = (.resting, 0.9) }
            return foe.heading * 215
        case .spitting:
            if foe.wait <= 0 {
                let drops = angry ? 14 : 11, first = Double.random(in: 0..<1, using: &random)
                for n in 0..<drops {
                    let way = Point.heading(2 * .pi * (Double(n) + first) / Double(drops))
                    shots.append(Shot(at: foe.at + way * 10, going: way * 90, fire: false))
                }
                (foe.mood, foe.wait) = (.resting, 0.5)
            }
        case .resting:
            if foe.wait <= 0 { (foe.mood, foe.wait) = (.idle, angry ? 0.9 : 1.5) }
        }
        return Point()
    }
}

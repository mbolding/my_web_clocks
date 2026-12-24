// Game — a sitting: which screen is up, the battle in play, the best scores, and what goes over
// the picture. Give it what's held and the time gone by, and it draws a frame.

import Foundation

/// What's held on the controller and the keyboard, before anyone decides what it means.
struct Held {
    /// The two sticks, with y up, the D-pad, and the keys that stand in for each stick.
    var left = Point(), right = Point(), cross = Point()
    var one = false, two = false, trick = false, square = false
    var zoom = 0.0
    var press = false, start = false, back = false
}

final class Game {
    enum Phase { case title, playing, paused, cleared, over, hangar, won }
    enum Song: Hashable { case title, field(Int), none }

    private(set) var phase = Phase.title
    private(set) var battle: Battle
    private(set) var level: Level
    private(set) var ride: Ride
    private(set) var best: [Int]
    private(set) var events: [Event] = []
    private(set) var ticked = false, bought = false
    /// Whether pushing the right stick up looks down.
    var flipped: Bool { didSet { store.set(flipped, forKey: "flipped") } }
    var hasPad = false, hasSticks = false

    private var view: Outlook?
    private var models: Models
    private var smoke = Smoke()
    private var clock = 0.0, shown = 0.0, owed = 0.0
    private var kicks = [0.0, 0.0], shake = 0.0, flash = 0.0, bolt = 0.0, sag = 0.0
    private var pitch = 0.0, roll = 0.0
    private var before = Held()
    private var newBest = false, walked = 0.0, twisted = 0.0
    private var notes: [(text: String, age: Double, color: Ink)] = []
    private var choice = 0
    /// What the hangar has done so far, which lasts until the title, and whether the field to come
    /// is the one just lost.
    private(set) var kit = Kit()
    private var row = 0, again = false, stood: Machine?
    private let store = UserDefaults.standard

    init() {
        let store = UserDefaults.standard, ride = Ride(rawValue: store.integer(forKey: "ride")) ?? .heron
        level = Level(rawValue: store.object(forKey: "level") as? Int ?? 1) ?? .normal
        flipped = store.bool(forKey: "flipped")
        best = Level.allCases.map { store.integer(forKey: "best\($0.rawValue)") }
        self.ride = ride
        battle = Battle(level: .easy, field: 0, ride: ride, seed: 12)
        models = Models(battle)
        dress()
    }

    var song: Song {
        switch phase {
        case .title, .won, .hangar: .title
        case .over: .none
        case .playing, .paused, .cleared: .field(battle.field)
        }
    }
    /// How hard the engine is working, and how fast the torso is going round, for the sound of them.
    var engine: (walks: Bool, work: Double, twist: Double)? {
        guard phase == .playing, !battle.dead, battle.stopped == 0 else { return nil }
        return (ride.kind.walks, ride.kind.walks ? 0.2 + battle.heat / 125 : abs(battle.you.speed) / 14, twisted)
    }

    func start(field: Int = 0, score: Int = 0) {
        battle = Battle(level: level, field: field, ride: ride, score: score, kit: kit)
        fresh()
        newBest = false
        go(.playing)
    }
    private func fresh() {
        (smoke, notes, owed, kicks, shake, flash, walked, sag) = (Smoke(), [], 0, [0, 0], 0, 0, 0, 0)
        (pitch, roll) = (0, 0)
        models = Models(battle)
        view?.use(battle.look)
    }
    /// Your own colours, for the title.
    private func dress() { models.paint(Vec(0.24, 0.50, 0.56)) }
    func skip() { if phase == .playing { battle.skip() } }
    func pause() { if phase == .playing { go(.paused) } }
    func togglePause() { phase == .paused ? go(.playing) : pause() }
    func giveUp() {
        guard phase != .title else { return }
        stand(on: .random(in: 0..<Field.all.count))
        kit = Kit()
        go(.title)
    }
    /// Into the hangar, after a field that was won or lost.
    private func park(_ lost: Bool) {
        kit.settle()
        (again, row) = (lost, Part.allCases.contains(where: kit.affords) ? 2 : 0)
        view?.use(Hangar.field)
        dress()
        show()
        go(.hangar)
    }
    /// Puts the machine you've picked on its spot.
    private func show() {
        let m = Machine(ride.kind, at: Hangar.spot, heading: 2.5)
        m.z = 0
        stood = m
    }
    private func stand(on field: Int) {
        battle = Battle(level: .easy, field: field, ride: ride)
        fresh()
        dress()
    }
    func use(_ ride: Ride) {
        self.ride = ride
        store.set(ride.rawValue, forKey: "ride")
        if phase == .title { stand(on: battle.field) }
        if phase == .hangar { show() }
    }
    func use(_ level: Level) {
        self.level = level
        store.set(level.rawValue, forKey: "level")
    }
    private func go(_ next: Phase) { (phase, shown) = (next, 0) }

    // MARK: Time

    /// Whether there's something to aim with besides what walks. If so it goes the way it's
    /// pushed from where you're looking, and if not the torso or turret stays with what's under it,
    /// which steers.
    private var follows: Bool { !hasPad || hasSticks }

    /// Says what the sticks mean: the left one walks and the right one twists.
    func drive(_ held: Held) -> Drive {
        /// Gentle near the middle of the stick, for laying the guns.
        func soft(_ v: Double) -> Double { v * (0.35 + 0.65 * abs(v)) }
        var drive = Drive(right: held.one, left: held.two, trick: held.trick, square: held.square, zoom: held.zoom)
        drive.walk = held.cross.length > 0 ? held.cross : held.left
        drive.follow = follows
        // Straight ahead needn't be exact.
        if abs(drive.walk.y) > 0.6, abs(drive.walk.x) < 0.18 { drive.walk.x = 0 }
        drive.twist = Point(x: soft(held.right.x), y: soft(held.right.y) * (flipped ? -1 : 1))
        // The hull of a tank goes round without its turret, so one stick has to bring it along.
        if hasPad, !hasSticks, !ride.kind.walks { drive.twist.x = clamp(turn(battle.you.heading - battle.you.turret) * 3, -1, 1) }
        return drive
    }

    func update(_ dt: Double, _ held: Held) {
        let was = before
        before = held
        (events, ticked, bought) = ([], false, false)
        clock += dt
        shown += dt
        let press = (held.press && !was.press) || (held.one && !was.one), start = held.start && !was.start, back = held.back && !was.back
        /// A flick of either stick or the D-pad, once for each.
        func flick(_ part: (Point) -> Double) -> Int {
            func way(_ h: Held) -> Int { [h.cross, h.left, h.right].map { Int(part($0).rounded()) }.first { $0 != 0 } ?? 0 }
            return way(held) != way(was) ? way(held) : 0
        }
        func pick(_ side: Int) {
            guard side != 0 else { return }
            ticked = true
            use(Ride(rawValue: (ride.rawValue + side + Ride.allCases.count) % Ride.allCases.count)!)
        }
        switch phase {
        case .title:
            let up = flick(\.y), side = flick(\.x)
            if up != 0 { (choice, ticked) = (1 - choice, true) }
            if choice == 0 { pick(side) } else if side != 0 {
                ticked = true
                use(Level(rawValue: (level.rawValue + side + 3) % 3)!)
            }
            if (press || start), shown > 0.4 { self.start() }
        case .playing:
            if start || back { return go(.paused) }
            if held.cross.length + held.left.length > 0 { walked += dt }
            let facing = battle.you.turret
            run(dt) { _ in self.drive(held) }
            twisted += (min(1, abs(turn(battle.you.turret - facing)) / max(dt, 0.001) / 1.6) - twisted) * min(1, dt * 12)
            if battle.dead && battle.wounds.isEmpty || (battle.fallen ?? 0) > 3 { finish(.over) }
            if (battle.won ?? 0) > (battle.look.gated ? 6 : 3) { battle.field == Field.all.count - 1 ? finish(.won) : finish(.cleared) }
        case .paused:
            if press || start { go(.playing) } else if back { giveUp() }
        case .cleared:
            run(dt) { _ in Drive() }
            events = []
            if shown > 1, press || start { park(false) }
        case .over:
            run(dt) { _ in Drive() }
            events = []
            if shown > 1.2 { if press || start { park(true) } else if back { giveUp() } }
        case .hangar:
            stood?.heading += dt * 0.35
            if let stood { stood.turret = stood.heading + sin(clock * 0.6) * 0.4 }
            let up = flick(\.y), side = flick(\.x)
            if up != 0 { (row, ticked) = ((row - up + Hangar.rows) % Hangar.rows, true) }
            if row == 1 { pick(side) }
            if row > 1, up == 0, side < 0, kit.undo(Part(rawValue: row - 2)!) { ticked = true }
            guard shown > 0.4, press || start else { break }
            if start || row == 0 { self.start(field: battle.field + (again ? 0 : 1), score: again ? 0 : battle.score) }
            else if row > 1 { if kit.buy(Part(rawValue: row - 2)!) { bought = true } else { ticked = true } }
        case .won:
            run(dt) { _ in Drive() }
            events = []
            if shown > 2, press || start || back { giveUp() }
        }
    }

    private func finish(_ next: Phase) {
        // A field that was lost still leaves something to pick over.
        kit.salvage += next == .over ? battle.salvage / 2 : battle.salvage
        if battle.score > best[level.rawValue] {
            best[level.rawValue] = battle.score
            newBest = true
            store.set(battle.score, forKey: "best\(level.rawValue)")
        }
        go(next)
    }

    private func run(_ dt: Double, _ wheel: (Battle) -> Drive) {
        owed = min(owed + dt, 0.1)
        while owed >= Battle.step {
            owed -= Battle.step
            battle.update(wheel(battle))
            for event in battle.events { take(event) }
        }
        smoke.update(dt, battle)
        for i in 0...1 { kicks[i] = max(0, kicks[i] - dt * (ride.arms[i] == .repeater ? 9 : 3.2)) }
        shake = max(0, shake - dt * 5)
        // Something that size is felt coming.
        if let e = battle.enemies.first(where: { $0.giant && !$0.dead }), abs(e.speed) > 0.3 { shake = max(shake, 0.22 * (1 - e.gap(battle.you.at) / 110)) }
        flash = max(0, flash - dt * 6)
        bolt = max(0, bolt - dt * 3)
        sag = max(0, sag - dt * 2.4)
        if battle.look.weather == .ash, Double.random(in: 0...1) < dt * 0.12 { bolt = 1 }
        // A walker keeps its cockpit nearly level, and a tank doesn't.
        let pull = min(1, dt * 7), f = battle.twisted, you = battle.you
        let nose = ride.kind.walks ? 0 : you.pitch * cos(f) - you.roll * sin(f), lean = ride.kind.walks ? 0 : you.roll * cos(f) + you.pitch * sin(f)
        pitch += (nose * 0.5 - pitch) * pull
        roll += (lean * 0.5 - roll) * pull
        for i in notes.indices { notes[i].age += dt }
        notes.removeAll { $0.age > 1.8 }
    }

    private func take(_ event: Event) {
        events.append(event)
        smoke.take(event, battle)
        let sides = ["FRONT", "RIGHT", "BACK", "LEFT"]
        switch event {
        case .fired(let arm, let gun):
            kicks[gun] = 1
            if arm == .repeater { shake = max(shake, 0.12) } else { (shake, flash) = (max(shake, arm == .lance ? 0.2 : 0.6), 0.5) }
        case .step(let pace): sag = max(sag, 0.25 + 0.4 * pace * (ride == .ox || ride == .ram ? 1.4 : 1))
        case .landed(let hard): (sag, shake) = (1 + hard, max(shake, hard * 1.4))
        case .hurt(_, let much): shake = max(shake, min(1.6, 0.3 + much / 14))
        case .stripped(let side): note("\(sides[side]) PLATE GONE", Dash.red)
        case .struck(_, let side, let legs): if side == 2, !legs, notes.last?.text != "IN THE BACK" { note("IN THE BACK", Dash.green) }
        case .lamed: note("LEGS GONE, IT CAN'T WALK", Dash.green)
        case .squashed: note("FLATTENED", Dash.green)
        case .killed(_, _, let paid): note("+\(paid)", Dash.amber)
        case .crate: note("PATCHED UP", Dash.green)
        case .hot: note("GETTING HOT", Dash.red)
        case .shutDown: note("TOO HOT, STOPPED", Dash.red)
        case .blocked where battle.target?.giant == true:
            if battle.shield == 0, notes.last?.text != "SHOOT ITS GUNS AND TREADS" { note("SHOOT ITS GUNS AND TREADS", Dash.cream) }
        case .torn(let p, let name, let paid):
            shake = max(shake, 1.2 - size(Land.way(battle.eye, p)) / 120)
            note("\(name) GONE, +\(paid)", Dash.amber)
        case .halted: note("IT CAN'T MOVE", Dash.green)
        case .bared: note("ITS ARMOUR IS OPEN, FINISH IT", Dash.green)
        case .fallen: shake = 1.6
        case .blocked: if battle.shield == 0, !battle.burning, notes.last?.text != "ITS FRONT IS PROOF, GO ROUND" { note("ITS FRONT IS PROOF, GO ROUND", Dash.cream) }
        case .shield: note("SHIELD UP", Dash.blue)
        case .mended: note("PATCHED UP", Dash.green)
        case .coolant: note("COOLED OFF", Dash.blue)
        case .incoming: note("INCOMING", Dash.red)
        case .whizz: shake = max(shake, 0.4)
        case .dug(let p, let r): shake = max(shake, (r > 1.05 ? 1 : 0.2) - size(Land.way(battle.eye, p)) / 40)
        case .collapsed(let p, _): shake = max(shake, 1.2 - size(Land.way(battle.eye, p)) / 50)
        default: break
        }
    }
    private func note(_ text: String, _ color: Ink) {
        notes.append((text, 0, color))
        if notes.count > 3 { notes.removeFirst() }
    }

    // MARK: Drawing

    func draw(on screen: Screen) {
        let b = battle, view = view ?? Outlook(b.look, on: screen)
        self.view = view
        if phase == .title {
            parade(b, view, screen)
            return title(screen)
        }
        if phase == .hangar, let stood {
            Hangar.draw(stood, models, view, clock)
            return Hangar.bench(kit, ride, Field.all[battle.field + (again ? 0 : 1)].name, row, again: again, pad: hasPad, clock: clock, on: screen)
        }
        scene(b, view, screen)
        if phase == .playing || phase == .paused {
            Dash.cockpit(b, kicks, bob, on: screen)
            Dash.sight(b, view, clock: clock, on: screen)
            Dash.compass(b, on: screen)
            Dash.behemoth(b, clock: clock, on: screen)
        }
        Dash.panel(b, clock: clock, on: screen)
        if phase == .playing { words(screen) } else { card(screen) }
    }

    /// How far the cockpit has swung with the walk, in pixels.
    private var bob: Point {
        guard ride.kind.walks else { return Point() }
        let you = battle.you
        return Point(x: sin(you.gait * 2 * .pi) * 5 * you.pace, y: sag * 5 + abs(sin(you.gait * 2 * .pi)) * -3 * you.pace)
    }

    private func world(_ b: Battle, _ view: Outlook) {
        view.sky(clock)
        view.ground(b.land)
        models.blocks(b, view)
        view.plants(b.plants, b.time)
        for e in b.enemies { models.machine(e, view, b.land, clock) }
        if let crate = b.crate { view.crate(crate, b.land.height(crate), clock) }
        for shell in b.shells {
            view.shell(shell)
            guard let mark = shell.mark else { continue }
            // A red ring where one of their mortars is about to land.
            for i in 0..<18 {
                let p = mark + Point(angle: Double(i) / 18 * 2 * .pi + clock, 7)
                view.puff(Vec(p.x, p.y, b.land.height(p) + 0.5), 0.35, Dash.red, .solid, least: 1)
            }
        }
        for beam in b.beams { view.beam(beam) }
        smoke.draw(view)
        view.weather(clock)
    }

    private func scene(_ b: Battle, _ view: Outlook, _ screen: Screen) {
        var c = Camera()
        let calm = 1 - b.zoom, bump = shake * calm, you = b.you, swing = you.gait * 2 * .pi
        c.reach = 270 * (1 + b.zoom * 2.2)
        c.heading = you.turret
        c.at = b.eye
        if ride.kind.walks {
            // Up over each leg in turn, and down with a thump.
            c.at.z += (abs(sin(swing)) * 0.35 * you.pace - sag * 0.35) * calm
            let side = Point(x: cos(you.turret), y: -sin(you.turret)) * (sin(swing) * 0.3 * you.pace * calm)
            c.at.x += side.x
            c.at.y += side.y
        } else { c.at.z += sin(clock * 31) * 0.02 * abs(you.speed) / 14 }
        if b.dead { c.at.z -= 0.6 }
        c.horizon = Outlook.middle.y + tan(you.tilt + pitch * calm) * c.reach + sin(clock * 67) * bump * 4 - max(kicks[0], kicks[1] * (ride.arms[1] == .repeater ? 0.1 : 1)) * 3 * calm
        c.slope = -tan(roll * calm) + sin(clock * 53) * bump * 0.012 + sin(swing) * 0.008 * you.pace * calm + (b.dead ? 0.16 : 0)
        view.glare = max(flash * 0.3, bolt > 0.6 || (bolt > 0.3 && bolt < 0.45) ? bolt * 0.45 : 0)
        view.aim(c)
        world(b, view)
        if you.flash > 0.5 { screen.box(0, 0, Screen.width, Outlook.height, Dash.red, .veil(Int((you.flash - 0.5) * 170))) }
        if b.shield > 0, b.shield > 0.8 || Int(clock * 12) % 2 == 0 {
            // The shield, brightest at the edges.
            for i in 0..<14 {
                let c = ink(Vec(0.05, 0.20, 0.30) * (1 - Double(i) / 14))
                screen.box(i * 2, 0, 2, Outlook.height, c, .light)
                screen.box(Screen.width - 2 - i * 2, 0, 2, Outlook.height, c, .light)
            }
        }
        // The lights go out while it's stopped.
        if b.stopped > 0 { screen.box(0, 0, Screen.width, Outlook.height, 0xFF02060A, .veil(130)) }
    }

    /// The title: the machine you've picked, seen from all round.
    private func parade(_ b: Battle, _ view: Outlook, _ screen: Screen) {
        let you = b.you, way = clock * 0.35, back = ride.kind.walks ? 21.0 : 15, tall = you.body.z
        let eye = you.at + headed(way) * -back + headed(way + .pi / 2) * (ride.kind.walks ? -4.6 : -3.9)
        view.glare = 0
        view.aim(Camera(at: Vec(eye.x, eye.y, max(b.land.height(eye) + 1.6, you.z + tall * 0.42)), heading: way, horizon: 96, slope: 0, reach: 235))
        view.sky(clock)
        view.ground(b.land)
        models.blocks(b, view)
        view.plants(b.plants, b.time)
        you.turret = you.heading + sin(clock * 0.6) * 0.5
        models.machine(you, view, b.land, clock)
        view.weather(clock)
        for y in Outlook.height..<Screen.height { screen.row(y, 0, Screen.width, 0xFF080C10) }
    }

    private func words(_ s: Screen) {
        let b = battle, t = b.time
        for (i, n) in notes.enumerated() where n.age < 1.3 || Int(n.age * 12) % 2 == 0 {
            s.centre(n.text, 24 + i * 11 - Int(n.age * 5), n.color)
        }
        if t < 3.4 {
            let slide = Int(pow(max(0, 1 - t / 0.5), 2) * 400 - pow(max(0, (t - 2.9) / 0.5), 2) * 420), line = "FIELD \(b.field + 1), \(b.look.hour)"
            s.write(line, (Screen.width - Screen.wide(line)) / 2 + slide, 56, Dash.amber)
            s.write(b.look.name, (Screen.width - Screen.wide(b.look.name, 2)) / 2 - slide, 70, size: 2, Dash.cream)
        } else if let lull = b.lull, b.group > 0 {
            if lull > 2.6 { s.centre("ALL CLEAR", 56, Dash.green) } else if Int(lull * 5) % 2 == 0 { s.centre("MORE ON THE WAY", 56, Dash.red) }
        }
        if let e = b.enemies.first(where: { $0.giant }), !e.dead, e.age < 5 {
            s.centre("BEHEMOTH", 48, size: 3, Int(clock * 5) % 4 == 0 ? Dash.cream : Dash.red)
            s.centre("SHOOT OFF ITS TREADS TO SLOW IT", 78, Dash.cream)
        } else if b.threat.map({ $0 < 90 }) ?? false, b.fallen == nil, Int(clock * 3) % 3 > 0 { s.centre("IT'S NEARLY AT THE GATE", 40, Dash.red) }
        if b.fallen != nil { s.centre("THE GATE IS GONE", 56, size: 2, Dash.red) }
        if b.won != nil { s.centre(b.look.gated ? "THE GATE STANDS" : "FIELD WON", 56, size: 2, hue(clock * 0.5)) }
        if b.dead { s.centre("BROUGHT DOWN", 56, size: 2, Dash.red) }
        if b.stopped > 0, !b.dead { s.centre("STARTING AGAIN", 66, Int(clock * 4) % 2 == 0 ? Dash.amber : Dash.grey) }
        if let hint, b.won == nil, !b.dead { s.centre(hint, 134, Dash.cream) }
    }

    /// Advice, on the first field only.
    private var hint: String? {
        let b = battle, walks = ride.kind.walks
        guard b.field == 0, b.group <= 1, b.stopped == 0 else { return nil }
        if walked < 1.5 {
            guard b.time > 2 else { return nil }
            return hasPad ? (walks ? "LEFT STICK WALKS" : "LEFT STICK DRIVES") : (walks ? "W A S D WALKS" : "W A S D DRIVES")
        }
        if b.time < 9, abs(b.twisted) < 0.5 { return hasPad ? (walks ? "RIGHT STICK TWISTS AND AIMS" : "RIGHT STICK TURNS THE TURRET") : "ARROWS TWIST AND AIM" }
        if abs(b.twisted) > 1.2, walks, !follows { return hasPad ? "PRESS A STICK TO TURN THE LEGS TO MATCH" : "F TURNS THE LEGS TO MATCH" }
        guard let foe = b.target else { return b.left > 0 ? "THE RED MARK ABOVE SHOWS THE WAY" : nil }
        if b.hits == 0, b.shots < 3 { return hasPad ? "A TRIGGER FOR EACH GUN" : "SPACE AND SHIFT FIRE" }
        if b.ranged > 0.8 { return "KEEP MOVING, THEY HAVE YOUR RANGE" }
        if b.heat > 60 { return "HOLD YOUR FIRE TO COOL" }
        if foe.kind.small, walks, ride != .tick { return "SMALL ONES CAN BE TRODDEN ON" }
        return nil
    }

    private func card(_ s: Screen) {
        s.box(0, 0, Screen.width, Screen.height, 0xFF060A10, .veil(158))
        let b = battle, go = hasPad ? "FIRE" : "SPACE", quit = hasPad ? "SELECT" : "ESC"
        func record(_ y: Int) { s.centre(newBest ? "YOUR BEST YET ON \(level.name)" : "BEST \(best[level.rawValue])", y, newBest ? hue(clock) : Dash.grey) }
        switch phase {
        case .paused:
            s.centre("PAUSED", 24, size: 3, 0xFFFFFFFF)
            controls(58, s)
            s.centre("\(go) TO CARRY ON, \(quit) TO GIVE UP", 186, Dash.amber)
        case .cleared:
            s.centre("FIELD WON", 34, size: 3, Dash.green)
            s.centre("SCORE \(b.score)", 72)
            s.centre("\(b.hits) HITS, \(Int(b.whole * 100))% ARMOUR LEFT", 86, Dash.grey)
            s.centre("SALVAGE +\(b.salvage)", 110, Dash.amber)
            if shown > 1 { s.centre("\(go) FOR THE HANGAR", 150, Dash.amber) }
        case .over:
            s.centre(b.fallen == nil ? "BROUGHT DOWN" : "THE GATE IS GONE", 30, size: b.fallen == nil ? 3 : 2, Dash.red)
            s.centre("SCORE \(b.score)", 68)
            record(82)
            let tips = switch ride {
            case .terrapin: ["STAY BEHIND A RIDGE WHILE YOU LOAD", "KEEP YOUR HULL TOWARDS THEM", "STOP TO SHOOT, THEN MOVE", "SMOKE SPOILS THEIR AIM"]
            case .skate: ["NEVER STOP, IT'S ALL YOU HAVE", "TURN EARLY, IT SLIDES", "BOOST OUT OF A RED RING", "GET BEHIND THEM"]
            case .mule: ["HIT THEM FROM BEHIND A HOUSE", "AIM FOR THE BLINKING CROSS", "KEEP YOUR DISTANCE", "THE MORTAR CAN'T HIT A GUNSHIP"]
            case .ram: ["CHARGE THROUGH THE HOUSES", "THE GREAT PLATE IS IN FRONT, SHOW IT", "HEAD DOWN, YOU CAN'T SHOOT", "TREAD ON THE SMALL ONES"]
            case .tick: ["GET IN CLOSE WITH THE SCATTER", "SHIELD UP BEFORE THE ROCKETS LAND", "GO SIDEWAYS, YOU NEEDN'T TURN", "SHOOT THE LEGS TO STOP A WALKER"]
            default: ["TWIST AWAY TO SPARE A WORN PLATE", "A HOUSE HIDES YOU WHILE YOU COOL", "GO ACROSS THEM, NOT AT THEM", "SHOOT THE LEGS TO STOP A WALKER"]
            }
            let last = ["ITS TREADS FIRST, IF IT'S CLOSE", "GO FOR ONE GUN AT A TIME", "EACH SIDE HAS ITS OWN GUNS, PICK ONE", "WITH EVERY GUN GONE IT'S OPEN"]
            s.centre(b.look.gated ? last[b.shots % last.count] : tips[b.shots % tips.count], 104, Dash.cream)
            s.centre("SALVAGE +\(b.salvage / 2)", 126, Dash.amber)
            if shown > 1.2 {
                s.centre("\(go) FOR THE HANGAR", 172, Dash.amber)
                s.centre("\(quit) FOR THE TITLE", 186, Dash.grey)
            }
        default:
            s.centre("A TALL ORDER, FILLED", 40, size: 2, hue(clock * 0.3))
            s.centre("THE BEHEMOTH IS DOWN AND THE GATE STANDS", 68)
            s.centre("SCORE \(b.score)", 92, Dash.cream)
            record(106)
            if level != .hard { s.centre("NOW TRY IT ON \(Level(rawValue: level.rawValue + 1)!.name)", 134, Dash.amber) }
        }
    }

    private func controls(_ top: Int, _ s: Screen) {
        let walks = ride.kind.walks, arms = ride.arms.map(\.name)
        var rows = hasPad
            ? [("L STICK", (walks ? "WALK" : "DRIVE") + (follows ? "" : " AND TURN")), ("R STICK", walks ? "TWIST AND AIM" : "TURRET AND AIM"), ("R", arms[0]), ("L", arms[1]), ("R1 OR A", ride.trickName), ("L1", "ZOOM")]
            : [("W A S D", walks ? "WALK" : "DRIVE"), ("ARROWS", walks ? "TWIST AND AIM" : "TURRET AND AIM"), ("SPACE", arms[0]), ("SHIFT", arms[1]), ("C", ride.trickName), ("Z", "ZOOM")]
        if walks, !follows { rows.append((hasPad ? "STICK IN" : "F", "LEGS TO MATCH TORSO")) }
        for (i, row) in rows.enumerated() {
            s.write(row.0, 96, top + i * 13, Dash.amber)
            s.write(row.1, 170, top + i * 13)
        }
        s.centre(ride == .terrapin ? "YOUR FRONT IS THICK, YOUR SIDES AREN'T" : ride.about, top + 100, Dash.grey)
    }

    private func title(_ s: Screen) {
        for y in 0..<Outlook.height {
            // Dark on the left, where the words are.
            for x in 0..<230 { s.plot(x, y, 0xFF080C10, .veil(min(205, (230 - x) * 2))) }
        }
        for (i, word) in ["TALL", "ORDER"].enumerated() {
            s.write(word, 18, 18 + i * 36, size: 4) { _ in 0xFF10181C }
            s.write(word, 16, 16 + i * 36, size: 4) { row in ink(blend(Vec(0.96, 1.0, 0.90), Vec(0.16, 0.62, 0.70), Double(row) / 6)) }
        }
        func option(_ i: Int, _ label: String, _ value: String, _ y: Int) {
            let on = choice == i
            s.write(label, 16, y, on ? Dash.amber : Dash.grey)
            s.write(on ? "< \(value) >" : value, on ? 68 : 84, y, on ? 0xFFFFFFFF : Dash.grey)
        }
        option(0, "GO IN", ride.name, 96)
        s.write(ride.about, 16, 108, Dash.cream)
        s.write("R \(ride.arms[0].name)", 16, 122, Dash.blue)
        s.write("L \(ride.arms[1].name)", 16, 133, Dash.blue)
        s.write("\(hasPad ? "R1" : "C") \(ride.trickName)", 16, 144, Dash.blue)
        option(1, "LEVEL", level.name, 164)
        if Int(clock * 2) % 3 != 0 { s.write(hasPad ? "PRESS FIRE" : "PRESS SPACE", 16, 194, Dash.cream) }
        let line = "BEST \(best[level.rawValue])"
        s.write(line, 368 - Screen.wide(line), 194, Dash.grey)
    }
}

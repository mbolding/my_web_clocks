// Game — a sitting: which screen is up, the fight in play, the best scores, and what goes over the
// picture. Give it what's held and the time gone by, and it draws a frame. It uses only Foundation.

import Foundation

/// What's held on the controller and the keyboard, before anyone decides what it means.
struct Held {
    /// The two sticks, with y up, and the D-pad or the keys that stand in for it.
    var left = Point(), right = Point(), cross = Point()
    var fire = false, missile = false, boost = false, brake = false, next = false
    var press = false, start = false, back = false
}

final class Game {
    enum Phase { case title, playing, paused, cleared, over, won }
    enum Song: Hashable { case title, mission(Int), none }

    private(set) var phase = Phase.title
    private(set) var fight: Fight
    private(set) var level: Level
    private(set) var best: [Int]
    private(set) var events: [Event] = []
    private(set) var ticked = false
    /// Whether pushing the stick up puts the nose down, as in an aeroplane.
    var flipped: Bool { didSet { store.set(flipped, forKey: "flipped") } }
    var hasPad = false, hasSticks = false

    private var lens: Lens?
    private var models: Models
    private var skies: [Int: Heaven] = [:]
    private var sparks = Sparks()
    private var clock = 0.0, shown = 0.0, owed = 0.0
    private var shake = 0.0, kick = 0.0, sway = Point(), wide = 215.0, lit = 0.0, blow = 0.0
    private var before = Held()
    private var newBest = false, steered = 0.0, dodges = 0, boosted = 0.0, launched = 0
    private var notes: [(text: String, age: Double, color: Ink)] = []
    private var call: (text: String, age: Double)?
    private var choice = 0
    private let store = UserDefaults.standard

    init() {
        let store = UserDefaults.standard
        level = Level(rawValue: store.object(forKey: "level") as? Int ?? 1) ?? .normal
        flipped = store.bool(forKey: "flipped")
        best = Level.allCases.map { store.integer(forKey: "best\($0.rawValue)") }
        fight = Fight(level: .easy, mission: 0, seed: 12)
        let heaven = Heaven(Mission.all[0].heaven)
        skies[0] = heaven
        models = Models(Mission.all[0], heaven)
    }

    var song: Song {
        switch phase {
        case .title, .won: .title
        case .over: .none
        case .playing, .paused, .cleared: .mission(fight.number)
        }
    }
    /// How hard the engines are working, from 0 to 1, for the sound of them.
    var engine: Double? {
        guard phase == .playing, !fight.dead else { return nil }
        return clamp((fight.you.speed - 30) / 145, 0, 1)
    }

    func start(mission: Int = 0, score: Int = 0) {
        fight = Fight(level: level, mission: mission, score: score)
        fresh()
        newBest = false
        go(.playing)
    }
    private func fresh() {
        (sparks, notes, call, owed, shake, kick, blow) = (Sparks(), [], nil, 0, 0, 0, 0)
        let n = fight.number
        if skies[n] == nil {
            // One sky besides the title's is enough to keep.
            skies = skies.filter { $0.key == 0 }
            skies[n] = Heaven(fight.mission.heaven)
        }
        models = Models(fight.mission, skies[n]!)
    }
    func skip() { if phase == .playing { fight.skip() } }
    func pause() { if phase == .playing { go(.paused) } }
    func togglePause() { phase == .paused ? go(.playing) : pause() }
    func giveUp() {
        guard phase != .title else { return }
        fight = Fight(level: .easy, mission: 0, seed: 12)
        fresh()
        go(.title)
    }
    func use(_ level: Level) {
        self.level = level
        store.set(level.rawValue, forKey: "level")
    }
    private func go(_ next: Phase) { (phase, shown) = (next, 0) }

    // MARK: Time

    /// Says what the sticks mean: the left one steers, and the right one is the speed and the dodge.
    func drive(_ held: Held, _ was: Held) -> Drive {
        /// Gentle near the middle of the stick, for aiming.
        func soft(_ v: Double) -> Double { v * (0.35 + 0.65 * abs(v)) }
        var drive = Drive(fire: held.fire, missile: held.missile, next: held.next)
        let stick = held.cross.length > 0 ? held.cross.unit : held.left
        drive.steer = Point(x: soft(stick.x), y: soft(stick.y) * (flipped ? -1 : 1))
        drive.throttle = held.boost ? 1 : held.brake ? -1 : abs(held.right.y) > abs(held.right.x) ? held.right.y : 0
        if abs(held.right.x) > 0.6, abs(held.right.x) > abs(held.right.y), abs(was.right.x) <= 0.6 { drive.dodge = held.right.x > 0 ? 1 : -1 }
        return drive
    }

    func update(_ dt: Double, _ held: Held) {
        let was = before
        before = held
        (events, ticked) = ([], false)
        clock += dt
        shown += dt
        let press = (held.press && !was.press) || (held.fire && !was.fire), start = held.start && !was.start, back = held.back && !was.back
        /// A flick of either stick or the D-pad, once for each.
        func flick(_ part: (Point) -> Double) -> Int {
            func way(_ h: Held) -> Int { [h.cross, h.left, h.right].map { Int(part($0).rounded()) }.first { $0 != 0 } ?? 0 }
            return way(held) != way(was) ? way(held) : 0
        }
        switch phase {
        case .title:
            let up = flick(\.y), side = flick(\.x)
            if up != 0 { (choice, ticked) = (1 - choice, true) }
            if side != 0 {
                ticked = true
                if choice == 0 { use(Level(rawValue: (level.rawValue + side + 3) % 3)!) } else { flipped.toggle() }
            }
            if press || start, shown > 0.4 { self.start() }
        case .playing:
            if start || back { return go(.paused) }
            var drive = drive(held, was)
            if drive.steer.length > 0.3 { steered += dt }
            if drive.dodge != 0 { dodges += 1 }
            if drive.throttle > 0.4 { boosted += dt }
            run(dt) { _ in
                // A flick is only one, however many steps there are to a frame.
                defer { drive.dodge = 0 }
                return drive
            }
            if (fight.lost ?? 0) > (fight.boatLost ? 4.2 : 2.4) { finish(.over) }
            if (fight.won ?? 0) > (fight.hulk?.kind == .tempest ? 5 : 3) { fight.number == Mission.all.count - 1 ? finish(.won) : finish(.cleared) }
        case .paused:
            if press || start { go(.playing) } else if back { giveUp() }
        case .cleared:
            run(dt) { _ in Drive() }
            events = []
            if shown > 0.8, press || start { self.start(mission: fight.number + 1, score: fight.score) }
        case .over:
            run(dt) { _ in Drive() }
            events = []
            if shown > 0.8 { if press || start { self.start(mission: fight.number) } else if back { giveUp() } }
        case .won:
            run(dt) { _ in Drive() }
            events = []
            if shown > 2, press || start || back { giveUp() }
        }
    }

    private func finish(_ next: Phase) {
        if fight.score > best[level.rawValue] {
            best[level.rawValue] = fight.score
            newBest = true
            store.set(fight.score, forKey: "best\(level.rawValue)")
        }
        go(next)
    }

    private func run(_ dt: Double, _ hands: (Fight) -> Drive) {
        owed = min(owed + dt, 0.1)
        while owed >= Fight.step {
            owed -= Fight.step
            fight.update(hands(fight))
            for event in fight.events { take(event) }
        }
        sparks.update(dt, fight)
        kick = max(0, kick - dt * 14)
        shake = max(0, shake - dt * 4)
        blow = max(0, blow - dt * 1.6)
        let y = fight.you, pull = min(1, dt * 6)
        sway += (Point(x: -y.rate.x * 7 - dot(y.shove, y.way.r) * 0.10, y: y.rate.y * 5 + (y.boosting ? 3 : y.braking ? -2 : 0)) - sway) * pull
        wide += ((y.boosting ? 180 : y.braking ? 228 : 212) - wide) * min(1, dt * 4)
        for i in notes.indices { notes[i].age += dt }
        notes.removeAll { $0.age > 1.6 }
        if let c = call { call = c.age > 3.6 ? nil : (c.text, c.age + dt) }
    }

    private func take(_ event: Event) {
        events.append(event)
        sparks.take(event, fight)
        switch event {
        case .shot: kick = 1
        case .launched: (shake, launched) = (max(shake, 0.4), launched + 1)
        case .hurt(let shield, let much): shake = max(shake, min(1.6, (shield ? 0.35 : 0.7) + much / 20))
        case .crash: shake = 1.6
        case .killed(let p, let kind, let paid):
            note("\(kind.name) +\(paid)", Dash.gold)
            shake = max(shake, 1.2 - size(p - fight.you.at) / 250)
        case .shieldGone: note("SHIELD DOWN", Dash.rose)
        case .shieldBack: note("SHIELD BACK", Dash.sky)
        case .jammed: note("GUNS TOO HOT", Dash.rose)
        case .noLock: if notes.last?.text != "NO LOCK" { note("NO LOCK", Dash.grey) }
        case .warned: note("MISSILE COMING, DODGE IT", Dash.rose)
        case .mended: note("PATCHED UP", Dash.mint)
        case .bared: say("THAT'S HER GUNS. NOW THE ENGINES")
        case .group: say(fight.mission.calls[fight.group])
        case .breaking: (shake, blow) = (1.4, 1)
        default: break
        }
    }
    private func say(_ text: String) { call = (text, 0) }
    private func note(_ text: String, _ color: Ink) {
        notes.append((text, 0, color))
        if notes.count > 3 { notes.removeFirst() }
    }

    // MARK: Drawing

    func draw(on screen: Screen) {
        let lens = lens ?? Lens(on: screen)
        self.lens = lens
        if phase == .title {
            parade(lens, screen)
            return title(screen)
        }
        scene(lens, screen)
        if phase == .playing || phase == .paused {
            Dash.marks(fight, lens, clock: clock, on: screen)
            if !fight.dead || fight.boatLost { Dash.cockpit(fight, sway, lit, kick, on: screen) }
            Dash.errand(fight, clock: clock, on: screen)
        }
        Dash.panel(fight, clock: clock, on: screen)
        if phase == .playing { words(screen) } else { card(screen) }
    }

    private func scene(_ lens: Lens, _ s: Screen) {
        let f = fight, y = f.you
        var way = y.way, at = y.at
        way.turn(right: sin(clock * 53) * shake * 0.007, up: sin(clock * 67) * shake * 0.009, over: y.lean + dot(y.shove, y.way.r) * 0.0016 + sin(clock * 41) * shake * 0.006)
        if f.dead, !f.boatLost {
            // From outside, for the end of it.
            at = y.at - y.way.f * (25 + (f.lost ?? 0) * 16) + Vec(0, 0, 12)
            way = Stance(y.at - at)
        } else if f.over, let hulk = f.hulk, hulk.broke != nil {
            // Round to watch it go.
            way = Stance(Fight.toward(y.way.f, unit(hulk.at - y.at), min(3, (f.time - hulk.broke!) * 1.2)), up: y.way.u)
            if size(hulk.at - y.at) < 320 { at = y.at - unit(hulk.at - y.at) * min(320 - size(hulk.at - y.at), (f.time - hulk.broke!) * 130) }
        }
        lens.aim(at, way, reach: wide)
        models.world(f, lens, sparks, clock)
        if f.dead, !f.boatLost, f.lost! < 0.25 { Models.ship(y.at, y.way, lens, clock) }
        models.dust(lens, y.velocity)
        let place = models.place
        lit += (lens.glare(place.flare, place.glare) - lit) * 0.2
        if y.quiet < 0.25, !f.dead {
            // A hit washes over the window: blue while the shield holds.
            let k = 1 - y.quiet / 0.25
            s.box(0, 0, Screen.width, Lens.height, y.shield > 0 ? Dash.sky : Dash.rose, .veil(Int(k * (y.shield > 0 ? 46 : 80))))
        }
        if blow > 0.6 { s.box(0, 0, Screen.width, Lens.height, 0xFFFFE8C8, .veil(Int((blow - 0.6) * 380))) }
    }

    /// The title: your own ship over the edge of the world, seen from all round.
    private func parade(_ lens: Lens, _ s: Screen) {
        let turn = clock * 0.22, way = Stance(unit(Vec(0.25, 1, 0.04)))
        let at = Vec(0, clock * 60, 0), eye = Vec(sin(turn) * 5 - 6, -31 + cos(turn * 0.7) * 4, 7 + sin(turn * 0.8) * 3)
        var look = Stance(unit(eye * -1 + Vec(-7.5, 0, 2.0)))
        look.turn(over: sin(turn * 0.6) * 0.10)
        lens.aim(at + eye, look, reach: 250)
        lens.light(models.place)
        lens.sky(models.heaven)
        lens.stars(models.heaven)
        models.dust(lens, Vec(20, 82, 3))
        var ship = way
        ship.turn(over: sin(clock * 0.7) * 0.22)
        ship.turn(up: sin(clock * 0.9) * 0.03)
        Models.ship(at + Vec(0, 0, sin(clock * 0.8) * 0.5), ship, lens, clock)
        lens.glare(models.place.flare, 0.7)
        for y in Lens.height..<Screen.height { s.row(y, 0, Screen.width, 0xFF0C0914) }
    }

    private func words(_ s: Screen) {
        let f = fight, t = f.time
        for (i, n) in notes.enumerated() where n.age < 1.2 || Int(n.age * 12) % 2 == 0 {
            s.centre(n.text, 30 + i * 11 - Int(n.age * 5), n.color)
        }
        if t < 4.2 {
            let slide = Int(pow(max(0, 1 - t / 0.5), 2) * 400 - pow(max(0, (t - 3.7) / 0.5), 2) * 420), name = f.mission.name
            s.write(f.mission.place, (Screen.width - Screen.wide(f.mission.place)) / 2 + slide, 50, Dash.peach)
            s.write(name, (Screen.width - Screen.wide(name, 3)) / 2 - slide, 62, size: 3, Dash.cream)
            for (i, line) in f.mission.brief.enumerated() { s.write(line, (Screen.width - Screen.wide(line)) / 2 + slide, 104 + i * 11, Dash.cream) }
        } else if let c = call, !f.over {
            // Control, a letter at a time.
            let text = String(c.text.prefix(Int(c.age * 34)))
            let x = (Screen.width - Screen.wide(c.text)) / 2
            s.box(x - 6, 147, Screen.wide(c.text) + 12, 12, 0xFF000000, .veil(110))
            s.write(text, x, 149, Dash.peach)
        }
        if f.won != nil {
            s.centre(f.hulk?.kind == .tempest ? "THERE SHE GOES" : "ALL CLEAR", 56, size: 2, hue(clock * 0.5))
        } else if f.dead {
            s.centre(f.boatLost ? "THE MAIL BOAT IS LOST" : "SHOT DOWN", 40, size: 2, Dash.rose)
        } else if size(f.you.at) > Fight.edge {
            s.centre("COMING ROUND, NOTHING OUT HERE", 126, Int(clock * 4) % 2 == 0 ? Dash.peach : Dash.grey)
        } else if call == nil, t > 4.2, let hint { s.centre(hint, 132, Dash.cream) }
    }

    /// Advice, on the first mission only.
    private var hint: String? {
        let f = fight
        guard f.number == 0 else { return nil }
        if steered < 1.2 { return hasPad ? "LEFT STICK STEERS" : "ARROWS STEER" }
        guard let t = f.target else { return nil }
        let v = f.you.way.into(t.at - f.you.at)
        if v.x < 0, f.group == 0 { return "FOLLOW THE RED ARROW ROUND" }
        if f.hits < 4 { return hasPad ? "SIGHT ON THE RING, THEN HOLD R" : "SIGHT ON THE RING, THEN HOLD SPACE" }
        if f.group >= 1, boosted < 0.3 { return hasPad ? (hasSticks ? "RIGHT STICK UP IS BOOST, DOWN IS BRAKE" : "A IS BOOST, B IS BRAKE") : "SHIFT IS BOOST, Z IS BRAKE" }
        if f.group >= 1, dodges == 0, hasSticks || !hasPad { return hasPad ? "FLICK IT LEFT OR RIGHT TO DODGE" : "Q AND E DODGE" }
        if f.group == 2, launched == 0, f.lock >= 1 { return hasPad ? "L SENDS A MISSILE" : "X SENDS A MISSILE" }
        return nil
    }

    private func card(_ s: Screen) {
        s.box(0, 0, Screen.width, Lens.height, 0xFF0A0614, .veil(158))
        s.box(0, Lens.height, Screen.width, Screen.height - Lens.height, 0xFF0C0914)
        let f = fight, go = hasPad ? "FIRE" : "SPACE", quit = hasPad ? "SELECT" : "ESC"
        func record(_ y: Int) { s.centre(newBest ? "YOUR BEST YET ON \(level.name)" : "BEST \(best[level.rawValue])", y, newBest ? hue(clock) : Dash.grey) }
        switch phase {
        case .paused:
            s.centre("PAUSED", 20, size: 3, 0xFFFFFFFF)
            controls(54, s)
            s.centre("\(go) TO CARRY ON, \(quit) TO GIVE UP", 192, Dash.peach)
        case .cleared:
            let next = Mission.all[f.number + 1]
            s.centre(f.mission.name, 26, Dash.grey)
            s.centre("ALL CLEAR", 38, size: 3, Dash.mint)
            s.centre("SCORE \(f.score)", 74)
            s.centre("\(f.shots > 0 ? 100 * f.hits / f.shots : 0)% OF SHOTS HIT, \(Int(f.you.hull))% HULL LEFT", 88, Dash.grey)
            s.centre("NEXT", 116, Dash.grey)
            s.centre(next.name, 128, size: 2, Dash.cream)
            s.centre(next.place, 148, Dash.peach)
            if shown > 0.8 { s.centre("\(go) TO GO ON", 186, Dash.peach) }
        case .over:
            s.centre(f.boatLost ? "MAIL LOST" : "SHOT DOWN", 34, size: 3, Dash.rose)
            s.centre("SCORE \(f.score)", 72)
            record(86)
            let tips = f.boatLost ? ["GO FOR THE GALES FIRST", "TORPEDOES CAN BE SHOT DOWN"]
                : ["BRAKE TO TURN TIGHTER", "DODGE WHEN THEIR GUNS LIGHT UP", "LEFT ALONE, YOUR SHIELD COMES BACK", "SHORT BURSTS KEEP THE GUNS COOL", "BOOST AWAY WHEN THE SHIELD IS DOWN"]
            s.centre(tips[f.shots % tips.count], 114, Dash.cream)
            if shown > 0.8 {
                s.centre("\(go) TO FLY IT AGAIN", 168, Dash.peach)
                s.centre("\(quit) FOR THE TITLE", 182, Dash.grey)
            }
        default:
            s.centre("THE MAIL GETS THROUGH", 40, size: 2, hue(clock * 0.3))
            s.centre("ALL FIVE MISSIONS FLOWN", 68)
            s.centre("SCORE \(f.score)", 92, Dash.cream)
            record(106)
            if level != .hard { s.centre("NOW TRY IT ON \(Level(rawValue: level.rawValue + 1)!.name)", 134, Dash.peach) }
        }
    }

    private func controls(_ top: Int, _ s: Screen) {
        let rows = !hasPad
            ? [("ARROWS", "STEER, OR W A S D"), ("SPACE", "GUNS"), ("X", "MISSILE, ONCE IT LOCKS"), ("SHIFT", "BOOST"), ("Z", "BRAKE, AND TURN TIGHTER"), ("Q AND E", "DODGE LEFT AND RIGHT"), ("TAB", "ANOTHER TARGET")]
            : hasSticks
            ? [("L STICK", "STEER"), ("R", "GUNS"), ("L", "MISSILE, ONCE IT LOCKS"), ("R STICK", "UP BOOST, DOWN BRAKE"), ("", "LEFT AND RIGHT DODGE"), ("R1 OR A", "BOOST"), ("L1 OR B", "BRAKE, AND TURN TIGHTER"), ("X OR Y", "ANOTHER TARGET")]
            : [("D-PAD", "STEER"), ("R", "GUNS"), ("L", "MISSILE, ONCE IT LOCKS"), ("A", "BOOST"), ("B", "BRAKE, AND TURN TIGHTER"), ("X OR Y", "ANOTHER TARGET")]
        for (i, row) in rows.enumerated() {
            s.write(row.0, 84, top + i * 12, Dash.peach)
            s.write(row.1, 158, top + i * 12)
        }
        s.centre("PUT THE SIGHT ON THE RING, NOT THE SHIP", top + 106, Dash.grey)
        s.centre("STICK UP \(flipped ? "DIVES" : "CLIMBS"), CHANGE IT IN THE GAME MENU", top + 118, Dash.grey)
    }

    private func title(_ s: Screen) {
        for (i, word) in ["THIN", "AIR"].enumerated() {
            s.write(word, 18, 18 + i * 44, size: 5) { _ in 0xFF1C1430 }
            s.write(word, 16, 16 + i * 44, size: 5) { row in ink(blend(Vec(1.0, 0.97, 0.88), Vec(0.98, 0.45, 0.36), Double(row) / 6)) }
        }
        func option(_ i: Int, _ label: String, _ value: String, _ y: Int) {
            let on = choice == i
            s.write(label, 16, y, on ? Dash.peach : Dash.grey)
            s.write(on ? "< \(value) >" : value, on ? 88 : 104, y, on ? 0xFFFFFFFF : Dash.grey)
        }
        option(0, "LEVEL", level.name, 142)
        option(1, "STICK UP", flipped ? "DIVES" : "CLIMBS", 156)
        if Int(clock * 2) % 3 != 0 { s.write(hasPad ? "PRESS FIRE TO FLY" : "PRESS SPACE TO FLY", 16, 194, Dash.cream) }
        let line = "BEST \(best[level.rawValue])"
        s.write(line, 368 - Screen.wide(line), 194, Dash.grey)
    }
}

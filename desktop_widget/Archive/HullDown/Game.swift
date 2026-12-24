// Game — a sitting: which screen is up, the battle in play, the best scores, and what goes over
// the picture. Give it what's held and the time gone by, and it draws a frame.

import Foundation

/// What's held on the controller and the keyboard, before anyone decides what it means.
struct Held {
    /// The two sticks, with y up, and the D-pad or the arrow keys.
    var left = Point(), right = Point(), cross = Point()
    var fire = false
    /// How far the sight's trigger is squeezed.
    var zoom = 0.0
    var press = false, start = false, back = false
}

final class Game {
    enum Phase { case title, playing, paused, cleared, over, won }
    enum Song: Hashable { case title, field(Int), none }

    private(set) var phase = Phase.title
    private(set) var battle: Battle
    private(set) var level: Level
    /// A stick to each tread, or one stick for both.
    private(set) var treads: Bool
    private(set) var best: [Int]
    private(set) var events: [Event] = []
    private(set) var ticked = false
    /// Whether there's a controller, and whether it has two sticks.
    var hasPad = false, hasSticks = false

    private var view: Outlook?
    private var smoke = Smoke(), bot = Bot()
    private var clock = 0.0, shown = 0.0, owed = 0.0
    private var kick = 0.0, shake = 0.0, flash = 0.0, bolt = 0.0
    /// The view's own springy pitch and roll, and how high up it's looking when zoomed.
    private var pitch = 0.0, roll = 0.0, raise = 0.0
    private var before = Held()
    private var newBest = false, moved = 0.0
    private var notes: [(text: String, age: Double, color: Ink)] = []
    private var choice = 0
    private let store = UserDefaults.standard

    init() {
        level = Level(rawValue: UserDefaults.standard.object(forKey: "level") as? Int ?? 1) ?? .normal
        treads = UserDefaults.standard.object(forKey: "treads") as? Bool ?? true
        best = Level.allCases.map { UserDefaults.standard.integer(forKey: "best\($0.rawValue)") }
        battle = Battle(level: .easy, field: 0, seed: 12)
    }

    var song: Song {
        switch phase {
        case .title, .won: .title
        case .over: .none
        case .playing, .paused, .cleared: .field(battle.field)
        }
    }
    /// How hard each tread's engine is working, for the sound of it.
    var engines: (left: Double, right: Double)? {
        phase == .playing && !battle.dead ? (abs(battle.you.left) / 14, abs(battle.you.right) / 14) : nil
    }

    func start(field: Int = 0, score: Int = 0) {
        battle = Battle(level: level, field: field, score: score)
        fresh()
        newBest = false
        go(.playing)
    }
    private func fresh() {
        (smoke, notes, owed, kick, shake, flash, moved) = (Smoke(), [], 0, 0, 0, 0, 0)
        (pitch, roll, raise) = (0, 0, 0)
        view?.use(battle.look)
    }
    func skip() { if phase == .playing { battle.skip() } }
    func pause() { if phase == .playing { go(.paused) } }
    func togglePause() { phase == .paused ? go(.playing) : pause() }
    func giveUp() {
        guard phase != .title else { return }
        battle = Battle(level: .easy, field: .random(in: 0..<Field.all.count))
        fresh()
        go(.title)
    }
    func use(treads: Bool) {
        self.treads = treads
        store.set(treads, forKey: "treads")
    }
    func use(_ level: Level) {
        self.level = level
        store.set(level.rawValue, forKey: "level")
    }
    private func go(_ next: Phase) { (phase, shown) = (next, 0) }

    // MARK: Time

    /// Turns the sticks into treads.
    func drive(_ held: Held) -> Drive {
        var drive = Drive(fire: held.fire, zoom: held.zoom)
        /// Gentle near the middle of the stick, for laying the gun.
        func soft(_ v: Double) -> Double { v * (0.45 + 0.55 * abs(v)) }
        if held.cross.length > 0 {
            (drive.left, drive.right) = Chassis.mixed(held.cross.x, held.cross.y)
        } else if treads, hasSticks {
            (drive.left, drive.right) = (soft(held.left.y), soft(held.right.y))
        } else {
            // The other stick turns as well, for anyone used to that.
            (drive.left, drive.right) = Chassis.mixed(clamp(held.left.x + held.right.x, -1, 1), held.left.y)
        }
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
                if choice == 0 { use(Level(rawValue: (level.rawValue + side + 3) % 3)!) } else { use(treads: !treads) }
            }
            run(dt) { self.bot.drive($0) }
            events = []
            if battle.dead || (battle.won ?? 0) > 3 || battle.time > 100 {
                battle = Battle(level: .easy, field: (battle.field + 1) % Field.all.count)
                fresh()
            }
            if (press || start), shown > 0.4 { self.start() }
        case .playing:
            if start || back { return go(.paused) }
            if held.cross.length + held.left.length + held.right.length > 0 { moved += dt }
            run(dt) { _ in self.drive(held) }
            if battle.dead, battle.wounds.isEmpty { finish(.over) }
            if (battle.won ?? 0) > 3 { battle.field == Field.all.count - 1 ? finish(.won) : finish(.cleared) }
        case .paused:
            if press || start { go(.playing) } else if back { giveUp() }
        case .cleared:
            run(dt) { _ in Drive() }
            events = []
            if shown > 1, press || start { self.start(field: battle.field + 1, score: battle.score) }
        case .over:
            run(dt) { _ in Drive() }
            events = []
            if shown > 1.2 { if press || start { self.start(field: battle.field) } else if back { giveUp() } }
        case .won:
            run(dt) { _ in Drive() }
            events = []
            if shown > 2, press || start || back { giveUp() }
        }
    }

    private func finish(_ next: Phase) {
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
        kick = max(0, kick - dt * 3.2)
        shake = max(0, shake - dt * 5)
        flash = max(0, flash - dt * 6)
        bolt = max(0, bolt - dt * 3)
        if battle.look.weather == .ash, Double.random(in: 0...1) < dt * 0.12 { bolt = 1 }
        let pull = min(1, dt * 7)
        pitch += (battle.you.pitch * 0.55 - pitch) * pull
        roll += (battle.you.roll * 0.55 - roll) * pull
        for i in notes.indices { notes[i].age += dt }
        notes.removeAll { $0.age > 1.8 }
    }

    private func take(_ event: Event) {
        events.append(event)
        smoke.take(event, battle)
        switch event {
        case .fired: (kick, shake, flash) = (1, max(shake, 0.7), 0.5)
        case .hurt(let face, _):
            shake = 1.6
            note(face == .front ? "HIT ON THE FRONT" : face == .side ? "HIT ON THE SIDE" : "HIT FROM BEHIND", Dash.red)
        case .bounced: note("ONLY DENTED IT", Dash.cream)
        case .struck(_, let face): note(face == .rear ? "RIGHT IN THE BACK" : "THROUGH THE SIDE", Dash.green)
        case .killed(_, _, let paid): note("+\(paid)", Dash.amber)
        case .crate: note("PATCHED UP", Dash.green)
        case .whizz: shake = max(shake, 0.4)
        case .dug(let p, _):
            let far = Land.way(battle.eye, p)
            shake = max(shake, 1 - size(far) / 40)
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
        scene(b, view, screen)
        switch phase {
        case .title: title(screen)
        case .playing:
            instruments(b, view, screen)
            words(screen)
        case .paused:
            instruments(b, view, screen)
            card(screen)
        case .cleared, .over, .won: card(screen)
        }
    }

    private func scene(_ b: Battle, _ view: Outlook, _ screen: Screen) {
        var c = Camera()
        c.reach = 262 * (1 + b.zoom * 2.4)
        c.heading = b.you.heading
        c.at = b.eye
        // Down on its springs when it's dead.
        if b.dead { c.at.z -= 0.6 }
        let calm = 1 - b.zoom, bump = shake * calm
        c.at.z += sin(clock * 31) * 0.02 * abs(b.you.speed) / 14
        // The view follows the gun up and down, all the way when zoomed in.
        let way = Land.way(b.eye, b.aim), up = way.z / max(20, Point(x: way.x, y: way.y).length)
        raise += (up - raise) * 0.12
        c.horizon = Outlook.middle.y + tan(pitch * calm) * c.reach + raise * c.reach * min(1, 0.4 + b.zoom) + sin(clock * 67) * bump * 4 - kick * 3 * calm
        c.slope = -tan(roll * calm) + sin(clock * 53) * bump * 0.012 + (b.dead ? 0.12 : 0)
        view.glare = max(flash * 0.35, bolt > 0.6 || (bolt > 0.3 && bolt < 0.45) ? bolt * 0.45 : 0)
        view.aim(c)
        view.sky(clock)
        view.ground(b.land)
        view.plants(b.plants, b.time)
        for e in b.enemies { view.tank(e, clock) }
        if let crate = b.crate { view.crate(crate, b.land.height(crate), clock) }
        for shell in b.shells { view.shell(shell) }
        smoke.draw(view, b)
        view.weather(clock)
        if b.you.flash > 0.5 { screen.box(0, 0, Screen.width, Outlook.height, Dash.red, .veil(Int((b.you.flash - 0.5) * 170))) }
    }

    private func instruments(_ b: Battle, _ view: Outlook, _ screen: Screen) {
        if !b.dead { Dash.gun(b, kick, view, on: screen) }
        Dash.sight(b, view, clock: clock, on: screen)
        Dash.compass(b, on: screen)
        Dash.panel(b, clock: clock, on: screen)
    }

    private func words(_ s: Screen) {
        let b = battle, t = b.time
        for (i, n) in notes.enumerated() where n.age < 1.3 || Int(n.age * 12) % 2 == 0 {
            s.centre(n.text, 22 + i * 11 - Int(n.age * 5), n.color)
        }
        if t < 3.4 {
            let slide = Int(pow(max(0, 1 - t / 0.5), 2) * 400 - pow(max(0, (t - 2.9) / 0.5), 2) * 420)
            s.write("FIELD \(b.field + 1), \(b.look.hour)", (Screen.width - Screen.wide("FIELD \(b.field + 1), \(b.look.hour)")) / 2 + slide, 56, Dash.amber)
            s.write(b.look.name, (Screen.width - Screen.wide(b.look.name, 2)) / 2 - slide, 70, size: 2, Dash.cream)
        } else if let lull = b.lull, b.group > 0 {
            if lull > 2.6 { s.centre("ALL CLEAR", 56, Dash.green) } else if Int(lull * 5) % 2 == 0 { s.centre("MORE ON THE WAY", 56, Dash.red) }
        }
        if b.won != nil { s.centre("FIELD WON", 56, size: 2, hue(clock * 0.5)) }
        if b.dead { s.centre("KNOCKED OUT", 56, size: 2, Dash.red) }
        if let hint, b.won == nil, !b.dead { s.centre(hint, 150, Dash.cream) }
    }

    /// Advice, on the first field only.
    private var hint: String? {
        let b = battle
        guard b.field == 0, b.group <= 1 else { return nil }
        if moved < 2.5 {
            guard b.time > 2 else { return nil }
            if !hasPad { return "ARROWS TO DRIVE, SPACE TO FIRE" }
            return treads && hasSticks ? "A STICK FOR EACH TREAD, PUSH BOTH" : "ONE STICK TO DRIVE, R TO FIRE"
        }
        if b.group == 0 { return "THE RED MARK ABOVE SHOWS THE WAY" }
        guard let foe = b.target else { return b.left > 0 ? "TURN TOWARDS THE RED MARK" : nil }
        if b.hullDown { return "HULL DOWN! THE RIDGE TAKES THE HITS" }
        if b.shots > 2, b.hits == 0 { return "HOLD STILL UNTIL THE RING CLOSES" }
        if b.shots == 0 { return hasPad ? "L ZOOMS, R FIRES WHEN IT'S GREEN" : "SHIFT ZOOMS, SPACE FIRES" }
        return foe.life == 1 ? "ONE MORE" : "ITS SIDE IS WEAKER THAN ITS FRONT"
    }

    private func card(_ s: Screen) {
        s.box(0, 0, Screen.width, Screen.height, 0xFF0A0810, .veil(150))
        let b = battle, go = hasPad ? "FIRE" : "SPACE", quit = hasPad ? "SELECT" : "ESC"
        let tally = "\(b.hits) HITS FROM \(b.shots) SHOTS"
        switch phase {
        case .paused:
            s.centre("PAUSED", 34, size: 3, 0xFFFFFFFF)
            controls(74, s)
            s.centre("\(go) TO CARRY ON, \(quit) TO GIVE UP", 176, Dash.amber)
        case .cleared:
            s.centre("FIELD WON", 40, size: 3, Dash.green)
            s.centre("SCORE \(b.score)", 80)
            s.centre(tally, 94, Dash.grey)
            s.centre("ARMOUR LEFT \(Int(b.armour))", 108, Dash.grey)
            s.centre("NEXT, \(Field.all[b.field + 1].name)", 132, Dash.cream)
            if shown > 1 { s.centre("\(go) TO DRIVE ON", 152, Dash.amber) }
        case .over:
            s.centre("KNOCKED OUT", 40, size: 3, Dash.red)
            s.centre("SCORE \(b.score)", 80)
            s.centre(tally, 94, Dash.grey)
            s.centre(newBest ? "YOUR BEST YET ON \(level.name)" : "BEST \(best[level.rawValue])", 108, newBest ? hue(clock) : Dash.grey)
            s.centre(["STAY BEHIND A RIDGE WHILE YOU LOAD", "YOUR FRONT TAKES HALF THE HURT", "BACK AWAY, DON'T TURN AWAY", "A GUN GLOWS JUST BEFORE IT FIRES"][b.shots % 4], 130, Dash.cream)
            if shown > 1.2 {
                s.centre("\(go) TO TRY THIS FIELD AGAIN", 154, Dash.amber)
                s.centre("\(quit) FOR THE TITLE", 168, Dash.grey)
            }
        default:
            s.centre("THE LONG DAY IS OVER", 40, size: 2, hue(clock * 0.3))
            s.centre("ALL FIVE FIELDS ARE YOURS", 68)
            s.centre("SCORE \(b.score)", 92, Dash.cream)
            s.centre(newBest ? "YOUR BEST YET ON \(level.name)" : "BEST \(best[level.rawValue])", 106, newBest ? hue(clock) : Dash.grey)
            if level != .hard { s.centre("NOW TRY IT ON \(Level(rawValue: level.rawValue + 1)!.name)", 134, Dash.amber) }
        }
    }

    private func controls(_ top: Int, _ s: Screen) {
        let rows: [(String, String)] = !hasPad
            ? [("ARROWS", "DRIVE AND TURN"), ("SPACE", "FIRE"), ("SHIFT", "ZOOM THE SIGHT")]
            : (treads && hasSticks ? [("L STICK", "LEFT TREAD"), ("R STICK", "RIGHT TREAD"), ("D-PAD", "BOTH AT ONCE")] : [("L STICK", "DRIVE AND TURN")])
                + [("R", "FIRE, OR ANY BUTTON"), ("L", "ZOOM THE SIGHT")]
        for (i, row) in rows.enumerated() {
            s.write(row.0, 104, top + i * 13, Dash.amber)
            s.write(row.1, 176, top + i * 13)
        }
        s.centre("FRONTS ARE THICK, SIDES ARE THIN", top + 70, Dash.grey)
        s.centre("HOLD STILL FOR A TRUE SHOT", top + 82, Dash.grey)
    }

    private func title(_ s: Screen) {
        for y in 0..<Screen.height {
            // Dark at the bottom, where the words are, and a little at the top.
            let k = y < 80 ? 70 - y / 2 : min(190, (y - 80) * 2)
            s.row(y, 0, Screen.width, 0xFF0C0914, .veil(k))
        }
        for y in Outlook.height..<Screen.height { s.row(y, 0, Screen.width, 0xFF0C0914) }
        let name = "HULL DOWN", x = (Screen.width - Screen.wide(name, 5)) / 2
        s.write(name, x + 2, 34, size: 5) { _ in 0xFF1A1018 }
        s.write(name, x, 32, size: 5) { row in ink(blend(Vec(1, 0.93, 0.70), Vec(0.90, 0.30, 0.16), Double(row) / 6)) }
        s.centre("FIVE FIELDS FROM DAWN TO DAWN", 74, Dash.cream)
        func option(_ i: Int, _ label: String, _ value: String, _ y: Int) {
            let on = choice == i, text = on ? "< \(value) >" : value
            s.write(label, 180 - Screen.wide(label), y, on ? Dash.amber : Dash.grey)
            s.write(text, 196 - (on ? 0 : -16), y, on ? 0xFFFFFFFF : Dash.grey)
        }
        option(0, "LEVEL", level.name, 126)
        option(1, "DRIVE", treads ? "TWO STICKS" : "ONE STICK", 140)
        if treads, !hasSticks { s.centre(hasPad ? "THIS PAD DRIVES WITH ONE" : "THE KEYBOARD DRIVES WITH THE ARROWS", 154, 0xFF6A6874) }
        if Int(clock * 2) % 3 != 0 { s.centre(hasPad ? "PRESS FIRE" : "PRESS SPACE", 172, size: 1, Dash.cream) }
        s.centre("BEST \(best[level.rawValue])", 196, Dash.grey)
    }
}

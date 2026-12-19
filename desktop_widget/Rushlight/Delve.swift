// Delve — a sitting of Rushlight: which screen is up, the cellar in play, the best score,
// and the moment-to-moment reading of the pad, the light, the sounds and the sparks.

import SwiftUI

final class Delve: ObservableObject {
    enum Phase { case title, playing, paused, died, won }

    /// Something small and short-lived flying about.
    struct Spark {
        var at: Point
        var going: Point
        var color: Color
        var life: Double
        var age = 0.0
    }

    @Published private(set) var phase = Phase.title
    @Published var muted = UserDefaults.standard.bool(forKey: "muted") {
        didSet {
            chirps.muted = muted
            UserDefaults.standard.set(muted, forKey: "muted")
        }
    }
    @Published var still = UserDefaults.standard.bool(forKey: "noRumble") {
        didSet {
            pads.rumble.off = still
            UserDefaults.standard.set(still, forKey: "noRumble")
        }
    }
    @Published private(set) var best = UserDefaults.standard.integer(forKey: "best")
    private(set) var newBest = false
    let pads = Pads()

    // Read by the canvas every frame, so not worth publishing.
    private(set) var cellar: Cellar
    private(set) var lamp = Lamp()
    private(set) var sparks: [Spark] = []
    private(set) var clock = 0.0
    /// How hard the picture is shaking.
    private(set) var shake = 0.0
    /// What has just happened, in words, and how long they've been up.
    private(set) var news = ""
    private(set) var newsAge = 0.0
    private(set) var bigMap = false
    /// Seconds since this floor began, for fading in.
    private(set) var arrived = 0.0

    private let chirps = Chirps()
    private var before = Held()
    private var last: Date?
    /// How long the screen has been up, so a press meant for the game doesn't skip it.
    private var shown = 0.0
    /// A blow stops everything for a moment.
    private var pause = 0.0
    private var awake: NSObjectProtocol?

    init(cellar: Cellar = Cellar()) {
        self.cellar = cellar
        chirps.muted = muted
        pads.rumble.off = still
        pads.onDisconnect = { [weak self] in self?.stop() }
    }

    func stop() { if phase == .playing { go(.paused) } }
    func togglePause() { phase == .paused ? go(.playing) : stop() }
    func newGame() {
        cellar = Cellar()
        sparks = []
        newBest = false
        bigMap = false
        arrive()
        go(.playing)
    }

    private func arrive() {
        lamp = Lamp()
        arrived = 0
        say(cellar.last ? "The old hearth. Something is down here." : cellar.floor == 1
            ? "Light both braziers to open the way down" : "Cellar \(cellar.floor), \(cellar.unlit) braziers")
    }

    private func say(_ words: String) { (news, newsAge) = (words, 0) }

    private func go(_ next: Phase) {
        phase = next
        shown = 0
        // A controller doesn't count as using the Mac, so keep the display on while playing.
        if next == .playing, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled],
                                                          reason: "Playing Rushlight")
        } else if next != .playing, let token = awake {
            ProcessInfo.processInfo.endActivity(token)
            awake = nil
        }
    }

    /// Called for every frame on screen.
    func tick(_ date: Date) {
        let dt = min(max(date.timeIntervalSince(last ?? date), 0), 0.05)
        last = date
        tick(dt, pads.read())
    }

    func tick(_ dt: Double, _ now: Held) {
        clock += dt
        shown += dt
        let was = before
        before = now
        let strike = now.strike && !was.strike, start = now.start && !was.start, back = now.back && !was.back
        let press = start || (now.face && !was.face)

        switch phase {
        case .title:
            // The first cellar shows behind the card, keeping still.
            play(dt, nil)
            // On an Xbox pad A is A, so B and the rest are left alone.
            if start || (pads.isXbox ? strike : press) {
                pads.learnFirst()
                // Read again, so the button's new meaning doesn't count as a fresh press.
                before = pads.read()
                newGame()
            }
        case .playing:
            if start || back { return go(.paused) }
            if now.map && !was.map { bigMap.toggle() }
            play(dt, Moves(walk: now.walk, aim: now.aim, raise: now.raise, strike: strike,
                           dodge: now.dodge && !was.dodge, fire: now.fire && !was.fire, eat: now.eat && !was.eat))
        case .paused:
            if start || strike { go(.playing) }
            if back && shown > 0.3 { go(.title) }
        case .died, .won:
            play(dt, nil)
            if (start || strike) && shown > 1 { newGame() }
            if back { go(.title) }
        }
    }

    /// Moves the cellar on, or with no moves just the sparks and the light.
    private func play(_ dt: Double, _ moves: Moves?) {
        arrived += dt
        newsAge += dt
        shake = max(0, shake - dt * 3)
        for i in sparks.indices {
            sparks[i].at += sparks[i].going * dt
            sparks[i].going = sparks[i].going * pow(0.05, dt)
            sparks[i].age += dt
        }
        sparks.removeAll { $0.age > $0.life }
        if pause > 0 {
            pause -= dt
            // Keep a button pressed during the stop for when it ends.
            if moves?.strike == true { before.strike = false }
            if moves?.dodge == true { before.dodge = false }
            if moves?.fire == true { before.fire = false }
            if moves?.eat == true { before.eat = false }
            return
        }
        if let moves { for event in cellar.step(dt, moves) { handle(event) } }
        lamp.update(cellar, dt)
    }

    private func handle(_ event: Event) {
        chirps.play(event)
        pads.rumble.play(event)
        switch event {
        case .struck(let p):
            scatter(6, at: p, .white)
            pause = 0.035
        case .killed(let p, let kind):
            scatter(kind == .snuffer ? 80 : 16, at: p, Paint.color(of: kind), speed: kind == .snuffer ? 190 : 110)
            pause = kind == .snuffer ? 0.25 : 0.05
            shake = kind == .snuffer ? 1.5 : max(shake, 0.3)
            if kind == .snuffer { say("It's over. Light the hearth.") }
        case .burst(let p, let fire): scatter(7, at: p, fire ? Paint.flame : Paint.water, speed: 70)
        case .smashed(let p): scatter(9, at: p, Paint.clay, speed: 80)
        case .got(let prize, let p): scatter(5, at: p, prize == .coin ? Paint.gold : .white, speed: 45)
        case .ate: scatter(8, at: cellar.hero, .green, speed: 45)
        case .hurt(let p):
            scatter(12, at: p, .red)
            shake = 1
            pause = 0.08
        case .lit(let p, let left):
            scatter(26, at: p, Paint.flame, speed: 90)
            if !cellar.last {
                say(left > 0 ? "\(left) brazier\(left == 1 ? "" : "s") to go" : "The stairs have opened")
            }
        case .opened(let gift, let p):
            scatter(20, at: p, Paint.gold, speed: 90)
            say(gift.words)
        case .roared: shake = max(shake, 0.5)
        case .dry: say("Out of oil for that")
        case .descended:
            sparks = []
            arrive()
        case .won, .died:
            if cellar.score > best {
                newBest = true
                best = cellar.score
                UserDefaults.standard.set(best, forKey: "best")
            }
            go(event == .won ? .won : .died)
        case .swung, .dodged, .threw, .noticed: break
        }
    }

    private func scatter(_ count: Int, at p: Point, _ color: Color, speed: Double = 100) {
        for _ in 0..<count {
            sparks.append(Spark(at: p, going: .heading(.random(in: 0..<2 * .pi)) * .random(in: speed * 0.2...speed),
                                color: color, life: .random(in: 0.2...0.6)))
        }
    }
}

/// What can be seen and how brightly, square by square, eased so light spreads and fades.
struct Lamp {
    private(set) var seen = [Bool](repeating: false, count: Grid.across * Grid.down)
    private(set) var glow = [Double](repeating: 0, count: Grid.across * Grid.down)
    private var burning = -1
    /// Light from lit braziers, which stays.
    private var steady = [Double](repeating: 0, count: Grid.across * Grid.down)

    func shows(_ p: Point) -> Bool { Grid.index(Spot(p)).map { glow[$0] > 0.3 } ?? false }

    mutating func update(_ cellar: Cellar, _ dt: Double) {
        let lit = cellar.braziers.filter(\.lit)
        if lit.count != burning {
            burning = lit.count
            for brazier in lit { spread(from: brazier.at.middle, 130, cellar.grid) { steady[$0] = max(steady[$0], $1 * 0.85) } }
            for i in steady.indices where steady[i] > 0.05 { seen[i] = true }
        }
        var want = steady
        for i in want.indices where seen[i] { want[i] = max(want[i], 0.2) }
        spread(from: cellar.hero, cellar.light, cellar.grid) {
            want[$0] = max(want[$0], $1)
            seen[$0] = true
        }
        let ease = 1 - pow(0.0005, dt)
        for i in glow.indices { glow[i] += (want[i] - glow[i]) * ease }
    }

    private func spread(from p: Point, _ radius: Double, _ grid: Grid, _ shine: (Int, Double) -> Void) {
        let reach = Int(radius / Grid.tile) + 1, here = Spot(p)
        for y in here.y - reach...here.y + reach {
            for x in here.x - reach...here.x + reach {
                let s = Spot(x, y)
                guard let i = Grid.index(s) else { continue }
                let far = s.middle.distance(to: p) / radius
                if far < 1 && grid.clear(from: p, to: s.middle) { shine(i, min(1, 1.5 * (1 - far * far))) }
            }
        }
    }
}

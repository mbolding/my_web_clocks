// Game — the arcade itself: the menu, the game being played with its minute running down, the
// medals and best scores, and the round of all five. Give it what's held and the time gone by,
// and it draws a frame.

import Foundation

enum Kind: Int, CaseIterable {
    case slope, lamps, tower, rooms, shaft

    var name: String { ["FALL LINE", "LAMPLIGHTER", "TOPPING OUT", "WET PAINT", "ROCK BOTTOM"][rawValue] }
    /// What it's about, in a line of the screen or less.
    var line: String {
        ["SKI THROUGH THE GATES", "SWING FROM LAMP TO LAMP", "STACK THE FLOORS SQUARE",
         "SLIDE TO PAINT EVERY FLOOR", "DIG DEEP, GRAB WHAT SHINES"][rawValue]
    }
    /// What the D-pad and the button do.
    var ways: [(String, String)] {
        switch self {
        case .slope: return [("< >", "STEER"), ("DOWN", "TUCK, GO FASTER"), ("BUTTON", "JUMP")]
        case .lamps: return [("BUTTON", "HOLD TO SWING"), ("LET GO", "WHEN ROPE IS GREEN"), ("LAMPS", "PASS UNDER, LIGHT")]
        case .tower: return [("BUTTON", "DROP THE FLOOR"), ("SQUARE", "COUNTS AS TWO"), ("3 SQUARE", "WIDENS IT AGAIN")]
        case .rooms: return [("D-PAD", "SLIDE TO A WALL"), ("+10", "EACH ROOM DONE"), ("BUTTON", "ANOTHER ROOM")]
        case .shaft: return [("D-PAD", "DIG"), ("BUTTON", "DYNAMITE"), ("ROCKS", "FALL ON YOU")]
        }
    }
    /// The scores for bronze, silver and gold.
    var medals: [Int] {
        [[500, 750, 1000], [50, 110, 220], [30, 55, 90], [220, 380, 540], [220, 330, 440]][rawValue]
    }
    /// Where its best score is kept: a new name when a change of rules makes old scores mean nothing.
    var key: String { self == .lamps ? "bestLamps2" : "best\(rawValue)" }
    func medal(_ score: Int) -> Int { medals.filter { score >= $0 }.count }
    /// What a score is worth in a round, where a gold is a hundred.
    func points(_ score: Int) -> Int { score * 100 / medals[2] }

    func make(_ seed: UInt64) -> Toy {
        switch self {
        case .slope: return Slope(seed: seed)
        case .lamps: return Lamps(seed: seed)
        case .tower: return Tower(seed: seed)
        case .rooms: return Rooms(seed: seed)
        case .shaft: return Shaft(seed: seed)
        }
    }
}

final class Game {
    enum Phase { case menu, ready, playing, paused, done, total }
    enum Song: Hashable { case title, game(Kind), none }

    private(set) var phase = Phase.menu
    /// The game on the screen; behind the menu it plays itself.
    private(set) var toy: Toy
    private(set) var kind = Kind.slope
    /// What happened since the last frame, for the sounds and the rumble.
    private(set) var cues: [Cue] = []
    /// The controller being used, or not, which changes what the instructions call things.
    var hasPad = false

    /// The place in the menu: one of the games, or the round of them all after the last.
    private var choice: Int
    /// The scores so far in a round, or nil when playing just one.
    private var round: [Int]?
    private(set) var best: [Int]
    private(set) var bestRound: Int
    private var clock = 0.0, shown = 0.0, owed = 0.0
    private var before = Held()
    private var newBest = false
    private let store: UserDefaults
    private static let getReady = 2.6

    init(store: UserDefaults = .standard) {
        self.store = store
        best = Kind.allCases.map { store.integer(forKey: $0.key) }
        bestRound = store.integer(forKey: "bestRound2")
        choice = max(0, min(Kind.allCases.count, store.integer(forKey: "choice")))
        toy = Slope(seed: 1)
        show()
    }

    var left: Double { max(0, Toy.minute - toy.time) }

    var song: Song {
        switch phase {
        case .menu, .total: return .title
        case .ready, .done: return .none
        case .playing, .paused: return .game(kind)
        }
    }
    /// How fast the music goes: faster for the last ten seconds.
    var hurry: Bool { phase == .playing && left < 10 }

    // MARK: Moving between screens

    private func go(_ next: Phase) { (phase, shown, owed) = (next, 0, 0) }

    /// Puts up the chosen game to play itself behind the menu.
    private func show() {
        kind = Kind(rawValue: choice) ?? Kind.allCases.randomElement()!
        toy = kind.make(.random(in: 0...UInt64.max))
    }

    func start(_ kind: Kind) {
        choice = kind.rawValue
        round = nil
        begin(kind)
    }
    func startRound() {
        choice = Kind.allCases.count
        round = []
        begin(.slope)
    }
    func again() {
        guard phase != .menu else { return }
        round == nil ? begin(kind) : startRound()
    }
    private func begin(_ next: Kind) {
        kind = next
        toy = next.make(.random(in: 0...UInt64.max))
        store.set(choice, forKey: "choice")
        newBest = false
        go(.ready)
    }
    func pause() { if phase == .playing || phase == .ready { go(.paused) } }
    func togglePause() { phase == .paused ? carryOn() : pause() }
    private func carryOn() { toy.time > 0 ? go(.playing) : go(.ready) }
    func menu() {
        round = nil
        go(.menu)
        show()
    }

    // MARK: Time

    func update(_ dt: Double, _ held: Held) {
        let was = before
        before = held
        cues = []
        clock += dt
        shown += dt
        let press = held.button && !was.button, start = held.start && !was.start, back = held.back && !was.back
        switch phase {
        case .menu:
            let count = Kind.allCases.count + 1
            if held.x != 0, held.x != was.x {
                choice = (choice + held.x + count) % count
                cues.append(.tick)
                shown = 0
                show()
            }
            run(dt) { $0.bot() }
            toy.cues = []
            if toy.time > 25 { show() }
            if press || start, clock > 0.3 { choice < Kind.allCases.count ? self.start(Kind(rawValue: choice)!) : startRound() }
        case .ready:
            if back { return menu() }
            if start { return go(.paused) }
            if shown > Game.getReady || (press && shown > 0.25) {
                cues.append(.go)
                go(.playing)
            }
        case .playing:
            if start || back { return go(.paused) }
            let before = left
            // The press that got here isn't one for the game.
            run(dt) { _ in held }
            cues += toy.cues
            toy.cues = []
            if left < 5, Int(before.rounded(.up)) != Int(left.rounded(.up)), left > 0 { cues.append(.hurry) }
            if left <= 0 { finish() }
        case .paused:
            if start || press { carryOn() } else if back { menu() }
        case .done:
            guard shown > 0.9 else { return }
            if press || start { next() } else if back { menu() }
        case .total:
            guard shown > 0.9 else { return }
            if press || start { startRound() } else if back { menu() }
        }
    }

    private func run(_ dt: Double, _ held: (Toy) -> Held) {
        owed = min(owed + dt, 0.1)
        while owed >= Toy.step, toy.time < Toy.minute {
            owed -= Toy.step
            toy.update(held(toy))
        }
    }

    private func finish() {
        if toy.score > best[kind.rawValue] {
            best[kind.rawValue] = toy.score
            store.set(toy.score, forKey: kind.key)
            newBest = true
        }
        round?.append(toy.score)
        cues.append(.timeUp)
        if newBest || kind.medal(toy.score) == 3 { cues.append(.best) }
        go(.done)
    }

    private func next() {
        guard let round else { return begin(kind) }
        if let kind = Kind(rawValue: round.count) { return begin(kind) }
        newBest = total(round) > bestRound
        if newBest {
            bestRound = total(round)
            store.set(bestRound, forKey: "bestRound2")
            cues.append(.best)
        }
        go(.total)
    }

    private func total(_ round: [Int]) -> Int { zip(Kind.allCases, round).map { $0.points($1) }.reduce(0, +) }

    // MARK: Drawing

    func draw(on screen: Screen) {
        toy.draw(on: screen)
        if phase == .playing, toy.shake > 0.5 { jolt(screen) }
        switch phase {
        case .menu: menu(screen)
        case .ready:
            strip(screen)
            ready(screen)
        case .playing:
            strip(screen)
            if toy.time < 0.7 { big("GO", 60, Hue.lime, screen) }
        case .paused:
            strip(screen)
            screen.box(0, Screen.strip, Screen.width, 160, Hue.black, .veil(170))
            big("PAUSED", 34, Hue.white, screen)
            how(64, screen)
            screen.centre(hasPad ? "START CARRIES ON" : "SPACE CARRIES ON", 118, Hue.yellow)
            screen.centre(hasPad ? "SELECT GIVES UP" : "ESC GIVES UP", 132, Hue.silver)
        case .done:
            strip(screen)
            result(screen)
        case .total: totals(screen)
        }
    }

    private func jolt(_ screen: Screen) {
        let dx = Int((sin(toy.time * 90) * toy.shake * 0.6).rounded()), w = Screen.width, bytes = MemoryLayout<Ink>.stride
        guard dx != 0 else { return }
        for y in 0..<Screen.height {
            let row = screen.pixels + y * w
            if dx > 0 { memmove(row + dx, row, (w - dx) * bytes) } else { memmove(row, row - dx, (w + dx) * bytes) }
        }
    }

    private static func brass(_ row: Int) -> Ink { [0xFFFFF4C0, 0xFFFFE48A, 0xFFFFCD75, 0xFFF2A65A, 0xFFEF7D57, 0xFFFFB866, 0xFFFFE08A][row] }

    private func big(_ text: String, _ y: Int, _ ink: Ink, _ screen: Screen) {
        let size = 3, x = (Screen.width - Screen.wide(text, size)) / 2
        for (dx, dy) in [(-2, 0), (2, 0), (0, -2), (0, 2), (2, 2)] { screen.write(text, x + dx, y + dy, size: size, shadow: false) { _ in Hue.black } }
        screen.write(text, x, y, size: size, shadow: false) { $0 < 3 ? mix(ink, 0xFFFFFFFF, 90) : ink }
    }

    /// The score, the time, and a line that shortens as the minute goes.
    private func strip(_ screen: Screen) {
        screen.box(0, 0, Screen.width, Screen.strip, Hue.black)
        screen.write("\(toy.score)", 4, 3, Hue.white)
        let seconds = Int(left.rounded(.up)), late = left < 10 && phase == .playing
        let text = "\(seconds)", ink = late ? (Int(left * 4) % 2 == 0 ? Hue.red : Hue.yellow) : Hue.yellow
        screen.write(text, Screen.width - 4 - Screen.wide(text), 3, ink)
        if kind == .shaft, let shaft = toy as? Shaft {
            for i in 0..<shaft.sticks {
                screen.box(104 + i * 6, 4, 4, 7, Hue.red)
                screen.box(105 + i * 6, 2, 1, 2, Hue.yellow)
            }
        } else {
            screen.centre(toy.note, 3, Hue.silver)
        }
        screen.box(0, Screen.strip - 1, Int(Double(Screen.width) * left / Toy.minute), 1, ink)
    }

    private func how(_ top: Int, _ screen: Screen) {
        for (i, way) in kind.ways.enumerated() {
            let name = hasPad ? way.0 : way.0.replacingOccurrences(of: "BUTTON", with: "SPACE").replacingOccurrences(of: "D-PAD", with: "ARROWS")
            screen.write(name, 20, top + i * 14, Hue.orange)
            screen.write(way.1, 90, top + i * 14)
        }
    }

    private func ready(_ screen: Screen) {
        screen.box(0, Screen.strip, Screen.width, 160, Hue.black, .veil(130))
        screen.write(kind.name, (Screen.width - Screen.wide(kind.name, 2)) / 2, 30, size: 2, Game.brass)
        if let round { screen.centre("GAME \(round.count + 1) OF 5", 18, Hue.silver) }
        how(58, screen)
        screen.centre(best[kind.rawValue] > 0 ? "BEST \(best[kind.rawValue])" : "GOLD IS \(kind.medals[2])", 108, Hue.silver)
        let count = 3 - Int(shown / Game.getReady * 3)
        big("\(max(1, count))", 126, Hue.yellow, screen)
    }

    /// A coin with a medal's colour, or a blank one, turned some way round.
    private func coin(_ at: Point, _ radius: Double, _ medal: Int, turn: Double, _ screen: Screen) {
        let metal: [(Ink, Ink)] = [(0xFF566C86, 0xFF333C57), (0xFFC9764A, 0xFF7A4030), (0xFFD5E2EC, 0xFF7C93A8), (0xFFFFD764, 0xFFC98A2E)]
        let (face, edge) = metal[medal], wide = abs(cos(turn))
        for pass in 0..<3 {
            let r = radius - Double(pass) + (pass == 0 ? 0.5 : 0), ink = pass == 0 ? Hue.black : pass == 1 ? edge : face
            for y in Int(-r)...Int(r) {
                let half = Int(((r * r - Double(y * y)).squareRoot() * max(0.15, wide)).rounded())
                screen.row(Int(at.y) + y, Int(at.x) - half, Int(at.x) + half + 1, ink)
            }
        }
        guard wide > 0.5, radius > 4 else { return }
        let r = radius * 0.45
        screen.box(Int(at.x - r * wide), Int(at.y - r), max(1, Int(r * 0.6)), max(1, Int(r * 0.9)), mix(face, 0xFFFFFFFF, 170))
        if radius > 8 { screen.box(Int(at.x + r * 0.2), Int(at.y - r * 0.8), 2, Int(r * 1.8), edge) }
    }

    /// How far up to move each game's picture for its middle to show between the menu's panels.
    private var lift: Int { [0, 12, 28, 28, 6][kind.rawValue] }

    private func menu(_ screen: Screen) {
        memmove(screen.pixels, screen.pixels + lift * Screen.width, (Screen.height - lift) * Screen.width * MemoryLayout<Ink>.stride)
        screen.box(0, 0, Screen.width, 27, Hue.black, .veil(200))
        screen.box(0, 27, Screen.width, 1, Hue.yellow)
        for (i, letter) in "POCKET CHANGE".enumerated() {
            let bob = sin(clock * 3 - Double(i) * 0.5) * 1.6
            screen.write(String(letter), 17 + i * 16, 7 + Int(bob.rounded()), size: 2, Game.brass)
        }
        let top = 90
        screen.box(0, top, Screen.width, 70, Hue.black, .veil(215))
        screen.box(0, top, Screen.width, 1, Hue.yellow)
        let count = Kind.allCases.count
        for i in 0...count {
            let x = Double(Screen.width / 2 + (i * 2 - count) * 11), chosen = i == choice
            let medal = i < count ? Kind(rawValue: i)!.medal(best[i]) : roundMedal(bestRound)
            coin(Point(x: x, y: Double(top + 12)), chosen ? 9 : 6, medal, turn: chosen ? shown * 3.5 : 0, screen)
        }
        screen.write("<", 24, top + 9, Hue.yellow)
        screen.write(">", Screen.width - 31, top + 9, Hue.yellow)
        let all = choice == count, name = all ? "THE ROUND" : kind.name
        screen.write(name, (Screen.width - Screen.wide(name, 2)) / 2, top + 26, size: 2, Game.brass)
        screen.centre(all ? "ALL FIVE, FIVE MINUTES" : kind.line, top + 44)
        let score = all ? bestRound : best[choice], medals = all ? Game.rounds : kind.medals
        if score == 0 {
            screen.centre(Int(clock * 1.6) % 4 == 0 ? "" : hasPad ? "PRESS A BUTTON" : "PRESS SPACE", top + 57, Hue.yellow)
        } else {
            screen.write("BEST \(score)", 12, top + 57, Hue.silver)
            let won = medals.filter { score >= $0 }.count
            let aim = won == 3 ? "GOLD" : "\(["BRONZE", "SILVER", "GOLD"][won]) \(medals[won])"
            screen.write(aim, Screen.width - 12 - Screen.wide(aim), top + 57, Hue.yellow)
        }
    }

    /// What a round has to add up to for each medal.
    private static let rounds = [200, 330, 500]
    private func roundMedal(_ points: Int) -> Int { Game.rounds.filter { points >= $0 }.count }

    private func result(_ screen: Screen) {
        screen.box(0, Screen.strip, Screen.width, 160, Hue.black, .veil(Int(min(1, shown * 3) * 185)))
        guard shown > 0.5 else { return big("TIME!", 62, Hue.red, screen) }
        screen.centre(kind.name, 24, Hue.silver)
        let counted = Int(Double(toy.score) * min(1, (shown - 0.5) / 0.5)), medal = kind.medal(toy.score)
        big("\(counted)", 40, Hue.white, screen)
        if shown > 1 {
            let spin = max(0, 1.6 - shown) * 14
            coin(Point(x: 120, y: 84), 13, medal, turn: spin, screen)
            screen.centre(newBest ? "YOUR BEST YET" : medal > 0 ? ["BRONZE", "SILVER", "GOLD"][medal - 1] : "BRONZE IS \(kind.medals[0])",
                          102, newBest ? (Int(clock * 6) % 2 == 0 ? Hue.yellow : Hue.white) : Hue.silver)
            if !newBest { screen.centre("BEST \(best[kind.rawValue])", 114, Hue.silver) }
        }
        guard shown > 0.9 else { return }
        let button = hasPad ? "A BUTTON" : "SPACE"
        if let round {
            screen.centre("ROUND SO FAR \(total(round))", 128, Hue.orange)
            screen.centre(round.count < Kind.allCases.count ? "NEXT: \(Kind(rawValue: round.count)!.name)" : "\(button) FOR THE TOTAL", 143, Hue.yellow)
        } else {
            screen.centre("\(button) TO PLAY AGAIN", 130, Hue.yellow)
            screen.centre(hasPad ? "SELECT FOR THE MENU" : "ESC FOR THE MENU", 144, Hue.silver)
        }
    }

    private func totals(_ screen: Screen) {
        guard let round else { return }
        screen.box(0, 0, Screen.width, Screen.height, Hue.black, .veil(215))
        screen.write("THE ROUND", (Screen.width - Screen.wide("THE ROUND", 2)) / 2, 8, size: 2, Game.brass)
        for (i, kind) in Kind.allCases.enumerated() where shown > Double(i) * 0.25 {
            let y = 32 + i * 14, points = "\(kind.points(round[i]))"
            coin(Point(x: 18, y: Double(y + 3)), 5, kind.medal(round[i]), turn: 0, screen)
            screen.write(kind.name, 32, y)
            screen.write("\(round[i])", 160 - Screen.wide("\(round[i])"), y, Hue.silver)
            screen.write(points, 226 - Screen.wide(points), y, Hue.yellow)
        }
        guard shown > 1.4 else { return }
        big("\(total(round))", 106, Hue.white, screen)
        coin(Point(x: 34, y: 116), 11, roundMedal(total(round)), turn: max(0, 2.2 - shown) * 12, screen)
        screen.centre(newBest ? "YOUR BEST ROUND YET" : "BEST ROUND \(bestRound)", 132, newBest ? Hue.yellow : Hue.silver)
        screen.centre(hasPad ? "SELECT FOR THE MENU" : "ESC FOR THE MENU", 146, Hue.silver)
    }
}

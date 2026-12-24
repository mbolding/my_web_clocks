// Toy — what the five games have in common: what the player is holding, the sixteen colours
// they are all drawn in, the sounds they can ask for, and the class each of them is. It uses
// only Foundation, as all of the game does but App, Cabinet, Pads, Sound and Icon.

import Foundation

extension Screen {
    static let width = 240, height = 160
    /// The strip along the top for the score and the time, which the games keep clear of.
    static let strip = 14
}

/// What the player is holding at this moment. One button is all any of the games need.
struct Held: Equatable {
    var x = 0, y = 0
    var button = false, start = false, back = false
}

/// The sixteen colours, close to those of an old handheld.
enum Hue {
    static let black: Ink = 0xFF1A1C2C, plum: Ink = 0xFF5D275D, red: Ink = 0xFFD8425A, orange: Ink = 0xFFEF7D57
    static let yellow: Ink = 0xFFFFCD75, lime: Ink = 0xFFA7F070, green: Ink = 0xFF38B764, teal: Ink = 0xFF257179
    static let navy: Ink = 0xFF29366F, blue: Ink = 0xFF3B5DC9, sky: Ink = 0xFF41A6F6, ice: Ink = 0xFF73EFF7
    static let white: Ink = 0xFFF4F4F4, silver: Ink = 0xFF94B0C2, slate: Ink = 0xFF566C86, coal: Ink = 0xFF333C57
    static let skin: Ink = 0xFFF2B48C, brown: Ink = 0xFF8F563B, bark: Ink = 0xFF5B3A36

    static let letters: [Character: Ink] = [
        "k": black, "p": plum, "r": red, "o": orange, "y": yellow, "l": lime, "g": green, "t": teal,
        "n": navy, "b": blue, "s": sky, "i": ice, "w": white, "e": silver, "d": slate, "c": coal,
        "f": skin, "m": brown, "M": bark,
    ]
}

extension Sprite {
    /// A picture written out as text, a letter to a pixel, each letter one of the colours.
    init(_ art: String) {
        let rows = art.split(separator: "\n").map(Array.init)
        let wide = rows.map(\.count).max() ?? 0
        self.init(width: wide, height: rows.count, pixels: rows.flatMap { row in
            (0..<wide).map { $0 < row.count ? Hue.letters[row[$0]] ?? 0 : 0 }
        })
    }

    /// The same shape all in one colour, for a shadow or an outline.
    func flat(_ ink: Ink) -> Sprite {
        Sprite(width: width, height: height, pixels: pixels.map { $0 >> 24 == 0 ? 0 : ink })
    }
}

extension Dice {
    mutating func pick(_ count: Int) -> Int { min(count - 1, Int(roll(0...Double(count)))) }
    mutating func chance(_ odds: Double) -> Bool { roll(0...1) < odds }
}

/// A number from 0 to 1 that belongs to a place, for scenery that is always the same there.
func grain(_ x: Int, _ y: Int = 0) -> Double {
    var z = UInt64(bitPattern: Int64(x &* 73_856_093 ^ y &* 19_349_663)) &+ 0x9E37_79B9_7F4A_7C15
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
}

/// Something heard, and perhaps felt.
enum Cue: Hashable {
    case tick, go, hurry, timeUp, best
    /// A bell, higher the longer a run of good things goes on, from 0 to 9.
    case chime(Int)
    case jump, land, crash, miss
    case hook, letGo, bounce
    case drop, place, topple
    case stop, room
    case dig, scrape, boom, bonk

    /// How the pad shakes for it: how strongly, how sharply and for how long.
    var shake: (Float, Float, Double)? {
        switch self {
        case .go: return (0.5, 0.6, 0.1)
        case .timeUp: return (0.8, 0.3, 0.4)
        case .chime(let step): return (0.2 + Float(step) * 0.03, 0.8, 0.05)
        case .land: return (0.4, 0.4, 0.08)
        case .crash: return (1, 0.4, 0.45)
        case .hook: return (0.45, 0.8, 0.06)
        case .bounce: return (0.8, 0.2, 0.2)
        case .place: return (0.5, 0.6, 0.07)
        case .topple: return (1, 0.2, 0.6)
        case .stop: return (0.3, 0.9, 0.04)
        case .room: return (0.5, 0.7, 0.2)
        case .scrape: return (0.25, 0.5, 0.06)
        case .boom: return (1, 0.3, 0.35)
        case .bonk: return (0.9, 0.6, 0.3)
        default: return nil
        }
    }
}

/// A speck flying off something, and a word that floats up from where points were scored.
struct Speck { var at: Point, going: Point, ink: Ink, life: Double, heavy: Double }
struct Shout { var text: String, at: Point, ink: Ink, age = 0.0 }

/// One of the games. Each has a minute, which never ends early: whatever goes wrong only costs
/// time. It moves in steps of a fixed length, so that a game goes the same way on any Mac.
class Toy {
    static let step = 1.0 / 120, minute = 60.0

    var dice: Dice
    var score = 0
    /// How long this one has been going.
    private(set) var time = 0.0
    /// What was heard in the steps since the list was last emptied.
    var cues: [Cue] = []
    var specks: [Speck] = []
    var shouts: [Shout] = []
    var shake = 0.0
    /// Whether the button went down in this step.
    private(set) var pressed = false
    private var was = Held()

    /// `seed` lays out the course, so the same seed is the same course.
    init(seed: UInt64) { dice = Dice(state: seed) }

    final func update(_ held: Held) {
        pressed = held.button && !was.button
        time += Toy.step
        move(held)
        was = held
        for i in specks.indices {
            specks[i].at += specks[i].going * Toy.step
            specks[i].going.y += specks[i].heavy * Toy.step
            specks[i].life -= Toy.step
        }
        specks.removeAll { $0.life <= 0 }
        for i in shouts.indices { shouts[i].age += Toy.step }
        shouts.removeAll { $0.age > 0.9 }
        shake = max(0, shake - Toy.step * 16)
    }

    // What each game says for itself.

    func move(_ held: Held) {}
    /// Draws all of the picture but the strip along the top.
    func draw(on screen: Screen) {}
    /// What a fair player would hold now, for the demonstration behind the menu and for
    /// checking the medals.
    func bot() -> Held { Held() }
    /// Something for the middle of the strip.
    var note: String { "" }

    // What they can use.

    func burst(_ at: Point, _ count: Int, _ speed: Double, _ inks: [Ink], life: Double = 0.6, heavy: Double = 200) {
        for _ in 0..<count where specks.count < 300 {
            specks.append(Speck(at: at, going: Point(angle: .random(in: 0..<2 * .pi), speed * .random(in: 0.2...1)),
                                ink: inks.randomElement()!, life: life * .random(in: 0.5...1), heavy: heavy))
        }
    }

    func shout(_ text: String, _ at: Point, _ ink: Ink = Hue.yellow) {
        shouts.append(Shout(text: text, at: at, ink: ink))
    }

    /// Draws the specks and the shouts, with `corner` the place at the picture's top left.
    func trimmings(_ corner: Point, on screen: Screen) {
        for speck in specks {
            let p = speck.at - corner, size = speck.life > 0.25 ? 2 : 1
            screen.box(Int(p.x.rounded()), Int(p.y.rounded()), size, size, speck.ink)
        }
        for shout in shouts {
            let p = shout.at - corner, wide = Screen.wide(shout.text)
            let x = max(2, min(Screen.width - wide - 2, Int(p.x) - wide / 2))
            screen.write(shout.text, x, max(Screen.strip + 2, Int(p.y - 26 * (1 - pow(1 - shout.age / 0.9, 2)))), shout.ink)
        }
    }
}

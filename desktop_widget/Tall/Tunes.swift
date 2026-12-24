// Tunes — the music and the sounds, as the notes for Shared/Pixels/Synth.swift to play: marches,
// for something heavy walking, one for the title and one for each field. It uses only Foundation;
// Sound.swift does the playing.

import Foundation

extension Tune {
    static let title = Tune(
        tempo: 100,
        chords: [["C2", "D#", "G"], ["C2", "D#", "G"], ["G#2", "C", "D#"], ["A#2", "D", "F"],
                 ["C2", "D#", "G"], ["F2", "G#", "C"], ["G#2", "C", "D#"], ["G2", "B", "D"]],
        lead: """
        C5 - - - G4 - C5 - D#5 - - D5 C5 - - - C5 - D#5 - G#5 - - G5 F5 - D5 - A#4 - - -
        C5 - - - G5 - - F#5 F5 - - D#5 C5 - - - D#5 - F5 - G5 - G#5 - G5 - - - D5 - B4 -
        """,
        bass: "x...x...x.x.x...", kick: "x.......x.x.....", snare: "....x.......x..x", hat: "x...x...x...x.x.")

    static let fields = [
        Tune(tempo: 108,
             chords: [["A2", "C#", "E"], ["A2", "C#", "E"], ["D3", "F#", "A"], ["A2", "C#", "E"],
                      ["F#2", "A", "C#"], ["D3", "F#", "A"], ["B2", "D", "F#"], ["E2", "G#", "B"]],
             lead: """
             E5 - - C#5 A4 - - - B4 - C#5 - E5 - - - F#5 - - E5 D5 - F#5 - E5 - C#5 - A4 - - -
             C#5 - - A4 F#4 - A4 - F#5 - - E5 D5 - - - D5 - C#5 - B4 - D5 - E5 - G#5 - B5 - - .
             """,
             bass: "x...o...x...o...", kick: "x.......x.......", snare: "....x.......x.x.", hat: "x.x.x.x.x.x.x.x."),
        Tune(tempo: 112,
             chords: [["D2", "F", "A"], ["C3", "E", "G"], ["A#2", "D", "F"], ["A2", "C#", "E"],
                      ["D2", "F", "A"], ["G2", "A#", "D"], ["A#2", "D", "F"], ["A2", "C#", "E"]],
             lead: """
             D5 - A4 - D5 E5 F5 - E5 - C5 - G4 - - - D5 - A#4 - D5 E5 F5 - E5 - - - C#5 - A4 -
             F5 - D5 - F5 G5 A5 - A#5 - A5 G5 D5 - - - F5 - E5 D5 A#4 - D5 - C#5 - E5 - A5 - - .
             """,
             bass: "x..x....x..x..o.", kick: "x.....x.x.......", snare: "....x.......x...", hat: "x.xxx.x.x.xxx.x."),
        Tune(tempo: 122,
             chords: [["E2", "G", "B"], ["E2", "G", "B"], ["C3", "E", "G"], ["D3", "F#", "A"],
                      ["E2", "G", "B"], ["A2", "C", "E"], ["C3", "E", "G"], ["B2", "D#", "F#"]],
             lead: """
             E5 . E5 G5 - F#5 E5 - B4 - - . B4 D5 E5 - G5 . G5 E5 - D5 C5 - D5 - - - F#5 - A5 -
             B5 . B5 A5 - G5 E5 - C6 - B5 A5 E5 - - - G5 - E5 - C5 - E5 - D#5 - - - F#5 - B4 .
             """,
             bass: "x.x.o.x.x.x.o.xo", kick: "x...x...x...x...", snare: "....x.......x..x", hat: "..x...x...x...x."),
        Tune(tempo: 94,
             chords: [["F#2", "A", "C#"], ["D3", "F#", "A"], ["A2", "C#", "E"], ["E2", "G#", "B"],
                      ["F#2", "A", "C#"], ["B2", "D", "F#"], ["D3", "F#", "A"], ["C#3", "F", "G#"]],
             lead: """
             C#5 - - - F#5 - - - A5 - - G#5 F#5 - - - E5 - - - C#5 - - - B4 - - - G#4 - . .
             A4 - - - C#5 - F#5 - D5 - - - B4 - - - A5 - - F#5 D5 - - - C#5 - - - F5 - G#5 -
             """,
             bass: "x.......x...x...", kick: "x.......x.......", snare: "............x...", hat: "x...x.x.x...x.x."),
        Tune(tempo: 126,
             chords: [["C2", "D#", "G"], ["C#3", "F", "G#"], ["C2", "D#", "G"], ["A#2", "D", "F"],
                      ["G#2", "C", "D#"], ["F2", "G#", "C"], ["C#3", "F", "G#"], ["G2", "B", "D"]],
             lead: """
             G5 . G5 - D#5 - C5 - G#5 . G#5 - F5 - C#5 - G5 . G5 - D#5 - C5 - A#4 - D5 - F5 - - .
             C6 - A#5 G#5 D#5 - G#5 - C6 - G#5 - F5 - C5 - C#5 - F5 - G#5 - C#6 - B5 - - - G5 - D5 -
             """,
             bass: "x.xxx.xxx.xxo.xo", kick: "x...x...x...x.x.", snare: "....x..x....x...", hat: "x.xxx.xxx.xxx.xx"),
        // A slow tread, for something very big on its way.
        Tune(tempo: 104,
             chords: [["D2", "F", "A"], ["D2", "F", "A"], ["D#2", "G", "A#"], ["D2", "F", "A"],
                      ["A#2", "D", "F"], ["G2", "A#", "D"], ["D#2", "G", "A#"], ["A2", "C#", "E"]],
             lead: """
             D4 - - - D4 - F4 - A4 - - - G#4 - A4 - A#4 - - - G4 - D#4 - A4 - - - F4 - D4 -
             D5 - - - F5 - D5 - A#4 - - - D5 - G5 - D#5 - - - A#4 - G4 - A4 - C#5 - E5 - - .
             """,
             bass: "x.x.x.x.x.x.o.o.", kick: "x..x..x.x..x..x.", snare: "....x.......x.xx", hat: "x...x...x...x..."),
    ]
}

/// The sounds that go on and on, half a second each, made to meet at the ends.
enum Hum: CaseIterable {
    case walker, tank, whir

    func play() -> [Float] {
        switch self {
        case .tank: return Hum.engine()
        case .walker: return Hum.chord([(28, 1), (42, 0.7), (56, 0.35), (113, 0.18)], flutter: 6, 0.5)
        case .whir: return Hum.chord([(210, 0.5), (317, 0.25), (421, 0.2)], flutter: 24, 0.45)
        }
    }

    /// Whole numbers of waves added up, so that the end joins the beginning, with a flutter in them.
    private static func chord(_ parts: [(waves: Double, loud: Double)], flutter: Double, _ volume: Double) -> [Float] {
        (0..<22050).map { i in
            let t = Double(i) / 22050 * 2 * .pi
            var v = 0.0
            for part in parts { v += sin(part.waves * t) * part.loud }
            return Float(tanh(v * (0.8 + 0.2 * sin(flutter * t))) * volume)
        }
    }

    /// A tank's engine, sixteen strokes to the half second.
    private static func engine() -> [Float] {
        var dice = Dice(state: 6), hiss = 0.0
        let count = 22050, noise = (0..<count).map { _ in dice.roll(-1...1) }
        // Run in, so that the end of the noise meets its beginning.
        for v in noise.suffix(500) { hiss += (v - hiss) * 0.05 }
        var out: [Float] = []
        for i in 0..<count {
            let t = Double(i) / Double(count)
            // Sixteen strokes, no two alike, each a thump that dies away.
            let stroke = t * 16, k = Int(stroke), part = stroke - Double(k)
            let loud: Double = [1, 0.7, 0.86, 0.62][k % 4]
            hiss += (noise[i] - hiss) * 0.05
            let ends = min(1, part * 20) * min(1, (1 - part) * 12)
            let thump = sin(3 * .pi * part) * exp(-part * 3.2) * ends * loud
            let rattle = hiss * 0.9 * (0.4 + 0.6 * exp(-part * 4)), drone = 0.22 * sin(2 * .pi * t * 48)
            out.append(Float(tanh((thump + rattle + drone) * 1.3) * 0.6))
        }
        return out
    }
}

/// The short sounds, each some notes sliding from one pitch to another, part of them noise.
enum Noise: Hashable, CaseIterable {
    case gun, lance, rockets, repeater, theirs, theirLance, loaded, step, landed, jet, struck, lamed, killed, big, squashed
    case hurt, stripped, dug, tap, whizz, crack, collapsed, aimed, incoming, locked, hot, shutDown, restarted, coolant, smoke
    case crate, group, cleared, lost, tick, scatter, thump, blocked, shield, charge, mended, bought, torn

    init?(_ event: Event) {
        switch event {
        case .fired(let arm, _): self = arm == .repeater ? .repeater : arm == .lance ? .lance : arm == .rockets ? .rockets : arm == .scatter ? .scatter : arm == .mortar ? .thump : .gun
        case .enemyFired(_, let arm): self = arm == .lance ? .theirLance : arm == .repeater ? .repeater : arm == .scatter ? .scatter : .theirs
        case .loaded: self = .loaded
        case .step: self = .step
        case .landed: self = .landed
        case .jet: self = .jet
        case .struck: self = .struck
        case .lamed: self = .lamed
        case .killed(_, let kind, _): self = kind.scale > 1 || kind == .giant ? .big : .killed
        case .squashed: self = .squashed
        case .hurt: self = .hurt
        case .stripped: self = .stripped
        case .dug(_, let r): self = r > 1.05 ? .dug : .tap
        case .whizz: self = .whizz
        case .felled: self = .crack
        case .collapsed: self = .collapsed
        case .aimed: self = .aimed
        case .incoming: self = .incoming
        case .locked: self = .locked
        case .hot: self = .hot
        case .shutDown: self = .shutDown
        case .restarted: self = .restarted
        case .coolant: self = .coolant
        case .smoke: self = .smoke
        case .crate: self = .crate
        case .group: self = .group
        case .cleared: self = .cleared
        case .lost: self = .lost
        case .blocked: self = .blocked
        case .shield: self = .shield
        case .charge, .boost: self = .charge
        case .mended: self = .mended
        case .torn: self = .torn
        case .halted: self = .shutDown
        case .bared: self = .locked
        case .fallen: self = .big
        }
    }

    func play() -> [Float] {
        let slides: [Slides.Slide], volume: Double
        switch self {
        case .gun: (slides, volume) = ([(900, 120, 0.05, 0.85), (130, 34, 0.55, 0.8)], 1)
        case .lance: (slides, volume) = ([(2600, 700, 0.10, 0.15), (700, 180, 0.28, 0.35)], 0.55)
        case .rockets: (slides, volume) = ([(300, 1500, 0.12, 0.9), (1500, 500, 0.5, 0.92)], 0.7)
        case .repeater: (slides, volume) = ([(700, 130, 0.07, 0.75)], 0.34)
        case .theirs: (slides, volume) = ([(420, 90, 0.06, 0.8), (90, 40, 0.4, 0.85)], 0.5)
        case .theirLance: (slides, volume) = ([(1700, 400, 0.10, 0.2), (400, 140, 0.25, 0.4)], 0.4)
        case .loaded: (slides, volume) = ([(300, 200, 0.05, 0.6), (900, 500, 0.03, 0.4), (240, 120, 0.08, 0.5)], 0.32)
        case .step: (slides, volume) = ([(110, 38, 0.13, 0.55), (420, 260, 0.05, 0.7)], 0.5)
        case .landed: (slides, volume) = ([(160, 30, 0.4, 0.8)], 0.95)
        case .jet: (slides, volume) = ([(400, 1300, 0.15, 0.95), (1300, 700, 0.6, 0.97)], 0.5)
        case .struck: (slides, volume) = ([(1200, 300, 0.05, 0.6), (240, 60, 0.3, 0.75)], 0.6)
        case .lamed: (slides, volume) = ([(1400, 200, 0.12, 0.5), (300, 50, 0.5, 0.7)], 0.8)
        case .killed: (slides, volume) = ([(700, 120, 0.08, 0.7), (170, 30, 1.0, 0.9)], 1)
        case .big: (slides, volume) = ([(500, 60, 0.4, 0.8), (260, 50, 0.5, 0.85), (140, 24, 1.8, 0.92)], 1)
        case .squashed: (slides, volume) = ([(900, 90, 0.18, 0.7), (200, 40, 0.3, 0.8)], 0.95)
        case .hurt: (slides, volume) = ([(1500, 240, 0.05, 0.5), (200, 46, 0.4, 0.6)], 0.85)
        case .stripped: (slides, volume) = ([(2200, 900, 0.08, 0.3), (1100, 200, 0.3, 0.5)], 0.8)
        case .dug: (slides, volume) = ([(200, 36, 0.4, 0.92)], 0.55)
        case .tap: (slides, volume) = ([(500, 160, 0.06, 0.9)], 0.16)
        case .whizz: (slides, volume) = ([(1500, 380, 0.22, 0.75)], 0.4)
        case .crack: (slides, volume) = ([(900, 300, 0.03, 0.8), (500, 160, 0.10, 0.85)], 0.3)
        case .collapsed: (slides, volume) = ([(500, 160, 0.3, 0.95), (220, 40, 1.1, 0.95)], 0.85)
        case .aimed: (slides, volume) = ([(1320, 1320, 0.05, 0), (0, 0, 0.04, 0), (1320, 1320, 0.05, 0)], 0.22)
        case .incoming: (slides, volume) = ((0..<4).flatMap { _ in [(988.0, 988.0, 0.06, 0.0), (740, 740, 0.06, 0)] }, 0.26)
        case .locked: (slides, volume) = ([(1760, 1760, 0.16, 0)], 0.2)
        case .hot: (slides, volume) = ((0..<2).flatMap { _ in [(622.0, 622.0, 0.12, 0.0), (0, 0, 0.05, 0)] }, 0.35)
        case .shutDown: (slides, volume) = ([(520, 40, 1.1, 0.15)], 0.6)
        case .restarted: (slides, volume) = ([(60, 440, 0.5, 0.15), (880, 880, 0.08, 0)], 0.4)
        case .coolant: (slides, volume) = ([(3000, 1200, 0.6, 0.98)], 0.4)
        case .smoke: (slides, volume) = ([(200, 90, 0.08, 0.7), (1600, 500, 0.7, 0.98)], 0.45)
        case .crate: (slides, volume) = ([(523, 523, 0.06, 0), (659, 659, 0.06, 0), (784, 784, 0.06, 0), (1047, 1047, 0.18, 0)], 0.4)
        case .group: (slides, volume) = ([(294, 294, 0.14, 0), (0, 0, 0.03, 0), (294, 294, 0.07, 0), (392, 392, 0.3, 0)], 0.4)
        case .cleared: (slides, volume) = ([392, 523, 622, 784, 622, 784, 1047].map { ($0, $0, $0 == 1047 ? 0.5 : 0.12, 0) }, 0.45)
        case .lost: (slides, volume) = ([(600, 70, 0.3, 0.8), (110, 24, 1.4, 0.9)], 1)
        case .scatter: (slides, volume) = ([(1100, 160, 0.05, 0.92), (300, 70, 0.22, 0.88)], 0.8)
        case .thump: (slides, volume) = ([(260, 60, 0.10, 0.6), (90, 34, 0.45, 0.6)], 1)
        case .blocked: (slides, volume) = ([(2400, 1500, 0.04, 0.2), (1500, 1100, 0.14, 0.1)], 0.35)
        case .shield: (slides, volume) = ([(220, 880, 0.25, 0.1), (880, 700, 0.35, 0.05)], 0.45)
        case .charge: (slides, volume) = ([(90, 420, 0.4, 0.6), (420, 260, 0.4, 0.75)], 0.7)
        case .mended: (slides, volume) = ((0..<3).flatMap { _ in [(1800.0, 900.0, 0.04, 0.5), (0, 0, 0.07, 0)] } + [(660, 660, 0.12, 0), (880, 880, 0.2, 0)], 0.4)
        case .bought: (slides, volume) = ([(1500, 400, 0.05, 0.6), (0, 0, 0.05, 0), (587, 587, 0.07, 0), (880, 880, 0.18, 0)], 0.45)
        case .torn: (slides, volume) = ([(1600, 260, 0.10, 0.5), (420, 70, 0.35, 0.75), (120, 28, 0.9, 0.9)], 1)
        case .tick: (slides, volume) = ([(880, 880, 0.03, 0)], 0.25)
        }
        return Slides.play(slides, volume)
    }
}

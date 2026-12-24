// Tunes — the music and the sounds, as the notes for Shared/Pixels/Synth.swift to play: a tune
// for the menu and one for each game. It uses only Foundation; Sound.swift does the playing.

import Foundation

extension Tune {
    static let title = Tune(
        tempo: 116,
        chords: [["C3", "E", "G"], ["A2", "C", "E"], ["F2", "A", "C"], ["G2", "B", "D"],
                 ["C3", "E", "G"], ["A2", "C", "E"], ["D3", "F", "A"], ["G2", "B", "D"]],
        lead: """
        G5 . E5 G5 - . C6 - A5 . E5 A5 - - . . F5 . A5 C6 - A5 F5 - G5 - B5 - D6 - . .
        E6 . C6 G5 - . C6 - E6 . C6 A5 - - . . F5 A5 D6 - C6 - A5 - B5 - G5 A5 B5 - . .
        """,
        bass: "x..x..o.x..x..o.", kick: "x.....x.x.......", snare: "....x.......x...", hat: "x.x.x.x.x.x.x.x.")

    static func of(_ kind: Kind) -> Tune {
        switch kind {
        case .slope: return Tune(
            tempo: 152,
            chords: [["D3", "F#", "A"], ["A2", "C#", "E"], ["B2", "D", "F#"], ["G2", "B", "D"],
                     ["D3", "F#", "A"], ["A2", "C#", "E"], ["G2", "B", "D"], ["A2", "C#", "E"]],
            lead: """
            D5 - F#5 A5 - F#5 A5 D6 C#6 - A5 E5 - - A5 - B5 - D6 B5 - F#5 B5 D6 B5 - G5 D5 - - . .
            F#5 - A5 D6 - A5 D6 F#6 E6 - C#6 A5 - - C#6 - D6 B5 G5 B5 D6 - B5 - C#6 - E6 - A5 - . .
            """,
            bass: "x.o.x.o.x.o.x.o.", kick: "x...x...x...x...", snare: "....x.......x.x.", hat: "..x...x...x...x.")
        case .lamps: return Tune(
            tempo: 120,
            chords: [["A2", "C", "E"], ["D3", "F", "A"], ["E2", "G#", "B"], ["A2", "C", "E"],
                     ["F2", "A", "C"], ["C3", "E", "G"], ["B2", "D", "F"], ["E2", "G#", "B"]],
            lead: """
            A5 - - E5 A5 - C6 - B5 - A5 F5 - - D5 - E5 - G#5 B5 - D6 B5 G#5 A5 - - - E5 - . .
            F5 - - A5 C6 - F6 - E6 - C6 G5 - - E5 - D5 - F5 B5 - A5 F5 D5 E5 - G#5 - B5 - . .
            """,
            bass: "x.....x.o.....x.", kick: "x.........x.....", snare: "....x.......x..x", hat: "x..xx..xx..xx..x")
        case .tower: return Tune(
            tempo: 104,
            chords: [["F2", "A", "C"], ["F2", "A", "C"], ["A#2", "D", "F"], ["C3", "E", "G"],
                     ["D3", "F", "A"], ["D3", "F", "A"], ["G2", "A#", "D"], ["C3", "E", "G"]],
            lead: """
            C5 . F5 . A5 . . C6 A5 . F5 . C5 - . . D5 . F5 . A#5 . . D6 C6 . G5 . E5 - . .
            D5 . F5 . A5 . . D6 C6 . A5 . F5 - . . A#5 . G5 . D5 . . G5 E5 . G5 . C6 - . .
            """,
            bass: "x..xx...o..xx.o.", kick: "x..x....x..x....", snare: "....x.......x...", hat: "x.xxx.xxx.xxx.xx")
        case .rooms: return Tune(
            tempo: 98,
            chords: [["G2", "B", "D"], ["E2", "G", "B"], ["C3", "E", "G"], ["D3", "F#", "A"],
                     ["G2", "B", "D"], ["B2", "D", "F#"], ["C3", "E", "G"], ["D3", "F#", "A"]],
            lead: """
            B4 - D5 - G5 - - D5 E5 - - B4 G4 - - . C5 - E5 - G5 - A5 G5 F#5 - - D5 A4 - - .
            B4 - D5 - G5 - - B5 A5 - - F#5 D5 - - . E5 - G5 - C6 - B5 G5 A5 - F#5 - D5 - - .
            """,
            bass: "x.....x.x.......", kick: "x.......x.......", snare: "....x.......x...", hat: "..x...x...x...x.")
        case .shaft: return Tune(
            tempo: 136,
            chords: [["E2", "G", "B"], ["E2", "G", "B"], ["C3", "E", "G"], ["D3", "F#", "A"],
                     ["E2", "G", "B"], ["G2", "B", "D"], ["A2", "C", "E"], ["B2", "D#", "F#"]],
            lead: """
            E5 . B4 . E5 G5 - . F#5 . E5 . B4 - . . G5 . E5 . C5 E5 - . F#5 . D5 . A4 - . .
            E5 . G5 . B5 E6 - . D6 . B5 . G5 - . . C6 . A5 . E5 A5 - . B5 . F#5 . D#5 - . .
            """,
            bass: "x.xxo.xxx.xxo.xo", kick: "x...x...x...x...", snare: "....x.......x...", hat: "..x...x...x...xx")
        }
    }
}

extension Cue: CaseIterable {
    static let allCases: [Cue] = [.tick, .go, .hurry, .timeUp, .best, .jump, .land, .crash, .miss, .hook, .letGo, .bounce,
                                  .drop, .place, .topple, .stop, .room, .dig, .scrape, .boom, .bonk] + (0...9).map { .chime($0) }

    func play() -> [Float] {
        let slides: [Slides.Slide], volume: Double
        switch self {
        case .tick: (slides, volume) = ([(880, 880, 0.03, 0)], 0.25)
        case .go: (slides, volume) = ([(784, 784, 0.07, 0), (1175, 1175, 0.2, 0)], 0.45)
        case .hurry: (slides, volume) = ([(988, 988, 0.05, 0)], 0.4)
        case .timeUp: (slides, volume) = ([(880, 860, 0.12, 0.1), (880, 860, 0.12, 0.1), (660, 440, 0.5, 0.1)], 0.55)
        case .best: (slides, volume) = ([523, 659, 784, 1047, 784, 1047, 1319].map { ($0, $0, $0 == 1319 ? 0.5 : 0.09, 0) }, 0.4)
        case .chime(let step):
            // Up a major scale, a step for each good thing in a row.
            let pitch = Tune.pitch(76 + [0, 2, 4, 5, 7, 9, 11, 12, 14, 16][min(9, step)])
            (slides, volume) = ([(pitch, pitch, 0.05, 0), (pitch * 1.5, pitch * 1.5, 0.16, 0)], 0.35)
        case .jump: (slides, volume) = ([(300, 760, 0.14, 0.15)], 0.3)
        case .land: (slides, volume) = ([(260, 90, 0.1, 0.8)], 0.4)
        case .crash: (slides, volume) = ([(500, 160, 0.12, 0.8), (220, 60, 0.4, 0.85)], 0.8)
        case .miss: (slides, volume) = ([(330, 220, 0.16, 0.1)], 0.3)
        case .hook: (slides, volume) = ([(1500, 700, 0.04, 0.4), (420, 420, 0.05, 0)], 0.3)
        case .letGo: (slides, volume) = ([(420, 980, 0.12, 0.35)], 0.22)
        case .bounce: (slides, volume) = ([(200, 70, 0.1, 0.6), (140, 340, 0.16, 0.2)], 0.6)
        case .drop: (slides, volume) = ([(700, 480, 0.06, 0.1)], 0.22)
        case .place: (slides, volume) = ([(210, 80, 0.12, 0.6)], 0.6)
        case .topple: (slides, volume) = ([(300, 120, 0.15, 0.8), (200, 60, 0.2, 0.85), (120, 35, 0.5, 0.9)], 0.9)
        case .stop: (slides, volume) = ([(520, 260, 0.06, 0.35)], 0.3)
        case .room: (slides, volume) = ([(659, 659, 0.07, 0), (784, 784, 0.07, 0), (988, 988, 0.07, 0), (1319, 1319, 0.2, 0)], 0.4)
        case .dig: (slides, volume) = ([(420, 200, 0.05, 0.85)], 0.3)
        case .scrape: (slides, volume) = ([(300, 420, 0.07, 0.8), (380, 180, 0.08, 0.8)], 0.35)
        case .boom: (slides, volume) = ([(420, 90, 0.12, 0.85), (140, 30, 0.7, 0.92)], 1)
        case .bonk: (slides, volume) = ([(620, 180, 0.09, 0.2), (240, 120, 0.25, 0.3)], 0.6)
        }
        return Slides.play(slides, volume)
    }
}

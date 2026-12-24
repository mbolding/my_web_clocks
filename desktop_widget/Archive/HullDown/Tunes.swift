// Tunes — the music and the sounds, as the notes for Shared/Pixels/Synth.swift to play: a tune
// for the title and one for each field. It uses only Foundation; Sound.swift does the playing.

import Foundation

extension Tune {
    static let title = Tune(
        tempo: 96,
        chords: [["D2", "F", "A"], ["A#2", "D", "F"], ["F2", "A", "C"], ["C3", "E", "G"],
                 ["D2", "F", "A"], ["A#2", "D", "F"], ["G2", "A#", "D"], ["A2", "C#", "E"]],
        lead: """
        D5 - - A4 D5 - F5 - F5 - E5 D5 A#4 - - - C5 - - A4 C5 - F5 - G5 - F5 E5 C5 - - -
        A5 - - F5 A5 - D6 - D6 - C6 A#5 F5 - - - A#5 - A5 G5 D5 - G5 - A5 - - G5 E5 - C#5 -
        """,
        bass: "x..x..x.x..x..o.", kick: "x.....x.x.....x.", snare: "....x.......x.xx", hat: "x.x.x.x.x.x.x.x.")

    static let fields = [
        Tune(tempo: 104,
             chords: [["E2", "G#", "B"], ["E2", "G#", "B"], ["F2", "A", "C"], ["F2", "A", "C"],
                      ["E2", "G#", "B"], ["D3", "F", "A"], ["F2", "A", "C"], ["E2", "G#", "B"]],
             lead: """
             B4 - - C5 B4 - G#4 - E5 - - - D5 C5 B4 - C5 - - D5 C5 - A4 - F5 - - - E5 D5 C5 -
             E5 - F5 E5 G#5 - F5 E5 F5 - E5 D5 A4 - - - C5 - D5 E5 F5 - E5 D5 E5 - - - - - . .
             """,
             bass: "x..x..x...x.x...", kick: "x..x....x.x.....", snare: "....x..x....x...", hat: "x.xxx.x.x.xxx.x."),
        Tune(tempo: 118,
             chords: [["G2", "B", "D"], ["C3", "E", "G"], ["G2", "B", "D"], ["D3", "F#", "A"],
                      ["E2", "G", "B"], ["C3", "E", "G"], ["D3", "F#", "A"], ["G2", "B", "D"]],
             lead: """
             D5 - B4 D5 G5 - - - E5 - G5 E5 C5 - - - B4 - D5 G5 B5 - A5 G5 A5 - - F#5 D5 - - -
             G5 - E5 G5 B5 - - - C6 - B5 A5 G5 - E5 - F#5 - A5 D6 C6 - B5 A5 G5 - - - - - . .
             """,
             bass: "x...o...x...o.x.", kick: "x.......x.......", snare: "..xx..x...xx.xxx", hat: "x...x...x...x..."),
        Tune(tempo: 110,
             chords: [["A2", "C", "E"], ["G2", "B", "D"], ["F2", "A", "C"], ["E2", "G#", "B"],
                      ["A2", "C", "E"], ["C3", "E", "G"], ["F2", "A", "C"], ["E2", "G#", "B"]],
             lead: """
             A4 - - E5 - - D5 C5 B4 - - D5 - - - . A4 - - C5 - - B4 A4 G#4 - - B4 - - - .
             A5 - - E5 - - G5 F5 E5 - - G5 - - - . F5 - E5 D5 C5 - D5 F5 E5 - - - G#4 - B4 -
             """,
             bass: "x..xx..xx..xx.x.", kick: "x..x..x.x..x..x.", snare: "....x.......x...", hat: "..x...x...x...xx"),
        Tune(tempo: 92,
             chords: [["B2", "D", "F#"], ["G2", "B", "D"], ["D3", "F#", "A"], ["A2", "C#", "E"],
                      ["B2", "D", "F#"], ["G2", "B", "D"], ["E2", "G", "B"], ["F#2", "A#", "C#"]],
             lead: """
             F#5 - - - - - D5 - B4 - - - - - . . A4 - D5 - F#5 - A5 - E5 - - - - - . .
             B5 - - - - - F#5 - G5 - - - D5 - - - E5 - G5 - B5 - G5 - F#5 - - - A#4 - C#5 -
             """,
             bass: "x.....x.x.......", kick: "x.......x.x.....", snare: "............x...", hat: "x.x.x.x.x.x.x.x."),
        Tune(tempo: 128,
             chords: [["C3", "D#", "G"], ["C3", "D#", "G"], ["G#2", "C", "D#"], ["G2", "B", "D"],
                      ["C3", "D#", "G"], ["A#2", "D", "F"], ["G#2", "C", "D#"], ["G2", "B", "D"]],
             lead: """
             C5 . C5 C5 . D#5 . G5 F#5 - G5 - D#5 - C5 - C5 . C5 C5 . D#5 . G#5 G5 - - F5 D5 - B4 -
             C6 . C6 C6 . G5 . D#5 F5 - A#5 - D6 - A#5 - C6 - G#5 - D#5 - G#5 - G5 - - - B5 - D6 -
             """,
             bass: "x.xxx.xxx.xxx.xo", kick: "x...x...x...x...", snare: "....x..x....x.x.", hat: "x.x.x.x.x.x.x.xx"),
    ]

    /// Half a second of a tank's engine, for each tread to play faster or slower, round and round.
    static func engine() -> [Float] {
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
    case gun, theirs, loaded, bounced, struck, killed, big, hurt, dug, whizz, crack, aimed, crate, group, cleared, lost, tick

    init?(_ event: Event) {
        switch event {
        case .fired: self = .gun
        case .enemyFired: self = .theirs
        case .loaded: self = .loaded
        case .bounced: self = .bounced
        case .struck: self = .struck
        case .killed(_, let make, _): self = make == .landship ? .big : .killed
        case .hurt: self = .hurt
        case .dug: self = .dug
        case .whizz: self = .whizz
        case .felled: self = .crack
        case .aimed: self = .aimed
        case .crate: self = .crate
        case .group: self = .group
        case .cleared: self = .cleared
        case .lost: self = .lost
        }
    }

    func play() -> [Float] {
        let slides: [Slides.Slide], volume: Double
        switch self {
        case .gun: (slides, volume) = ([(900, 120, 0.05, 0.85), (130, 34, 0.55, 0.8)], 1)
        case .theirs: (slides, volume) = ([(420, 90, 0.06, 0.8), (90, 40, 0.4, 0.85)], 0.5)
        case .loaded: (slides, volume) = ([(300, 200, 0.05, 0.6), (900, 500, 0.03, 0.4), (240, 120, 0.08, 0.5)], 0.4)
        case .bounced: (slides, volume) = ([(1900, 1500, 0.06, 0.2), (1450, 1380, 0.35, 0.05)], 0.4)
        case .struck: (slides, volume) = ([(1200, 300, 0.05, 0.6), (240, 60, 0.35, 0.75)], 0.75)
        case .killed: (slides, volume) = ([(700, 120, 0.08, 0.7), (170, 30, 1.0, 0.9)], 1)
        case .big: (slides, volume) = ([(500, 60, 0.4, 0.8), (260, 50, 0.5, 0.85), (140, 24, 1.8, 0.92)], 1)
        case .hurt: (slides, volume) = ([(1500, 240, 0.05, 0.5), (200, 46, 0.45, 0.6)], 0.95)
        case .dug: (slides, volume) = ([(200, 36, 0.4, 0.92)], 0.6)
        case .whizz: (slides, volume) = ([(1500, 380, 0.22, 0.75)], 0.4)
        case .crack: (slides, volume) = ([(900, 300, 0.03, 0.8), (500, 160, 0.10, 0.85)], 0.35)
        case .aimed: (slides, volume) = ([(1320, 1320, 0.05, 0), (0, 0, 0.04, 0), (1320, 1320, 0.05, 0)], 0.22)
        case .crate: (slides, volume) = ([(523, 523, 0.06, 0), (659, 659, 0.06, 0), (784, 784, 0.06, 0), (1047, 1047, 0.18, 0)], 0.4)
        case .group: (slides, volume) = ([(330, 330, 0.14, 0), (0, 0, 0.03, 0), (330, 330, 0.07, 0), (440, 440, 0.3, 0)], 0.4)
        case .cleared: (slides, volume) = ([392, 523, 659, 784, 659, 784, 1047].map { ($0, $0, $0 == 1047 ? 0.5 : 0.12, 0) }, 0.45)
        case .lost: (slides, volume) = ([(600, 70, 0.3, 0.8), (110, 24, 1.4, 0.9)], 1)
        case .tick: (slides, volume) = ([(880, 880, 0.03, 0)], 0.25)
        }
        return Slides.play(slides, volume)
    }
}

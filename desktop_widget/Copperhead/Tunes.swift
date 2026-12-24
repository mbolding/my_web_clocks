// Tunes — the music and the sounds, as the notes for Shared/Pixels/Synth.swift to play: a tune
// for the title, one for each stage and one for the bosses. It uses only Foundation;
// Sound.swift does the playing.

import Foundation

extension Tune {
    static let title = Tune(
        tempo: 108,
        chords: [["A2", "C", "E"], ["F2", "A", "C"], ["C3", "E", "G"], ["G2", "B", "D"],
                 ["A2", "C", "E"], ["F2", "A", "C"], ["D3", "F", "A"], ["E2", "G#", "B"]],
        lead: """
        A4 - - - C5 - E5 - F5 - - - E5 - C5 - G5 - - - E5 - C5 - D5 - - - B4 - G4 -
        A5 - - - G5 - E5 - F5 - - - A5 - C6 - D6 - C6 - A5 - F5 - E5 - - - G#5 - - -
        """,
        bass: "x...x..xx...x.o.", kick: "x.......x.x.....", snare: "....x.......x...", hat: "..x...x...x...x.")

    static let stages = [
        Tune(tempo: 125,
             chords: [["D2", "F", "A"], ["A#2", "D", "F"], ["C3", "E", "G"], ["A2", "C", "E"],
                      ["D2", "F", "A"], ["A#2", "D", "F"], ["G2", "A#", "D"], ["A2", "C#", "E"]],
             lead: """
             D5 - F5 A5 - G5 F5 E5 D5 - - F5 - D5 A#4 - C5 - E5 G5 - F5 E5 D5 E5 - - C5 A4 - - .
             D5 - F5 A5 - C6 A5 G5 F5 - D5 F5 A#5 - A5 G5 G5 - A#5 D6 - C6 A#5 A5 A5 - - - C#6 - - .
             """,
             bass: "x.o.x.o.x.o.x.oo", kick: "x...x...x...x...", snare: "....x.......x..x", hat: "..x...x...x...x."),
        Tune(tempo: 132,
             chords: [["E2", "G", "B"], ["G2", "B", "D"], ["D3", "F#", "A"], ["C3", "E", "G"],
                      ["E2", "G", "B"], ["G2", "B", "D"], ["A2", "C", "E"], ["B2", "D#", "F#"]],
             lead: """
             E5 . E5 G5 . F#5 . E5 D5 . D5 G5 . B5 . A5 F#5 - - A5 - - F#5 D5 E5 - - G5 - - E5 C5
             B5 . B5 E6 . D6 . B5 G5 . B5 D6 . B5 . G5 A5 - C6 E6 - D6 C6 A5 B5 - - - D#6 - F#5 B5
             """,
             bass: "x..x..x.x..x..o.", kick: "x..x..x...x..x..", snare: "....x.......x...", hat: "x.x.x.x.x.x.x.xx"),
        Tune(tempo: 140,
             chords: [["C3", "D#", "G"], ["G#2", "C", "D#"], ["A#2", "D", "F"], ["G2", "B", "D"],
                      ["C3", "D#", "G"], ["G#2", "C", "D#"], ["F2", "G#", "C"], ["G2", "B", "D"]],
             lead: """
             C5 C5 . D#5 - D5 C5 G4 G#4 - C5 D#5 - - C5 - D5 D5 . F5 - D#5 D5 A#4 B4 - D5 G5 - - . .
             C6 - A#5 G5 - D#5 G5 - G#5 - G5 D#5 - C5 D#5 - F5 - G#5 C6 - A#5 G#5 F5 G5 - B5 D6 - - . .
             """,
             bass: "xxoxxxoxxxoxxxoo", kick: "x...x...x...x.x.", snare: "....x.......x...", hat: "..x...x...x...x."),
    ]

    /// The one for the bosses, at the pace of the stage, so that it comes in on the beat.
    static func boss(_ stage: Int) -> Tune {
        Tune(tempo: Stage.all[stage].tempo,
             chords: [["E2", "G", "B"], ["E2", "G", "B"], ["F2", "A", "C"], ["F2", "A", "C"],
                      ["E2", "G", "B"], ["G2", "B", "D"], ["C3", "E", "G"], ["B2", "D#", "F#"]],
             lead: """
             E5 . E5 . G5 . E5 . B5 - - G5 - - E5 . F5 . F5 . A5 . F5 . C6 - - A5 - - F5 .
             E6 - D6 B5 - G5 B5 - D6 - B5 G5 - B5 D6 - E6 - - C6 - G5 E5 - D#5 - F#5 B5 - - D#6 -
             """,
             bass: "xxxoxxxoxxxoxxoo", kick: "x...x...x...x...", snare: "....x..x....x.x.", hat: "x.x.x.x.x.x.x.x.", opens: false)
    }
}

/// The short sounds, each some notes sliding from one pitch to another, part of them noise.
enum Noise: Hashable, CaseIterable {
    case shot, hit, pop, crash, beam, full, disk, lost, extra, warning, broke, bossDied, cleared, over, tick

    init?(_ event: Event) {
        switch event {
        case .shot: self = .shot
        case .hit: self = .hit
        case .killed(_, let kind): self = kind == .cube || kind == .eye ? .crash : .pop
        case .beam: self = .beam
        case .full: self = .full
        case .disk: self = .disk
        case .lost: self = .lost
        case .extra: self = .extra
        case .warning: self = .warning
        case .broke: self = .broke
        case .bossDied: self = .bossDied
        case .cleared: self = .cleared
        case .over: self = .over
        case .stage: return nil
        }
    }

    func play() -> [Float] {
        let slides: [Slides.Slide], volume: Double
        switch self {
        case .shot: (slides, volume) = ([(1300, 500, 0.05, 0.25)], 0.1)
        case .hit: (slides, volume) = ([(500, 300, 0.03, 0.6)], 0.12)
        case .pop: (slides, volume) = ([(620, 110, 0.18, 0.65)], 0.5)
        case .crash: (slides, volume) = ([(300, 60, 0.15, 0.7), (120, 40, 0.4, 0.85)], 0.8)
        case .beam: (slides, volume) = ([(180, 1400, 0.12, 0.2), (900, 220, 0.9, 0.35)], 0.55)
        case .full: (slides, volume) = ([(660, 660, 0.05, 0), (990, 990, 0.05, 0), (1320, 1320, 0.12, 0)], 0.35)
        case .disk: (slides, volume) = ([(523, 523, 0.05, 0), (784, 784, 0.05, 0), (1047, 1047, 0.05, 0), (1568, 1568, 0.14, 0)], 0.4)
        case .lost: (slides, volume) = ([(700, 90, 0.35, 0.5), (90, 30, 0.6, 0.85)], 1)
        case .extra: (slides, volume) = ([(784, 784, 0.08, 0), (988, 988, 0.08, 0), (1175, 1175, 0.08, 0), (1568, 1568, 0.25, 0)], 0.5)
        case .warning: (slides, volume) = ([(440, 660, 0.28, 0), (440, 660, 0.28, 0), (440, 660, 0.28, 0), (440, 660, 0.4, 0)], 0.4)
        case .broke: (slides, volume) = ([(1800, 700, 0.08, 0.7), (900, 200, 0.2, 0.7)], 0.6)
        case .bossDied: (slides, volume) = ([(400, 50, 0.5, 0.75), (160, 30, 1.6, 0.9)], 1)
        case .cleared: (slides, volume) = ([392, 523, 659, 784, 659, 784, 1047].map { ($0, $0, $0 == 1047 ? 0.5 : 0.12, 0) }, 0.45)
        case .over: (slides, volume) = ([(330, 325, 0.25, 0), (262, 255, 0.25, 0), (220, 215, 0.25, 0), (165, 110, 0.9, 0.05)], 0.5)
        case .tick: (slides, volume) = ([(880, 880, 0.03, 0)], 0.25)
        }
        return Slides.play(slides, volume)
    }
}

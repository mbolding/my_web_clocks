// Tunes — the music and the sounds, as the notes for Shared/Pixels/Synth.swift to play: one tune
// for the title and one for each mission. It uses only Foundation; Sound.swift does the playing.

import Foundation

extension Tune {
    static let title = Tune(
        tempo: 96,
        chords: [["D2", "F#", "A"], ["A2", "C#", "E"], ["B2", "D", "F#"], ["G2", "B", "D"],
                 ["D2", "F#", "A"], ["F#2", "A", "C#"], ["G2", "B", "D"], ["A2", "C#", "E"]],
        lead: """
        D5 - - - A5 - - - G5 - F#5 E5 - - C#5 - D5 - - - F#5 - - - E5 - D5 B4 - - - -
        A5 - - - D6 - - - C#6 - A5 F#5 - - A5 - B5 - A5 G5 - - D5 - E5 - - - A4 - - -
        """,
        bass: "x.....x.x.....x.", kick: "x.......x.......", snare: "........x.......", hat: "..x...x...x...x.")

    static let missions = [
        // Setting off.
        Tune(tempo: 124,
             chords: [["G2", "B", "D"], ["D3", "F#", "A"], ["E2", "G", "B"], ["C3", "E", "G"],
                      ["G2", "B", "D"], ["B2", "D", "F#"], ["C3", "E", "G"], ["D3", "F#", "A"]],
             lead: """
             D5 - G5 - - A5 B5 - A5 - - F#5 D5 - - - G5 - E5 - - F#5 G5 - E5 - - C5 E5 - - -
             B5 - - G5 D5 - G5 - F#5 - - D5 B4 - D5 - C5 - E5 G5 - - C6 - A5 - - B5 A5 - F#5 .
             """,
             bass: "x.x.o.x.x.x.o.x.", kick: "x...x...x...x...", snare: "....x.......x...", hat: "..x...x...x...xx"),
        // Between the rocks.
        Tune(tempo: 116,
             chords: [["A2", "C", "E"], ["A2", "C", "E"], ["F2", "A", "C"], ["G2", "B", "D"],
                      ["A2", "C", "E"], ["D3", "F", "A"], ["F2", "A", "C"], ["E2", "G#", "B"]],
             lead: """
             A4 . C5 E5 . A5 - G5 E5 - - . C5 D5 E5 - F5 . E5 C5 . A4 - C5 D5 - - . B4 - G4 -
             A5 . G5 E5 . C5 - E5 F5 - - . A5 - F5 - E5 . F5 A5 . C6 - A5 G#5 - - - B5 - E5 .
             """,
             bass: "x..x..x.x..x..oo", kick: "x..x....x..x....", snare: "....x.......x..x", hat: "x.x.x.x.x.x.x.x."),
        // Looking after somebody.
        Tune(tempo: 104,
             chords: [["F2", "A", "C"], ["C3", "E", "G"], ["D3", "F", "A"], ["A#2", "D", "F"],
                      ["F2", "A", "C"], ["A2", "C", "E"], ["A#2", "D", "F"], ["C3", "E", "G"]],
             lead: """
             C5 - - F5 - - A5 - G5 - - E5 C5 - - - F5 - - A5 - - D6 - C6 - A#5 - F5 - - -
             A5 - - C6 - - F5 - E5 - - G5 C6 - B5 - A#5 - - A5 G5 - F5 - G5 - - - E5 - C5 -
             """,
             bass: "x...x.x.x...x.o.", kick: "x.......x..x....", snare: "....x.......x...", hat: "x.x.x.xxx.x.x.xx"),
        // The carrier.
        Tune(tempo: 134,
             chords: [["C2", "D#", "G"], ["C2", "D#", "G"], ["G#2", "C", "D#"], ["A#2", "D", "F"],
                      ["F2", "G#", "C"], ["C3", "D#", "G"], ["C#3", "F", "G#"], ["G2", "B", "D"]],
             lead: """
             C5 . C5 D#5 . C5 G5 - - . F5 D#5 . C5 D5 - D#5 . D#5 G5 . D#5 C6 - A#5 . G#5 F5 . D5 F5 -
             G#5 - G5 F5 . C5 F5 - G5 - F5 D#5 . C5 D#5 - F5 . G#5 C#6 . C6 G#5 - G5 - B5 D6 - - G5 .
             """,
             bass: "xx.xxx.oxx.xxx.o", kick: "x...x...x...x.x.", snare: "....x.......x...", hat: "x.xxx.xxx.xxx.xx"),
        // The edge of the drain.
        Tune(tempo: 142,
             chords: [["B2", "D", "F#"], ["G2", "B", "D"], ["E2", "G", "B"], ["F#2", "A#", "C#"],
                      ["B2", "D", "F#"], ["D3", "F#", "A"], ["C3", "E", "G"], ["F#2", "A#", "C#"]],
             lead: """
             F#5 - B5 - - C#6 D6 - B5 - - G5 D5 - - - E5 - G5 - - B5 E6 - D6 - C#6 - A#5 - F#5 -
             B5 . B5 D6 . B5 F#5 - A5 . A5 D6 . A5 F#5 - G5 . G5 C6 . E6 D6 C6 C#6 - - - A#5 - - .
             """,
             bass: "x.xox.xox.xox.xo", kick: "x...x...x...x...", snare: "....x..x....x..x", hat: "x.x.x.x.x.x.x.x."),
    ]

    /// Your engines, half a second of them that meets itself at the ends: a low chord, and a rush of air.
    static func engine() -> [Float] {
        let count = 22050
        var dice = Dice(state: 6), hiss = 0.0
        let noise = (0..<count).map { _ in dice.roll(-1...1) }
        for v in noise.suffix(800) { hiss += (v - hiss) * 0.10 }
        return (0..<count).map { i in
            let t = Double(i) / Double(count) * 2 * .pi
            hiss += (noise[i] - hiss) * 0.10
            let low = sin(33 * t) + 0.7 * sin(49 * t + 1) + 0.4 * sin(66 * t) + 0.2 * sin(131 * t)
            return Float(tanh(low * (0.55 + 0.1 * sin(8 * t)) + hiss * 0.9) * 0.5)
        }
    }
}

/// The short sounds, each some notes sliding from one pitch to another, part of them noise.
enum Noise: Hashable, CaseIterable {
    case shot, theirs, launched, theirLaunch, noLock, locked, warned, struck, glanced, killed, big, huge, hurt, hull, shieldGone, shieldBack
    case crash, dodged, boost, jammed, cooled, tap, burst, bared, group, cleared, lost, mended, tick

    init?(_ event: Event) {
        switch event {
        case .shot: self = .shot
        case .theirShot: self = .theirs
        case .launched: self = .launched
        case .theirLaunch: self = .theirLaunch
        case .noLock: self = .noLock
        case .locked: self = .locked
        case .warned: self = .warned
        case .struck: self = .struck
        case .glanced: self = .glanced
        case .killed(_, let kind, _): self = kind == .gale || kind == .mistral || kind == .engine ? .big : .killed
        case .hurt(let shield, _): self = shield ? .hurt : .hull
        case .shieldGone: self = .shieldGone
        case .shieldBack: self = .shieldBack
        case .crash: self = .crash
        case .dodged: self = .dodged
        case .boost: self = .boost
        case .jammed: self = .jammed
        case .cooled: self = .cooled
        case .chipped, .hulkHit: self = .tap
        case .burst: self = .burst
        case .bared: self = .bared
        case .breaking: self = .huge
        case .group: self = .group
        case .cleared: self = .cleared
        case .lost: self = .lost
        case .mended: self = .mended
        }
    }

    func play() -> [Float] {
        let slides: [Slides.Slide], volume: Double
        switch self {
        case .shot: (slides, volume) = ([(1500, 420, 0.07, 0.25), (420, 200, 0.05, 0.5)], 0.30)
        case .theirs: (slides, volume) = ([(620, 210, 0.10, 0.35)], 0.22)
        case .launched: (slides, volume) = ([(240, 1500, 0.14, 0.9), (1500, 420, 0.55, 0.93)], 0.65)
        case .theirLaunch: (slides, volume) = ([(200, 900, 0.2, 0.92), (900, 300, 0.4, 0.95)], 0.4)
        case .noLock: (slides, volume) = ([(196, 185, 0.12, 0.05)], 0.3)
        case .locked: (slides, volume) = ([(1568, 1568, 0.05, 0), (0, 0, 0.03, 0), (1568, 1568, 0.14, 0)], 0.22)
        case .warned: (slides, volume) = ((0..<5).flatMap { _ in [(1175.0, 1175.0, 0.06, 0.0), (880, 880, 0.06, 0)] }, 0.28)
        case .struck: (slides, volume) = ([(1300, 340, 0.05, 0.6), (300, 120, 0.09, 0.8)], 0.40)
        case .glanced: (slides, volume) = ([(2400, 3000, 0.05, 0.05), (3000, 1900, 0.10, 0.05)], 0.16)
        case .killed: (slides, volume) = ([(760, 130, 0.08, 0.7), (190, 32, 0.95, 0.9)], 0.95)
        case .big: (slides, volume) = ([(500, 60, 0.35, 0.8), (260, 50, 0.45, 0.85), (140, 24, 1.5, 0.92)], 1)
        case .huge: (slides, volume) = ([(320, 60, 0.5, 0.85), (240, 40, 0.5, 0.9), (300, 50, 0.6, 0.88), (200, 20, 2.6, 0.94)], 1)
        case .hurt: (slides, volume) = ([(900, 260, 0.08, 0.35), (260, 90, 0.16, 0.6)], 0.6)
        case .hull: (slides, volume) = ([(1500, 240, 0.05, 0.6), (200, 46, 0.4, 0.7)], 0.9)
        case .shieldGone: (slides, volume) = ([(1400, 180, 0.5, 0.2)], 0.55)
        case .shieldBack: (slides, volume) = ([(330, 990, 0.35, 0.05)], 0.3)
        case .crash: (slides, volume) = ([(420, 60, 0.12, 0.8), (130, 30, 0.7, 0.85)], 1)
        case .dodged: (slides, volume) = ([(500, 1500, 0.10, 0.96), (1500, 380, 0.24, 0.97)], 0.5)
        case .boost: (slides, volume) = ([(160, 900, 0.30, 0.93), (900, 420, 0.5, 0.96)], 0.5)
        case .jammed: (slides, volume) = ((0..<2).flatMap { _ in [(330.0, 311.0, 0.10, 0.1), (0, 0, 0.05, 0)] } + [(2600, 900, 0.5, 0.98)], 0.35)
        case .cooled: (slides, volume) = ([(660, 660, 0.05, 0), (990, 990, 0.09, 0)], 0.25)
        case .tap: (slides, volume) = ([(500, 160, 0.06, 0.9)], 0.16)
        case .burst: (slides, volume) = ([(600, 90, 0.06, 0.8), (150, 36, 0.5, 0.92)], 0.7)
        case .bared: (slides, volume) = ([392, 494, 587, 784].map { ($0, $0, $0 == 784 ? 0.3 : 0.08, 0) }, 0.4)
        case .group: (slides, volume) = ([(587, 587, 0.09, 0), (0, 0, 0.03, 0), (587, 587, 0.05, 0), (880, 880, 0.22, 0)], 0.3)
        case .cleared: (slides, volume) = ([440, 554, 659, 880, 659, 880, 1109].map { ($0, $0, $0 == 1109 ? 0.5 : 0.11, 0) }, 0.42)
        case .lost: (slides, volume) = ([(600, 70, 0.3, 0.8), (110, 24, 1.6, 0.92)], 1)
        case .mended: (slides, volume) = ([(523, 523, 0.06, 0), (659, 659, 0.06, 0), (784, 784, 0.12, 0)], 0.28)
        case .tick: (slides, volume) = ([(880, 880, 0.03, 0)], 0.25)
        }
        return Slides.play(slides, volume)
    }
}

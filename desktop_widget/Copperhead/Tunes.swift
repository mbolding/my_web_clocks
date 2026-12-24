// Tunes — the music and the sounds, played by a small synthesiser rather than from files: four
// tunes in the manner of an old tracker, with a lead, a chord run through fast enough to blur
// into one voice, a bass and drums. It uses only Foundation; Sound.swift does the playing.

import Foundation

/// Two channels of sound, each sample from -1 to 1.
struct Stereo {
    var left: [Float], right: [Float]
    init(count: Int) { (left, right) = ([Float](repeating: 0, count: count), [Float](repeating: 0, count: count)) }
}

struct Tune {
    static let rate = 44100.0

    var tempo: Double
    /// A chord to a bar, as its notes from the bottom.
    var chords: [[String]]
    /// The tune, eight steps to a bar: a note, - to hold it, or . for a rest.
    var lead: String
    /// Which sixteenths of a bar the bass plays, and which of those are an octave up.
    var bass: String
    var kick: String, snare: String, hat: String
    /// Whether the second time through opens out, with the lead resting at first.
    var opens = true

    // MARK: The tunes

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

    // MARK: Playing them

    private static let names = ["C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11]

    /// A note's number, 69 being the A at 440 hertz; one without an octave goes in the fourth.
    static func number(_ name: String) -> Int {
        let octave = Int(String(name.last!))
        return names[octave == nil ? name : String(name.dropLast())]! + 12 * ((octave ?? 4) + 1)
    }
    static func pitch(_ number: Int) -> Double { 440 * pow(2, Double(number - 69) / 12) }

    /// The whole tune, whose end runs on into its beginning.
    func play() -> Stereo {
        let bars = chords.count * (opens ? 2 : 1), step = 15 / tempo * Tune.rate
        var out = Synth(count: Int((Double(bars * 16) * step).rounded()))
        let steps = lead.split(whereSeparator: \.isWhitespace).map(String.init)
        for bar in 0..<bars {
            let chord = chords[bar % chords.count], again = bar >= chords.count
            let quiet = again && bar % chords.count < 4   // four bars without the lead
            let start = Double(bar * 16), root = Tune.number(chord[0])
            // The chord's notes round about the octave above middle C.
            let tones = chord.map { Tune.number($0.last!.isNumber ? String($0.dropLast()) : $0) }.sorted()

            for i in 0..<16 {
                let at = (start + Double(i)) * step
                func on(_ pattern: String) -> Character { Array(pattern)[i] }
                if on(kick) == "x" { out.kick(at) }
                if on(snare) == "x" { out.snare(at) }
                if on(hat) == "x" { out.hat(at, i % 8 == 6 ? 0.09 : 0.035) }
                if on(bass) != "." {
                    out.note(Tune.pitch(root + (on(bass) == "o" ? 12 : 0)), at, step * 0.9, .saw, 0.3, pan: 0)
                }
                // Up and down through the chord, twice as fast while it has the floor.
                let run = [0, 1, 2, 1].map { tones[$0] + 12 }
                let high = quiet ? 12 : 0
                out.note(Tune.pitch(run[i % 4] + (i % 8 < 4 ? 0 : high)), at, step * 0.8, .pulse(0.25), quiet ? 0.13 : 0.075, pan: i % 2 == 0 ? -0.6 : 0.6)
            }
            guard !quiet else { continue }
            for i in 0..<8 {
                let place = (bar % chords.count) * 8 + i, name = steps[place]
                guard name != "-", name != "." else { continue }
                var long = 1
                while place + long < steps.count, steps[place + long] == "-" { long += 1 }
                let at = (start + Double(i * 2)) * step, number = Tune.number(name), length = Double(long * 2) * step * 0.92
                out.note(Tune.pitch(number), at, length, .pulse(0.42), 0.2, pan: -0.15, wobble: true)
                // Its echo, three sixteenths behind on the other side.
                out.note(Tune.pitch(number), at + step * 3, length, .pulse(0.42), 0.065, pan: 0.7, wobble: true)
                if again {
                    // A second voice, on the chord's next note down.
                    let under = (1...12).map { number - $0 }.first { n in tones.contains { ($0 - n) % 12 == 0 } } ?? number - 12
                    out.note(Tune.pitch(under), at, length, .pulse(0.3), 0.1, pan: 0.35, wobble: true)
                }
            }
        }
        return out.finished()
    }
}

/// Adds notes and drums to a loop of sound, going round past its end.
struct Synth {
    enum Voice { case pulse(Double), saw }
    private var wave: Stereo
    private let count: Int
    private var dice = Dice(state: 3)

    init(count: Int) {
        self.count = count
        wave = Stereo(count: count)
    }

    private mutating func put(_ at: Int, _ v: Double, _ pan: Double) {
        let i = at % count
        wave.left[i] += Float(v * min(1, 1 - pan))
        wave.right[i] += Float(v * min(1, 1 + pan))
    }

    /// Rounds off the corner of a jump in the wave, which would otherwise ring at pitches of its own.
    @inline(__always) private func corner(_ phase: Double, _ rate: Double) -> Double {
        if phase < rate { let t = phase / rate; return t + t - t * t - 1 }
        if phase > 1 - rate { let t = (phase - 1) / rate; return t * t + t + t + 1 }
        return 0
    }

    mutating func note(_ pitch: Double, _ at: Double, _ length: Double, _ voice: Voice, _ volume: Double, pan: Double, wobble: Bool = false) {
        let start = Int(at), long = Int(length), fade = 900
        var phase = 0.0, smooth = 0.0
        for i in 0..<long + fade {
            let t = Double(i) / Tune.rate
            let bend = wobble ? 1 + 0.006 * sin(2 * .pi * 5.5 * t) * min(1, max(0, t - 0.12) * 6) : 1
            let step = pitch * bend / Tune.rate
            phase += step
            if phase >= 1 { phase -= 1 }
            var v: Double
            switch voice {
            case .pulse(let duty):
                let other = phase - duty < 0 ? phase - duty + 1 : phase - duty
                v = (phase < duty ? 1.0 : -1.0) + corner(phase, step) - corner(other, step) - (2 * duty - 1)
            case .saw:
                v = 2 * phase - 1 - corner(phase, step)
                // Its brightness closes as the note goes on.
                smooth += (v - smooth) * min(1, 0.05 + 0.22 * exp(-t * 14))
                v = smooth * 1.5
            }
            let shape = min(1, Double(i) / 60) * (0.55 + 0.45 * exp(-t * 6)) * (i < long ? 1 : 1 - Double(i - long) / Double(fade))
            put(start + i, v * shape * volume, pan)
        }
    }

    mutating func kick(_ at: Double) {
        var phase = 0.0
        for i in 0..<8000 {
            let t = Double(i) / Tune.rate
            phase += (46 + 150 * exp(-t * 38)) / Tune.rate
            put(Int(at) + i, sin(2 * .pi * phase) * exp(-t * 15) * 0.6 * min(1, Double(8000 - i) / 500), 0)
        }
    }

    mutating func snare(_ at: Double) {
        var last = 0.0
        for i in 0..<7000 {
            let t = Double(i) / Tune.rate, hiss = dice.roll(-1...1)
            put(Int(at) + i, ((hiss - last * 0.5) * exp(-t * 22) * 0.24 + sin(2 * .pi * 190 * t) * exp(-t * 32) * 0.25), 0)
            last = hiss
        }
    }

    mutating func hat(_ at: Double, _ length: Double) {
        var last = 0.0
        for i in 0..<Int(length * 3 * Tune.rate) {
            let hiss = dice.roll(-1...1)
            put(Int(at) + i, (hiss - last) * exp(-Double(i) / Tune.rate / length * 2.5) * 0.07, 0.25)
            last = hiss
        }
    }

    /// The loop, with its loudest parts rounded off rather than clipped.
    func finished() -> Stereo {
        var out = wave
        for i in 0..<count {
            out.left[i] = tanh(out.left[i] * 1.1) * 0.8
            out.right[i] = tanh(out.right[i] * 1.1) * 0.8
        }
        return out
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

    private typealias Slide = (from: Double, to: Double, length: Double, noise: Double)

    func play() -> [Float] {
        let slides: [Slide], volume: Double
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
        var out: [Float] = [], phase = 0.0, hiss = 0.0, dice = Dice(state: 11)
        for slide in slides {
            let count = Int(slide.length * Tune.rate)
            for i in 0..<count {
                let t = Double(i) / Double(count), pitch = slide.from + (slide.to - slide.from) * t
                phase += pitch / Tune.rate
                // Noise through a simple filter that follows the pitch.
                hiss += (dice.roll(-1...1) - hiss) * min(1, pitch * 12 / Tune.rate)
                let tone = 0.6 * sin(2 * .pi * phase) + 0.25 * sin(6 * .pi * phase) + 0.12 * sin(10 * .pi * phase)
                let fade = min(1, Double(i) / 60) * pow(1 - t, 0.8)
                out.append(Float((tone * (1 - slide.noise) + hiss * 1.8 * slide.noise) * fade * volume * 0.7))
            }
        }
        return out
    }
}

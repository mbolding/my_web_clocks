// The running order: which part is on, when it changes to the next and how, and the words
// the parts use. It knows nothing about drawing; Renderer.swift hands its numbers and its
// little texture of words to the shader in Resources/Parts.metal.

import Foundation

/// The parts, numbered as the shader numbers them.
enum Part: Int, CaseIterable {
    case stars, copper, plasma, tunnel, rotozoom, blobs, glass, twister, fire
}

/// What the shader is told for a frame, laid out as its `Show` struct.
struct Uniforms {
    var screen = SIMD4<Float>()
    var parts = SIMD4<Float>()
    var times = SIMD4<Float>()
    var words = SIMD4<Float>()
}

final class Show {
    private struct Turn {
        var part: Part
        var seed = Float.random(in: 0..<1)
        var starts: Double
        var length: Double
        /// What the scroller says, when this is its turn.
        var message = ""
        /// How it gives way to the next, one of the shader's five changes.
        var change = Int.random(in: 0..<5)
    }

    static let changeLength = 1.8
    static let title = "RASTER TIME"

    private let aspect: Double
    private let settings: Settings
    private let parts: [Part]
    private var current: Turn
    private var next: Turn
    private var queue: [Part] = []
    private var messages: [String] = []
    /// The scroller's message, for whichever part on screen is the scroller.
    var message: String { current.part == .copper ? current.message : next.message }

    /// Starts with a part of your choosing, or the title, or any part if the title's is left out.
    init(aspect: Double, settings: Settings = Settings(), first: Part? = nil) {
        self.aspect = aspect
        self.settings = settings
        parts = Part.allCases.filter(settings.parts.contains)
        let first = first ?? (parts.contains(.stars) ? .stars : parts.randomElement() ?? .stars)
        queue = parts.filter { $0 != first }.shuffled()
        current = Turn(part: first, starts: 0, length: 0)
        next = current
        prepare(&current)
        next = following(current)
    }

    /// Where the show is, `t` seconds in. Call it with times that go forwards.
    func uniforms(at t: Double) -> Uniforms {
        while t >= current.starts + current.length {
            current = next
            next = following(current)
        }
        let across = max(0, (t - next.starts) / Self.changeLength)
        var u = Uniforms()
        u.screen.z = Float(t)
        u.parts = [Float(current.part.rawValue), Float(next.part.rawValue), Float(min(across, 1)), Float(current.change)]
        u.times = [Float(t - current.starts), Float(max(0, t - next.starts)), current.seed, next.seed]
        return u
    }

    /// The next part starts while this one is still leaving, except that the scroller waits for
    /// itself when it's the only part, as there's room for one message at a time.
    private func following(_ turn: Turn) -> Turn {
        if queue.isEmpty {
            queue = parts.shuffled()
            if queue[0] == turn.part { queue.swapAt(0, queue.count - 1) }
        }
        let part = queue.removeFirst()
        let overlap = part == .copper && turn.part == .copper ? 0 : Self.changeLength
        var following = Turn(part: part, starts: turn.starts + turn.length - overlap, length: 0)
        prepare(&following)
        return following
    }

    /// Sets how long a part stays, picking the scroller's message when it's the scroller's turn.
    private func prepare(_ turn: inout Turn) {
        switch turn.part {
        case .stars: turn.length = settings.stay * 16 / 22
        case .copper:
            if messages.isEmpty { messages = (settings.messages.isEmpty ? Self.scrollers : settings.messages).shuffled() }
            turn.message = messages.removeLast()
            // The shader moves the message 0.62 screen heights a second, a font pixel being
            // 3/240 of one, from off the right side to off the left.
            turn.length = (aspect + Double(turn.message.count * 8) * 3 / 240) / 0.62 + Self.changeLength
        default: turn.length = settings.stay
        }
    }

    // Capitals, digits and . , ! ? : - ' / only, as Letters.txt has them; * is a heart.
    private static let scrollers = [
        "HELLO FROM YOUR MAC! * NOBODY IS TYPING, SO HERE IS A SCROLLER, BECAUSE THERE IS ALWAYS A SCROLLER...",
        "GREETINGS TO EVERYONE WHO EVER WAITED FOR A DISK TO LOAD, AND TO THE ONE WHO SAID IT WAS WORTH IT *",
        "NINE PARTS, ONE SHADER, NO DISK TWO. MOVE THE MOUSE WHENEVER YOU LIKE, THE BARS WILL WAIT...",
        "THE BARS ARE COPPER, THE WATER IS SINES, THE CATS ARE SIXTEEN BY SIXTEEN * TEA IS THE CORRECT PALETTE",
        "GREETINGS TO THE MINI, THE STUDIO, THE AIR, THE IMAC AND THE M1... SAME CODE, FIVE SCREENS, NO EXCUSES!",
        "REMEMBER TO LOOK OUT OF A WINDOW NOW AND THEN. THE FRAME RATE OUT THERE IS EXCELLENT *",
    ]
}

/// The words and the cat as rows of bytes, one to a font pixel, for the shader to read.
struct Words {
    private(set) var width = 16
    let height = 40
    private(set) var bytes: [UInt8] = []
    /// The lengths of the three lines in font pixels.
    private(set) var lengths = SIMD4<Float>()

    init(lines: [String], letters: Letters) {
        width = max(16, (lines.map(\.count).max() ?? 0) * 8)
        bytes = [UInt8](repeating: 0, count: width * height)
        for (row, line) in lines.enumerated() {
            lengths[row] = Float(max(1, line.count * 8 - 1))
            for (i, character) in line.enumerated() {
                stamp(letters.glyphs[String(character)] ?? [], x: i * 8, y: row * 8)
            }
        }
        stamp(letters.glyphs["tile"] ?? [], x: 0, y: 24)
    }

    private mutating func stamp(_ glyph: [[UInt8]], x: Int, y: Int) {
        for (j, row) in glyph.enumerated() {
            for (i, level) in row.enumerated() where x + i < width && y + j < height {
                bytes[(y + j) * width + x + i] = level
            }
        }
    }

    /// The time as this Mac shows it, 24-hour or 12, without the AM or PM.
    static func time(_ date: Date = Date()) -> String {
        let hours24 = !(DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "").contains("a")
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = hours24 ? "HH:mm" : "h:mm"
        return formatter.string(from: date)
    }
}

/// The glyphs drawn in Resources/Letters.txt.
struct Letters {
    private(set) var glyphs: [String: [[UInt8]]] = [:]

    init(text: String) {
        let levels: [Character: UInt8] = [".": 0, "#": 255, "a": 64, "b": 128, "c": 191, "d": 255]
        var name: String?
        for line in text.split(separator: "\n") {
            if line.hasPrefix("= ") {
                name = String(line.dropFirst(2))
            } else if let name {
                glyphs[name, default: []].append(line.map { levels[$0] ?? 0 })
            }
        }
    }
}

// Screen — a 384 x 216 picture in memory, and the few ways of drawing on it. The whole game,
// words and all, is drawn here a pixel at a time, as a machine with no graphics chip would,
// and only the finished picture goes to the Mac. It uses only Foundation, so the game can be
// run, played by a bot and looked at without a Mac.

import Foundation

/// A colour as 0xAARRGGBB, which in memory is the BGRA that Metal wants.
typealias Ink = UInt32

func ink(_ r: Double, _ g: Double, _ b: Double) -> Ink {
    func byte(_ v: Double) -> UInt32 { UInt32(max(0, min(1, v)) * 255 + 0.5) }
    return 0xFF00_0000 | byte(r) << 16 | byte(g) << 8 | byte(b)
}

/// A colour from round the wheel, as Raster Time picks them.
func hue(_ h: Double, _ bright: Double = 1) -> Ink {
    func part(_ shift: Double) -> Double { (0.5 + 0.5 * cos(2 * .pi * (h + shift))) * bright }
    return ink(part(0), part(0.33), part(0.67))
}

/// `a` with `b`'s light added to it.
@inline(__always) func add(_ a: Ink, _ b: Ink) -> Ink {
    let odd = (a & 0xFF00FF) + (b & 0xFF00FF), over = odd & 0x1000100
    let green = min(((a >> 8) & 0xFF) + ((b >> 8) & 0xFF), 255)
    return 0xFF00_0000 | ((odd | (over &- (over >> 8))) & 0xFF00FF) | green << 8
}

/// Some way from `a` to `b`, with `amount` from 0 to 256.
@inline(__always) func mix(_ a: Ink, _ b: Ink, _ amount: Int) -> Ink {
    let t = UInt32(max(0, min(256, amount))), s = 256 - t
    let odd = (((a & 0xFF00FF) * s + (b & 0xFF00FF) * t) >> 8) & 0xFF00FF
    let green = (((a >> 8) & 0xFF) * s + ((b >> 8) & 0xFF) * t) >> 8
    return 0xFF00_0000 | odd | green << 8
}

@inline(__always) func dim(_ a: Ink, _ amount: Int) -> Ink { mix(0, a, amount) }

struct Point: Equatable {
    var x = 0.0, y = 0.0
    var length: Double { (x * x + y * y).squareRoot() }
    var unit: Point { let l = length; return l > 0 ? Point(x: x / l, y: y / l) : self }
    var angle: Double { atan2(y, x) }
    init(x: Double = 0, y: Double = 0) { (self.x, self.y) = (x, y) }
    init(angle: Double, _ length: Double = 1) { (x, y) = (cos(angle) * length, sin(angle) * length) }
    static func + (a: Point, b: Point) -> Point { Point(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Point, b: Point) -> Point { Point(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Point, k: Double) -> Point { Point(x: a.x * k, y: a.y * k) }
    static func += (a: inout Point, b: Point) { a = a + b }
}

/// A small picture, clear where its alpha is 0.
struct Sprite {
    var width: Int, height: Int
    var pixels: [Ink]

    var mirrored: Sprite {
        var copy = self
        for y in 0..<height { for x in 0..<width { copy.pixels[y * width + x] = pixels[y * width + width - 1 - x] } }
        return copy
    }
}

final class Screen {
    static let width = 384, height = 216
    let pixels = UnsafeMutablePointer<Ink>.allocate(capacity: Screen.width * Screen.height)

    init() { pixels.initialize(repeating: 0xFF00_0000, count: Screen.width * Screen.height) }
    deinit { pixels.deallocate() }

    enum Blend { case solid, light, veil(Int) }

    @inline(__always) func plot(_ x: Int, _ y: Int, _ ink: Ink, _ blend: Blend = .solid) {
        guard x >= 0, y >= 0, x < Screen.width, y < Screen.height else { return }
        put(y * Screen.width + x, ink, blend)
    }

    @inline(__always) private func put(_ i: Int, _ ink: Ink, _ blend: Blend) {
        switch blend {
        case .solid: pixels[i] = ink
        case .light: pixels[i] = add(pixels[i], ink)
        case .veil(let amount): pixels[i] = mix(pixels[i], ink, amount)
        }
    }

    /// A run of one row, from `from` up to but not including `to`.
    @inline(__always) func row(_ y: Int, _ from: Int, _ to: Int, _ ink: Ink, _ blend: Blend = .solid) {
        guard y >= 0, y < Screen.height else { return }
        let start = max(0, from), end = min(Screen.width, to)
        guard start < end else { return }
        for i in (y * Screen.width + start)..<(y * Screen.width + end) { put(i, ink, blend) }
    }

    func box(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ ink: Ink, _ blend: Blend = .solid) {
        for line in max(0, y)..<max(0, y, min(Screen.height, y + height)) { row(line, x, x + width, ink, blend) }
    }

    func disc(_ at: Point, _ radius: Double, _ ink: Ink, _ blend: Blend = .solid) {
        guard radius > 0 else { return }
        for y in Int((at.y - radius).rounded(.up))...max(Int((at.y - radius).rounded(.up)), Int(at.y + radius)) {
            let dy = Double(y) - at.y, half = (max(0, radius * radius - dy * dy)).squareRoot()
            row(y, Int((at.x - half).rounded()), Int((at.x + half).rounded()) + 1, ink, blend)
        }
    }

    func ring(_ at: Point, _ radius: Double, _ ink: Ink, _ blend: Blend = .light) {
        let steps = max(8, Int(radius * 5))
        var last = (-1, -1)
        for i in 0..<steps {
            let p = at + Point(angle: Double(i) / Double(steps) * 2 * .pi, radius)
            let spot = (Int(p.x.rounded()), Int(p.y.rounded()))
            if spot != last { plot(spot.0, spot.1, ink, blend) }
            last = spot
        }
    }

    func line(_ a: Point, _ b: Point, _ ink: Ink, _ blend: Blend = .solid) {
        let steps = max(1, Int(max(abs(b.x - a.x), abs(b.y - a.y)).rounded()))
        for i in 0...steps {
            let p = a + (b - a) * (Double(i) / Double(steps))
            plot(Int(p.x.rounded()), Int(p.y.rounded()), ink, blend)
        }
    }

    /// Fills a polygon with no dents in it.
    func fill(_ corners: [Point], _ ink: Ink, _ blend: Blend = .solid) {
        guard let top = corners.map(\.y).min(), let bottom = corners.map(\.y).max() else { return }
        let first = max(0, Int((top - 0.5).rounded(.up))), last = min(Screen.height - 1, Int((bottom - 0.5).rounded(.up)) - 1)
        guard first <= last else { return }
        for y in first...last {
            let middle = Double(y) + 0.5
            var left = Double.infinity, right = -Double.infinity
            var a = corners[corners.count - 1]
            for b in corners {
                if (a.y <= middle) != (b.y <= middle) {
                    let x = a.x + (b.x - a.x) * (middle - a.y) / (b.y - a.y)
                    left = min(left, x)
                    right = max(right, x)
                }
                a = b
            }
            if left < right { row(y, Int((left - 0.5).rounded(.up)), Int((right - 0.5).rounded(.up)), ink, blend) }
        }
    }

    /// Draws a sprite with its middle at a point; `flash` turns it that much (0-256) towards white.
    func draw(_ sprite: Sprite, _ at: Point, flash: Int = 0, scale: Double = 1) {
        if scale != 1 { return draw(sprite, at, flash: flash, wide: scale) }
        let left = Int((at.x - Double(sprite.width) / 2).rounded()), top = Int((at.y - Double(sprite.height) / 2).rounded())
        for y in max(0, -top)..<max(0, -top, min(sprite.height, Screen.height - top)) {
            for x in max(0, -left)..<max(0, -left, min(sprite.width, Screen.width - left)) {
                let ink = sprite.pixels[y * sprite.width + x]
                guard ink >> 24 != 0 else { continue }
                pixels[(top + y) * Screen.width + left + x] = flash > 0 ? mix(ink, 0xFFFFFFFF, flash) : ink
            }
        }
    }

    private func draw(_ sprite: Sprite, _ at: Point, flash: Int, wide scale: Double) {
        let w = Int(Double(sprite.width) * scale), h = Int(Double(sprite.height) * scale)
        guard w > 0, h > 0 else { return }
        for y in 0..<h {
            for x in 0..<w {
                let ink = sprite.pixels[Int(Double(y) / scale) * sprite.width + Int(Double(x) / scale)]
                if ink >> 24 != 0 { plot(Int(at.x) - w / 2 + x, Int(at.y) - h / 2 + y, flash > 0 ? mix(ink, 0xFFFFFFFF, flash) : ink) }
            }
        }
    }

    // MARK: Words

    static func wide(_ text: String, _ size: Int = 1) -> Int { max(0, text.count * 8 - 1) * size }

    /// Writes with a drop shadow; `ink` gives the colour of each of the seven rows of a letter.
    func write(_ text: String, _ x: Int, _ y: Int, size: Int = 1, shadow: Bool = true, _ ink: (Int) -> Ink) {
        var left = x
        for letter in text {
            defer { left += 8 * size }
            guard left > -8 * size, left < Screen.width, let glyph = Letters.glyphs[letter] else { continue }
            for pass in (shadow ? 0 : 1)..<2 {
                let off = pass == 0 ? max(1, size / 2) : 0
                for row in 0..<7 {
                    for column in 0..<7 where glyph >> UInt64(48 - row * 7 - column) & 1 == 1 {
                        box(left + column * size + off, y + row * size + off, size, size,
                            pass == 0 ? 0xFF000000 : ink(row), pass == 0 ? .veil(200) : .solid)
                    }
                }
            }
        }
    }

    func write(_ text: String, _ x: Int, _ y: Int, size: Int = 1, _ ink: Ink = 0xFFFFFFFF) {
        write(text, x, y, size: size) { _ in ink }
    }

    func centre(_ text: String, _ y: Int, size: Int = 1, _ ink: Ink = 0xFFFFFFFF) {
        write(text, (Screen.width - Screen.wide(text, size)) / 2, y, size: size, ink)
    }
}

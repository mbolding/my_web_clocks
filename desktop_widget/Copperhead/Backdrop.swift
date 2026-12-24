// Backdrop — what goes on behind: a copper sky over water, a plasma between two chequered
// floors, a tunnel with a fire at the bottom, and the stars of the title. All of it is kept
// darker than the things that can hurt you.

import Foundation

final class Backdrop {
    private static let w = Screen.width, h = Screen.height
    static let shore = 178

    private struct Star { var x: Double, y: Int, speed: Double, ink: Ink }
    private var stars: [Star] = []
    private let ridges: [[Int]]
    private let sine: [Double] = (0..<1024).map { sin(Double($0) / 1024 * 2 * .pi) }
    private var palette = [Ink](repeating: 0, count: 256)
    /// For each pixel of the tunnel, how far round and how deep, and how bright.
    private var tunnel: [(round: UInt8, deep: UInt16, light: UInt8)] = []
    private static let fireWidth = 192, fireHeight = 70
    private var heat = [UInt8](repeating: 0, count: fireWidth * (fireHeight + 1))
    private let embers: [Ink]
    private var fireClock = 0.0
    private var line = [Ink](repeating: 0, count: w)
    private var dice = Dice(state: 7)

    init() {
        var dice = Dice(state: 42)
        for i in 0..<110 {
            let near = Double(i % 3)
            stars.append(Star(x: dice.roll(0...384), y: Int(dice.roll(0...215)), speed: 14 + near * near * 26,
                              ink: ink(0.3 + near * 0.25, 0.32 + near * 0.25, 0.45 + near * 0.25)))
        }
        // Mountains, made of waves that all come round again after 1024 pixels.
        ridges = [(26.0, 3), (17.0, 5)].map { tall, first in
            let parts = (0..<7).map { (Double(first) * pow(1.7, Double($0)).rounded(), dice.roll(0...6.28), 1 / pow(1.55, Double($0))) }
            return (0..<1024).map { x in
                let height = parts.reduce(0) { $0 + abs(sin(Double(x) / 1024 * .pi * $1.0 + $1.1)) * $1.2 }
                return Int(height * tall * 0.55)
            }
        }
        embers = (0..<256).map { i in
            let t = Double(i) / 255
            return ink(min(1, t * 1.5) * 0.5, max(0, t * 1.7 - 0.6) * 0.4, max(0, t * 2 - 1.4) * 0.3)
        }
        tunnel.reserveCapacity(Backdrop.w * Backdrop.h)
        for y in 0..<Backdrop.h {
            for x in 0..<Backdrop.w {
                let dx = Double(x) - 215 + 0.5, dy = (Double(y) - 92 + 0.5) * 1.15, r = (dx * dx + dy * dy).squareRoot()
                tunnel.append((UInt8(truncatingIfNeeded: Int(atan2(dy, dx) / (2 * .pi) * 256 + 256)),
                               UInt16(min(60000, 5200 / (r + 2))), UInt8(min(62, r * 0.4))))
            }
        }
    }

    /// `beat` runs from 1 on each beat of the music down to 0 before the next.
    func draw(_ look: Stage.Look?, _ time: Double, _ beat: Double, on screen: Screen) {
        switch look {
        case .sky: sky(time, beat, screen)
        case .plasma: plasma(time, beat, screen)
        case .fire: burning(time, beat, screen)
        case nil:
            for y in 0..<Backdrop.h { screen.row(y, 0, Backdrop.w, ink(0.02, 0.01, 0.06 + 0.12 * Double(y) / 216)) }
            sprinkle(time, screen, to: Backdrop.h)
        }
    }

    private func sprinkle(_ time: Double, _ screen: Screen, to bottom: Int) {
        for star in stars where star.y < bottom {
            let x = Int((star.x - time * star.speed).truncatingRemainder(dividingBy: 384) + 384) % 384
            screen.plot(x, star.y, star.ink, .light)
            if star.speed > 100 { screen.plot(x + 1, star.y, dim(star.ink, 110), .light) }
        }
    }

    // MARK: The copper sky

    private func sky(_ time: Double, _ beat: Double, _ screen: Screen) {
        let shore = Backdrop.shore
        // The evening goes on as you fly.
        let late = min(1, time / 75)
        for y in 0..<shore {
            let up = 1 - Double(y) / Double(shore), glow = exp(-up * 4.2)
            // Sixteen steps of each colour, as the old copper had, set line by line.
            func step(_ v: Double) -> Double { ((v * 24) + (y % 2 == 0 ? 0.25 : 0.75)).rounded(.down) / 24 }
            screen.row(y, 0, Backdrop.w, ink(step(0.03 + 0.62 * glow + 0.10 * (1 - up)), step(0.02 + (0.26 - 0.16 * late) * glow),
                                             step(0.13 + 0.17 * glow + 0.06 * late)))
        }
        sprinkle(time, screen, to: 120)
        // The sun, in slices.
        let sun = Point(x: 262, y: 128 + late * 34), size = 36.0
        for y in Int(sun.y - size)...Int(sun.y + size) where y < shore {
            let dy = Double(y) - sun.y, half = Int(max(0, size * size - dy * dy).squareRoot())
            if dy > -8, (y + 400) % 7 < Int((dy + 14) / 9) { continue }
            let t = (dy + size) / (2 * size)
            screen.row(y, Int(sun.x) - half, Int(sun.x) + half, ink(0.78 + 0.06 * beat, 0.56 - 0.42 * t, 0.2 + 0.16 * t))
        }
        for (i, ridge) in ridges.enumerated() {
            let along = Int(time * (i == 0 ? 11 : 30)), ground = i == 0 ? ink(0.20, 0.07, 0.24) : ink(0.07, 0.03, 0.13)
            let rim = i == 0 ? ink(0.42, 0.15, 0.32) : ink(0.24, 0.09, 0.26)
            for x in 0..<Backdrop.w {
                let top = shore - ridge[(x + along) & 1023]
                for y in max(0, top)..<max(0, top, shore) { screen.pixels[y * Backdrop.w + x] = y == top ? rim : ground }
            }
        }
    }

    /// The water: what's above the shore, upside down and rippling. Drawn after the copper
    /// bars, so that they are in it too.
    func water(_ time: Double, _ screen: Screen, from shore: Int = Backdrop.shore) {
        for y in shore..<Backdrop.h {
            let depth = Double(y - shore), above = max(0, shore - 1 - Int(depth * 2.2))
            let shift = Int((sin(90 * depth / (12 + depth * 1.4) - time * 4) * (0.8 + depth * 0.14)).rounded())
            for x in 0..<Backdrop.w {
                line[x] = screen.pixels[above * Backdrop.w + min(Backdrop.w - 1, max(0, x + shift))]
            }
            for x in 0..<Backdrop.w { screen.pixels[y * Backdrop.w + x] = add(dim(line[x], 135), 0xFF020814) }
        }
        screen.row(shore, 0, Backdrop.w, ink(0.35, 0.22, 0.3), .light)
    }

    // MARK: Plasma

    private func plasma(_ time: Double, _ beat: Double, _ screen: Screen) {
        let w = Backdrop.w, top = 40, bottom = 176
        for i in 0..<256 {
            let v = Double(i) / 256, bright = 0.24 + 0.05 * beat + 0.12 * sin(v * 4 * .pi)
            palette[i] = ink((0.5 + 0.5 * cos(2 * .pi * (v + time * 0.03))) * bright,
                             (0.5 + 0.5 * cos(2 * .pi * (v + 0.35))) * bright * 0.8,
                             (0.62 + 0.38 * cos(2 * .pi * (v + 0.6 - time * 0.02))) * bright * 1.25)
        }
        func s(_ v: Double) -> Double { sine[Int(v * 163) & 1023] }
        for cy in stride(from: top, to: bottom, by: 4) {
            let y = Double(cy)
            for cx in stride(from: 0, to: w, by: 4) {
                let x = Double(cx) + time * 26
                let dx = Double(cx) - 200 + 70 * s(time * 0.5), dy = y - 108 + 40 * s(time * 0.7)
                let v = s(x * 0.026 + 40) + s(y * 0.05 + time * 0.9 + 40) + s((x + y) * 0.021 + time * 0.6 + 40)
                    + s((dx * dx + dy * dy).squareRoot() * 0.055 - time * 1.6 + 80)
                let ink = palette[Int(v * 40 + 512) & 255]
                for yy in cy..<cy + 4 { for xx in cx..<cx + 4 { screen.pixels[yy * w + xx] = ink } }
            }
        }
        // The floor and the roof, chequered, running off into the distance.
        for y in 0..<Backdrop.h where y < top || y >= bottom {
            let off = Double(y < top ? top - y : y - bottom + 1), far = 900 / (off + 5)
            let across = far / 150, lit = min(1, off / 34) * 0.62
            let row = Int((far * 0.9 + time * 26) / 9) & 1
            let a = ink(0.62 * lit, 0.2 * lit, 0.75 * lit), b = ink(0.08 * lit, 0.05 * lit, 0.2 * lit)
            for x in 0..<w {
                let u = Int((Double(x) - 192) * across * 3 + time * 60 + 9000) / 24
                screen.pixels[y * w + x] = (u + row) & 1 == 0 ? a : b
            }
        }
        for (y, way) in [(top, 1), (bottom - 1, -1)] {
            for i in 0..<10 { screen.row(y + way * i, 0, w, 0xFF000000, .veil(200 - i * 20)) }
        }
    }

    // MARK: The tunnel and the fire

    private func burning(_ time: Double, _ beat: Double, _ screen: Screen) {
        let round = Int(time * 9), deep = Int(time * 62)
        for i in 0..<tunnel.count {
            let t = tunnel[i]
            // Scales: each row of them half a step round from the last.
            let v = Int(t.deep) * 2 + deep, row = v >> 5
            let u = Int(t.round) + round + (row & 1) * 8
            let across = (u & 15) - 8, down = v & 31
            let edge = across * across / 3 + down < 26 ? 200 : 80
            let light = Int(t.light) * edge * (row % 8 == 0 ? 3 : 2) / 400
            screen.pixels[i] = 0xFF00_0000 | UInt32(min(150, light)) << 16 | UInt32(light * 2 / 7) << 8 | UInt32(light * 5 / 8)
        }
        let w = Backdrop.fireWidth, h = Backdrop.fireHeight
        while fireClock < time || fireClock > time + 1 {
            fireClock = fireClock > time + 1 || time - fireClock > 0.5 ? time : fireClock + 1.0 / 40
            for x in 0..<w { heat[h * w + x] = UInt8(dice.roll(0...1) < 0.55 ? 255 : 90) }
            for y in 0..<h {
                for x in 0..<w {
                    let below = (y + 1) * w, more = min(h, y + 2) * w
                    let sum = Int(heat[below + (x + w - 1) % w]) + Int(heat[below + x]) + Int(heat[below + (x + 1) % w]) + Int(heat[more + x])
                    heat[y * w + x] = UInt8(max(0, sum / 4 - (x * 7 + y * 13 + Int(time * 40)) % 6 - 2))
                }
            }
        }
        for y in 0..<h {
            for x in 0..<w {
                let hot = heat[y * w + x]
                guard hot > 8 else { continue }
                let ink = embers[Int(hot)], i = (Backdrop.h - h * 2 + y * 2) * Backdrop.w + x * 2
                for j in [i, i + 1, i + Backdrop.w, i + Backdrop.w + 1] { screen.pixels[j] = add(screen.pixels[j], ink) }
            }
        }
    }
}

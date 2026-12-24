// Outlook — what you see over the gun: the sky, the ground drawn a column of the screen at a time
// from near to far, as the voxel landscapes of 1992 were, and the machines, trees and smoke set
// into it by comparing distances. It uses only Foundation.

import Foundation

/// Where you are looking from. Tilting is done by sliding the picture's columns, so every
/// upright stays upright.
struct Camera {
    var at = Vec()
    var heading = 0.0
    /// How far down the screen the horizon is at its middle, and how much it slopes.
    var horizon = 80.0, slope = 0.0
    /// How many pixels off centre something is when it's as far aside as it is away.
    var reach = 250.0
}

final class Outlook {
    // Each game says how big its view is: `width`, `height` and `middle`, where the horizon goes.
    static let far = 460.0

    var camera = Camera()
    /// One over how far away each pixel is; nothing for the sky.
    private let near: UnsafeMutablePointer<Float>
    let screen: Screen
    private(set) var ahead = Point(), right = Point()
    private(set) var parts: [Make: Solid.Parts] = [:]
    private var plant = Solid()
    private(set) var look: Field
    private var sun = Vec(), haze = Vec()
    /// The lightning, or the flash of the gun, on everything.
    var glare = 0.0

    init(_ look: Field, on screen: Screen) {
        (self.look, self.screen) = (look, screen)
        near = .allocate(capacity: Outlook.width * Outlook.height)
        near.initialize(repeating: 0, count: Outlook.width * Outlook.height)
        use(look)
    }
    deinit { near.deallocate() }

    func use(_ look: Field) {
        self.look = look
        for make in [Make.scout, .medium, .heavy, .landship] { parts[make] = Solid.parts(make, look.paint) }
        plant = Solid.plant(look.growth, look.plantColor)
        (sun, haze) = (look.sunWay, look.haze)
    }

    func aim(_ camera: Camera) {
        self.camera = camera
        ahead = headed(camera.heading)
        right = Point(x: ahead.y, y: -ahead.x)
    }

    /// How far into the haze something is, from 0 to 1.
    @inline(__always) private func fog(_ z: Double) -> Double { 1 - exp(-pow(z / look.clear, 2) * 0.69) }

    // MARK: Sky

    func sky(_ clock: Double) {
        let c = camera, w = Outlook.width, h = Outlook.height, tall = 0.62
        let bands = look.sky.count - 1
        // The sky's colours from the horizon up, a pixel at a time.
        let steps = (0..<512).map { i -> Vec in
            let t = min(1, Double(i) / c.reach / tall) * Double(bands), k = min(bands - 1, Int(t))
            return blend(look.sky[k], look.sky[k + 1], t - Double(k))
        }
        let inks = steps.map { ink($0) }, below = ink(haze)
        for x in 0..<w {
            let level = c.horizon + (Double(x) - Outlook.middle.x) * c.slope
            let way = c.heading + atan((Double(x) - Outlook.middle.x) / c.reach)
            // Hills on the skyline, further than anyone can drive, that turn with you.
            let hills = (sin(way * 5 + 1) * 0.35 + sin(way * 11 + 2) * 0.22 + sin(way * 23) * 0.10 + 0.55) * 0.055 * c.reach
            let skyline = Int(level - max(0, hills))
            for y in 0..<h {
                let i = y * w + x, up = Int(level) - y
                near[i] = 0
                // Two nearby shades side by side hide the steps between them.
                let stir = ((x & 1) << 1 | (y & 1)) * 3
                screen.pixels[i] = y >= skyline ? below : inks[min(511, max(0, up + stir - 4))]
            }
            if hills > 0 {
                let hill = ink(blend(haze, look.sky[1], 0.35))
                for y in max(0, skyline)..<max(0, skyline, min(h, Int(level) + 2)) { screen.pixels[y * w + x] = hill }
            }
            if look.aurora { aurora(x, way, level, clock) }
        }
        if look.stars {
            var dice = Dice(state: 21)
            for _ in 0..<420 {
                let way = dice.roll(-3.14...3.14), up = dice.roll(0.06...0.9), bright = dice.roll(0.2...0.9)
                guard let p = high(way, up) else { continue }
                let x = Int(p.x), y = Int(p.y), glow = bright * (0.75 + 0.25 * sin(clock * 3 + way * 40))
                if y < h { screen.plot(x, y, ink(glow, glow, glow), .light) }
            }
        }
        disc()
        if look.name == "HIGH PASTURE" { clouds(clock) }
    }

    /// Where a place in the sky is on the screen.
    private func high(_ way: Double, _ up: Double) -> Point? {
        let off = turn(way - camera.heading)
        guard abs(off) < 1.2 else { return nil }
        let x = Outlook.middle.x + tan(off) * camera.reach
        return Point(x: x, y: camera.horizon + (x - Outlook.middle.x) * camera.slope - tan(up) / cos(off) * camera.reach)
    }

    private func disc() {
        guard let p = high(look.sunAt.heading, look.sunAt.up) else { return }
        let r = look.sunSize * camera.reach
        for i in 0..<9 {
            let k = 0.030 * Double(9 - i) / 9
            for y in max(0, Int(p.y - r * (1.3 + Double(i) * 0.42)))..<max(0, Int(p.y - r * (1.3 + Double(i) * 0.42)), min(Outlook.height, Int(p.y + r * (1.3 + Double(i) * 0.42)))) {
                let wide = r * (1.3 + Double(i) * 0.42), dy = Double(y) - p.y, half = max(0, wide * wide - dy * dy).squareRoot()
                screen.row(y, Int(p.x - half), Int(p.x + half), ink(look.sun * k * (look.stars ? 1 : 2)), .light)
            }
        }
        let color = ink(look.sun), low = ink(blend(look.sun, look.sky[1], 0.5))
        for y in Int(p.y - r)...Int(p.y + r) where y < Outlook.height {
            let dy = Double(y) - p.y, half = max(0, r * r - dy * dy).squareRoot(), t = dy / r
            // The evening sun goes down in slices.
            if look.hour == "DUSK", t > 0, Int(t * 22) % 4 == 0 { continue }
            screen.row(y, Int(p.x - half), Int(p.x + half), mix(color, low, Int(max(0, t) * 220)))
        }
        if look.stars {
            screen.disc(p + Point(x: r * 0.3, y: -r * 0.2), r * 0.22, 0xFFC4D0E4)
            screen.disc(p + Point(x: -r * 0.35, y: r * 0.3), r * 0.15, 0xFFC8D4E8)
        }
    }

    private func aurora(_ x: Int, _ way: Double, _ level: Double, _ clock: Double) {
        for band in 0..<2 {
            let b = Double(band), wave = sin(way * 3 + clock * 0.13 + b * 2) * 0.09 + sin(way * 7 - clock * 0.21 + b) * 0.04
            let foot = level - (0.24 + b * 0.13 + wave) * camera.reach
            let bright = max(0, 0.55 + 0.45 * sin(way * 2 - clock * 0.17 + b * 3)) * (0.6 + 0.4 * sin(way * 60 + clock * 1.1 + sin(way * 21) * 3))
            let tall = 0.20 * camera.reach
            for y in max(0, Int(foot - tall))..<max(0, Int(foot - tall), min(Outlook.height, Int(foot))) {
                let t = (foot - Double(y)) / tall, k = bright * (1 - t) * min(1, t * 9) * 0.55
                screen.plot(x, y, ink(k * (0.15 + t * 0.6), k * (0.95 - t * 0.5), k * (0.55 + t * 0.3)), .light)
            }
        }
    }

    private func clouds(_ clock: Double) {
        var dice = Dice(state: 8)
        for _ in 0..<16 {
            let way = dice.roll(-3.14...3.14) + clock * 0.002, up = dice.roll(0.10...0.42), big = dice.roll(0.05...0.10) * camera.reach
            let lumps = (0..<6).map { _ in (dice.roll(-1.7...1.7), dice.roll(0.4...0.9)) }
            guard let p = high(way, up) else { continue }
            for (shift, color) in [(big * 0.16, 0xFFB4CBE0 as Ink), (0, 0xFFF2F7FC)] {
                for (x, r) in lumps {
                    // Flat underneath.
                    let at = Point(x: p.x + x * big, y: p.y + shift), wide = r * big * (1 - abs(x) * 0.28)
                    for y in Int(at.y - wide)...Int(at.y) where y >= 0 && y < Outlook.height {
                        let dy = Double(y) - at.y, half = max(0, wide * wide - dy * dy).squareRoot()
                        screen.row(y, Int(at.x - half), Int(at.x + half), color, .veil(215))
                    }
                }
            }
        }
    }

    // MARK: Ground

    func ground(_ land: Land) {
        let w = Outlook.width, tall = Outlook.height, c = camera, pixels = screen.pixels, near = near
        // The distances to look at, further apart the further off.
        var stops: [(z: Double, fog: UInt32, w: Float)] = [], z = 0.8
        while z < Outlook.far {
            stops.append((z, UInt32(min(256, fog(z) * 256)), Float(1 / z)))
            z += max(0.16, z * 0.0075)
        }
        let top = land.top + 3, haze = ink(haze), glare = ink(self.glare * 0.5, self.glare * 0.5, self.glare * 0.55), lit = self.glare > 0.02
        let ahead = ahead, right = right, reach = c.reach
        let list = stops
        DispatchQueue.concurrentPerform(iterations: 8) { slice in
            list.withUnsafeBufferPointer { stops in
                for x in w * slice / 8..<w * (slice + 1) / 8 {
                    let aside = (Double(x) + 0.5 - Outlook.middle.x) / reach
                    let dx = ahead.x + right.x * aside, dy = ahead.y + right.y * aside
                    let level = c.horizon + (Double(x) - Outlook.middle.x) * c.slope
                    var edge = tall
                    for stop in stops {
                        let z = stop.z, gx = c.at.x + dx * z, gy = c.at.y + dy * z
                        let y = Int(level + (c.at.z - land.height(gx, gy)) * reach / z)
                        guard y < edge else { continue }
                        var color = land.colors[(Int(gy.rounded(.down)) & Land.mask) << 10 + (Int(gx.rounded(.down)) & Land.mask)]
                        if z < 60 {
                            // Close to, a finer grain than a metre.
                            let a = Int(gx * 5), b = Int(gy * 5), h = (a &* 374761393 &+ b &* 668265263) ^ (a &* 91 &+ b &* 57)
                            let speck = (h ^ (h >> 7)) & 31
                            color = dim(color, 256 - speck * Int(60 - z) / 60)
                        }
                        color = mix(color, haze, Int(stop.fog))
                        if lit { color = add(color, glare) }
                        let from = max(0, y)
                        var i = from * w + x
                        for _ in from..<edge {
                            pixels[i] = color
                            near[i] = stop.w
                            i += w
                        }
                        edge = from
                        if edge == 0 { break }
                        if level + (c.at.z - top) * reach / z > Double(edge) { break }
                    }
                }
            }
        }
    }

    // MARK: Solids

    /// A place on the screen, and one over how far away it is, or nil when it's behind.
    func place(_ p: Vec) -> (Point, Double)? {
        let way = Land.way(camera.at, p), flat = Point(x: way.x, y: way.y), z = flat.along(ahead)
        guard z > 0.4 else { return nil }
        let x = Outlook.middle.x + flat.along(right) / z * camera.reach
        return (Point(x: x, y: camera.horizon + (x - Outlook.middle.x) * camera.slope - way.z / z * camera.reach), 1 / z)
    }

    /// Fills a flat side, where nothing is nearer.
    private func fill(_ corners: [Vec], _ color: Ink) {
        // Aside, up and away from the eye, cut off just in front of it.
        let seen = corners.map { c -> Vec in
            let way = Land.way(camera.at, c), flat = Point(x: way.x, y: way.y)
            return Vec(flat.along(right), way.z, flat.along(ahead))
        }
        var spots: [(x: Double, y: Double, w: Double)] = [], before = seen[seen.count - 1]
        func add(_ v: Vec) {
            let x = Outlook.middle.x + v.x / v.z * camera.reach
            spots.append((x, camera.horizon + (x - Outlook.middle.x) * camera.slope - v.y / v.z * camera.reach, 1 / v.z))
        }
        for v in seen {
            if (v.z > 0.5) != (before.z > 0.5) { add(before + (v - before) * ((0.5 - before.z) / (v.z - before.z))) }
            if v.z > 0.5 { add(v) }
            before = v
        }
        guard spots.count > 2 else { return }
        let top = spots.map(\.y).min()!, bottom = spots.map(\.y).max()!
        let first = max(0, Int((top - 0.5).rounded(.up))), last = min(Outlook.height - 1, Int((bottom - 0.5).rounded(.up)) - 1)
        guard first <= last else { return }
        for y in first...last {
            let mid = Double(y) + 0.5
            var l = (x: Double.infinity, w: 0.0), r = (x: -Double.infinity, w: 0.0), a = spots[spots.count - 1]
            for b in spots {
                if (a.y <= mid) != (b.y <= mid) {
                    let t = (mid - a.y) / (b.y - a.y), x = a.x + (b.x - a.x) * t, w = a.w + (b.w - a.w) * t
                    if x < l.x { l = (x, w) }
                    if x > r.x { r = (x, w) }
                }
                a = b
            }
            let from = max(0, Int((l.x - 0.5).rounded(.up))), to = min(Outlook.width, Int((r.x - 0.5).rounded(.up)))
            guard from < to else { continue }
            let step = (r.w - l.w) / max(0.001, r.x - l.x)
            var w = l.w + (Double(from) + 0.5 - l.x) * step, i = y * Outlook.width + from
            for _ in from..<to {
                if Float(w) >= near[i] {
                    near[i] = Float(w)
                    screen.pixels[i] = color
                }
                w += step
                i += 1
            }
        }
    }

    /// Three directions something stands along: ahead, to its right and up.
    struct Stance {
        var x: Vec, y: Vec, z: Vec, at: Vec
        init(at: Vec, heading: Double, pitch: Double = 0, roll: Double = 0) {
            let f = headed(heading), flat = Vec(f.x, f.y, 0), side = Vec(f.y, -f.x, 0), up = Vec(0, 0, 1)
            x = flat * cos(pitch) + up * sin(pitch)
            let above = up * cos(pitch) - flat * sin(pitch)
            y = side * cos(roll) - above * sin(roll)
            z = above * cos(roll) + side * sin(roll)
            self.at = at
        }
        func callAsFunction(_ p: Vec) -> Vec { at + x * p.x + y * p.y + z * p.z }
        func along(_ p: Vec) -> Vec { x * p.x + y * p.y + z * p.z }
    }

    func draw(_ shape: Solid, _ stance: Stance, size: Double = 1, burnt: Bool = false, flash: Double = 0) {
        let way = Land.way(camera.at, stance.at), z = Point(x: way.x, y: way.y).length
        let hide = Int(fog(z) * 256), haze = ink(haze)
        for face in shape.faces {
            let normal = stance.along(face.normal)
            guard dot(normal, Land.way(camera.at, stance(face.corners[0] * size))) < 0 else { continue }
            let lit = max(0, dot(normal, sun)), up = 0.5 + normal.z * 0.5
            var color = burnt ? Vec(0.13, 0.11, 0.11) + face.color * 0.05 : face.color
            if !face.glows || burnt { color = color * (look.shade * (1.1 + 0.6 * up) + look.sunlight * lit) }
            if flash > 0 { color = blend(color, Vec(1, 1, 0.9), flash * 0.8) }
            color += Vec(repeating: glare * 0.3)
            fill(face.corners.map { stance($0 * size) }, mix(ink(color), haze, hide))
        }
    }

    /// A turret blown off its tank, turning over in the air.
    func turret(_ make: Make, _ at: Vec, _ heading: Double, _ tumble: Double) {
        guard let parts = parts[make] else { return }
        draw(parts.turret, Stance(at: at, heading: heading, pitch: tumble, roll: tumble * 0.7), burnt: true)
    }

    func plants(_ all: [Plant], _ time: Double) {
        for p in all {
            let way = Land.way(Point(x: camera.at.x, y: camera.at.y), p.at), z = way.along(ahead)
            guard z > 2, z < 330, abs(way.along(right)) < z * Outlook.middle.x / camera.reach + 8 else { continue }
            var pitch = 0.0
            if let fell = p.fell { pitch = -min(1.5, pow((time - fell) * 1.9, 2)) }
            draw(plant, Stance(at: Vec(p.at.x, p.at.y, p.z), heading: p.way, pitch: pitch), size: p.size)
        }
    }

    func crate(_ at: Point, _ z: Double, _ clock: Double) {
        draw(Solid.crate, Stance(at: Vec(at.x, at.y, z + 0.4 + 0.3 * sin(clock * 3)), heading: clock * 0.8), size: 1.2)
        for i in 0..<14 { puff(Vec(at.x, at.y, z + 4 + Double(i) * 2.2), 0.35, ink(0.05, 0.28, 0.12), .light, least: 0.8) }
    }

    /// A round blot of light or smoke, cut off by whatever is in front of it.
    func puff(_ at: Vec, _ radius: Double, _ color: Ink, _ blend: Screen.Blend, least: Double = 0, most: Double = 120) {
        guard let (p, w) = place(at) else { return }
        let r = min(most, max(least, radius * w * camera.reach))
        guard r > 0.35, p.x + r > 0, p.x - r < Double(Outlook.width), p.y + r > 0, p.y - r < Double(Outlook.height) else { return }
        // A little nearer than it is, so that it doesn't cut into the ground it's on.
        let front = Float(1 / max(0.3, 1 / w - radius * 0.7))
        for y in max(0, Int(p.y - r))...max(0, min(Outlook.height - 1, Int(p.y + r))) {
            let dy = Double(y) + 0.5 - p.y, half = max(0, r * r - dy * dy).squareRoot()
            let from = max(0, Int((p.x - half).rounded())), to = min(Outlook.width, max(Int((p.x - half).rounded()) + 1, Int((p.x + half).rounded())))
            guard from < to else { continue }
            for i in y * Outlook.width + from..<y * Outlook.width + to where near[i] <= front {
                switch blend {
                case .solid: screen.pixels[i] = color
                case .light: screen.pixels[i] = add(screen.pixels[i], color)
                case .veil(let amount): screen.pixels[i] = mix(screen.pixels[i], color, amount)
                }
            }
        }
    }

    /// A straight streak of light between two places, cut off by whatever is in front of it.
    func streak(_ from: Vec, _ to: Vec, _ radius: Double, _ color: Ink, least: Double = 0.5, most: Double = 14) {
        func seen(_ p: Vec) -> Vec {
            let way = Land.way(camera.at, p), flat = Point(x: way.x, y: way.y)
            return Vec(flat.along(right), way.z, flat.along(ahead))
        }
        var a = seen(from), b = seen(to)
        guard max(a.z, b.z) > 0.6 else { return }
        if a.z < 0.6 { a += (b - a) * ((0.6 - a.z) / (b.z - a.z)) }
        if b.z < 0.6 { b += (a - b) * ((0.6 - b.z) / (a.z - b.z)) }
        func spot(_ v: Vec) -> Vec {
            let x = Outlook.middle.x + v.x / v.z * camera.reach
            return Vec(x, camera.horizon + (x - Outlook.middle.x) * camera.slope - v.y / v.z * camera.reach, 1 / v.z)
        }
        let p = spot(a), q = spot(b), wide = abs(q.x - p.x) > abs(q.y - p.y)
        // A step to each row or column, whichever it crosses more of, and as thick as it's near.
        let (start, end) = wide ? (p.x, q.x) : (p.y, q.y), limit = Double(wide ? Outlook.width : Outlook.height)
        let low = max(0, min(start, end)), high = min(limit - 1, max(start, end))
        guard low <= high else { return }
        for i in Int(low)...Int(high) {
            let t = abs(end - start) < 0.5 ? 0 : clamp((Double(i) - start) / (end - start), 0, 1), v = p + (q - p) * t
            let r = min(most, max(least, radius * v.z * camera.reach)), mid = wide ? v.y : v.x, front = Float(v.z)
            let across = wide ? Outlook.height : Outlook.width
            for j in max(0, Int((mid - r).rounded()))..<max(0, Int((mid - r).rounded()), min(across, Int((mid + r).rounded()) + 1)) {
                let k = wide ? j * Outlook.width + i : i * Outlook.width + j
                if near[k] <= front { screen.pixels[k] = add(screen.pixels[k], color) }
            }
        }
    }

    /// Snow or ash blowing past, which wraps round in a box that goes with you.
    func weather(_ clock: Double) {
        guard look.weather != .none else { return }
        var dice = Dice(state: 4)
        let snow = look.weather == .snow, box = 34.0
        for _ in 0..<260 {
            let p = Vec(dice.roll(0...box), dice.roll(0...box), dice.roll(0...box)), pace = dice.roll(0.7...1.3)
            var q = p + Vec(clock * (snow ? 2.2 : 4) * pace, sin(clock * pace + p.x) * 0.8, clock * (snow ? -3.2 : 1.4) * pace) - camera.at
            q = Vec(q.x - box * (q.x / box).rounded(), q.y - box * (q.y / box).rounded(), q.z - box * (q.z / box).rounded())
            puff(camera.at + q, snow ? 0.045 : 0.05, snow ? 0xFFDDE8FF : ink(1, 0.45 * pace, 0.1), .veil(snow ? 190 : 230), least: 0.6)
        }
    }
}

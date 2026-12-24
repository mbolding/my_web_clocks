// Picture — draws the flight on the screen: the bars, the drones, the bosses, the ship and
// the readings along the top.

import Foundation

/// Something small and bright flying off an explosion.
struct Spark { var at: Point, going: Point, hue: Double, life: Double, age = 0.0 }

final class Picture {
    let models = Models()
    let backdrop = Backdrop()

    func draw(_ flight: Flight, sparks: [Spark], clock: Double, on screen: Screen) {
        let time = flight.time, look = flight.look
        let beat = 1 - (time * look.tempo / 60).truncatingRemainder(dividingBy: 1)
        backdrop.draw(look.look, time, beat, on: screen)
        for bar in flight.bars { copper(bar, ridden: flight.riding.map { abs($0.y - bar.y) < 0.01 } ?? false, beat, screen) }
        if look.look == .sky { backdrop.water(time, screen) }

        if let boss = flight.boss, !boss.dead {
            switch boss {
            case let glenz as Glenz: draw(glenz, screen)
            case let twister as Twister: draw(twister, screen)
            case let snake as Snake: draw(snake, screen)
            default: break
            }
        }
        for foe in flight.foes {
            let frames = models.foes[foe.kind]!, rate = foe.kind == .cube ? 11.0 : 14.0
            // A mine blinks faster as it is about to go off.
            var flash = foe.hurt > 0 && Int(clock * 30) % 2 == 0 ? 130 : 0
            if foe.kind == .mine, foe.wait < 1.2, Int(foe.wait * 12) % 2 == 0 { flash = 130 }
            let spot = foe.at + foe.step
            if foe.disk { screen.ring(spot, foe.kind.radius + 5 + sin(clock * 9) * 1.5, hue(clock * 1.5, 0.9)) }
            screen.draw(frames[Int(foe.age * rate) % frames.count], spot, flash: flash)
        }
        for disk in flight.disks {
            screen.ring(disk.at, 12 + sin(clock * 8) * 2, ink(0.4, 0.6, 1))
            screen.draw(models.disk[Int(disk.age * 10) % models.disk.count], disk.at)
        }
        for shot in flight.shots { draw(shot, screen) }
        ship(flight, clock, screen)
        for spark in sparks {
            let left = 1 - spark.age / spark.life
            let c = left > 0.7 ? 0xFFFFFFFF : hue(spark.hue, left * 1.3)
            screen.plot(Int(spark.at.x), Int(spark.at.y), c, .light)
            if left > 0.4 {
                screen.plot(Int(spark.at.x) + 1, Int(spark.at.y), c, .light)
                screen.plot(Int(spark.at.x), Int(spark.at.y) + 1, c, .light)
            }
        }
        for bullet in flight.bullets { draw(bullet, clock, screen) }
    }

    /// A bright rounded bar of light, brighter still with the ship inside.
    private func copper(_ bar: Bar, ridden: Bool, _ beat: Double, _ screen: Screen) {
        guard bar.half > 1 else { return }
        let strength = ridden ? 0.62 + 0.2 * beat : 0.3 + 0.08 * beat
        for y in Int(bar.y - bar.half)...Int(bar.y + bar.half) {
            let x = max(0, 1 - abs(Double(y) - bar.y) / bar.half), b = x * (2 - x)
            let c = hue(bar.hue, b * strength), white = pow(b, 7) * strength * 0.55
            screen.row(y, 0, Screen.width, dim(0, 0), .veil(Int(b * 90)))
            screen.row(y, 0, Screen.width, add(c, ink(white, white, white)), .light)
        }
    }

    private func draw(_ shot: Shot, _ screen: Screen) {
        let x = Int(shot.at.x), y = Int(shot.at.y), slant = shot.going.y / shot.going.x
        for i in 0..<9 {
            screen.plot(x - i, Int((shot.at.y - Double(i) * slant).rounded()), i < 4 ? 0xFFFFFFE0 : ink(1, 0.62 - Double(i) * 0.05, 0.15))
        }
        if shot.bite >= 1 { screen.row(y - 1, x - 5, x, ink(0.8, 0.5, 0.1), .light) }
    }

    private func draw(_ bullet: Bullet, _ clock: Double, _ screen: Screen) {
        let blink = Int(clock * 16) % 2 == 0
        if bullet.needle {
            let way = bullet.going.unit * 5.5, side = Point(x: -way.y, y: way.x) * 0.38
            screen.fill([bullet.at + way * 1.5, bullet.at + side * 1.7, bullet.at - way * 1.5, bullet.at - side * 1.7], 0xFF100018)
            screen.fill([bullet.at + way * 1.2, bullet.at + side, bullet.at - way * 1.2, bullet.at - side], blink ? 0xFF50F0FF : 0xFF20B0FF)
            screen.line(bullet.at - way * 0.4, bullet.at + way * 0.7, 0xFFFFFFFF)
        } else {
            screen.disc(bullet.at, 4.4, 0xFF180010)
            screen.disc(bullet.at, 3.4, blink ? 0xFFFF4FA8 : 0xFFFF2080)
            screen.disc(bullet.at, 1.7, 0xFFFFF0F8)
        }
    }

    // MARK: The ship

    private func ship(_ flight: Flight, _ clock: Double, _ screen: Screen) {
        guard flight.away == nil else { return }
        let at = flight.at
        if flight.beam > 0 { beam(flight, clock, screen) }
        for bob in flight.bobs { screen.draw(models.bob, bob) }
        if flight.safe > 0, Int(clock * 14) % 2 == 0 { return }
        // The flame, flickering.
        let long = 9 + 4 * sin(clock * 61) + 3 * sin(clock * 37)
        for i in 0..<Int(long) {
            let t = Double(i) / long, half = Int((1 - t) * 2.6)
            screen.box(Int(at.x) - 11 - i, Int(at.y.rounded()) - half, 1, half * 2 + 1, t < 0.3 ? 0xFFFFFFD0 : ink(1, 0.7 - t * 0.6, 0.15), .light)
        }
        let frame = 3 + Int((flight.bank * 3).rounded())
        screen.draw(models.ship[max(0, min(6, frame))], at)
        if flight.riding != nil {
            screen.ring(at, 17 + sin(clock * 20), hue(flight.beamHue, 0.55))
        }
        // With the bobs drawn in, a dot shows the part of the ship that counts.
        if flight.focus > 0.5 {
            screen.disc(at, 2.6, 0xFFFFFFFF)
            screen.disc(at, 1.3, 0xFFFF3060)
        }
    }

    private func beam(_ flight: Flight, _ clock: Double, _ screen: Screen) {
        let half = flight.beam + sin(clock * 50) * 1.2, from = Int(flight.at.x) + 14
        for y in Int(flight.at.y - half)...Int(flight.at.y + half) {
            let d = abs(Double(y) - flight.at.y) / half, start = from + Int(d * d * 16)
            let bright = 1 - d * d
            let c = add(hue(flight.beamHue + d * 0.35 - clock * 2, bright), ink(pow(bright, 4), pow(bright, 4), pow(bright, 4)))
            screen.row(y, start, Screen.width, c, .veil(Int(120 + 136 * bright)))
        }
        screen.disc(Point(x: Double(from), y: flight.at.y), half * 0.7, 0xFFFFFFFF, .veil(200))
    }

    // MARK: Bosses

    private static let corners: [Spot3] = (0..<8).map { Spot3($0 & 1 == 0 ? -1 : 1, $0 & 2 == 0 ? -1 : 1, $0 & 4 == 0 ? -1 : 1) }
    /// Each side of a cube as its axis and the way round its corners, to be raised in the
    /// middle into four faces.
    private static let sides: [(out: Spot3, round: [Int])] = [
        ([1, 0, 0], [1, 3, 7, 5]), ([-1, 0, 0], [0, 4, 6, 2]), ([0, 1, 0], [2, 6, 7, 3]),
        ([0, -1, 0], [0, 1, 5, 4]), ([0, 0, 1], [4, 5, 7, 6]), ([0, 0, -1], [0, 2, 3, 1]),
    ]

    private func draw(_ boss: Glenz, _ screen: Screen) {
        let t = boss.age, turn = Turn(x: t * 0.9, y: t * 0.7, z: t * 0.4)
        let swell = 1.25 + 0.55 * sin(t * 0.8), size = 27.0
        func flat(_ p: Spot3) -> Point {
            let q = turn(p), near = 1 + q.z * 0.09
            return Point(x: boss.at.x + q.x * size * near, y: boss.at.y - q.y * size * near)
        }
        var faces: [(points: [Point], ink: Ink, front: Bool)] = []
        for (i, side) in Picture.sides.enumerated() {
            for j in 0..<4 {
                // Faces go in an order that takes them from all over.
                guard (i * 4 + j) * 7 % Glenz.faces < boss.facesLeft else { continue }
                let a = Picture.corners[side.round[j]], b = Picture.corners[side.round[(j + 1) % 4]], c = side.out * swell
                let points = [flat(a), flat(b), flat(c)]
                let winding = (points[1].x - points[0].x) * (points[2].y - points[0].y) - (points[1].y - points[0].y) * (points[2].x - points[0].x)
                let n = turn(unit(a + b + c)), lit = 0.35 + 0.65 * max(0, dot(n, unit([-0.4, 0.6, 0.7])))
                let shade = (i / 2 + j) % 2 == 0 ? hue(t * 0.04, lit) : ink(lit, lit, lit * 1.05)
                faces.append((points, boss.hurt > 0 && Int(t * 20) % 2 == 0 ? mix(shade, 0xFFFFFFFF, 60) : shade, winding < 0))
            }
        }
        for face in faces where !face.front { screen.fill(face.points, dim(face.ink, 150), .veil(110)) }
        core(boss.at, boss.bare ? 15 : 11, hot: boss.hurt > 0 && boss.bare, t, screen)
        for face in faces where face.front {
            screen.fill(face.points, face.ink, .veil(128))
            for i in 0..<3 { screen.line(face.points[i], face.points[(i + 1) % 3], ink(0.28, 0.26, 0.34), .light) }
        }
    }

    /// The glowing heart of a thing.
    private func core(_ at: Point, _ radius: Double, hot: Bool, _ t: Double, _ screen: Screen) {
        let r = radius + sin(t * 9) * 1.5
        screen.disc(at, r + 5, ink(0.3, 0.06, 0.12), .light)
        screen.disc(at, r + 2, ink(0.3, 0.1, 0.1), .light)
        screen.disc(at, r, 0xFFC01838)
        screen.disc(at + Point(x: -1, y: -1), r * 0.78, 0xFFFF5040)
        screen.disc(at + Point(x: -2, y: -2), r * 0.45, 0xFFFFC080)
        screen.disc(at + Point(x: -3, y: -3), r * 0.18, 0xFFFFFFFF)
        if hot { screen.disc(at, r, 0xFFFFFFFF, .veil(140)) }
    }

    private func draw(_ boss: Twister, _ screen: Screen) {
        let reach = Twister.size * 2.0.squareRoot(), center = boss.at.x
        for y in 0..<Screen.height {
            let turn = boss.angle(Double(y)), dark = Double(y) < 14 ? Double(y) / 14 : 1
            for side in 0..<4 {
                let a = turn + Double(side) * .pi / 2, facing = cos(a)
                guard facing > 0 else { continue }
                let from = center + sin(a - .pi / 4) * reach, to = center + sin(a + .pi / 4) * reach
                let check = ((y + Int(boss.age * 22)) / 12) & 1 == 0
                let tone = (0.1 + 0.62 * facing * facing) * dark
                let c = check ? hue(Double(side) * 0.25 + 0.08, tone) : ink(tone * 0.95, tone * 0.9, tone * 1.05)
                let x0 = Int(from.rounded()), x1 = Int(to.rounded())
                screen.row(y, x0, x1, c)
                // Half of each side is checked the other way, and its edges catch the light.
                let half = (x0 + x1) / 2
                screen.row(y, half, x1, check ? ink(tone * 0.95, tone * 0.9, tone * 1.05) : hue(Double(side) * 0.25 + 0.08, tone))
                screen.plot(x0, y, ink(tone + 0.25, tone + 0.25, tone + 0.3))
                screen.plot(x1 - 1, y, 0xFF0A0614, .veil(150))
            }
        }
        for port in boss.ports {
            let facing = boss.facing(port), at = boss.spot(port)
            guard facing > 0.05 else { continue }
            oval(at, 13 * facing, 13, 0xFF14101E, screen)
            oval(at, 11 * facing, 11, port.health > 0 ? ink(0.6, 0.62, 0.74) : 0xFF2A2430, screen)
            oval(at, 8.5 * facing, 8.5, 0xFF14101E, screen)
            guard port.health > 0 else { continue }
            let open = facing > 0.15 ? 1.0 : 0.5, left = port.health / (boss.whole / 5)
            oval(at, 7 * facing, 7, boss.hurt > 0 && facing > 0.15 && Int(boss.age * 20) % 2 == 0 ? 0xFFFFFFFF : ink(open, 0.75 * left * open, 0.15), screen)
            oval(at + Point(x: -1.5 * facing, y: -1.5), 3 * facing, 3, 0xFFFFF0D0, screen)
        }
    }

    private func oval(_ at: Point, _ wide: Double, _ tall: Double, _ ink: Ink, _ screen: Screen) {
        for y in Int((at.y - tall).rounded(.up))...Int(at.y + tall) {
            let d = (Double(y) - at.y) / tall, half = wide * max(0, 1 - d * d).squareRoot()
            screen.row(y, Int((at.x - half).rounded()), Int((at.x + half).rounded()) + 1, ink)
        }
    }

    private func draw(_ boss: Snake, _ screen: Screen) {
        let order = (0..<boss.length).map { ($0, boss.ball($0)) }.sorted { ($0.1.near, -$0.0) < ($1.1.near, -$1.0) }
        let hit = boss.hurt > 0 && Int(boss.age * 20) % 2 == 0
        for (i, ball) in order {
            let r = boss.radius(i) * (1 + ball.near * 0.12), which = max(0, min(11, Int((r - 4).rounded())))
            screen.draw(models.balls[which], ball.at, flash: hit ? 40 : 0)
        }
        screen.draw(models.head[boss.looks > 0 ? 0 : 1], boss.at, flash: hit ? 80 : 0)
    }

    // MARK: Readings

    func readings(_ flight: Flight, best: Int, clock: Double, on screen: Screen) {
        for y in 0..<14 { screen.row(y, 0, Screen.width, 0xFF000000, .veil(215 - y * 10)) }
        screen.write(Picture.padded(flight.score, 7), 6, 3) { ink(1, 0.95 - Double($0) * 0.07, 0.75 - Double($0) * 0.1) }
        if flight.times > 1 { screen.write("X\(flight.times)", 70, 3, hue(clock, 1)) }

        // The charge, in the colour of the bar that filled it.
        let left = 132, wide = 120, full = flight.charge >= 1
        screen.box(left - 1, 3, wide + 2, 7, ink(0.35, 0.3, 0.42))
        screen.box(left, 4, wide, 5, 0xFF0A0614)
        for x in 0..<Int(flight.charge * Double(wide)) {
            let glow = full ? 0.75 + 0.25 * sin(clock * 12 - Double(x) * 0.15) : 0.8
            for y in 0..<5 { screen.plot(left + x, 4 + y, hue(flight.beamHue + Double(x) * 0.002, glow * (1 - abs(Double(y) - 1.5) * 0.2))) }
        }
        // It takes this much to light the beam.
        screen.box(left + wide / 4, 4, 1, 5, 0xFFFFFFFF, .veil(150))

        for i in 0..<Flight.maxPower { screen.box(266 + i * 7, 4, 5, 5, i < flight.power ? 0xFF50A0FF : 0xFF242038) }
        screen.write("*", 330, 3, 0xFFFF7040)
        screen.write("\(max(0, flight.ships))", 342, 3)

        if let boss = flight.boss, !boss.dead, boss.age > 1.2 {
            let wide = 200, x = (Screen.width - wide) / 2
            screen.box(x - 1, 205, wide + 2, 5, 0xFF0A0614)
            screen.box(x, 206, wide, 3, 0xFF3A1020)
            screen.box(x, 206, Int(Double(wide) * boss.left), 3, 0xFFFF4050)
        }
    }

    static func padded(_ number: Int, _ digits: Int) -> String {
        let text = String(number)
        return String(repeating: "0", count: max(0, digits - text.count)) + text
    }

    /// The seven rows of chrome lettering: sky, a dark horizon, then warm ground, with a gleam.
    static func chrome(_ row: Int) -> Ink {
        [0xFF3A62D8, 0xFF86B4F4, 0xFFE6F6FF, 0xFF5A2038, 0xFFB05A34, 0xFFF0A050, 0xFFFFE090][row]
    }
}

extension Screen {
    static let width = 384, height = 216
}

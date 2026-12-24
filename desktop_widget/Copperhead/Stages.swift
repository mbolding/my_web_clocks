// Stages — what comes at you and when. Times are in bars of the music, four beats each, so
// the waves arrive with it.

import Foundation

struct Wave {
    enum Path {
        /// Across from the right on a wave.
        case sine(y: Double, swing: Double, speed: Double)
        /// In from the right, round in a loop, and on out to the left; `up` is which way it turns.
        case loop(y: Double, up: Bool, speed: Double)
        /// Comes to a spot, stays some seconds, and goes on out to the left.
        case hover(x: Double, y: Double, stay: Double)
        /// Down from the top, or up from the bottom, drifting left.
        case drop(x: Double, up: Bool, speed: Double)
        /// Across from the right, edging towards you.
        case hunt(y: Double, speed: Double)
    }
    var bar: Double
    var kind: Foe.Kind
    var path: Path
    var count = 1
    /// Seconds between one and the next, and how far each is moved from the last.
    var gap = 0.28
    var step = Point()
    /// The last of them carries a disk.
    var disk = false

    init(_ bar: Double, _ kind: Foe.Kind, _ path: Path, count: Int = 1, gap: Double = 0.28,
         step: Point = Point(), disk: Bool = false) {
        (self.bar, self.kind, self.path, self.count, self.gap, self.step, self.disk) = (bar, kind, path, count, gap, step, disk)
    }
}

struct Stage {
    enum Look { case sky, plasma, fire }
    var name: String
    var look: Look
    /// Beats a minute, which the music, the waves and the lights all keep to.
    var tempo: Double
    var copper: Int
    var waves: [Wave]
    /// The bar the boss arrives in.
    var bossBar: Double

    var bar: Double { 240 / tempo }

    static let all = [
        Stage(name: "COPPER SKY", look: .sky, tempo: 125, copper: 2, waves: [
            Wave(2, .dart, .sine(y: 70, swing: 22, speed: 95), count: 6),
            Wave(4, .dart, .sine(y: 140, swing: 22, speed: 95), count: 6, disk: true),
            Wave(6, .dart, .loop(y: 60, up: false, speed: 120), count: 6, gap: 0.2),
            Wave(7.5, .dart, .loop(y: 150, up: true, speed: 120), count: 6, gap: 0.2),
            Wave(9, .ring, .sine(y: 100, swing: 45, speed: 60), count: 4, gap: 0.6, disk: true),
            Wave(11, .dart, .hunt(y: 40, speed: 130), count: 5, gap: 0.35, step: Point(y: 32)),
            Wave(13, .eye, .hover(x: 290, y: 60, stay: 6)),
            Wave(13.5, .eye, .hover(x: 290, y: 150, stay: 6), disk: true),
            Wave(16.5, .ring, .drop(x: 330, up: false, speed: 55), count: 4, gap: 0.5),
            Wave(17.5, .ring, .drop(x: 350, up: true, speed: 55), count: 4, gap: 0.5),
            Wave(19.5, .dart, .loop(y: 105, up: true, speed: 150), count: 8, gap: 0.16),
            Wave(21, .cube, .sine(y: 108, swing: 12, speed: 38), disk: true),
            Wave(23, .dart, .sine(y: 50, swing: 14, speed: 110), count: 7),
            Wave(23, .dart, .sine(y: 165, swing: 14, speed: 110), count: 7),
            Wave(25.5, .mine, .sine(y: 40, swing: 5, speed: 42), count: 5, gap: 0.3, step: Point(y: 34)),
            Wave(28, .ring, .sine(y: 108, swing: 70, speed: 75), count: 6, gap: 0.4, disk: true),
            Wave(30, .dart, .hunt(y: 108, speed: 150), count: 6, gap: 0.3),
        ], bossBar: 33),
        Stage(name: "PLASMA CANYON", look: .plasma, tempo: 132, copper: 3, waves: [
            Wave(2, .dart, .loop(y: 70, up: false, speed: 140), count: 8, gap: 0.16),
            Wave(3.5, .dart, .loop(y: 145, up: true, speed: 140), count: 8, gap: 0.16, disk: true),
            Wave(5.5, .mine, .sine(y: 50, swing: 30, speed: 48), count: 4, gap: 0.8, step: Point(y: 35)),
            Wave(8, .cube, .sine(y: 75, swing: 10, speed: 40)),
            Wave(9, .cube, .sine(y: 145, swing: 10, speed: 40), disk: true),
            Wave(11, .ring, .drop(x: 300, up: true, speed: 70), count: 5, gap: 0.35),
            Wave(12, .ring, .drop(x: 340, up: false, speed: 70), count: 5, gap: 0.35),
            Wave(14, .dart, .hunt(y: 60, speed: 150), count: 8, gap: 0.22, step: Point(y: 12)),
            Wave(16, .eye, .hover(x: 300, y: 108, stay: 7), disk: true),
            Wave(16.5, .ring, .sine(y: 50, swing: 14, speed: 60), count: 4, gap: 0.6),
            Wave(17.5, .ring, .sine(y: 165, swing: 14, speed: 60), count: 4, gap: 0.6),
            Wave(20.5, .mine, .drop(x: 360, up: false, speed: 34), count: 4, gap: 0.5, step: Point(x: -45)),
            Wave(22, .dart, .sine(y: 108, swing: 75, speed: 120), count: 12, gap: 0.18, disk: true),
            Wave(24.5, .eye, .hover(x: 280, y: 50, stay: 6)),
            Wave(24.5, .eye, .hover(x: 280, y: 165, stay: 6)),
            Wave(26, .cube, .sine(y: 108, swing: 8, speed: 45), disk: true),
            Wave(29, .dart, .loop(y: 108, up: true, speed: 170), count: 10, gap: 0.13),
            Wave(30, .dart, .hunt(y: 30, speed: 160), count: 6, gap: 0.25, step: Point(y: 30)),
        ], bossBar: 33),
        Stage(name: "THE BURNING DISK", look: .fire, tempo: 140, copper: 3, waves: [
            Wave(2, .ring, .sine(y: 60, swing: 30, speed: 80), count: 5, gap: 0.35),
            Wave(3, .ring, .sine(y: 150, swing: 30, speed: 80), count: 5, gap: 0.35, disk: true),
            Wave(5, .dart, .hunt(y: 30, speed: 170), count: 10, gap: 0.2, step: Point(y: 18)),
            Wave(7.5, .cube, .sine(y: 50, swing: 6, speed: 46)),
            Wave(7.5, .cube, .sine(y: 165, swing: 6, speed: 46), disk: true),
            Wave(9.5, .mine, .sine(y: 108, swing: 60, speed: 55), count: 6, gap: 0.55),
            Wave(12, .eye, .hover(x: 310, y: 55, stay: 6)),
            Wave(12.3, .eye, .hover(x: 270, y: 108, stay: 6), disk: true),
            Wave(12.6, .eye, .hover(x: 310, y: 160, stay: 6)),
            Wave(16.5, .dart, .loop(y: 50, up: false, speed: 180), count: 10, gap: 0.12),
            Wave(17.5, .dart, .loop(y: 165, up: true, speed: 180), count: 10, gap: 0.12, disk: true),
            Wave(19.5, .ring, .drop(x: 280, up: false, speed: 80), count: 6, gap: 0.3),
            Wave(20.5, .ring, .drop(x: 320, up: true, speed: 80), count: 6, gap: 0.3),
            Wave(22.5, .cube, .sine(y: 60, swing: 10, speed: 50), count: 3, gap: 1.4, step: Point(y: 45), disk: true),
            Wave(26, .dart, .sine(y: 108, swing: 80, speed: 140), count: 14, gap: 0.15),
            Wave(28, .eye, .hover(x: 290, y: 75, stay: 5), disk: true),
            Wave(28, .eye, .hover(x: 290, y: 140, stay: 5)),
            Wave(31.5, .dart, .hunt(y: 108, speed: 190), count: 8, gap: 0.2),
        ], bossBar: 35),
    ]
}

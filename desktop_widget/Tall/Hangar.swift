// Hangar — the shed between fields, where salvage buys improvements and you can change machine:
// the place itself, built like everything else, and the bench to choose at.

import Foundation

enum Hangar {
    /// A concrete floor and four dim walls of air, drawn as if it were a field.
    static let field = Field(
        name: "THE HANGAR", hour: "BETWEEN TIMES",
        shape: { _, _ in 0 },
        ground: { _, _, grain in Vec(0.30, 0.31, 0.34) * (0.85 + 0.3 * grain) },
        churned: Vec(0.2, 0.2, 0.2),
        sky: [Vec(0.09, 0.10, 0.13), Vec(0.07, 0.08, 0.11), Vec(0.05, 0.06, 0.08), Vec(0.04, 0.05, 0.07), Vec(0.03, 0.04, 0.06)],
        haze: Vec(0.08, 0.09, 0.12), clear: 90,
        sunAt: (-0.9, 0.9), sun: Vec(0.05, 0.06, 0.08), sunSize: 0.001,
        sunlight: Vec(1.05, 0.92, 0.72), shade: Vec(0.36, 0.42, 0.54),
        growth: .rock, plants: 0, plantColor: Vec(0.3, 0.3, 0.3), paint: Vec(0.86, 0.30, 0.16), groups: [])
    static let land = Land(field, seed: 1)
    static let spot = Point(x: 512, y: 512)

    /// The shed, with the machine's place in the middle and the great door ahead (x).
    static let shed: Solid = {
        var s = Solid()
        let steel = Vec(0.34, 0.36, 0.42), dark = Vec(0.17, 0.18, 0.22), lamp = Vec(1.0, 0.86, 0.56), yellow = Vec(0.92, 0.68, 0.14)
        // The back wall, in ribs, and girders across the roof with lamps along them.
        for i in -6...6 {
            let y = Double(i) * 5
            s.block((26, 26.6, 2.45, 0), (26, 26.6, 2.45, 19), y: y, i % 2 == 0 ? steel * 0.62 : steel * 0.52)
            s.block((25.3, 26, 0.25, 0), (25.3, 26, 0.25, 19), y: y + 2.5, dark)
        }
        for x in [6.0, 16.0] {
            s.slab((x - 0.4, x + 0.4, 32, 16.4), (x - 0.4, x + 0.4, 32, 17.4), dark)
            for y in [-18.0, -6, 6, 18] { s.slab((x - 0.7, x + 0.7, 1.3, 15.9), (x - 0.5, x + 0.5, 1.1, 16.4), y: y, lamp, glows: true) }
        }
        // Gantries on either side, with a rail, and a row of drums.
        for side in [-1.0, 1] {
            for x in [-3.0, 5.0] { s.block((x - 0.3, x + 0.3, 0.3, 0), (x - 0.3, x + 0.3, 0.3, 10), y: side * 8.5, yellow * 0.8) }
            s.slab((-4, 6, 1.3, 6.2), (-4, 6, 1.3, 6.6), y: side * 8.8, steel)
            s.slab((-4, 6, 0.08, 7.6), (-4, 6, 0.08, 7.75), y: side * 7.5, yellow)
            for i in 0..<4 { s.block((10 + Double(i) * 1.7, 11.2 + Double(i) * 1.7, 0.6, 0), (10 + Double(i) * 1.7, 11.2 + Double(i) * 1.7, 0.6, 1.8), y: side * 12, i % 2 == 0 ? Vec(0.62, 0.20, 0.14) : Vec(0.16, 0.38, 0.44)) }
        }
        // A ring of yellow and black round where it stands.
        for i in 0..<24 where i % 2 == 0 {
            let a = Double(i) / 24 * 2 * .pi, b = Double(i + 1) / 24 * 2 * .pi
            func p(_ t: Double, _ r: Double) -> Vec { Vec(cos(t) * r, sin(t) * r, 0.06) }
            s.add([p(a, 5.6), p(a, 6.2), p(b, 6.2), p(b, 5.6)], yellow, glows: true)
        }
        return s
    }()

    /// The machine on its spot, turning slowly, with a spark now and then from whoever's working on it.
    static func draw(_ m: Machine, _ models: Models, _ view: Outlook, _ clock: Double) {
        let far = m.kind.walks ? 21.0 : 15.5, tall = m.body.z
        view.glare = 0
        view.aim(Camera(at: Vec(spot.x - 4.6 * far / 21, spot.y - far, tall * 0.5 + 0.6), heading: 0, horizon: 88, slope: 0, reach: 235))
        view.sky(clock)
        view.ground(land)
        view.draw(shed, Outlook.Stance(at: Vec(spot.x, spot.y, 0), heading: 0))
        models.machine(m, view, land, clock)
        let beat = clock.truncatingRemainder(dividingBy: 3.1)
        if beat < 0.9, Int(clock * 23) % 3 > 0 {
            let at = Vec(spot.x + 1.6, spot.y - m.body.x * 0.7, tall * (0.35 + 0.3 * sin((clock / 3.1).rounded(.down) * 2.1)))
            view.puff(at, 0.7, ink(0.35, 0.55, 0.9), .light)
            view.puff(at, 0.2, 0xFFFFFFFF, .solid, least: 1)
        }
    }

    /// The bench: go, the machine, and what can be done to it.
    static let rows = 2 + Part.allCases.count
    static func bench(_ kit: Kit, _ ride: Ride, _ next: String, _ row: Int, again: Bool, pad: Bool, clock: Double, on s: Screen) {
        for y in 0..<Outlook.height { for x in 0..<232 { s.plot(x, y, 0xFF080C10, .veil(min(190, (232 - x) * 2))) } }
        s.write("HANGAR", 14, 8, size: 2) { r in ink(blend(Vec(0.96, 1.0, 0.90), Vec(0.16, 0.62, 0.70), Double(r) / 6)) }
        let worth = "SALVAGE \(kit.salvage)"
        s.box(364 - Screen.wide(worth), 8, Screen.wide(worth) + 8, 15, 0xFF080C10, .veil(200))
        s.write(worth, 368 - Screen.wide(worth), 12, Dash.amber)
        func line(_ i: Int, _ y: Int, _ label: String, _ value: String = "") {
            let on = row == i
            if on { s.write(">", 8, y, Int(clock * 4) % 2 == 0 ? 0xFFFFFFFF : Dash.amber) }
            s.write(label, 18, y, on ? 0xFFFFFFFF : Dash.cream)
            s.write(value, 100, y, on ? 0xFFFFFFFF : Dash.cream)
        }
        line(0, 32, again ? "TRY AGAIN" : "GO ON TO", next)
        line(1, 48, "MACHINE", row == 1 ? "< \(ride.name) >" : ride.name)
        for part in Part.allCases {
            let i = 2 + part.rawValue, y = 68 + part.rawValue * 14
            line(i, y, part.name(ride))
            // What can still be taken back is in blue.
            for k in 0..<part.most { s.box(100 + k * 9, y, 7, 7, k < kit.settled[part.rawValue] ? Dash.green : k < kit[part] ? Dash.blue : 0xFF303C42) }
            if let cost = kit.cost(part) { s.write("\(cost)", 150, y, kit.affords(part) ? Dash.amber : 0xFF5C4A34) } else { s.write("FULL", 150, y, Dash.grey) }
        }
        let fire = pad ? "FIRE" : "SPACE"
        let about: String, how: String
        var undo = "FITS ANY MACHINE"
        switch row {
        case 0: (about, how) = (again ? "THE SAME FIELD, WITH WHAT YOU'VE GOT" : "THE NEXT FIELD", "\(fire) TO GO")
        case 1: (about, how) = (ride.about, "LEFT AND RIGHT TO CHANGE")
        default:
            let part = Part(rawValue: row - 2)!
            (about, how) = (part.about(ride), kit.cost(part) == nil ? "NOTHING MORE TO DO" : kit.affords(part) ? "\(fire) TO FIT IT" : "NOT ENOUGH SALVAGE")
            if kit.undoes(part) { undo = "LEFT TO TAKE IT BACK" }
        }
        for y in Outlook.height..<Screen.height { s.row(y, 0, Screen.width, 0xFF080C10) }
        s.row(Outlook.height, 0, Screen.width, 0xFF4C6470)
        s.write(about, 14, 188, Dash.cream)
        s.write(how, 14, 201, Dash.amber)
        s.write(undo, 368 - Screen.wide(undo), 201, undo.hasPrefix("LEFT") ? Dash.blue : Dash.grey)
    }
}

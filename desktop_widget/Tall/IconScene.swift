// IconScene — the picture for the app icon, kept apart from Icon.swift so that it can be looked at
// without a Mac.

import Foundation

enum IconScene {
    static let part = CGRect(x: 104, y: 4, width: 172, height: 172)

    static func draw(on screen: Screen) {
        // An Ox from below, over a tank, with the sun behind it.
        let b = Battle(level: .easy, field: 1, ride: .ox, seed: 5), view = Outlook(b.look, on: screen), you = b.you
        var models = Models(b)
        models.paint(Vec(0.20, 0.52, 0.60))
        let way = b.look.sunAt.heading + 0.35, eye = you.at + headed(way) * -17
        you.heading = way + .pi - 0.45
        you.turret = way + .pi + 0.15
        for _ in 0..<22 { _ = you.walk(1, 0, best: 7, spin: 0, 1 / 60, on: b.land) }
        view.aim(Camera(at: Vec(eye.x, eye.y, b.land.height(eye) + 2.2), heading: way, horizon: 128, slope: 0, reach: 215))
        view.sky(0)
        view.ground(b.land)
        models.machine(you, view, b.land, 0)
    }
}

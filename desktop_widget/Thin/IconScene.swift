// IconScene — the picture for the app icon, kept apart from Icon.swift so that it can be looked at
// without a Mac.

import Foundation

enum IconScene {
    static let part = CGRect(x: 104, y: 4, width: 172, height: 172)

    static func draw(on screen: Screen) {
        // Banking away over the world, seen from behind and to one side.
        let place = Mission.all[0].heaven, heaven = Heaven(place), lens = Lens(on: screen), eye = Vec(-13, -25, 8)
        var look = Stance(unit(eye * -1 + Vec(0, 0, -0.6)))
        look.turn(over: -0.16)
        lens.aim(eye, look, reach: 262)
        lens.light(place)
        lens.sky(heaven)
        lens.stars(heaven)
        var ship = Stance(unit(Vec(0.10, 1, 0.16)))
        ship.turn(over: 0.42)
        Models.ship(Vec(), ship, lens, 0)
    }
}

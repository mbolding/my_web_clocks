// IconScene — the picture for the app icon, kept apart from Icon.swift so that it can be looked at
// without a Mac.

import Foundation

enum IconScene {
    static let part = CGRect(x: 117, y: 20, width: 150, height: 150)

    static func draw(on screen: Screen) {
        let field = Field.all[0], land = Land(field, seed: 12), view = Outlook(field, on: screen)
        let way = field.sunAt.heading + 0.1
        // The most level stretch of a good many.
        var dice = Dice(state: 2), at = Point(), least = Double.infinity
        for _ in 0..<400 {
            let p = Point(x: dice.roll(0...1023), y: dice.roll(0...1023)), h = land.height(p)
            let rough = (1...10).map { abs(land.height(p + headed(way) * (Double($0) * 4)) - h) }.max()!
            if rough < least { (at, least) = (p, rough) }
        }
        let there = at + headed(way) * 24
        // A ridge between here and the tank, with only its turret over the top.
        let floor = land.height(there)
        for i in -24...24 {
            let side = at + headed(way) * 15 + Point(x: cos(way), y: -sin(way)) * Double(i)
            land.raise(side, to: floor + 1.7 - Double(i * i) * 0.004)
        }
        let tank = Tank(.medium, at: there, heading: way + .pi)
        for _ in 0..<60 { tank.settle(1 / 60, on: land) }
        tank.turret = way + .pi - 0.6
        view.aim(Camera(at: Vec(at.x, at.y, floor + 3.6), heading: way, horizon: 104, slope: 0, reach: 420))
        view.sky(0)
        view.ground(land)
        view.tank(tank, 0)
    }
}

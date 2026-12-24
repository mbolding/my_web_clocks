// Field — what one battlefield is like: the shape and colour of the ground, the sky, what grows
// and who is waiting. Each game has its own list of them. It uses only Foundation.

import Foundation

struct Field {
    enum Growth { case pine, cactus, snag, rock }
    enum Weather { case none, snow, ash }

    var name: String
    var hour: String
    /// The height of the ground from its broad and its fine lumps, each 0 to 1.
    var shape: (Double, Double) -> Double
    /// The colour of the ground from its height, how level it is (1 for flat) and a grain from 0 to 1.
    var ground: (Double, Double, Double) -> Vec
    var churned: Vec
    /// The sky from the horizon up.
    var sky: [Vec]
    var haze: Vec
    /// How far away the haze has half hidden things.
    var clear = 330.0
    var sunAt: (heading: Double, up: Double)
    var sun: Vec
    var sunSize: Double
    var sunlight: Vec
    var shade: Vec
    var stars = false
    var aurora = false
    var weather = Weather.none
    var growth: Growth
    var plants: Int
    var plantColor: Vec
    /// What the enemy paints its machines, to stand out here.
    var paint: Vec
    /// Whether there's a gate to be held.
    var gated = false
    /// Who comes, a group at a time. What a `Foe` is, each game says for itself.
    var groups: [[Foe]]

    var sunWay: Vec {
        let flat = headed(sunAt.heading)
        return Vec(flat.x * cos(sunAt.up), flat.y * cos(sunAt.up), sin(sunAt.up))
    }
}

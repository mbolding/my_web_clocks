// Fields — the five battlefields, a long day from one dawn to the next: the shape and colour
// of the ground, the sky, and who is waiting there.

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
    /// What the enemy paints its tanks, to stand out here.
    var paint: Vec
    /// Who comes, a group at a time.
    var groups: [[Make]]

    var sunWay: Vec {
        let flat = headed(sunAt.heading)
        return Vec(flat.x * cos(sunAt.up), flat.y * cos(sunAt.up), sin(sunAt.up))
    }

    static let all: [Field] = [
        Field(name: "THE LONG DUNES", hour: "DAWN",
              shape: { broad, fine in
                  let crest = 1 - abs(fine * 2 - 1)
                  return pow(broad, 1.4) * 34 + crest * crest * 9
              },
              ground: { h, level, grain in
                  blend(blend(Vec(0.80, 0.55, 0.40), Vec(0.98, 0.76, 0.52), h / 26), Vec(0.66, 0.40, 0.36), (0.93 - level) * 5)
              },
              churned: Vec(0.42, 0.26, 0.26),
              sky: [Vec(1.0, 0.72, 0.50), Vec(0.96, 0.50, 0.50), Vec(0.62, 0.36, 0.58), Vec(0.26, 0.24, 0.52), Vec(0.12, 0.13, 0.36)],
              haze: Vec(0.93, 0.62, 0.52),
              sunAt: (0.7, 0.20), sun: Vec(1, 0.93, 0.70), sunSize: 0.075,
              sunlight: Vec(1.9, 1.35, 0.95), shade: Vec(0.40, 0.36, 0.56),
              growth: .cactus, plants: 170, plantColor: Vec(0.34, 0.50, 0.40), paint: Vec(0.10, 0.62, 0.62),
              groups: [[.medium], [.scout, .scout], [.medium, .medium]]),
        Field(name: "HIGH PASTURE", hour: "NOON",
              shape: { broad, fine in broad * broad * 52 + fine * 13 },
              ground: { h, level, grain in
                  let grass = blend(Vec(0.30, 0.50, 0.20), Vec(0.62, 0.68, 0.30), h / 30 + (grain - 0.5) * 0.7)
                  return blend(grass, Vec(0.55, 0.50, 0.46), (0.90 - level) * 9)
              },
              churned: Vec(0.30, 0.20, 0.13),
              sky: [Vec(0.78, 0.90, 0.96), Vec(0.52, 0.76, 0.95), Vec(0.32, 0.58, 0.90), Vec(0.20, 0.42, 0.80), Vec(0.14, 0.32, 0.70)],
              haze: Vec(0.72, 0.85, 0.93),
              sunAt: (2.3, 0.85), sun: Vec(1, 1, 0.92), sunSize: 0.05,
              sunlight: Vec(0.98, 0.94, 0.80), shade: Vec(0.34, 0.40, 0.50),
              growth: .pine, plants: 520, plantColor: Vec(0.16, 0.36, 0.20), paint: Vec(0.88, 0.26, 0.20),
              groups: [[.medium, .scout], [.heavy], [.medium, .medium, .scout]]),
        Field(name: "COPPER MESAS", hour: "DUSK",
              shape: { broad, fine in
                  // Flat steps with ramps between them.
                  let h = broad * 5.2, step = h.rounded(.down)
                  return (step + ease(0.45, 0.95, h - step)) * 9.5 + fine * 7
              },
              ground: { h, level, grain in
                  let bands = 0.5 + 0.5 * sin(h * 1.9)
                  let cliff = blend(Vec(0.72, 0.30, 0.18), Vec(0.92, 0.56, 0.32), bands)
                  return blend(Vec(0.80, 0.46, 0.28), cliff, (0.93 - level) * 8)
              },
              churned: Vec(0.36, 0.17, 0.15),
              sky: [Vec(1.0, 0.55, 0.22), Vec(0.92, 0.28, 0.26), Vec(0.52, 0.13, 0.38), Vec(0.20, 0.08, 0.34), Vec(0.07, 0.05, 0.20)],
              haze: Vec(0.72, 0.36, 0.40),
              sunAt: (-1.2, 0.16), sun: Vec(1, 0.80, 0.36), sunSize: 0.12,
              sunlight: Vec(1.75, 1.20, 0.80), shade: Vec(0.36, 0.30, 0.62),
              growth: .rock, plants: 260, plantColor: Vec(0.62, 0.32, 0.24), paint: Vec(0.22, 0.80, 0.84),
              groups: [[.medium, .medium], [.heavy, .scout, .scout], [.heavy, .medium, .medium]]),
        Field(name: "THE WHITE FELL", hour: "NIGHT",
              shape: { broad, fine in pow(broad, 1.7) * 58 + fine * fine * 14 },
              ground: { h, level, grain in blend(Vec(0.78, 0.86, 1.0), Vec(0.32, 0.36, 0.48), (0.90 - level) * 8) },
              churned: Vec(0.22, 0.25, 0.36),
              sky: [Vec(0.16, 0.28, 0.46), Vec(0.08, 0.17, 0.36), Vec(0.04, 0.09, 0.25), Vec(0.02, 0.05, 0.16), Vec(0.01, 0.03, 0.10)],
              haze: Vec(0.15, 0.25, 0.42), clear: 290,
              sunAt: (0.4, 0.42), sun: Vec(0.95, 0.97, 1), sunSize: 0.045,
              sunlight: Vec(0.62, 0.72, 0.92), shade: Vec(0.17, 0.22, 0.38),
              stars: true, aurora: true, weather: .snow,
              growth: .pine, plants: 420, plantColor: Vec(0.30, 0.42, 0.52), paint: Vec(1.0, 0.46, 0.14),
              groups: [[.scout, .scout, .scout], [.heavy, .medium, .medium], [.heavy, .heavy, .scout]]),
        Field(name: "CINDER PLAIN", hour: "BEFORE DAWN",
              shape: { broad, fine in broad * broad * 34 + pow(1 - abs(fine * 2 - 1), 2) * 7 },
              ground: { h, level, grain in
                  // Embers still going in the low places.
                  let ash = blend(Vec(0.30, 0.25, 0.28), Vec(0.46, 0.40, 0.42), h / 24)
                  return blend(ash, Vec(2.4, 0.75, 0.18), ease(0.70, 0.86, grain) * ease(13, 7, h))
              },
              churned: Vec(0.12, 0.09, 0.11),
              sky: [Vec(0.86, 0.26, 0.10), Vec(0.48, 0.12, 0.12), Vec(0.22, 0.07, 0.12), Vec(0.10, 0.05, 0.10), Vec(0.05, 0.03, 0.07)],
              haze: Vec(0.46, 0.14, 0.11), clear: 270,
              sunAt: (3.0, 0.24), sun: Vec(1, 0.42, 0.20), sunSize: 0.09,
              sunlight: Vec(1.5, 0.78, 0.55), shade: Vec(0.52, 0.36, 0.44),
              weather: .ash,
              growth: .snag, plants: 330, plantColor: Vec(0.20, 0.15, 0.17), paint: Vec(0.62, 0.82, 0.90),
              groups: [[.medium, .medium, .scout], [.heavy, .medium], [.landship, .scout, .scout]]),
    ]
}

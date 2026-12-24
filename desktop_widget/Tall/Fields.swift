// Fields — the six places to fight over: the shape and colour of the ground, the sky, the houses
// that stand there, and who is waiting.

import Foundation

typealias Foe = Kind

/// The houses on a field.
struct Town {
    var count: Int
    /// How far apart the streets are, half how wide the houses are, and how tall.
    var street: Double, wide: ClosedRange<Double>, tall: ClosedRange<Double>
    var walls: [Vec], roof: Vec
    var lit = false
    /// Whether they have pitched roofs, or flat ones.
    var pitched = false

    static let all: [Int: Town] = [
        1: Town(count: 70, street: 34, wide: 3.5...5.5, tall: 4.5...7.5, walls: [Vec(0.86, 0.80, 0.68), Vec(0.72, 0.34, 0.26), Vec(0.80, 0.72, 0.62)], roof: Vec(0.42, 0.24, 0.20), pitched: true),
        2: Town(count: 330, street: 36, wide: 6...9.5, tall: 8...26, walls: [Vec(0.36, 0.33, 0.44), Vec(0.44, 0.34, 0.38), Vec(0.30, 0.34, 0.46)], roof: Vec(0.22, 0.21, 0.30), lit: true),
        4: Town(count: 130, street: 44, wide: 5...10, tall: 7...19, walls: [Vec(0.40, 0.30, 0.28), Vec(0.32, 0.30, 0.34), Vec(0.46, 0.34, 0.26)], roof: Vec(0.20, 0.17, 0.19), lit: true),
        5: Town(count: 90, street: 40, wide: 4...7, tall: 4.5...11, walls: [Vec(0.72, 0.62, 0.58), Vec(0.58, 0.54, 0.60), Vec(0.80, 0.70, 0.58)], roof: Vec(0.34, 0.30, 0.36), pitched: true),
    ]
}

extension Field {
    static let all: [Field] = [
        Field(name: "THE SALT MILE", hour: "MORNING",
              shape: { broad, fine in pow(broad, 2) * 30 + fine * 5 },
              ground: { h, level, grain in
                  // Cracked plates of salt, with blue in the hollows.
                  let salt = blend(Vec(0.62, 0.80, 0.84), Vec(0.96, 0.93, 0.88), h / 9 + (grain - 0.5) * 0.8)
                  return blend(salt, Vec(0.74, 0.58, 0.56), (0.95 - level) * 8)
              },
              churned: Vec(0.46, 0.38, 0.40),
              sky: [Vec(0.98, 0.90, 0.80), Vec(0.70, 0.86, 0.90), Vec(0.40, 0.68, 0.86), Vec(0.22, 0.46, 0.76), Vec(0.14, 0.32, 0.64)],
              haze: Vec(0.88, 0.88, 0.86),
              sunAt: (0.9, 0.42), sun: Vec(1, 0.98, 0.86), sunSize: 0.05,
              sunlight: Vec(1.0, 0.90, 0.74), shade: Vec(0.33, 0.39, 0.51),
              growth: .rock, plants: 190, plantColor: Vec(0.70, 0.48, 0.42), paint: Vec(0.86, 0.30, 0.16),
              groups: [[.tank(.scout), .tank(.scout)], [.walker(.heron)], [.tank(.medium), .car(.skate), .car(.skate)]]),
        Field(name: "STUBBLE", hour: "HARVEST",
              shape: { broad, fine in broad * broad * 40 + fine * 9 },
              ground: { h, level, grain in
                  // Strips of gold and green.
                  let strip = 0.5 + 0.5 * sin(h * 0.9)
                  let field = blend(Vec(0.86, 0.66, 0.26), Vec(0.52, 0.52, 0.20), strip * 0.8 + (grain - 0.5) * 0.5)
                  return blend(field, Vec(0.50, 0.36, 0.24), (0.90 - level) * 8)
              },
              churned: Vec(0.30, 0.19, 0.12),
              sky: [Vec(1.0, 0.86, 0.60), Vec(0.94, 0.72, 0.52), Vec(0.66, 0.62, 0.68), Vec(0.38, 0.46, 0.68), Vec(0.24, 0.32, 0.58)],
              haze: Vec(0.94, 0.78, 0.58),
              sunAt: (-0.8, 0.32), sun: Vec(1, 0.94, 0.70), sunSize: 0.07,
              sunlight: Vec(1.15, 0.92, 0.62), shade: Vec(0.34, 0.34, 0.46),
              growth: .pine, plants: 420, plantColor: Vec(0.72, 0.32, 0.12), paint: Vec(0.16, 0.42, 0.72),
              groups: [[.tank(.medium), .tank(.scout), .tank(.scout)], [.walker(.tick), .walker(.tick)], [.walker(.heron), .car(.mule)], [.walker(.ox)]]),
        Field(name: "LAMP STREET", hour: "EVENING",
              shape: { broad, fine in broad * 9 + fine * 2.5 },
              ground: { h, level, grain in blend(Vec(0.30, 0.29, 0.38), Vec(0.44, 0.40, 0.48), grain) },
              churned: Vec(0.18, 0.15, 0.17),
              sky: [Vec(0.98, 0.48, 0.44), Vec(0.66, 0.28, 0.50), Vec(0.32, 0.18, 0.46), Vec(0.14, 0.11, 0.32), Vec(0.06, 0.06, 0.20)],
              haze: Vec(0.50, 0.28, 0.44), clear: 300,
              sunAt: (1.9, 0.14), sun: Vec(1, 0.70, 0.44), sunSize: 0.10,
              sunlight: Vec(1.35, 0.86, 0.74), shade: Vec(0.46, 0.42, 0.68),
              growth: .pine, plants: 120, plantColor: Vec(0.18, 0.28, 0.30), paint: Vec(0.90, 0.72, 0.20),
              groups: [[.tank(.medium), .tank(.medium)], [.car(.gunship), .walker(.heron)], [.walker(.tick), .walker(.tick), .car(.mule)], [.walker(.ram), .tank(.scout)]]),
        Field(name: "THE COLD SHELF", hour: "MOONLIGHT",
              shape: { broad, fine in
                  // Shelves of ice with steps between them.
                  let h = broad * 5, step = h.rounded(.down)
                  return (step + ease(0.35, 0.95, h - step)) * 11 + fine * 5
              },
              ground: { h, level, grain in
                  blend(blend(Vec(0.66, 0.86, 0.92), Vec(0.90, 0.94, 1.0), h / 40), Vec(0.20, 0.50, 0.62), (0.92 - level) * 6)
              },
              churned: Vec(0.20, 0.30, 0.42),
              sky: [Vec(0.14, 0.34, 0.42), Vec(0.07, 0.20, 0.34), Vec(0.04, 0.11, 0.25), Vec(0.02, 0.06, 0.17), Vec(0.01, 0.03, 0.10)],
              haze: Vec(0.13, 0.30, 0.40), clear: 300,
              sunAt: (-0.5, 0.45), sun: Vec(0.95, 0.98, 1), sunSize: 0.045,
              sunlight: Vec(0.60, 0.76, 0.86), shade: Vec(0.16, 0.24, 0.38),
              stars: true, aurora: true, weather: .snow,
              growth: .rock, plants: 230, plantColor: Vec(0.42, 0.62, 0.74), paint: Vec(1.0, 0.40, 0.20),
              groups: [[.car(.skate), .car(.skate), .car(.skate)], [.tank(.heavy), .tank(.medium)], [.walker(.heron), .car(.gunship)], [.walker(.ox), .walker(.tick), .walker(.tick)]]),
        Field(name: "THE FOUNDRY", hour: "MIDNIGHT",
              shape: { broad, fine in broad * broad * 22 + fine * 5 },
              ground: { h, level, grain in
                  // Slag, still running in the low places.
                  let slag = blend(Vec(0.26, 0.23, 0.27), Vec(0.42, 0.36, 0.38), h / 16)
                  return blend(slag, Vec(2.6, 1.0, 0.22), ease(0.68, 0.84, grain) * ease(8, 4, h))
              },
              churned: Vec(0.12, 0.09, 0.11),
              sky: [Vec(0.90, 0.40, 0.12), Vec(0.46, 0.16, 0.14), Vec(0.18, 0.08, 0.14), Vec(0.07, 0.05, 0.11), Vec(0.03, 0.03, 0.07)],
              haze: Vec(0.44, 0.18, 0.12), clear: 270,
              sunAt: (2.8, 0.26), sun: Vec(1, 0.60, 0.34), sunSize: 0.07,
              sunlight: Vec(1.4, 0.84, 0.60), shade: Vec(0.50, 0.38, 0.46),
              weather: .ash,
              growth: .snag, plants: 160, plantColor: Vec(0.22, 0.17, 0.19), paint: Vec(0.50, 0.86, 0.60),
              groups: [[.tank(.heavy), .walker(.heron)], [.walker(.ram), .car(.mule), .car(.gunship)], [.walker(.ox), .tank(.medium)], [.walker(.colossus), .car(.skate), .car(.skate)]]),
        Field(name: "THE LAST GATE", hour: "DAYBREAK",
              shape: { broad, fine in broad * broad * 16 + fine * 4 },
              ground: { h, level, grain in
                  // Frosted grass, with the earth showing on the banks.
                  let grass = blend(Vec(0.38, 0.52, 0.42), Vec(0.66, 0.72, 0.62), h / 14 + (grain - 0.5) * 0.7)
                  return blend(grass, Vec(0.44, 0.34, 0.34), (0.94 - level) * 8)
              },
              churned: Vec(0.26, 0.19, 0.18),
              sky: [Vec(1.0, 0.80, 0.52), Vec(0.96, 0.56, 0.50), Vec(0.60, 0.42, 0.60), Vec(0.28, 0.32, 0.60), Vec(0.14, 0.20, 0.46)],
              haze: Vec(0.86, 0.60, 0.54), clear: 390,
              sunAt: (0.5, 0.16), sun: Vec(1, 0.92, 0.66), sunSize: 0.09,
              sunlight: Vec(1.25, 0.88, 0.66), shade: Vec(0.38, 0.40, 0.58),
              growth: .pine, plants: 260, plantColor: Vec(0.24, 0.40, 0.36), paint: Vec(0.66, 0.14, 0.16), gated: true,
              groups: [[.tank(.medium), .walker(.heron)], [.giant]]),
    ]
}

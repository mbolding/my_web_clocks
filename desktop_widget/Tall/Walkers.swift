// Walkers — what the walkers and the houses are built of, as flat-sided solids. x is ahead, y to
// the right and z up, in metres; the bones of a leg run along x from the joint above.

import Foundation

extension Solid {
    /// A block with an underside, since a walker is seen from below.
    mutating func slab(_ low: (back: Double, front: Double, half: Double, z: Double), _ high: (back: Double, front: Double, half: Double, z: Double),
                       y: Double = 0, _ color: Vec, glows: Bool = false) {
        block(low, high, y: y, color, glows: glows)
        add([Vec(low.back, y + low.half, low.z), Vec(low.front, y + low.half, low.z), Vec(low.front, y - low.half, low.z), Vec(low.back, y - low.half, low.z)], color * 0.8, glows: glows)
    }
}

struct WalkerParts {
    var pelvis = Solid(), thigh = Solid(), shin = Solid(), foot = Solid(), torso = Solid()
    /// The two bones of a leg, how far apart the hips are, and which way the knees bend.
    var bones = (thigh: 2.6, shin: 2.7), hips = 1.2, bird = false
    /// How high the ankle is.
    var ankle = 0.5

    init(_ frame: Frame, _ livery: Vec) {
        let steel = Vec(0.34, 0.34, 0.38), dark = Vec(0.17, 0.16, 0.19), glass = Vec(1.0, 0.75, 0.25)
        let paint = frame == .colossus ? livery * 0.5 + Vec(0.12, 0.10, 0.12) : livery
        func limb(_ s: inout Solid, _ long: Double, _ a: Double, _ b: Double, _ color: Vec) {
            s.slab((0, long, a * 0.8, -a), (0, long, b * 0.8, b), color)
        }
        switch frame {
        case .heron:
            (bones, hips, bird) = ((2.5, 2.7), 1.15, true)
            pelvis.slab((-0.7, 0.7, 1.0, -0.4), (-0.5, 0.6, 0.8, 0.5), steel)
            limb(&thigh, 2.5, 0.42, 0.42, paint * 0.85)
            limb(&shin, 2.7, 0.27, 0.27, steel)
            foot.slab((-0.7, 1.5, 0.55, -0.5), (-0.4, 0.5, 0.35, 0.1), dark)
            // A long nose, thin wings of armour, and a gun hung under each.
            torso.slab((-1.7, 1.6, 1.15, 0.5), (-1.5, 1.2, 0.95, 2.4), paint)
            torso.slab((1.2, 2.7, 0.75, 0.7), (1.2, 1.9, 0.6, 1.7), paint * 1.1)
            torso.slab((1.95, 2.25, 0.5, 1.35), (1.7, 2.0, 0.45, 1.75), glass, glows: true)
            torso.slab((-2.2, -1.6, 0.8, 0.9), (-2.2, -1.6, 0.6, 2.7), dark)
            torso.slab((-2.25, -2.2, 0.5, 1.0), (-2.25, -2.2, 0.5, 1.5), Vec(1, 0.5, 0.15), glows: true)
            for y in [-1.75, 1.75] {
                torso.slab((-0.9, 0.9, 0.5, 1.7), (-0.7, 0.5, 0.45, 2.6), y: y, paint * 0.9)
                torso.slab((-0.6, 2.9, 0.24, 1.1), (-0.6, 2.9, 0.24, 1.6), y: y, dark)
            }
            torso.slab((-0.6, -0.5, 0.05, 2.4), (-0.6, -0.5, 0.05, 4.1), y: 0.7, steel)
        case .ox, .colossus:
            (bones, hips) = ((2.4, 2.4), 1.55)
            pelvis.slab((-1.0, 1.0, 1.4, -0.6), (-0.8, 0.8, 1.2, 0.6), steel)
            limb(&thigh, 2.4, 0.66, 0.66, paint * 0.8)
            limb(&shin, 2.4, 0.58, 0.72, paint)
            foot.slab((-1.1, 1.6, 0.85, -0.5), (-0.7, 0.8, 0.6, 0.2), dark)
            // Square shoulders with a rack of rockets on one, and a great gun for the other arm.
            torso.slab((-1.7, 1.6, 1.7, 0.6), (-1.6, 1.3, 2.0, 3.6), paint)
            torso.slab((1.4, 1.9, 1.1, 0.9), (1.3, 1.6, 1.3, 2.4), paint * 1.12)
            torso.slab((-0.7, 1.0, 0.75, 3.6), (-0.5, 0.6, 0.6, 4.6), paint * 0.75)
            torso.slab((0.75, 1.02, 0.55, 3.85), (0.62, 0.9, 0.5, 4.25), glass, glows: true)
            for y in [-1.0, 1.0] {
                torso.slab((-2.1, -1.5, 0.45, 1.4), (-2.1, -1.5, 0.35, 4.3), y: y, dark)
                torso.slab((-2.16, -2.1, 0.3, 1.6), (-2.16, -2.1, 0.3, 2.4), y: y, Vec(1, 0.5, 0.15), glows: true)
            }
            for y in [-2.65, 2.65] { torso.slab((-1.1, 1.1, 0.75, 2.3), (-0.9, 0.9, 0.6, 3.9), y: y, paint * 0.9) }
            torso.slab((-0.7, 1.5, 0.45, 1.0), (-0.7, 1.5, 0.45, 2.3), y: 2.7, steel)
            torso.slab((1.5, 3.9, 0.28, 1.2), (1.5, 3.9, 0.28, 1.8), y: 2.7, dark)
            torso.slab((3.4, 4.1, 0.42, 1.05), (3.4, 4.1, 0.42, 1.95), y: 2.7, dark)
            torso.slab((-0.7, 2.2, 0.6, 1.0), (-0.7, 2.2, 0.6, 2.3), y: -2.7, steel)
            for (y, z) in [(-3.0, 1.15), (-2.4, 1.15), (-3.0, 1.75), (-2.4, 1.75)] {
                torso.slab((2.2, 2.26, 0.2, z), (2.2, 2.26, 0.2, z + 0.4), y: y, Vec(0.9, 0.25, 0.12), glows: true)
            }
        }
    }
}

extension Town {
    /// One house, with its windows.
    func house(_ b: Block) -> Solid {
        var s = Solid()
        let wall = walls[b.style % walls.count], x = b.half.x, y = b.half.y, h = b.tall
        s.block((-x, x, y, 0), (-x, x, y, h), wall)
        if pitched {
            let up = h + min(x, y) * 0.75
            s.add([Vec(-x - 0.4, -y - 0.4, h), Vec(x + 0.4, -y - 0.4, h), Vec(x, 0, up), Vec(-x, 0, up)], roof)
            s.add([Vec(x + 0.4, y + 0.4, h), Vec(-x - 0.4, y + 0.4, h), Vec(-x, 0, up), Vec(x, 0, up)], roof)
            s.add([Vec(x, -y, h), Vec(x, y, h), Vec(x, 0, up)], wall)
            s.add([Vec(-x, y, h), Vec(-x, -y, h), Vec(-x, 0, up)], wall)
        } else {
            s.block((-x - 0.2, x + 0.2, y + 0.2, h), (-x - 0.2, x + 0.2, y + 0.2, h + 0.7), roof)
            if b.style == 1 { s.block((-x * 0.5, x * 0.1, y * 0.35, h + 0.7), (-x * 0.5, x * 0.1, y * 0.35, h + 2.8), roof * 1.4) }
        }
        // Rows of windows, some with somebody at home.
        var dice = Dice(state: UInt64(abs(b.at.x) * 7 + abs(b.at.y) * 131))
        var z = pitched ? 1.6 : 2.2
        while z + 1.6 < h {
            for face in 0..<4 {
                let half = face % 2 == 0 ? x : y, deep = (face % 2 == 0 ? y : x) + 0.04
                let count = max(1, Int(half / 1.9))
                for i in 0..<count {
                    let mid = (Double(i) + 0.5) / Double(count) * 2 * half - half, w = 0.62
                    let on = lit && dice.roll(0...1) < 0.42
                    let color = on ? blend(Vec(1.0, 0.78, 0.36), Vec(1.0, 0.60, 0.30), dice.roll(0...1)) : lit ? wall * 0.45 : Vec(0.24, 0.27, 0.34)
                    let a = mid - w, c = mid + w, t = z + 1.4
                    let corners: [Vec] = switch face {
                    case 0: [Vec(a, -deep, z), Vec(c, -deep, z), Vec(c, -deep, t), Vec(a, -deep, t)]
                    case 1: [Vec(deep, a, z), Vec(deep, c, z), Vec(deep, c, t), Vec(deep, a, t)]
                    case 2: [Vec(c, deep, z), Vec(a, deep, z), Vec(a, deep, t), Vec(c, deep, t)]
                    default: [Vec(-deep, c, z), Vec(-deep, a, z), Vec(-deep, a, t), Vec(-deep, c, t)]
                    }
                    s.add(corners, color, glows: on)
                }
            }
            z += pitched ? 2.6 : 3.1
        }
        return s
    }

    /// What is left of it.
    func rubble(_ b: Block) -> Solid {
        var s = Solid(), dice = Dice(state: UInt64(abs(b.at.x) * 3 + abs(b.at.y) * 17))
        for _ in 0..<9 {
            let x = dice.roll(-0.8...0.8) * b.half.x, y = dice.roll(-0.8...0.8) * b.half.y, r = dice.roll(0.7...2.0), h = dice.roll(0.7...1.9)
            s.block((x - r, x + r, r * 0.8, 0), (x - r * 0.6, x + r * 0.5, r * 0.5, h), y: y, (walls[b.style % walls.count] + roof) * dice.roll(0.3...0.55))
        }
        return s
    }
}

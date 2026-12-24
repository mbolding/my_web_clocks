// Solid — flat-sided shapes built from a few blocks. x is ahead, y to the right and z up, in
// metres. It uses only Foundation.

import Foundation

struct Face3 {
    var corners: [Vec]
    var color: Vec
    var normal: Vec
    var glows = false
}

struct Solid {
    var faces: [Face3] = []

    mutating func add(_ corners: [Vec], _ color: Vec, glows: Bool = false) {
        faces.append(Face3(corners: corners, color: color, normal: unit(cross(corners[1] - corners[0], corners[2] - corners[0])), glows: glows))
    }

    /// A block from its floor to its roof, each a rectangle from back to front (x) and half its width (y).
    mutating func block(_ low: (back: Double, front: Double, half: Double, z: Double), _ high: (back: Double, front: Double, half: Double, z: Double),
                        y: Double = 0, _ color: Vec, glows: Bool = false) {
        func corners(_ r: (back: Double, front: Double, half: Double, z: Double)) -> [Vec] {
            [Vec(r.back, y - r.half, r.z), Vec(r.front, y - r.half, r.z), Vec(r.front, y + r.half, r.z), Vec(r.back, y + r.half, r.z)]
        }
        let a = corners(low), b = corners(high)
        add([b[0], b[1], b[2], b[3]], color, glows: glows)
        for i in 0..<4 { add([a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]], color, glows: glows) }
    }

    /// A spike with several sides, for trees.
    mutating func cone(_ z: Double, _ top: Double, _ radius: Double, _ color: Vec, sides: Int = 5) {
        for i in 0..<sides {
            let a = Point(angle: Double(i) / Double(sides) * 2 * .pi, radius), b = Point(angle: Double(i + 1) / Double(sides) * 2 * .pi, radius)
            add([Vec(a.x, a.y, z), Vec(b.x, b.y, z), Vec(0, 0, top)], color)
        }
    }
}

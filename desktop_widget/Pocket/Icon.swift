// The Pocket Change app icon: a coin over the night sky of Lamplighter, in the games' own chunky pixels.

import SwiftUI

struct IconFace: View {
    var body: some View {
        Canvas { context, size in
            let unit = size.height / 32
            func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ ink: Ink) {
                let color = Color(red: Double(ink >> 16 & 255) / 255, green: Double(ink >> 8 & 255) / 255, blue: Double(ink & 255) / 255)
                context.fill(Path(CGRect(x: Double(x) * unit, y: Double(y) * unit, width: Double(w) * unit + 0.5, height: Double(h) * unit + 0.5)), with: .color(color))
            }
            for y in 0..<32 { box(0, y, 32, 1, [Hue.black, 0xFF252A4A, Hue.navy, 0xFF3A3A78, 0xFF5D3A78, Hue.plum][min(5, y / 5)]) }
            for i in 0..<18 { box(Int(grain(i, 21) * 32), Int(grain(i, 22) * 20), 1, 1, i % 3 == 0 ? Hue.white : Hue.silver) }
            // The coin, a dark rim, a brass one, and a face with a slot's bright edge.
            for (r, ink) in [(12.4, Hue.black), (11.4, 0xFFC98A2E), (9.6, 0xFFFFD764)] as [(Double, Ink)] {
                for y in 0..<32 {
                    let d = Double(y) + 0.5 - 16
                    guard abs(d) < r else { continue }
                    let half = Int((r * r - d * d).squareRoot().rounded())
                    box(16 - half, y, half * 2, 1, ink)
                }
            }
            // A D-pad, stamped into it.
            box(14, 10, 4, 12, 0xFFC98A2E)
            box(10, 14, 12, 4, 0xFFC98A2E)
            box(15, 11, 2, 10, 0xFF8A5A2A)
            box(11, 15, 10, 2, 0xFF8A5A2A)
            box(9, 9, 3, 2, 0xFFFFF8D8)
            box(8, 11, 2, 2, 0xFFFFF8D8)
        }
    }
}

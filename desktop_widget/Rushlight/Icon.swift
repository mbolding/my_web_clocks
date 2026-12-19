// The Rushlight app icon: the hero holding up the lantern in a dark doorway, drawn with the
// game's own sprites.

import SwiftUI

struct IconFace: View {
    var body: some View {
        Canvas { context, size in
            let unit = size.width / 24
            let all = CGRect(origin: .zero, size: size)
            context.fill(Path(all), with: .color(Color(red: 0.07, green: 0.06, blue: 0.11)))
            // Courses of brick.
            for row in 0..<8 {
                for column in -1..<5 {
                    let x = (Double(column) * 6 + (row % 2 == 0 ? 0 : 3)) * unit
                    context.fill(Path(CGRect(x: x + unit * 0.2, y: (Double(row) * 3 + 0.2) * unit, width: unit * 5.6, height: unit * 2.6)),
                                 with: .color(Color(red: 0.2, green: 0.16, blue: 0.24)))
                }
            }
            let door = CGRect(x: size.width * 0.2, y: size.height * 0.14, width: size.width * 0.6, height: size.height)
            context.fill(Path(roundedRect: door, cornerRadius: size.width * 0.3), with: .color(Color(red: 0.04, green: 0.03, blue: 0.07)))
            let lantern = CGPoint(x: size.width * 0.68, y: size.height * 0.5)
            context.fill(Path(all), with: .radialGradient(
                Gradient(colors: [Paint.flame.opacity(0.85), Paint.flame.opacity(0.25), .clear]),
                center: lantern, startRadius: 0, endRadius: size.width * 0.6))
            var c = context
            c.translateBy(x: size.width * 0.46, y: size.height * 0.6)
            c.scaleBy(x: unit, y: unit)
            Paint.sprite(.hero, in: c)
            c.translateBy(x: 5.3, y: -2.4)
            Paint.lantern(in: c)
        }
    }
}

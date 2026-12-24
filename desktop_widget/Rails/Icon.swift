// The Cat on the Rails app icon: an orange cat's face over a railway line and a plane, on a
// sunset sky, drawn with the game's own code.

import SwiftUI

struct IconFace: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.98, green: 0.7, blue: 0.55), Color(red: 1, green: 0.9, blue: 0.72)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                let u = size.width / 100
                var c = context
                c.scaleBy(x: u, y: u)
                // Hills and the railway.
                c.fill(Paint.oval(30, 104, 120, 60), with: .color(Color(red: 0.55, green: 0.72, blue: 0.45)))
                c.fill(Paint.oval(85, 108, 110, 56), with: .color(Color(red: 0.45, green: 0.64, blue: 0.4)))
                var rail = Path()
                rail.move(to: CGPoint(x: -5, y: 88)); rail.addLine(to: CGPoint(x: 105, y: 80))
                c.stroke(rail, with: .color(MapArt.rail), style: StrokeStyle(lineWidth: 6, dash: [1.5, 3.5]))
                c.stroke(rail, with: .color(MapArt.rail), lineWidth: 1.6)
                var t = c
                t.translateBy(x: 74, y: 81.5); t.rotate(by: .degrees(-4)); t.scaleBy(x: 0.7, y: 0.7)
                Paint.train(clock: 0.3, in: t)
                var p = c
                p.translateBy(x: 80, y: 18); p.rotate(by: .degrees(-18)); p.scaleBy(x: 0.6, y: 0.6)
                Paint.plane(in: p)
                var h = c
                h.translateBy(x: 46, y: 52)
                h.scaleBy(x: 0.95, y: 0.95)
                Paint.head(.orange, mood: .happy, clock: 1, in: h)
            }
        }
    }
}

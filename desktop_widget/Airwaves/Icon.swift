// The Airwaves app icon: a Wi-Fi channel chart on paper, networks drawn as overlapping
// trapezoids in ink, the one this Mac is on in red.

import SwiftUI

struct IconFace: View {
    var body: some View {
        Canvas { ctx, size in
            let paper = Color(red: 1, green: 1, blue: 0.972)
            let ink = Color(red: 0.07, green: 0.07, blue: 0.07)
            let hair = Color(red: 0.85, green: 0.84, blue: 0.79)
            let red = Color(red: 0.76, green: 0.12, blue: 0.12)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))

            let left: CGFloat = 70, right = size.width - 70, bottom = size.height - 170
            for i in 1...3 {
                let y = bottom - CGFloat(i) * 150
                ctx.fill(Path(CGRect(x: left, y: y, width: right - left, height: 3)), with: .color(hair))
            }
            ctx.fill(Path(CGRect(x: left, y: bottom, width: right - left, height: 6)), with: .color(ink.opacity(0.7)))
            for x in [0.17, 0.5, 0.83] {
                let xx = left + (right - left) * x
                ctx.fill(Path(CGRect(x: xx - 3, y: bottom, width: 6, height: 26)), with: .color(ink.opacity(0.7)))
            }

            // (centre, half width, height) as fractions of the chart.
            let nets: [(CGFloat, CGFloat, CGFloat)] = [(0.17, 0.15, 0.55), (0.30, 0.14, 0.32), (0.66, 0.17, 0.42),
                                                      (0.83, 0.15, 0.62), (0.50, 0.13, 0.25)]
            func trap(_ c: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
                let x0 = left + (right - left) * (c - w), x1 = left + (right - left) * (c + w)
                let y = bottom - (bottom - 140) * h, ramp = (x1 - x0) * 0.14
                var p = Path()
                p.move(to: CGPoint(x: x0, y: bottom))
                p.addLine(to: CGPoint(x: x0 + ramp, y: y))
                p.addLine(to: CGPoint(x: x1 - ramp, y: y))
                p.addLine(to: CGPoint(x: x1, y: bottom))
                return p
            }
            for (c, w, h) in nets {
                ctx.stroke(trap(c, w, h), with: .color(ink.opacity(0.75)), style: StrokeStyle(lineWidth: 10, lineJoin: .round))
            }
            let mine = trap(0.5, 0.2, 0.86)
            ctx.fill(mine, with: .color(red.opacity(0.1)))
            ctx.stroke(mine, with: .color(red), style: StrokeStyle(lineWidth: 18, lineJoin: .round))
        }
    }
}

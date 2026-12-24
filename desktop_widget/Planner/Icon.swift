// The Planner app icon: a printed week on paper, a few events tinted in their calendars'
// colours, today's column faintly red with the now-line across it.

import SwiftUI

struct IconFace: View {
    var body: some View {
        Canvas { ctx, size in
            let paper = Color(red: 1, green: 1, blue: 0.972)
            let ink = Color(red: 0.07, green: 0.07, blue: 0.07)
            let hair = Color(red: 0.85, green: 0.84, blue: 0.79)
            let red = Color(red: 0.76, green: 0.12, blue: 0.12)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))

            let left: CGFloat = 64, right = size.width - 64, top: CGFloat = 214, bottom = size.height - 80
            let colW = (right - left) / 7
            let today = 3

            ctx.fill(Path(CGRect(x: left + colW * CGFloat(today), y: top, width: colW, height: bottom - top)),
                     with: .color(red.opacity(0.07)))
            for (i, s) in ["S", "M", "T", "W", "T", "F", "S"].enumerated() {
                ctx.draw(Text(s).font(.system(size: 64, weight: i == today ? .bold : .regular, design: .serif))
                            .foregroundStyle(i == today ? red : ink.opacity(0.55)),
                         at: CGPoint(x: left + colW * (CGFloat(i) + 0.5), y: 150))
            }
            for r in 0...6 {
                let y = top + (bottom - top) * CGFloat(r) / 6
                ctx.fill(Path(CGRect(x: left, y: y, width: right - left, height: 4)), with: .color(hair))
            }
            for c in 0...7 {
                let x = left + colW * CGFloat(c)
                ctx.fill(Path(CGRect(x: x - 2, y: top, width: 4, height: bottom - top)), with: .color(hair))
            }

            let blue = Color(red: 0.23, green: 0.49, blue: 0.85)
            let green = Color(red: 0.25, green: 0.64, blue: 0.30)
            let orange = Color(red: 0.91, green: 0.53, blue: 0.23)
            let purple = Color(red: 0.56, green: 0.36, blue: 0.78)
            let blocks: [(Int, CGFloat, CGFloat, Color)] = [
                (1, 0.08, 0.30, blue), (1, 0.55, 0.75, green), (2, 0.20, 0.52, orange),
                (3, 0.10, 0.28, blue), (3, 0.62, 0.90, purple), (4, 0.30, 0.48, green),
                (5, 0.05, 0.40, purple), (5, 0.68, 0.82, orange), (0, 0.40, 0.60, orange), (6, 0.25, 0.45, blue),
            ]
            for (c, a, b, color) in blocks {
                let r = CGRect(x: left + colW * CGFloat(c) + 8, y: top + (bottom - top) * a + 4,
                               width: colW - 16, height: (bottom - top) * (b - a) - 8)
                ctx.fill(Path(r), with: .color(color.opacity(0.3)))
                ctx.fill(Path(CGRect(x: r.minX, y: r.minY, width: 10, height: r.height)), with: .color(color))
            }

            let y = top + (bottom - top) * 0.45
            let x0 = left + colW * CGFloat(today)
            ctx.fill(Path(CGRect(x: x0, y: y - 4, width: colW, height: 8)), with: .color(red))
            ctx.fill(Path(ellipseIn: CGRect(x: x0 - 14, y: y - 14, width: 28, height: 28)), with: .color(red))
        }
    }
}

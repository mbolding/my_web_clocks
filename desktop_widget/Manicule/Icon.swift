// The Manicule app icon: a manicule, the pointing hand that readers drew in the margins of
// old books, in ink on cream paper with its cuff in the accent. It points at the # that
// starts a heading.

import SwiftUI

struct IconFace: View {
    @Environment(\.accent) private var accent
    private let ink = Color(red: 0.12, green: 0.14, blue: 0.20)
    private let line = StrokeStyle(lineWidth: 26, lineCap: .round, lineJoin: .round)

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [Color(red: 0.99, green: 0.97, blue: 0.92), Color(red: 0.93, green: 0.87, blue: 0.75)]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

            // The curled fingers from the bottom up, then the one that points.
            for finger in [CGRect(x: 265, y: 530, width: 160, height: 66), CGRect(x: 265, y: 464, width: 190, height: 66),
                           CGRect(x: 265, y: 398, width: 205, height: 66), CGRect(x: 265, y: 326, width: 308, height: 72)] {
                let path = Path(roundedRect: finger, cornerRadius: finger.height / 2)
                context.fill(path, with: .color(.white))
                context.stroke(path, with: .color(ink), style: line)
            }

            // The palm covers the ends of the fingers, and is only outlined along the thumb and below.
            var palm = Self.thumb
            palm.addCurve(to: CGPoint(x: 345, y: 430), control1: CGPoint(x: 330, y: 392), control2: CGPoint(x: 332, y: 410))
            palm.addLine(to: CGPoint(x: 330, y: 596))
            palm.addCurve(to: CGPoint(x: 190, y: 580), control1: CGPoint(x: 280, y: 600), control2: CGPoint(x: 240, y: 590))
            palm.closeSubpath()
            context.fill(palm, with: .color(.white))
            context.stroke(Self.thumb, with: .color(ink), style: line)
            context.stroke(Path { p in
                p.move(to: CGPoint(x: 345, y: 596))
                p.addCurve(to: CGPoint(x: 190, y: 580), control1: CGPoint(x: 290, y: 600), control2: CGPoint(x: 240, y: 590))
            }, with: .color(ink), style: line)

            let cuff = Path(roundedRect: CGRect(x: 96, y: 334, width: 94, height: 284), cornerRadius: 22)
            context.fill(cuff, with: .color(accent))
            context.stroke(cuff, with: .color(ink), style: line)

            context.stroke(Path { p in
                for (from, to) in [((668, 286), (650, 438)), ((724, 286), (706, 438)), ((634, 336), (742, 336)), ((626, 390), (734, 390))] {
                    p.move(to: CGPoint(x: from.0, y: from.1))
                    p.addLine(to: CGPoint(x: to.0, y: to.1))
                }
            }, with: .color(accent), style: line)
        }
        .frame(width: 824, height: 824)
    }

    /// From the wrist, over the thumb and back to where it meets the pointing finger.
    private static let thumb = Path { p in
        p.move(to: CGPoint(x: 190, y: 372))
        p.addCurve(to: CGPoint(x: 300, y: 296), control1: CGPoint(x: 235, y: 366), control2: CGPoint(x: 262, y: 330))
        p.addCurve(to: CGPoint(x: 398, y: 262), control1: CGPoint(x: 325, y: 274), control2: CGPoint(x: 362, y: 262))
        p.addCurve(to: CGPoint(x: 404, y: 314), control1: CGPoint(x: 432, y: 262), control2: CGPoint(x: 436, y: 306))
        p.addCurve(to: CGPoint(x: 340, y: 372), control1: CGPoint(x: 372, y: 322), control2: CGPoint(x: 356, y: 340))
    }
}

// Look — PixelAir's paper and ink: the palette, serif figures that line up, hairlines, text
// pickers instead of buttons, signal bars and sparklines.

import SwiftUI
import AppKit

/// Ink on paper, following the Mac's light or dark appearance.
enum Pal {
    static let paper = dynamic(0xFFFFF8, 0x151515)
    static let ink = dynamic(0x111111, 0xE8E6DF)
    static let muted = dynamic(0x77756C, 0x8E8C85)
    static let hair = dynamic(0xD9D6CA, 0x3A3936)
    static let accent = dynamic(0xC21F1F, 0xFF6B5E)

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { ap in
            let hex = ap.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .system(size: size, weight: weight, design: .serif)
}

/// Serif figures that line up, for dBm, channels and rates.
func numFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    serif(size, weight).monospacedDigit()
}

struct Hairline: View {
    var body: some View { Rectangle().fill(Pal.hair).frame(height: 1) }
}

/// An italic, muted line of explanation, in place of empty-state art.
struct Hint: View {
    let text: String
    var color: Color = Pal.muted
    init(_ text: String, color: Color = Pal.muted) { self.text = text; self.color = color }
    var body: some View {
        Text(text).font(serif(12)).italic().foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(serif(15, .semibold)).foregroundStyle(Pal.ink)
            .padding(.top, 22).padding(.bottom, 6)
    }
}

/// A word that acts when clicked: "allow", "hold".
struct ActionText: View {
    let text: String
    var color: Color = Pal.accent
    let action: () -> Void
    var body: some View {
        Button(action: action) { Text(text).font(serif(13)).foregroundStyle(color).underline() }
            .buttonStyle(.plain)
            .onHover { $0 ? NSCursor.pointingHand.push() : NSCursor.pop() }
    }
}

/// "band  all  2.4  5  6 GHz": the chosen word underlined in ink, the others muted.
struct TokenPicker: View {
    let label: String
    let options: [String]
    @Binding var selection: String
    var suffix: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            Text(label).font(serif(13)).italic().foregroundStyle(Pal.muted)
            ForEach(options, id: \.self) { o in
                Text(o).font(numFont(13))
                    .foregroundStyle(o == selection ? Pal.ink : Pal.muted)
                    .underline(o == selection)
                    .contentShape(Rectangle())
                    .onTapGesture { selection = o }
            }
            if let suffix { Text(suffix).font(serif(13)).foregroundStyle(Pal.muted) }
        }
    }
}

/// Signal as a short bar, from −100 dBm (empty) to −30 dBm (full).
struct SignalBar: View {
    let dbm: Double
    var color: Color = Pal.muted
    var body: some View {
        let f = max(0, min(1, (dbm + 100) / 70))
        ZStack(alignment: .leading) {
            Rectangle().fill(Pal.hair)
            Rectangle().fill(color).frame(width: 64 * f)
        }
        .frame(width: 64, height: 3)
    }
}

/// A sparkline of the newest `capacity` values, drawn from the right edge, with the last one
/// marked in red.
struct Spark: View {
    let values: [Double]
    let capacity: Int
    var lo: Double = -100
    var hi: Double = -30

    var body: some View {
        Canvas { ctx, size in
            guard values.count > 1 else { return }
            let step = size.width / CGFloat(max(capacity - 1, 1))
            let x0 = size.width - step * CGFloat(values.count - 1)
            func y(_ v: Double) -> CGFloat { size.height * (1 - CGFloat(max(0, min(1, (v - lo) / (hi - lo))))) }
            var p = Path()
            for (i, v) in values.enumerated() {
                let pt = CGPoint(x: x0 + step * CGFloat(i), y: y(v))
                i == 0 ? p.move(to: pt) : p.addLine(to: pt)
            }
            ctx.stroke(p, with: .color(Pal.ink.opacity(0.7)), lineWidth: 1)
            let last = CGPoint(x: size.width, y: y(values.last!))
            ctx.fill(Path(ellipseIn: CGRect(x: last.x - 2, y: last.y - 2, width: 4, height: 4)), with: .color(Pal.accent))
        }
    }
}

func ago(_ seconds: TimeInterval) -> String {
    let s = Int(max(0, seconds))
    return s < 60 ? "\(s) s ago" : "\(s / 60) min ago"
}

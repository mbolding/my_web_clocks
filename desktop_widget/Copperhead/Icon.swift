// The Copperhead app icon: the ship riding a copper bar, drawn with the game's own ship.

import SwiftUI

struct IconFace: View {
    private static let ship: CGImage = {
        let sprite = Models.shipModel.render(Turn(x: 0.42))
        let data = sprite.pixels.withUnsafeBytes { Data($0) }
        let layout = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little)
        return CGImage(width: sprite.width, height: sprite.height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: sprite.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: layout,
                       provider: CGDataProvider(data: data as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }()

    var body: some View {
        Canvas { context, size in
            let all = CGRect(origin: .zero, size: size), unit = size.height / 40
            context.fill(Path(all), with: .linearGradient(
                Gradient(colors: [Color(red: 0.03, green: 0.02, blue: 0.16), Color(red: 0.45, green: 0.12, blue: 0.34)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            var dice = Dice(state: 5)
            for _ in 0..<26 {
                let star = CGRect(x: dice.roll(0...40).rounded() * unit, y: dice.roll(0...40).rounded() * unit, width: unit * 0.6, height: unit * 0.6)
                context.fill(Path(star), with: .color(.white.opacity(dice.roll(0.3...0.9))))
            }
            for (middle, half, shift) in [(8.5, 3.5, 0.62), (20.0, 7.0, 0.03), (32.0, 3.5, 0.33)] {
                for row in Int(middle - half)..<Int(middle + half) {
                    let x = max(0, 1 - abs(Double(row) + 0.5 - middle) / half), bright = x * (2 - x)
                    let c = add(hue(shift, bright), ink(pow(bright, 6) * 0.6, pow(bright, 6) * 0.6, pow(bright, 6) * 0.6))
                    let color = Color(red: Double(c >> 16 & 255) / 255, green: Double(c >> 8 & 255) / 255, blue: Double(c & 255) / 255)
                    context.fill(Path(CGRect(x: 0, y: Double(row) * unit, width: size.width, height: unit + 0.5)), with: .color(color))
                }
            }
            let side = size.width * 0.92
            context.draw(Image(decorative: IconFace.ship, scale: 1).interpolation(.none),
                         in: CGRect(x: size.width * 0.05, y: size.height * 0.5 - side / 2, width: side, height: side))
        }
    }
}

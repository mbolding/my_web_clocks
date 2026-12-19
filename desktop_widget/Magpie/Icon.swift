// The Magpie app icon: the bird in front of the moon with a ring and a coin, all drawn by
// the game's own code.

import SwiftUI

struct IconFace: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.07, green: 0.09, blue: 0.22), Color(red: 0.16, green: 0.3, blue: 0.36)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { context, size in
                let unit = size.width / 48
                let moon = CGRect(x: size.width * 0.14, y: size.height * 0.14, width: size.width * 0.72, height: size.height * 0.72)
                context.fill(Path(ellipseIn: moon), with: .color(Color(red: 0.98, green: 0.94, blue: 0.8)))
                var bird = context
                bird.translateBy(x: size.width * 0.52, y: size.height * 0.48)
                bird.rotate(by: .degrees(-40))
                bird.scaleBy(x: unit * 1.15, y: unit * 1.15)
                Paint.magpie(flap: 1, in: bird)
                for (kind, x, y) in [(1, 0.83, 0.2), (0, 0.2, 0.83)] {
                    var c = context
                    c.translateBy(x: size.width * x, y: size.height * y)
                    c.scaleBy(x: unit, y: unit)
                    Paint.shiny(kind, twinkle: 0.65, in: c)
                }
            }
        }
    }
}

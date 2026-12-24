// The Hull Down app icon: a turret looking over a ridge at dawn, drawn with the game's own ground.

import SwiftUI

struct IconFace: View {
    private static let scene: CGImage = {
        let screen = Screen(width: Screen.width, height: Screen.height)
        IconScene.draw(on: screen)
        let data = Data(bytes: screen.pixels, count: Screen.width * Screen.height * 4)
        let layout = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue).union(.byteOrder32Little)
        let whole = CGImage(width: Screen.width, height: Screen.height, bitsPerComponent: 8, bitsPerPixel: 32,
                            bytesPerRow: Screen.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: layout,
                            provider: CGDataProvider(data: data as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        return whole.cropping(to: IconScene.part)!
    }()

    var body: some View {
        Image(decorative: IconFace.scene, scale: 1).interpolation(.none).resizable()
    }
}

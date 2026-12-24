// Sprites — the pixel art, kept as text: each letter is a colour and each dot is clear. Ones
// marked as halves are mirrored down the middle.

import SwiftUI

enum Sprite: CaseIterable {
    case hero, heroStep, moth, mothDown, rat, shade, damp, snuffer
    case pot, coin, oil, bread, brazier, chest, chestOpen, heart

    private static let colors: [Character: UInt32] = [
        "k": 0x15101c, "h": 0xb5482f, "H": 0xd96a42, "s": 0xf0c09a, "c": 0x8c3626, "b": 0x4b3226,
        "w": 0xd8cfc0, "W": 0xfff8ea, "g": 0x9a8f86, "G": 0x6f6570, "p": 0xe58f95,
        "v": 0x4a3f78, "V": 0x7f73bd, "u": 0x2d7c98, "U": 0x57b4c8, "y": 0xf7c948, "Y": 0xfff0a8,
        "o": 0xb87333, "O": 0xd99a52, "q": 0x7d4a24, "r": 0xd8344a, "R": 0xff8090, "e": 0xff5a3c,
        "i": 0x565064, "I": 0x8a84a0,
    ]

    private var art: (half: Bool, rows: [String]) {
        switch self {
        case .hero: (false, Sprite.body + ["..kckkkkck..", "..kbbkkbbk..", "...kk..kk..."])
        case .heroStep: (false, Sprite.body + ["..kckkkkck..", "...kbbkbbk..", "....kkkkk..."])
        case .moth: (true, ["......", "kk...k", "kwwk.g", "kwgwkg", "kwwwgW", ".kwwgg", "..kkwg", ".kwwkg", "..kk.k"])
        case .mothDown: (true, ["......", ".....k", "..kk.g", ".kwwkg", "kwwwgW", "kwgwgg", "kwwkwg", ".kk.kg", ".....k"])
        case .rat: (false, ["..........kk..", "........kkGpk.", ".kkkkkkkGGGGk.", "kGGGGGGGGGeGGk", "kGgGGGGGGGGGGp", "kGGGGGGGGGGkk.", "pkGGkkkkGGk...", "p.kk....kk....", ".pp..........."])
        case .shade: (true, ["...kkk", "..kvvv", ".kvvvV", ".kvVVV", ".kvVeV", ".kvVVV", "kvvvVV", "kvvvvV", "kvvvvv", "kvvkvv", "kvk.kv", ".k...k"])
        case .damp: (true, ["....kkk", "..kkuuu", ".kuuUUU", ".kuUUUU", "kuuUWkU", "kuUUkkU", "kuuUUUU", "kuuuUkk", ".kuuuuu", "..kkkkk"])
        case .snuffer: (true, [
            "...........k", "..........ko", "..........kO", ".........koO", ".........koO", "........kooO",
            "........koOO", ".......kooOO", ".......kooOO", "......kqqqqq", "......koooOO", ".....kooooOO",
            ".....kooooOO", "....koooooOO", "....kqqqqqqq", "...kkkkkkkkk", "...kkkkkkkkk", "...kkkyykkkk",
            "...kkkyYkkkk", "....kkkkkkkk", "....kk.kk.kk", ".....k..k..k"])
        case .pot: (true, ["..kkk", "..koO", "...ko", "..koo", ".kooO", ".kooO", ".kqoo", ".kqoo", "..kqo", "...kk"])
        case .coin: (true, ["..kk", ".kyy", "kyYY", "kyYy", "kyyy", ".kyy", "..kk"])
        case .oil: (true, ["..kk", "..kq", "..kw", ".kww", "kwyy", "kwyY", "kwyy", ".kkk"])
        case .bread: (false, ["..kkkkkk..", ".kOOOOOOk.", "kOWOWOWOOk", "kOOOOOOOOk", "kooooooook", ".kkkkkkkk."])
        case .brazier: (true, ["kkkkkkk", "kIIIIII", "kqqqqqq", ".kiiiII", "..kiiiI", "...kkii", ".....ki", "....kii", "...kiii", "...kkkk"])
        case .chest: (true, [".kkkkkk", "kqooooo", "kqoOOOO", "kqooooo", "kkkkkky", "kqooooy", "kqoOOOk", "kqooooo", "kqooooo", "kkkkkkk"])
        case .chestOpen: (true, [".kkkkkk", "kqooooo", "kqqqqqq", "kkkkkkk", "kkkkkkk", "kqooooo", "kqoOOOO", "kqooooo", "kqooooo", "kkkkkkk"])
        case .heart: (true, [".kk.", "krrk", "kRrr", "krrr", ".krr", "..kr", "...k"])
        }
    }

    private static let body = [
        "....kkkk....", "...khhHHk...", "..khhhHHHk..", "..khkkkkhk..", "..kkssssk...", "..kksksksk..",
        "..khssssk...", "..khhsshhk..", ".kcchhhhcck.", ".kscchhccsk.", ".kkcccccckk.", "..kcccccck..",
    ]

    private static let drawn: [Sprite: CGImage] = Dictionary(uniqueKeysWithValues: allCases.map { sprite in
        let (half, rows) = sprite.art
        let full = rows.map { half ? Array($0) + $0.reversed() : Array($0) }
        var pixels = Pixels(full.map(\.count).max()!, full.count)
        for (y, row) in full.enumerated() {
            for (x, letter) in row.enumerated() {
                if let color = colors[letter] { pixels.set(x, y, color) }
            }
        }
        return (sprite, pixels.image)
    })
    var image: CGImage { Sprite.drawn[self]! }
}

/// A picture made a dot at a time.
struct Pixels {
    let width: Int, height: Int
    private var bytes: [UInt8]

    init(_ width: Int, _ height: Int) {
        (self.width, self.height) = (width, height)
        bytes = [UInt8](repeating: 0, count: width * height * 4)
    }

    /// Sets a dot to an RGB colour, dimmed by `shade`.
    mutating func set(_ x: Int, _ y: Int, _ color: UInt32, shade: Double = 1) {
        let i = (y * width + x) * 4
        for (n, shift) in [UInt32(16), 8, 0].enumerated() {
            bytes[i + n] = UInt8(min(255, Double((color >> shift) & 255) * shade))
        }
        bytes[i + 3] = 255
    }
    /// Sets a dot to near-black, this opaque.
    mutating func darken(_ i: Int, _ opacity: Double) {
        let a = min(max(opacity, 0), 1)
        bytes[i * 4] = UInt8(8 * a)
        bytes[i * 4 + 1] = UInt8(6 * a)
        bytes[i * 4 + 2] = UInt8(16 * a)
        bytes[i * 4 + 3] = UInt8(255 * a)
    }

    var image: CGImage {
        CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: CGDataProvider(data: Data(bytes) as CFData)!, decode: nil, shouldInterpolate: true,
                intent: .defaultIntent)!
    }
}

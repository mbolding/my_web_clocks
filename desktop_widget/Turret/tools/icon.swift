import AppKit
// Cuts an app icon out of a picture of the game. Usage: icon.swift picture.png out.iconset
let a = CommandLine.arguments, im = NSImage(contentsOfFile: a[1])!, cg = im.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let side = cg.height, cut = cg.cropping(to: CGRect(x: (cg.width - side) / 2, y: 0, width: side, height: side))!
try! FileManager.default.createDirectory(atPath: a[2], withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] { for k in [1, 2] {
    let n = s * k, c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let r = CGRect(x: 0, y: 0, width: n, height: n).insetBy(dx: CGFloat(n) * 0.098, dy: CGFloat(n) * 0.098)
    c.interpolationQuality = .high
    c.addPath(CGPath(roundedRect: r, cornerWidth: r.width * 0.225, cornerHeight: r.width * 0.225, transform: nil)); c.clip(); c.draw(cut, in: r)
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(a[2])/icon_\(s)x\(s)\(k == 2 ? "@2x" : "").png"))
} }

// Art — painted pictures that stand in for the drawn ones where they exist. Put pictures in
// Rails/Resources/Art (build.sh copies Resources into the app) named for what they show:
//   dish-<dish id>.png    a dish on its plate or in its bowl, transparent background
//   glass-<pour id>.png   a glass or cup of the city's drink, transparent background
//   city-<city id>.jpg    the scene behind the table: sky, landmark and street, any wide shape
//                         (it fills the width and is cropped a little top and bottom)
//   map-world.jpg         the whole map stage, 1000 x 640 points, painted over the land shapes
//                         that tools/map_reference.py draws, so the cities land in the right place
//   vehicle-train.png     the little train on the map, side view facing right, transparent
//   vehicle-plane.png     the plane on the map, seen from above pointing right, transparent
//   view-countryside.jpg  the travel window's view on a train, scrolled sideways, any wide shape
//   view-clouds.jpg       the travel window's view on a plane, above the clouds, likewise
// import_art.sh copies them in from ~/Downloads, shrunk to the size they are drawn at.
// Anything without a picture is drawn in code as before, so they can come a few at a time.

import SwiftUI
import AppKit

enum Art {
    private static var cache: [String: (Image, CGSize)?] = [:]

    static func picture(_ name: String) -> (Image, CGSize)? {
        if let hit = cache[name] { return hit }
        var found: (Image, CGSize)?
        if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Art")
                ?? Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "Art"),
           let picture = NSImage(contentsOf: url) {
            found = (Image(nsImage: picture), picture.size)
        }
        cache[name] = found
        return found
    }

    private static var bounds: [String: CGRect] = [:]

    /// The part of a cut-out picture that isn't transparent, from 0 to 1 across and down. The
    /// pictures are quarters of a sheet, so what they show is rarely in the middle of them.
    static func content(_ name: String) -> CGRect {
        if let hit = bounds[name] { return hit }
        var found = CGRect(x: 0, y: 0, width: 1, height: 1)
        if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Art"),
           let cg = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            let n = 160
            var px = [UInt8](repeating: 0, count: n * n * 4)
            let drawn = px.withUnsafeMutableBytes { raw -> Bool in
                guard let c = CGContext(data: raw.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                c.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
                return true
            }
            var x0 = n, x1 = -1, y0 = n, y1 = -1
            for y in 0..<n { for x in 0..<n where px[(y * n + x) * 4 + 3] > 60 {
                x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
            } }
            if drawn, x1 >= x0 {
                let u = Double(n)
                found = CGRect(x: Double(x0) / u, y: Double(y0) / u, width: Double(x1 - x0 + 1) / u, height: Double(y1 - y0 + 1) / u)
            }
        }
        bounds[name] = found
        return found
    }

    /// Where to draw the whole picture so that what it shows fits inside `box`, in the middle
    /// and standing on the bottom edge (or centred both ways).
    static func place(_ name: String, in box: CGRect, centred: Bool = false) -> CGRect {
        guard let (_, size) = picture(name) else { return box }
        let part = content(name)
        let k = min(box.width / (size.width * part.width), box.height / (size.height * part.height))
        let w = size.width * k, h = size.height * k
        let y = centred ? box.midY - part.midY * h : box.maxY - part.maxY * h
        return CGRect(x: box.midX - part.midX * w, y: y, width: w, height: h)
    }

    static func image(_ name: String) -> Image? { picture(name)?.0 }

    static func dish(_ id: String) -> Image? { image("dish-" + id) }
    static func glass(_ id: String) -> Image? { image("glass-" + id) }
    static func city(_ id: String) -> (Image, CGSize)? { picture("city-" + id) }
    static func sticker(_ id: String) -> Image? { image("sticker-" + id) }
    static func cat(_ id: String) -> Image? { image("cat-" + id) }
}

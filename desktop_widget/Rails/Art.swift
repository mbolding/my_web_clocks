// Art — painted pictures that stand in for the drawn ones where they exist. Put pictures in
// Rails/Resources/Art (build.sh copies Resources into the app) named for what they show:
//   dish-<dish id>.png    a dish on its plate or in its bowl, transparent background
//   glass-<pour id>.png   a glass or cup of the city's drink, transparent background
//   city-<city id>.jpg    the scene behind the table: sky, landmark and street, any wide shape
//                         (it fills the width and is cropped a little top and bottom)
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

    static func image(_ name: String) -> Image? { picture(name)?.0 }

    static func dish(_ id: String) -> Image? { image("dish-" + id) }
    static func glass(_ id: String) -> Image? { image("glass-" + id) }
    static func city(_ id: String) -> (Image, CGSize)? { picture("city-" + id) }
    static func sticker(_ id: String) -> Image? { image("sticker-" + id) }
    static func cat(_ id: String) -> Image? { image("cat-" + id) }
}

// Art — painted pictures that stand in for the drawn ones where they exist. Put PNGs in
// Rails/Resources/Art (build.sh copies Resources into the app) named for what they show:
//   dish-<dish id>.png    a dish on its plate or in its bowl, transparent background
//   glass-<pour id>.png   a glass or cup of the city's drink, transparent background
//   city-<city id>.png    the scene behind the table: sky, landmark and street, 1600 x 650
// Anything without a picture is drawn in code as before, so they can come a few at a time.

import SwiftUI
import AppKit

enum Art {
    private static var cache: [String: Image?] = [:]

    static func image(_ name: String) -> Image? {
        if let hit = cache[name] { return hit }
        var found: Image?
        if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Art"),
           let picture = NSImage(contentsOf: url) {
            found = Image(nsImage: picture)
        }
        cache[name] = found
        return found
    }

    static func dish(_ id: String) -> Image? { image("dish-" + id) }
    static func glass(_ id: String) -> Image? { image("glass-" + id) }
    static func city(_ id: String) -> Image? { image("city-" + id) }
}

// Look — Acme's colours, and the two fonts. The colours are its own in light and dark
// alike: pale yellow text under pale blue tags.

import AppKit

@MainActor
enum Look {
    private static func color(_ hex: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    static let body = color(0xFFFFEA), bodySelection = color(0xEEEE9E)
    static let tag = color(0xEAFFFF), tagSelection = color(0x9EEEEE)
    static let bar = color(0x99994C)
    static let box = color(0x8888CC), dirty = color(0x000099)
    static let line = color(0x333333)
    static let text = NSColor.black
    /// What button 2 and button 3 are sweeping over.
    static let execute = color(0xAA0000), find = color(0x006600)

    static let barWidth: CGFloat = 13
    static let lineWidth: CGFloat = 1

    static func font(fixed: Bool) -> NSFont {
        let size = Settings.fontSize
        if fixed { return NSFont(name: "Menlo", size: size - 1) ?? .monospacedSystemFont(ofSize: size - 1, weight: .regular) }
        return NSFont(name: "LucidaGrande", size: size) ?? .systemFont(ofSize: size)
    }

    static func attributes(fixed: Bool, tab: Int) -> [NSAttributedString.Key: Any] {
        let font = font(fixed: fixed)
        let style = NSMutableParagraphStyle()
        style.tabStops = []
        style.defaultTabInterval = width(of: "0", in: font) * CGFloat(tab)
        return [.font: font, .foregroundColor: text, .paragraphStyle: style]
    }

    static func width(of text: String, in font: NSFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }
}

@MainActor
enum Settings {
    private static let store = UserDefaults.standard

    static func register() {
        store.register(defaults: ["fontSize": 13.0, "fixedWidth": false, "typingFollowsPointer": false,
                                  "pointerJumps": true])
    }

    static var fontSize: CGFloat {
        get { store.double(forKey: "fontSize") }
        set { store.set(Double(min(max(newValue, 9), 32)), forKey: "fontSize") }
    }
    /// Whether new windows start in the fixed-width font.
    static var fixedWidth: Bool {
        get { store.bool(forKey: "fixedWidth") }
        set { store.set(newValue, forKey: "fixedWidth") }
    }
    /// Acme types into whatever is under the pointer; a Mac types where you last clicked.
    static var typingFollowsPointer: Bool {
        get { store.bool(forKey: "typingFollowsPointer") }
        set { store.set(newValue, forKey: "typingFollowsPointer") }
    }
    static var pointerJumps: Bool {
        get { store.bool(forKey: "pointerJumps") }
        set { store.set(newValue, forKey: "pointerJumps") }
    }
}

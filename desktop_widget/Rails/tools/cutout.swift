// cutout.swift: makes the paper-white background of a dish or glass picture transparent.
// Usage: swift tools/cutout.swift file.png [border]   (rewrites the file in place)
// With a border (in pixels), a die-cut white edge that wide is drawn round the picture, for stickers:
// the flood takes the painted sticker's own white edge with the paper, so it is put back evenly.
// It floods in from the edges through near-white pixels only, so white inside the dish
// (rice, a plate's glaze) stays, and feathers the rim so it sits softly on the table.
import AppKit

let path = CommandLine.arguments[1]
guard let img = NSImage(contentsOfFile: path), let tiff = img.tiffRepresentation,
      let src = NSBitmapImageRep(data: tiff) else { fatalError("can't read \(path)") }
let w = src.pixelsWide, h = src.pixelsHigh
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: w * 4, bitsPerPixel: 32)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
src.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
NSGraphicsContext.restoreGraphicsState()
let p = rep.bitmapData!
func i(_ x: Int, _ y: Int) -> Int { (y * w + x) * 4 }
// Already cut out (transparent corners)? Leave it.
if p[i(0, 0) + 3] < 20 && p[i(w - 1, h - 1) + 3] < 20 { print("  already transparent: \(path)"); exit(0) }
// Whiteness: how far the darkest channel is from paper.
func paper(_ k: Int) -> Bool { min(p[k], p[k + 1], p[k + 2]) > 228 && Int(max(p[k], p[k + 1], p[k + 2])) - Int(min(p[k], p[k + 1], p[k + 2])) < 22 }
var bg = [Bool](repeating: false, count: w * h)
var stack: [(Int, Int)] = []
for x in 0..<w { stack.append((x, 0)); stack.append((x, h - 1)) }
for y in 0..<h { stack.append((0, y)); stack.append((w - 1, y)) }
while let (x, y) = stack.popLast() {
    let n = y * w + x
    if bg[n] || !paper(n * 4) { continue }
    bg[n] = true
    if x > 0 { stack.append((x - 1, y)) }; if x < w - 1 { stack.append((x + 1, y)) }
    if y > 0 { stack.append((x, y - 1)) }; if y < h - 1 { stack.append((x, y + 1)) }
}
// A sheet's quarters can catch a sliver of the next dish across the line: keep only the pieces
// at least a twentieth the size of the biggest, and clear the rest into the background.
var label = [Int](repeating: -1, count: w * h)
var sizes: [Int] = []
for start in 0..<(w * h) where !bg[start] && label[start] < 0 {
    let id = sizes.count
    var count = 0
    var todo = [start]
    label[start] = id
    while let n = todo.popLast() {
        count += 1
        let x = n % w, y = n / w
        for dy in -1...1 { for dx in -1...1 {
            let xx = x + dx, yy = y + dy
            guard xx >= 0, xx < w, yy >= 0, yy < h else { continue }
            let m = yy * w + xx
            if !bg[m] && label[m] < 0 { label[m] = id; todo.append(m) }
        } }
    }
    sizes.append(count)
}
let biggest = sizes.max() ?? 0
for n in 0..<(w * h) where label[n] >= 0 && sizes[label[n]] * 20 < biggest { bg[n] = true }
let border = CommandLine.arguments.count > 2 ? Int(CommandLine.arguments[2]) ?? 0 : 0
if border > 0 {
    // Chamfer distance (3-4, so units of a third of a pixel) from the picture, out into the background.
    let big = Int.max / 2
    var dist = bg.map { $0 ? big : 0 }
    for y in 0..<h { for x in 0..<w {
        let n = y * w + x
        if x > 0 { dist[n] = min(dist[n], dist[n - 1] + 3) }
        if y > 0 { dist[n] = min(dist[n], dist[n - w] + 3)
            if x > 0 { dist[n] = min(dist[n], dist[n - w - 1] + 4) }
            if x < w - 1 { dist[n] = min(dist[n], dist[n - w + 1] + 4) } }
    } }
    for y in stride(from: h - 1, through: 0, by: -1) { for x in stride(from: w - 1, through: 0, by: -1) {
        let n = y * w + x
        if x < w - 1 { dist[n] = min(dist[n], dist[n + 1] + 3) }
        if y < h - 1 { dist[n] = min(dist[n], dist[n + w] + 3)
            if x < w - 1 { dist[n] = min(dist[n], dist[n + w + 1] + 4) }
            if x > 0 { dist[n] = min(dist[n], dist[n + w - 1] + 4) } }
    } }
    // White out to the border, then a two-pixel soft edge; a faint shadow a few pixels lower.
    let b = Double(border)
    var out = [UInt8](repeating: 0, count: w * h * 4)
    for y in 0..<h { for x in 0..<w {
        let n = y * w + x, k = n * 4
        if !bg[n] { for c in 0..<4 { out[k + c] = p[k + c] }; continue }
        let d = Double(dist[n]) / 3
        let white = d <= b ? 1.0 : max(0, 1 - (d - b) / 2)
        let up = y >= 4 ? Double(dist[n - 4 * w]) / 3 : 99
        let shade = up <= b + 1 ? 0.16 : up <= b + 5 ? 0.16 * (1 - (up - b - 1) / 4) : 0
        let a = white + shade * (1 - white)
        let v = a > 0 ? (255 * white) / a * a : 0   // premultiplied: white on top of a dark shadow
        out[k] = UInt8(v); out[k + 1] = UInt8(v); out[k + 2] = UInt8(v); out[k + 3] = UInt8(255 * a)
    } }
    for k in 0..<(w * h * 4) { p[k] = out[k] }
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    print("  cut out with a border: \(path)")
    exit(0)
}
// Distance (in pixels, up to 3) from the background, for a soft rim.
let r = 3
for y in 0..<h { for x in 0..<w {
    let n = y * w + x, k = n * 4
    if bg[n] { p[k] = 0; p[k + 1] = 0; p[k + 2] = 0; p[k + 3] = 0; continue }
    var d = r + 1
    for dy in -r...r { for dx in -r...r {
        let xx = x + dx, yy = y + dy
        if xx >= 0, xx < w, yy >= 0, yy < h, bg[yy * w + xx] { d = min(d, max(abs(dx), abs(dy))) }
    } }
    if d <= r {
        let a = Double(d) / Double(r + 1)
        for c in 0..<3 { p[k + c] = UInt8(Double(p[k + c]) * a) }   // premultiplied
        p[k + 3] = UInt8(255 * a)
    }
} }
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
print("  cut out: \(path)")

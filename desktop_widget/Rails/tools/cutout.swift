// cutout.swift: makes the paper-white background of a dish or glass picture transparent.
// Usage: swift tools/cutout.swift file.png   (rewrites the file in place)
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

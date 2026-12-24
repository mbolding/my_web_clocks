// Shaft — Rock Bottom: dig down as far as a minute allows, picking up what shines on the way.

import Foundation

final class Shaft: Toy {
    enum Stuff { case air, dirt, clay, stone, boulder, gem, ruby, crate }
    static let wide = 15, tile = 16

    private(set) var rows: [[Stuff]] = []
    private var column = 7, row = 3
    /// The move under way: where it came from, and how much of it is left.
    private var from = (7, 3), part = 0.0, long = 0.1
    private var facing = 1, digging = false
    private(set) var sticks = 3
    private var stunned = 0.0, gems = 0
    private var eye = -16.0, flash = 0.0
    private var streak = 0, last = 0.0
    /// Boulders about to go, or on their way, by place, with the time until each next moves.
    private var loose: [Int: Double] = [:]

    override init(seed: UInt64) {
        super.init(seed: seed)
        for _ in 0..<4 { rows.append(Array(repeating: .air, count: Shaft.wide)) }
        rows.append(Array(repeating: .dirt, count: Shaft.wide))
        lay()
    }

    override var note: String { String(repeating: "/", count: min(sticks, 6)) }

    // MARK: Laying the ground

    private func lay() {
        while rows.count < row + 24 {
            let top = rows.count, deep = min(1, Double(top) / 260)
            var patch = [[Stuff]](repeating: Array(repeating: .dirt, count: Shaft.wide), count: 12)
            for y in 0..<12 { for x in 0..<Shaft.wide where grain((x + 1) / 3 + 90, (y + top) / 2) < 0.1 + 0.22 * deep { patch[y][x] = .clay } }
            // A hollow or two, to fall down.
            for _ in 0..<(dice.chance(0.6) ? 2 : 1) {
                let x = dice.pick(Shaft.wide), y = dice.pick(9), high = 3 + dice.pick(4)
                for dy in 0..<high where y + dy < 12 {
                    patch[y + dy][x] = .air
                    if dice.chance(0.45), x + 1 < Shaft.wide { patch[y + dy][x + 1] = .air }
                }
            }
            // Shelves of stone, which have to be gone round.
            for _ in 0..<(1 + Int(2.4 * deep + dice.roll(0...1))) {
                let long = 3 + dice.pick(4 + Int(3 * deep)), x = dice.pick(Shaft.wide) - 2, y = 1 + dice.pick(10)
                for i in 0..<long where x + i >= 0 && x + i < Shaft.wide { patch[y][x + i] = .stone }
            }
            for _ in 0..<(2 + Int(4 * deep)) {
                let x = dice.pick(Shaft.wide), y = dice.pick(11)
                if patch[y][x] == .dirt { patch[y][x] = .boulder }
            }
            for _ in 0..<3 {
                let x = 1 + dice.pick(Shaft.wide - 2), y = 1 + dice.pick(10), kind: Stuff = dice.chance(0.12 + 0.2 * deep) ? .ruby : .gem
                for (dx, dy) in kind == .ruby ? [(0, 0)] : [(0, 0), (1, 0), (0, 1)] where y + dy < 12 && x + dx < Shaft.wide {
                    if patch[y + dy][x + dx] != .stone { patch[y + dy][x + dx] = kind }
                }
            }
            if dice.chance(0.4) { patch[dice.pick(12)][dice.pick(Shaft.wide)] = .crate }
            rows += patch
        }
    }

    // MARK: Playing

    override func move(_ held: Held) {
        let dt = Toy.step
        flash = max(0, flash - dt * 5)
        fallRocks(dt)
        eye += ((Double(from.1) + Double(row - from.1) * (1 - part / long)) * 16 - 56 - eye) * min(1, 9 * dt)
        if stunned > 0 { return stunned -= dt }
        if pressed, sticks > 0 { return blast() }
        part -= dt
        guard part <= 0 else { return }
        (from, part, digging) = ((column, row), 0, false)
        if open(column, row + 1) { return go(0, 1, 0.05) }
        if held.x != 0, held.y <= 0 || cost(column, row + 1) > 0.5 { return dig(held.x, 0) }
        if held.y > 0 { dig(0, 1) }
    }

    /// Whether you'd drop into a square.
    private func open(_ x: Int, _ y: Int) -> Bool { rows[y][x] == .air }

    /// How long it takes to get into a square.
    private func cost(_ x: Int, _ y: Int) -> Double {
        guard x >= 0, x < Shaft.wide else { return 99 }
        switch rows[y][x] {
        case .air: return 0.08
        case .dirt, .gem, .ruby, .crate: return 0.15
        case .clay: return 0.3
        case .boulder: return 0.9
        case .stone: return 1.4
        }
    }

    private func dig(_ dx: Int, _ dy: Int) {
        if dx != 0 { facing = dx }
        let time = cost(column + dx, row + dy)
        guard time < 9 else { return }
        digging = time > 0.1
        if digging {
            cues.append(time > 0.25 ? .scrape : .dig)
            let at = Point(x: Double(column * 16 + 8 + dx * 10), y: Double(row * 16 + 8 + dy * 10))
            burst(at, time > 0.5 ? 12 : 5, 60, [Hue.brown, Hue.bark, Hue.orange], life: 0.35)
        }
        go(dx, dy, time)
    }

    private func go(_ dx: Int, _ dy: Int, _ time: Double) {
        (column, row) = (column + dx, row + dy)
        (part, long) = (time, time)
        take(column, row)
        loose[column + row * Shaft.wide] = nil
        rows[row][column] = .air
        score = max(0, row - 3) + gems
        lay()
    }

    private func take(_ x: Int, _ y: Int) {
        let at = Point(x: Double(x * 16 + 8), y: Double(y * 16))
        switch rows[y][x] {
        case .gem, .ruby:
            let worth = rows[y][x] == .ruby ? 10 : 4
            streak = time - last < 1 ? streak + 1 : 0
            last = time
            gems += worth
            cues.append(.chime(min(9, streak + (worth == 10 ? 3 : 0))))
            shout("+\(worth)", at, worth == 10 ? Hue.red : Hue.ice)
            burst(at + Point(y: 8), 8, 70, worth == 10 ? [Hue.red, Hue.white] : [Hue.ice, Hue.white], life: 0.4)
        case .crate:
            sticks = min(6, sticks + 1)
            cues.append(.chime(5))
            shout("DYNAMITE", at, Hue.orange)
        default: break
        }
    }

    /// Clears a hole three wide and four deep, straight down, whatever is there.
    private func blast() {
        sticks -= 1
        for y in (row + 1)...(row + 4) {
            for x in max(0, column - 1)...min(Shaft.wide - 1, column + 1) {
                take(x, y)
                if rows[y][x] != .air { burst(Point(x: Double(x * 16 + 8), y: Double(y * 16 + 8)), 5, 120, [Hue.orange, Hue.yellow, Hue.brown, Hue.slate], life: 0.6) }
                rows[y][x] = .air
                loose[x + y * Shaft.wide] = nil
            }
        }
        lay()
        (part, flash, shake) = (0, 1, 7)
        cues.append(.boom)
    }

    private func fallRocks(_ dt: Double) {
        // A boulder with nothing under it trembles for a moment and then drops.
        for y in stride(from: min(rows.count - 2, row + 9), through: max(0, row - 8), by: -1) {
            for x in 0..<Shaft.wide where rows[y][x] == .boulder && rows[y + 1][x] == .air && !(x == column && y + 1 == row && loose[x + y * Shaft.wide] == nil && part > 0) {
                let place = x + y * Shaft.wide, wait = (loose[place] ?? 0.45) - dt
                guard wait <= 0 else { loose[place] = wait; continue }
                loose[place] = nil
                rows[y][x] = .air
                if x == column, y + 1 == row {
                    let at = Point(x: Double(x * 16 + 8), y: Double(row * 16))
                    burst(at, 16, 110, [Hue.silver, Hue.slate, Hue.white], life: 0.6)
                    (stunned, shake, streak) = (1.0, 5, 0)
                    cues.append(.bonk)
                } else {
                    rows[y + 1][x] = .boulder
                    loose[place + Shaft.wide] = 0.075
                }
            }
        }
        if loose.count > 60 { loose = loose.filter { $0.key / Shaft.wide > row - 8 } }
    }

    override func bot() -> Held {
        guard part <= 0.02, stunned <= 0 else { return Held() }
        // The quickest way to each square in sight, and which of them pays best for the time.
        struct Way { var cost = Double.infinity, gain = 0.0, first = (0, 1) }
        let deep = 7
        var best = [[Way]](repeating: Array(repeating: Way(), count: Shaft.wide), count: deep)
        best[0][column] = Way(cost: 0, gain: 0)
        func pay(_ x: Int, _ y: Int) -> Double { rows[y][x] == .gem ? 4 : rows[y][x] == .ruby ? 10 : rows[y][x] == .crate ? 5 : 0 }
        for d in 0..<deep {
            let y = row + d
            for (order, side) in [(Array(0..<Shaft.wide), 1), (Array((0..<Shaft.wide).reversed()), -1)] {
                for x in order where x + side >= 0 && x + side < Shaft.wide && best[d][x].cost < 9 && !(rows[y + 1][x] == .air && d > 0) {
                    let price = best[d][x].cost + cost(x + side, y)
                    if price < best[d][x + side].cost {
                        best[d][x + side] = Way(cost: price, gain: best[d][x].gain + pay(x + side, y), first: d == 0 && x == column ? (side, 0) : best[d][x].first)
                    }
                }
            }
            guard d + 1 < deep else { break }
            for x in 0..<Shaft.wide where best[d][x].cost < 9 {
                let first = d == 0 && x == column ? (0, 1) : best[d][x].first
                best[d + 1][x] = Way(cost: best[d][x].cost + cost(x, y + 1) * (rows[y + 1][x] == .air ? 0.6 : 1), gain: best[d][x].gain + 1 + pay(x, y + 1), first: first)
            }
        }
        var top = (0.0, (0, 1), 0.0)
        for d in 1..<deep { for x in 0..<Shaft.wide where best[d][x].cost < 9 {
            let worth = best[d][x].gain / (best[d][x].cost + 0.25)
            if worth > top.0 { top = (worth, best[d][x].first, best[d][x].cost) }
        } }
        let shelf = (1...3).filter { [.stone, .boulder, .clay].contains(rows[row + $0][column]) }.count
        return Held(x: top.1.0, y: top.1.1, button: sticks > 0 && (shelf >= 2 || time > 50) && Int(time * 10) % 4 == 0)
    }

    // MARK: Drawing

    private static let digger = Sprite("""
    ...yyyyyy...
    ..yyyyywwy..
    .yyyyyyyyyy.
    ..fffkffkf..
    ..ffffffff..
    ...ffffff...
    .bbbbbbbbbb.
    .bbbbbbbbbb.
    .f.bbbbbb.f.
    ...bbbbbb...
    ...bb..bb...
    ..kkk..kkk..
    """)
    private static let gem = Sprite("""
    ..iiiiii..
    .iwwisssi.
    iwwiisssbb
    isiisssbbb
    .siissbbb.
    ..sissbb..
    ...ssbb...
    ....sb....
    """)
    private static let ruby = Sprite("""
    ...ffff...
    ..fwwrro..
    .fwwrrrrp.
    ffwrrrrrpp
    frrrrrrppp
    .frrrrppp.
    ..rrrppp..
    ...rppp...
    ....pp....
    """)
    private static let boulder = Sprite("""
    ....eeeeee....
    ..eewwweeedd..
    .eewwweeeeedd.
    .ewwweeeeeddd.
    eewweeeeeedddc
    eeeeeeeeeedddc
    eeeeeedeeedddc
    eeeeeddeeddddc
    eeedeeeeedddcc
    eeeeeeeeddddcc
    .deeeedddddcc.
    .ddddddddcccc.
    ..dddddccccc..
    ....cccccc....
    """)
    private static let crate = Sprite("""
    MMMMMMMMMMMM
    MmmmmmmmmmmM
    MmrrrrrrrrmM
    MmrwrwrwrrmM
    MmrrrrrrrrmM
    MmmmmmmmmmmM
    MmrrrrrrrrmM
    MmrwrwrwrrmM
    MmrrrrrrrrmM
    MmmmmmmmmmmM
    MMMMMMMMMMMM
    """)
    /// The ground's colours, light and dark, for each fifty squares down.
    private static let grounds: [(Ink, Ink)] = [(0xFF9A6240, 0xFF83503A), (0xFFA8503F, 0xFF8C3F3C), (0xFF6A5A8C, 0xFF584A7A),
                                                (0xFF3F6F86, 0xFF335C74), (0xFF4A7A5A, 0xFF3C664C), (0xFF7A3F6A, 0xFF66335A)]

    override func draw(on screen: Screen) {
        let top = Int(eye.rounded())
        for y in 0..<Screen.height where y + top < 64 { screen.row(y, 0, Screen.width, mix(0xFF7CC4F0, 0xFFFFE0B0, (y + top + 60) * 2)) }
        for r in max(0, top / 16 - 1)...min(rows.count - 2, (top + Screen.height) / 16) {
            for x in 0..<Shaft.wide { square(x, r, x * 16, r * 16 - top, screen) }
        }
        // Grass along the top.
        for x in 0..<Screen.width where 64 - top > -8 && rows[4][x / 16] != .air { screen.box(x, 62 - top - Int(grain(x, 77) * 3), 1, 5, x % 3 == 0 ? Hue.lime : Hue.green) }
        let done = part > 0 ? 1 - part / long : 1
        let x = (Double(from.0) + Double(column - from.0) * done) * 16 + 8
        let y = (Double(from.1) + Double(row - from.1) * done) * 16 + 9 - Double(top) + (digging ? sin(time * 70) : 0)
        let pose = facing > 0 ? Shaft.digger : Shaft.digger.mirrored
        if stunned > 0 {
            screen.draw(pose, Point(x: x + sin(time * 50), y: y), flash: Int(time * 12) % 2 == 0 ? 120 : 0)
            for i in 0..<3 {
                let p = Point(x: x, y: y - 11) + Point(x: cos(time * 7 + Double(i) * 2.1) * 9, y: sin(time * 7 + Double(i) * 2.1) * 3)
                screen.box(Int(p.x) - 1, Int(p.y) - 1, 3, 3, Hue.yellow)
            }
        } else {
            screen.draw(pose, Point(x: x, y: y))
        }
        // The lamp on the hat.
        screen.disc(Point(x: x, y: y), 34, 0xFF100E08, .light)
        screen.disc(Point(x: x, y: y), 20, 0xFF141008, .light)
        if flash > 0 { screen.box(0, 0, Screen.width, Screen.height, 0xFFFFF0C0, .veil(Int(flash * 200))) }
        trimmings(Point(y: Double(top)), on: screen)
    }

    private func square(_ x: Int, _ r: Int, _ left: Int, _ top: Int, _ screen: Screen) {
        let stuff = rows[r][x]
        if r < 4 { return }
        let layer = Double(r + Int(grain(x, 60) * 5)) / 50, ground = Shaft.grounds[Int(layer) % Shaft.grounds.count]
        if stuff == .air || stuff == .boulder {
            screen.box(left, top, 16, 16, mix(ground.1, Hue.black, 190))
            if r > 0, rows[r - 1][x] != .air, r > 4 { screen.box(left, top, 16, 3, Hue.black, .veil(110)) }
        }
        switch stuff {
        case .air: return
        case .boulder:
            let trembling = loose[x + r * Shaft.wide] != nil && rows[r + 1][x] == .air
            // Set in earth until it is dug out.
            if rows[r + 1][x] != .air { screen.box(left, top, 16, 16, ground.1) }
            return screen.draw(Shaft.boulder, Point(x: Double(left) + 8 + (trembling ? sin(time * 80) : 0), y: Double(top) + 8))
        case .stone:
            screen.box(left, top, 16, 16, Hue.coal)
            screen.box(left, top, 16, 15, Hue.slate)
            screen.box(left, top, 16, 2, Hue.silver)
            screen.box(left + (r % 2 == 0 ? 4 : 11), top + 2, 1, 6, Hue.coal)
            screen.box(left, top + 8, 16, 1, Hue.coal)
            screen.box(left + (r % 2 == 0 ? 12 : 5), top + 9, 1, 6, Hue.coal)
        default:
            let light = stuff == .clay ? mix(ground.0, 0xFF2A2030, 110) : ground.0, dark = stuff == .clay ? mix(ground.1, 0xFF2A2030, 130) : ground.1
            screen.box(left, top, 16, 16, light)
            for n in 0..<5 {
                screen.box(left + Int(grain(x * 9 + n, r) * 14), top + Int(grain(x * 9 + n, r + 7000) * 14), stuff == .clay ? 5 : 2, 2, dark)
            }
            if stuff == .clay { for n in 0..<3 { screen.row(top + 3 + n * 5, left, left + 16, dark) } }
        }
        // Edges, where the ground has been dug away.
        if r > 0, rows[r - 1][x] == .air { screen.box(left, top, 16, 1, mix(ground.0, 0xFFFFFFFF, 70)) }
        let middle = Point(x: Double(left) + 8, y: Double(top) + 8)
        let glint = Int(time * 3 + grain(x, r) * 9) % 9 == 0 ? 110 : 0
        switch stuff {
        case .gem: screen.draw(Shaft.gem, middle, flash: glint)
        case .ruby: screen.draw(Shaft.ruby, middle, flash: glint)
        case .crate: screen.draw(Shaft.crate, middle)
        default: break
        }
    }
}

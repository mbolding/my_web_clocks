// Shift — a minute helping out in the city's café. Cat customers sit down with an order and
// a patience ring; serve what they asked for before the ring runs out. Faster service earns
// bigger tips and a run of happy customers earns more again. Nobody can lose: a customer who
// waits too long just leaves without tipping.

import SwiftUI

struct Shift {
    struct Customer: Identifiable {
        let id: Int
        let seat: Int
        let coat: Coat
        /// What they want, as counter items: 0 to 2 for the dishes, 3 for the glass.
        let order: [Int]
        var served: [Int] = []
        let arrived: Double
        let patience: Double
        /// Seconds of patience lost to wrong dishes.
        var lost = 0.0
        /// When they got up to go, and whether they went happy.
        var left: Double?
        var happy = false

        var waiting: [Int] {
            var rest = order
            for s in served { if let i = rest.firstIndex(of: s) { rest.remove(at: i) } }
            return rest
        }
        func patienceLeft(_ clock: Double) -> Double { max(0, 1 - (clock - arrived + lost) / patience) }
    }

    struct Popup { let text: String; let x: Double; let y: Double; let at: Double; let good: Bool }

    static let length = 60.0
    /// Paid for the shift whatever the tips, so a slower minute still helps.
    static let wage = 15
    static let seats: [Double] = [170, 390, 610, 830]

    let city: String
    let start: Double
    var customers: [Customer] = []
    var nextID = 0
    /// How busy the café is, 0 to 1. It warms up through the shift and with every happy
    /// customer, and cools when one leaves hungry, so it settles at what the player can manage.
    var heat = 0.1
    var lastTick: Double
    var nextArrival: Double
    var earned = 0
    var served = 0
    var missed = 0
    var streak = 0
    var best = 0
    var popups: [Popup] = []
    var over = false

    init(city: String, start: Double) {
        self.city = city
        self.start = start
        lastTick = start
        nextArrival = start + 0.8
    }

    /// From 0 at the start of the shift to 1 at the end.
    func progress(_ clock: Double) -> Double { min(1, (clock - start) / Shift.length) }
    func items(_ city: City) -> Int { World.pour(city.id) == nil ? 3 : 4 }
}

extension Trip {
    func startShift() {
        guard shift == nil, journey == nil else { return }
        moment = nil
        hover = nil
        focus = nil
        shift = Shift(city: saved.here, start: clock + 2.5)
        screen = .shift
        sounds.play(.arrive)
        caption = nil
    }

    func tickShift() {
        guard var s = shift, !s.over, clock >= s.start else { return }
        let t = s.progress(clock)
        s.heat = min(1, s.heat + (clock - s.lastTick) * 0.012)
        s.lastTick = clock
        let d = s.heat
        let city = World.city(s.city)
        // Customers who ran out of patience get up and go.
        for i in s.customers.indices where s.customers[i].left == nil && s.customers[i].patienceLeft(clock) <= 0 {
            s.customers[i].left = clock
            s.missed += 1
            s.streak = 0
            s.heat = max(0, s.heat - 0.15)
            s.popups.append(.init(text: "Hmph!", x: Shift.seats[s.customers[i].seat], y: 250, at: clock, good: false))
            sounds.play(.tap)
        }
        s.customers.removeAll { $0.left.map { clock - $0 > 0.9 } ?? false }
        s.popups.removeAll { clock - $0.at > 1.2 }
        if t >= 1 {
            s.over = true
            s.earned += Shift.wage
            for i in s.customers.indices where s.customers[i].left == nil { s.customers[i].left = clock; s.customers[i].happy = true }
            saved.shifts += 1
            saved.bestShift = max(saved.bestShift, s.earned)
            saved.bestStreak = max(saved.bestStreak, s.best)
            sounds.play(.arrive)
        } else if clock >= s.nextArrival {
            let taken = Set(s.customers.map(\.seat))
            let free = (0..<Shift.seats.count).filter { !taken.contains($0) }
            if let seat = free.randomElement() {
                let n = s.items(city)
                // Nobody who looks like your cat, or like someone already at the counter.
                let seen = Set(s.customers.map(\.coat)).union([saved.coat])
                let coat = Coat.allCases.filter { !seen.contains($0) }.randomElement() ?? .grey
                var order = [Int.random(in: 0..<n)]
                if Double.random(in: 0...1) < 0.2 + 0.6 * d { order.append(Int.random(in: 0..<n)) }
                if Double.random(in: 0...1) < 0.7 * max(0, d - 0.4) { order.append(Int.random(in: 0..<n)) }
                let patience = (7.5 - 3.8 * d) * (1 + 0.3 * Double(order.count - 1))
                s.customers.append(.init(id: s.nextID, seat: seat, coat: coat, order: order,
                                         arrived: clock, patience: patience))
                s.nextID += 1
                sounds.play(.meow)
            }
            s.nextArrival = clock + (2.3 - 1.5 * d) * Double.random(in: 0.7...1.2)
        }
        shift = s
    }

    /// Hands counter item `item` to whoever wants it most urgently.
    func serve(_ item: Int) {
        guard var s = shift, !s.over, clock >= s.start else { return }
        let wanting = s.customers.indices.filter { s.customers[$0].left == nil && s.customers[$0].waiting.contains(item) }
        guard let i = wanting.min(by: { s.customers[$0].patienceLeft(clock) < s.customers[$1].patienceLeft(clock) }) else {
            s.streak = 0
            // A wrong dish costs everyone waiting a little patience.
            for j in s.customers.indices where s.customers[j].left == nil { s.customers[j].lost += 1.5 }
            s.heat = max(0, s.heat - 0.04)
            s.popups.append(.init(text: "Nobody ordered that!", x: 500, y: 420, at: clock, good: false))
            sounds.play(.tap)
            shift = s
            return
        }
        s.customers[i].served.append(item)
        sounds.play(.clink)
        if s.customers[i].waiting.isEmpty {
            let c = s.customers[i]
            let quick = c.patienceLeft(clock)
            s.streak += 1
            s.best = max(s.best, s.streak)
            let tip = c.order.count + Int((quick * 2).rounded()) + (s.streak >= 5 ? 1 : 0)
            s.heat = min(1, s.heat + 0.02)
            s.earned += tip
            s.served += 1
            s.customers[i].left = clock
            s.customers[i].happy = true
            s.popups.append(.init(text: "+\(tip) 🐟" + (s.streak >= 3 && s.streak % 3 == 0 ? "  \(s.streak) in a row!" : ""),
                                  x: Shift.seats[c.seat], y: 250, at: clock, good: true))
            sounds.play(.purr)
        }
        shift = s
    }

    func endShift() {
        guard let s = shift else { return }
        if s.over {
            saved.coins += s.earned
            say("\(saved.name) earned \(s.earned) fish coins at the café, serving \(s.served) customers.")
        } else {
            say("\(saved.name) took off the apron early.")
        }
        shift = nil
        screen = .city
    }
}

struct ShiftView: View {
    @ObservedObject var trip: Trip
    let date: Date
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        ZStack {
            Canvas { context, _ in
                var c = context
                c.scaleBy(x: scale, y: scale)
                if let s = trip.shift { ShiftArt.draw(trip: trip, shift: s, accent: accent, in: c) }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case .active(let p) = phase {
                    let i = item(at: p)
                    if trip.hover != i.map(AnyHashable.init) { trip.hover = i.map(AnyHashable.init) }
                    (i == nil ? NSCursor.arrow : NSCursor.pointingHand).set()
                } else {
                    trip.hover = nil
                    NSCursor.arrow.set()
                }
            }
            .onTapGesture(coordinateSpace: .local) { p in
                if let i = item(at: p) { trip.serve(i) }
            }
            if let s = trip.shift, s.over {
                Color.black.opacity(0.3)
                ShiftSummary(trip: trip, shift: s, scale: scale)
            }
        }
    }

    private func item(at p: CGPoint) -> Int? {
        guard let s = trip.shift else { return nil }
        let q = CGPoint(x: p.x / scale, y: p.y / scale)
        return (0..<s.items(trip.here)).first { ShiftArt.itemFrame($0).contains(q) }
    }
}

struct ShiftSummary: View {
    @ObservedObject var trip: Trip
    let shift: Shift
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        VStack(spacing: 10 * scale) {
            Text("Shift's over!").font(.system(size: 28 * scale, weight: .heavy, design: .rounded))
            Text("\(shift.served) happy customers · best run \(shift.best) in a row" + (shift.missed > 0 ? " · \(shift.missed) wandered off" : ""))
                .font(.system(size: 14 * scale, design: .rounded)).opacity(0.75)
            Text("\(shift.earned) 🐟").font(.system(size: 40 * scale, weight: .heavy, design: .rounded)).foregroundStyle(accent)
            Text("\(shift.earned - Shift.wage) in tips and \(Shift.wage) wages").font(.system(size: 13 * scale, design: .rounded)).opacity(0.6)
            if shift.earned >= trip.saved.bestShift && trip.saved.shifts > 1 {
                Text("Your best shift yet!").font(.system(size: 13 * scale, weight: .bold, design: .rounded)).foregroundStyle(accent)
            }
            Button { trip.endShift() } label: {
                Text("Collect")
                    .font(.system(size: 17 * scale, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 24 * scale).padding(.vertical, 9 * scale)
                    .background(accent, in: Capsule()).foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
        .foregroundStyle(Paint.ink)
        .padding(28 * scale)
        .background(Color(red: 1, green: 0.98, blue: 0.94), in: RoundedRectangle(cornerRadius: 22 * scale))
        .shadow(color: .black.opacity(0.2), radius: 14, y: 5)
    }
}

enum ShiftArt {
    static let counterTop = 440.0

    static var count = 4
    static func itemFrame(_ i: Int) -> CGRect {
        CGRect(x: 500 + (Double(i) - Double(count - 1) / 2) * 200 - 80, y: 468, width: 160, height: 136)
    }

    static func draw(trip: Trip, shift s: Shift, accent: Color, in c: GraphicsContext) {
        let clock = trip.clock
        let city = World.city(s.city)
        let size = Stage.size
        count = s.items(city)
        // The café: a warm wall, a window onto the city, a striped awning edge.
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.97, green: 0.9, blue: 0.8)))
        for i in 0..<26 { c.fill(Paint.rect(Double(i) * 40, 46, 20, size.height), with: .color(Color(red: 0.94, green: 0.85, blue: 0.74))) }
        let window = CGRect(x: 330, y: 74, width: 340, height: 122)
        c.fill(Path(roundedRect: window, cornerRadius: 70), with: .linearGradient(Gradient(colors: [city.sky.0.color, city.sky.1.color]),
                                                                             startPoint: CGPoint(x: 0, y: window.minY), endPoint: CGPoint(x: 0, y: window.maxY)))
        var view = c
        view.clip(to: Path(roundedRect: window, cornerRadius: 70))
        if let (art, px) = Art.city(city.id) {
            // The same painted view as from the table, with the landmark (left of centre) in the middle.
            let w = 400.0, h = w * px.height / px.width
            view.draw(art, in: CGRect(x: window.midX - w * 0.42, y: window.minY - max(0, h - window.height) * 0.3, width: w, height: max(h, window.height)))
        } else {
            view.translateBy(x: window.midX, y: window.maxY)
            view.scaleBy(x: 0.45, y: 0.45)
            Paint.landmark(city.landmark, tint: city.sky.0.mixed(city.sky.1, 0.3).darker(0.32), in: view)
        }
        c.stroke(Path(roundedRect: window, cornerRadius: 70), with: .color(Color(red: 0.55, green: 0.36, blue: 0.24)), lineWidth: 8)
        // The café's name on a board over the window, clear of the order bubbles.
        let sign = c.resolve(Text("\(city.name) Café").font(.system(size: 17, weight: .heavy, design: .serif)).foregroundStyle(Color(red: 1, green: 0.96, blue: 0.88)))
        let signW = sign.measure(in: CGSize(width: 400, height: 40)).width + 36
        c.fill(Path(roundedRect: CGRect(x: 500 - signW / 2, y: 56, width: signW, height: 30), cornerRadius: 10), with: .color(Color(red: 0.55, green: 0.36, blue: 0.24)))
        c.draw(sign, at: CGPoint(x: 500, y: 71))

        // The clock bar and the takings.
        let t = s.progress(clock)
        let bar = CGRect(x: 60, y: 62, width: 220, height: 14)
        c.fill(Path(roundedRect: bar, cornerRadius: 7), with: .color(.black.opacity(0.1)))
        c.fill(Path(roundedRect: CGRect(x: bar.minX, y: bar.minY, width: bar.width * (1 - t), height: bar.height), cornerRadius: 7), with: .color(accent))
        c.draw(Text(clock < s.start ? "Get ready…" : "\(Int(ceil(Shift.length * (1 - t))))s left").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink),
               at: CGPoint(x: bar.midX, y: bar.maxY + 14))
        c.draw(Text("\(s.earned) 🐟").font(.system(size: 26, weight: .heavy, design: .rounded)).foregroundStyle(Paint.ink), at: CGPoint(x: 850, y: 78))
        if s.streak >= 2 {
            c.draw(Text("\(s.streak) in a row").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(accent), at: CGPoint(x: 850, y: 106))
        }

        // The customers, sitting at the counter.
        for cust in s.customers {
            let x = Shift.seats[cust.seat]
            let gone = cust.left.map { min(1, (clock - $0) / 0.9) } ?? 0
            let arrive = min(1, (clock - cust.arrived) / 0.35)
            var k = c
            k.opacity = 1 - gone
            k.translateBy(x: x + (cust.happy ? 0 : gone * 60), y: counterTop + 20 + (1 - arrive) * 60 - (cust.happy ? gone * 30 : 0))
            k.scaleBy(x: 0.95, y: 0.95)
            let mood: Mood = cust.left != nil ? (cust.happy ? .love : .calm) : (cust.patienceLeft(clock) < 0.3 ? .wow : .calm)
            Paint.cat(cust.coat, mood: mood, clock: clock + Double(cust.id), in: k)
            guard cust.left == nil else { continue }
            // The order bubble with its patience ring.
            let b = CGPoint(x: x, y: counterTop - 196)
            let w = 84.0 + Double(cust.order.count - 1) * 66
            let bubble = Path(roundedRect: CGRect(x: b.x - w / 2, y: b.y - 40, width: w, height: 76), cornerRadius: 26)
            c.fill(bubble, with: .color(.white))
            var tail = Path()
            tail.move(to: CGPoint(x: b.x - 9, y: b.y + 34)); tail.addLine(to: CGPoint(x: b.x, y: b.y + 50)); tail.addLine(to: CGPoint(x: b.x + 9, y: b.y + 34))
            c.fill(tail, with: .color(.white))
            let left = cust.patienceLeft(clock)
            let ringColor = left > 0.5 ? Color(red: 0.4, green: 0.72, blue: 0.4) : (left > 0.25 ? Color.orange : Color.red)
            c.stroke(bubble.trimmedPath(from: 0, to: left), with: .color(ringColor), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            var pending = cust.waiting
            for (j, want) in cust.order.enumerated() {
                let ix = b.x - w / 2 + 42 + Double(j) * 66
                var m = c
                m.translateBy(x: ix, y: b.y + 2)
                let done: Bool
                if let k = pending.firstIndex(of: want) { pending.remove(at: k); done = false } else { done = true }
                if done { m.opacity = 0.25 }
                m.scaleBy(x: 0.6, y: 0.6)
                drawItem(want, city: city, in: m)
                if done {
                    c.draw(Text("✓").font(.system(size: 20, weight: .heavy)).foregroundStyle(Color(red: 0.3, green: 0.65, blue: 0.35)), at: CGPoint(x: ix, y: b.y))
                }
            }
        }

        // The counter, with what's on offer.
        c.fill(Paint.rect(0, counterTop, size.width, size.height - counterTop), with: .color(Color(red: 0.62, green: 0.4, blue: 0.27)))
        c.fill(Paint.rect(0, counterTop, size.width, 16), with: .color(Color(red: 0.75, green: 0.52, blue: 0.36)))
        for i in 0..<s.items(city) {
            let f = itemFrame(i)
            let lit = trip.hover == AnyHashable(i) || trip.focus == AnyHashable(i)
            c.fill(Path(roundedRect: f, cornerRadius: 18), with: .color(.white.opacity(lit ? 0.35 : 0.18)))
            if trip.focus == AnyHashable(i) { CityArt.focusRing(f, accent: accent, in: c) }
            var m = c
            m.translateBy(x: f.midX, y: f.midY - (lit ? 4 : 0))
            m.scaleBy(x: 1.05, y: 1.05)
            drawItem(i, city: city, in: m)
            c.draw(Text("\(i + 1)").font(.system(size: 12, weight: .heavy, design: .rounded)).foregroundStyle(.white.opacity(0.8)),
                   at: CGPoint(x: f.minX + 16, y: f.minY + 16))
        }

        for p in s.popups {
            let u = (clock - p.at) / 1.2
            var pc = c
            pc.opacity = 1 - u
            pc.draw(Text(p.text).font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(p.good ? accent : Color(red: 0.6, green: 0.3, blue: 0.3)),
                    at: CGPoint(x: p.x, y: p.y - u * 40))
        }
        if clock < s.start {
            c.draw(Text("Serve each cat what's in its bubble before the ring runs out!")
                .font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink), at: CGPoint(x: 500, y: 330))
        }
    }

    static func drawItem(_ i: Int, city: City, in c: GraphicsContext) {
        if i < city.dishes.count {
            Paint.dish(city.dishes[i], in: c)
        } else if let pour = World.pour(city.id) {
            var g = c
            g.translateBy(x: 0, y: -4)
            g.scaleBy(x: 1.2, y: 1.2)
            Paint.pour(pour, full: 1, in: g)
        }
    }
}

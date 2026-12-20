// CityView — sitting down in a city: its landmark on a postcard sky, the local cat to meet,
// and a café table with three dishes and a glass. Click a dish and your cat tastes it.

import SwiftUI

enum Table {
    static let edge = 404.0
    static let catX = 500.0
    static let dishY = 494.0
    static let spots: [Double] = [150, 320, 680]
    static let pourX = 860.0
    static let friend = CGPoint(x: 830, y: 372)

    static func frame(_ item: CityItem) -> CGRect {
        switch item {
        case .dish(let i): CGRect(x: spots[i] - 70, y: dishY - 70, width: 140, height: 120)
        case .pour: CGRect(x: pourX - 55, y: dishY - 70, width: 110, height: 120)
        case .friend: CGRect(x: friend.x - 70, y: friend.y - 130, width: 140, height: 140)
        case .pack(let i): CGRect(x: spots[i] - 44, y: dishY + 106 - 13, width: 88, height: 26)
        case .shift: CGRect(x: 40, y: 250, width: 130, height: 130)
        case .shop: CGRect(x: CityArt.stall.x - 64, y: CityArt.stall.y - 146, width: 128, height: 146)
        case .back, .journal, .quiz: .zero
        }
    }
}

struct CityView: View {
    @ObservedObject var trip: Trip
    let date: Date
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        Canvas { context, _ in
            var c = context
            c.scaleBy(x: scale, y: scale)
            CityArt.draw(trip: trip, accent: accent, in: c)
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let p):
                let item = item(at: p)
                if trip.hover != item.map(AnyHashable.init) { trip.hover = item.map(AnyHashable.init) }
                (item == nil ? NSCursor.arrow : NSCursor.pointingHand).set()
            case .ended:
                trip.hover = nil
                NSCursor.arrow.set()
            }
        }
        .onTapGesture(coordinateSpace: .local) { p in
            if let item = item(at: p) { trip.activate(item) }
        }
    }

    private func item(at p: CGPoint) -> CityItem? {
        let q = CGPoint(x: p.x / scale, y: p.y / scale)
        let items: [CityItem] = [.pack(0), .pack(1), .pack(2), .dish(0), .dish(1), .dish(2), .pour, .friend, .shop, .shift]
        return items.first { Table.frame($0).contains(q) }
    }
}

enum CityArt {
    static func draw(trip: Trip, accent: Color, in c: GraphicsContext) {
        let city = trip.here
        let clock = trip.clock
        let size = Stage.size
        let moment = trip.moment
        let since = moment.map { clock - $0.start } ?? 0

        // Sky, landmark and street.
        c.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: Table.edge)),
               with: .linearGradient(Gradient(colors: [city.sky.0.color, city.sky.1.color]), startPoint: .zero, endPoint: CGPoint(x: 0, y: Table.edge)))
        // A soft sun and a couple of drifting clouds.
        c.fill(Paint.disc(150, 120, 46), with: .color(.white.opacity(0.35)))
        for i in 0..<3 {
            let x = fmod(Double(i) * 380 + clock * 6, 1200) - 120
            let y = 70 + Double(i) * 38
            var cloud = Path()
            for (dx, dy, r) in [(0.0, 0.0, 18.0), (20, -8, 16), (38, 0, 15), (18, 6, 16)] {
                cloud.addEllipse(in: CGRect(x: x + dx - r, y: y + dy - r, width: 2 * r, height: 2 * r))
            }
            c.fill(cloud, with: .color(.white.opacity(0.6)))
        }
        if let (art, px) = Art.city(city.id) {
            // Fill the width; crop a little off the top so the street sits behind the table.
            let h = size.width * px.height / px.width
            let top = -max(0, h - Table.edge) * 0.35
            var a = c
            a.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: Table.edge)))
            a.draw(art, in: CGRect(x: 0, y: top, width: size.width, height: max(h, Table.edge)))
        } else {
            var mark = c
            mark.translateBy(x: 470, y: 372)
            mark.scaleBy(x: 1.15, y: 1.15)
            Paint.landmark(city.landmark, tint: city.sky.0.mixed(city.sky.1, 0.3).darker(0.32), in: mark)
            c.fill(Paint.rect(0, 360, size.width, Table.edge - 360), with: .color(city.sky.1.darker(0.18).color))
            c.fill(Paint.rect(0, 360, size.width, 3), with: .color(city.sky.1.darker(0.3).color))
        }

        // The local cat, sitting on the street.
        let met = trip.saved.friends.contains(city.id)
        let gift: (Dish, Int)? = { if case .gift(let d, let r) = moment?.kind { return (d, r) } else { return nil } }()
        let greeting = moment?.kind == .friend || gift != nil
        let friendHover = trip.hover == AnyHashable(CityItem.friend) || trip.focus == AnyHashable(CityItem.friend)
        var friend = c
        friend.translateBy(x: Table.friend.x, y: Table.friend.y - (friendHover ? 4 : 0) - (greeting ? abs(sin(since * 6)) * 6 : 0))
        friend.scaleBy(x: -0.85, y: 0.85)
        Paint.cat(city.cat.coat, mood: greeting ? .love : (friendHover ? .happy : .calm), clock: clock + 1.7, in: friend)
        // When the treat this cat wishes for is in the satchel, the tag says so, in the accent colour.
        let giving = met && trip.saved.wishes[city.id].map { trip.saved.satchel.contains($0) } == true
        let tag = Text(giving ? "Give the \(World.dish(trip.saved.wishes[city.id]!).inWords)!" : met ? city.cat.name : "Say hello?")
            .font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(giving ? Color.white : Paint.ink)
        let tagW = giving ? 170.0 : 100.0
        let tagRect = CGRect(x: Table.friend.x - tagW / 2, y: Table.friend.y + 4, width: tagW, height: 20)
        c.fill(Path(roundedRect: tagRect, cornerRadius: 10), with: giving ? .color(accent) : .color(.white.opacity(0.85)))
        c.draw(tag, at: CGPoint(x: tagRect.midX, y: tagRect.midY))
        if met && !greeting {
            if let wish = trip.saved.wishes[city.id] {
                // What this cat is dreaming of, in a thought bubble.
                let b = CGPoint(x: Table.friend.x - 70, y: Table.friend.y - 150 + sin(clock * 1.5) * 3)
                let carrying = trip.saved.satchel.contains(wish)
                c.fill(Paint.disc(Table.friend.x - 32, Table.friend.y - 102, 5), with: .color(.white.opacity(0.9)))
                c.fill(Paint.disc(Table.friend.x - 46, Table.friend.y - 116, 8), with: .color(.white.opacity(0.9)))
                c.fill(Paint.oval(b.x, b.y, 96, 70), with: .color(.white.opacity(0.95)))
                if carrying { c.stroke(Paint.oval(b.x, b.y, 96, 70), with: .color(accent), style: StrokeStyle(lineWidth: 3, dash: [6, 4])) }
                var d = c
                d.translateBy(x: b.x, y: b.y + 4)
                d.scaleBy(x: 0.6, y: 0.6)
                Paint.dish(World.dish(wish), in: d)
            } else if trip.saved.granted.contains(city.id) {
                Paint.heart(at: CGPoint(x: Table.friend.x + 40, y: Table.friend.y - 110), size: 18, color: Color(red: 0.92, green: 0.35, blue: 0.45), in: c)
            }
        }
        chalkboard(lit: trip.hover == AnyHashable(CityItem.shift) || trip.focus == AnyHashable(CityItem.shift), accent: accent, in: c)
        if trip.focus == AnyHashable(CityItem.shift) { focusRing(Table.frame(.shift), accent: accent, in: c) }
        drawStall(trip: trip, accent: accent, in: c)
        if let (dish, reward) = gift {
            var d = c
            d.translateBy(x: Table.friend.x - 60, y: Table.friend.y - 20)
            d.scaleBy(x: 0.6, y: 0.6)
            Paint.dish(dish, eaten: min(1, since / 2.5), in: d)
            stamp("+\(reward) 🐟", t: since, accent: accent, in: c)
        }
        if greeting {
            bubble(gift != nil ? "Thank you!" : city.hello, at: CGPoint(x: Table.friend.x - 30, y: Table.friend.y - 150), in: c)
            for i in 0..<3 {
                let t = fmod(since * 0.8 + Double(i) / 3, 1)
                Paint.heart(at: CGPoint(x: Table.friend.x - 60 + Double(i) * 14, y: Table.friend.y - 110 - t * 50), size: 12,
                            color: Color(red: 0.92, green: 0.35, blue: 0.45).opacity(1 - t), in: c)
            }
        }

        // Your cat, behind the table.
        let eating: Dish? = { if case .dish(let d) = moment?.kind { return d } else { return nil } }()
        let sipping: Pour? = { if case .pour(let p) = moment?.kind { return p } else { return nil } }()
        let bought: Keepsake? = { if case .keepsake(let id) = moment?.kind { return Keepsake.of(id) } else { return nil } }()
        var mood: Mood = .calm
        var lean = 0.0
        if eating != nil {
            if since < Trip.Moment.eat {
                mood = .eating
                lean = min(1, since * 3) * (0.8 + 0.2 * sin(since * 9))
            } else {
                mood = eating!.reaction.mood
            }
        } else if sipping != nil {
            mood = since < 1.6 ? .eating : .cozy
            lean = since < 1.6 ? min(1, since * 3) * 0.7 : 0
        } else if bought != nil {
            mood = since < 2 ? .wow : .happy
        } else if greeting {
            mood = .happy
        } else if trip.hover != nil || trip.focus != nil {
            mood = .happy
        }
        var cat = c
        cat.translateBy(x: Table.catX, y: Table.edge + 14)
        cat.scaleBy(x: 1.35, y: 1.35)
        Paint.cat(trip.saved.coat, mood: mood, clock: clock, lean: lean, wearing: trip.wearing, in: cat)

        // The table: a gingham cloth.
        let cloth = CGRect(x: 0, y: Table.edge, width: size.width, height: size.height - Table.edge)
        c.fill(Path(cloth), with: .color(Color(red: 1, green: 0.97, blue: 0.93)))
        var check = c
        check.clip(to: Path(cloth))
        for i in 0..<40 {
            check.fill(Paint.rect(Double(i) * 28, Table.edge, 14, cloth.height), with: .color(Color(red: 0.85, green: 0.3, blue: 0.3).opacity(0.22)))
        }
        for j in 0..<10 {
            check.fill(Paint.rect(0, Table.edge + Double(j) * 28, size.width, 14), with: .color(Color(red: 0.85, green: 0.3, blue: 0.3).opacity(0.22)))
        }
        c.fill(Paint.rect(0, Table.edge, size.width, 5), with: .color(.black.opacity(0.08)))

        // The dishes. The one being eaten slides over in front of the cat.
        for (i, dish) in city.dishes.enumerated() {
            let item = CityItem.dish(i)
            let lit = trip.hover == AnyHashable(item) || trip.focus == AnyHashable(item)
            var x = Table.spots[i], y = Table.dishY
            var eaten = 0.0
            if eating?.id == dish.id {
                let total = Trip.Moment.eat + Trip.Moment.react
                let go = min(1, since / 0.35), back = max(0, (since - total) / 0.35)
                let t = go - back
                x += (Table.catX - x) * t
                y += (Table.edge + 66 - y) * t
                eaten = since < Trip.Moment.eat ? since / Trip.Moment.eat : (since < total ? 1 : 0)
            }
            if trip.focus == AnyHashable(item) { focusRing(Table.frame(item), accent: accent, in: c) }
            var d = c
            d.translateBy(x: x, y: y - (lit ? 5 : 0))
            d.scaleBy(x: 1.2, y: 1.2)
            Paint.dish(dish, eaten: eaten, in: d)
            label(dish.name, spice: dish.spice, done: trip.saved.tasted.contains(dish.id), at: CGPoint(x: Table.spots[i], y: Table.dishY + 56), accent: accent, in: c)
            packPill(i, dish: dish, trip: trip, accent: accent, in: c)
        }
        if let pour = World.pour(city.id) {
            let lit = trip.hover == AnyHashable(CityItem.pour) || trip.focus == AnyHashable(CityItem.pour)
            if trip.focus == AnyHashable(CityItem.pour) { focusRing(Table.frame(.pour), accent: accent, in: c) }
            var g = c
            g.translateBy(x: Table.pourX, y: Table.dishY - (lit ? 5 : 0))
            g.scaleBy(x: 1.25, y: 1.25)
            let full = sipping != nil ? max(0.35, 1 - since / 1.6 * 0.65) : 1
            Paint.pour(pour, full: full, in: g)
            if sipping != nil {
                // The saucer of cream for the cat.
                var s = c
                s.translateBy(x: Table.catX + 4, y: Table.edge + 40)
                s.fill(Paint.oval(0, 0, 70, 18), with: .color(Color(red: 0.99, green: 0.98, blue: 0.95)))
                s.fill(Paint.oval(0, -1, 46, 10), with: .color(Color(red: 1, green: 0.97, blue: 0.88)))
                s.stroke(Paint.oval(0, 0, 70, 18), with: .color(Color(red: 0.55, green: 0.72, blue: 0.85).opacity(0.6)), lineWidth: 1.5)
            }
            label(pour.name, spice: 0, done: trip.saved.sipped.contains(pour.id), at: CGPoint(x: Table.pourX, y: Table.dishY + 56),
                  accent: accent, glass: true, in: c)
        }

        // The cat's reaction, floating up from its head.
        if let d = eating, since > Trip.Moment.eat {
            reaction(d.reaction, t: since - Trip.Moment.eat, at: CGPoint(x: Table.catX, y: Table.edge - 140), in: c)
            if moment?.first == true {
                stamp(d.spice >= 2 ? "New dish! 🌶" : "New dish!", t: since - Trip.Moment.eat, accent: accent, in: c)
            }
        }
        if sipping != nil, since > 1.6 {
            reaction(.cozy, t: since - 1.6, at: CGPoint(x: Table.catX, y: Table.edge - 140), in: c)
            if moment?.first == true { stamp("Cheers!", t: since - 1.6, accent: accent, in: c) }
        }
        if greeting, gift == nil, moment?.first == true { stamp("New friend!", t: since, accent: accent, in: c) }
        if bought != nil {
            stamp("New keepsake!", t: since, accent: accent, in: c)
            for i in 0..<6 {
                let a = Double(i) / 6 * 2 * .pi + since * 2
                Paint.sparkle(at: CGPoint(x: Table.catX + cos(a) * 70, y: Table.edge - 110 + sin(a) * 40), size: 8,
                              color: Color(red: 1, green: 0.8, blue: 0.25), in: c)
            }
        }
    }

    static func label(_ name: String, spice: Int, done: Bool, at p: CGPoint, accent: Color, glass: Bool = false, in c: GraphicsContext) {
        let text = Text((done ? "✓ " : "") + name)
            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
            .foregroundStyle(done ? accent : Paint.ink)
        let resolved = c.resolve(text)
        let w = min(170, resolved.measure(in: CGSize(width: 400, height: 40)).width + 20)
        let rect = CGRect(x: p.x - w / 2, y: p.y - 11, width: w, height: 22)
        c.fill(Path(roundedRect: rect, cornerRadius: 11), with: .color(.white.opacity(0.92)))
        c.draw(resolved, in: rect.insetBy(dx: 10, dy: 3))
        if spice > 0 {
            for i in 0..<3 { Paint.chilli(at: CGPoint(x: p.x - 14 + Double(i) * 14, y: p.y + 24), size: 13, lit: i < spice, in: c) }
        }
    }

    /// The "pack to go" button under a dish, marked when some cat wishes for it.
    static func packPill(_ i: Int, dish: Dish, trip: Trip, accent: Color, in c: GraphicsContext) {
        let item = CityItem.pack(i)
        let f = Table.frame(item)
        let lit = trip.hover == AnyHashable(item) || trip.focus == AnyHashable(item)
        let wanted = trip.saved.wishes.values.contains(dish.id)
        let full = trip.saved.satchel.count >= Trip.satchelSize
        c.fill(Path(roundedRect: f, cornerRadius: 13), with: .color(wanted ? accent : Color(red: 0.55, green: 0.36, blue: 0.24).opacity(lit ? 1 : 0.8)))
        if trip.focus == AnyHashable(item) { c.stroke(Path(roundedRect: f.insetBy(dx: -4, dy: -4), cornerRadius: 16), with: .color(accent), style: StrokeStyle(lineWidth: 2.5, dash: [5, 4])) }
        let text = Text(full ? "Satchel full" : "Pack · \(Trip.packPrice) 🐟").font(.system(size: 11.5, weight: .bold, design: .rounded)).foregroundStyle(.white)
        c.draw(text, at: CGPoint(x: f.midX, y: f.midY))
        if wanted {
            Paint.heart(at: CGPoint(x: f.maxX - 2, y: f.minY + 1), size: 13, color: Color(red: 0.93, green: 0.33, blue: 0.45), in: c)
        }
    }

    /// The café's "help wanted" sign on the street, for a shift.
    static func chalkboard(lit: Bool, accent: Color, in c: GraphicsContext) {
        var b = c
        b.translateBy(x: 105, y: 380 - (lit ? 4 : 0))
        let wood = Color(red: 0.55, green: 0.36, blue: 0.24)
        b.stroke(Path { p in
            p.move(to: CGPoint(x: -40, y: 0)); p.addLine(to: CGPoint(x: -28, y: -110))
            p.move(to: CGPoint(x: 40, y: 0)); p.addLine(to: CGPoint(x: 28, y: -110))
        }, with: .color(wood), lineWidth: 6)
        let board = CGRect(x: -44, y: -118, width: 88, height: 84)
        b.fill(Path(roundedRect: board, cornerRadius: 6), with: .color(wood))
        b.fill(Path(roundedRect: board.insetBy(dx: 5, dy: 5), cornerRadius: 3), with: .color(Color(red: 0.2, green: 0.26, blue: 0.24)))
        for (word, y) in [("Help", -99.0), ("wanted", -80.0)] {
            b.draw(Text(word).font(.system(size: 15, weight: .bold, design: .serif)).foregroundStyle(.white.opacity(0.9)), at: CGPoint(x: 0, y: y))
        }
        b.draw(Text("tips in 🐟").font(.system(size: 10, design: .rounded)).foregroundStyle(lit ? accent : .white.opacity(0.7)), at: CGPoint(x: 0, y: -55))
    }

    static func focusRing(_ rect: CGRect, accent: Color, in c: GraphicsContext) {
        c.stroke(Path(roundedRect: rect, cornerRadius: 18), with: .color(accent), style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
    }

    static func bubble(_ text: String, at p: CGPoint, in c: GraphicsContext) {
        let t = c.resolve(Text(text).font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink))
        let s = t.measure(in: CGSize(width: 300, height: 50))
        let rect = CGRect(x: p.x - s.width / 2 - 14, y: p.y - s.height / 2 - 8, width: s.width + 28, height: s.height + 16)
        var tail = Path()
        tail.move(to: CGPoint(x: rect.midX + 10, y: rect.maxY - 2)); tail.addLine(to: CGPoint(x: rect.midX + 34, y: rect.maxY + 16))
        tail.addLine(to: CGPoint(x: rect.midX + 24, y: rect.maxY - 2))
        c.fill(tail, with: .color(.white))
        c.fill(Path(roundedRect: rect, cornerRadius: rect.height / 2), with: .color(.white))
        c.draw(t, at: CGPoint(x: rect.midX, y: rect.midY))
    }

    static func stamp(_ text: String, t: Double, accent: Color, in c: GraphicsContext) {
        let pop = min(1, t * 4)
        var s = c
        s.translateBy(x: Table.catX + 150, y: Table.edge - 170)
        s.rotate(by: .degrees(-10))
        s.scaleBy(x: 0.6 + 0.4 * pop, y: 0.6 + 0.4 * pop)
        s.opacity = pop
        let label = s.resolve(Text(text).font(.system(size: 18, weight: .heavy, design: .rounded)).foregroundStyle(accent))
        let size = label.measure(in: CGSize(width: 300, height: 50))
        let r = CGRect(x: -size.width / 2 - 14, y: -size.height / 2 - 7, width: size.width + 28, height: size.height + 14)
        s.fill(Path(roundedRect: r, cornerRadius: 8), with: .color(.white))
        s.stroke(Path(roundedRect: r.insetBy(dx: 3, dy: 3), cornerRadius: 6), with: .color(accent), lineWidth: 2)
        s.draw(label, at: .zero)
    }

    static func reaction(_ r: Reaction, t: Double, at p: CGPoint, in c: GraphicsContext) {
        switch r {
        case .love:
            for i in 0..<5 {
                let u = fmod(t * 0.7 + Double(i) / 5, 1)
                Paint.heart(at: CGPoint(x: p.x - 60 + Double(i) * 30 + sin(u * 6 + Double(i)) * 8, y: p.y + 30 - u * 90), size: 16,
                            color: Color(red: 0.93, green: 0.33, blue: 0.45).opacity(1 - u), in: c)
            }
        case .wow:
            for i in 0..<7 {
                let a = Double(i) / 7 * 2 * .pi + t
                let rr = 60 + 20 * sin(t * 3 + Double(i))
                Paint.sparkle(at: CGPoint(x: p.x + cos(a) * rr, y: p.y + 40 + sin(a) * rr * 0.6), size: 9,
                              color: Color(red: 1, green: 0.8, blue: 0.25), in: c)
            }
        case .spicy:
            for i in 0..<4 {
                let u = fmod(t * 1.1 + Double(i) / 4, 1)
                let x = p.x - 70 + Double(i % 2) * 140
                var flame = Path()
                flame.move(to: CGPoint(x: x, y: p.y + 60 - u * 70))
                flame.addQuadCurve(to: CGPoint(x: x, y: p.y + 30 - u * 70), control: CGPoint(x: x + 14, y: p.y + 44 - u * 70))
                flame.addQuadCurve(to: CGPoint(x: x, y: p.y + 60 - u * 70), control: CGPoint(x: x - 14, y: p.y + 44 - u * 70))
                c.fill(flame, with: .color(Color(red: 1, green: 0.45 + u * 0.3, blue: 0.1).opacity(1 - u)))
            }
            for i in 0..<3 { Paint.chilli(at: CGPoint(x: p.x - 20 + Double(i) * 20, y: p.y - 20 - abs(sin(t * 5 + Double(i))) * 8), size: 18, lit: true, in: c) }
        case .cozy:
            for i in 0..<3 {
                let u = fmod(t * 0.5 + Double(i) / 3, 1)
                c.draw(Text("z").font(.system(size: 16 + Double(i) * 5, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.6 * (1 - u))),
                       at: CGPoint(x: p.x + 50 + u * 30, y: p.y + 20 - u * 60))
            }
            Paint.heart(at: CGPoint(x: p.x - 50, y: p.y + 10), size: 14, color: Color(red: 0.93, green: 0.45, blue: 0.55).opacity(0.8), in: c)
        case .tidy:
            for i in 0..<4 {
                let a = Double(i) * 1.6 + t * 2
                Paint.sparkle(at: CGPoint(x: p.x - 40 + cos(a) * 20, y: p.y + 60 + sin(a) * 16), size: 6, color: .white, in: c)
            }
            c.draw(Text("♪").font(.system(size: 24, weight: .bold)).foregroundStyle(Paint.ink.opacity(0.7)),
                   at: CGPoint(x: p.x + 60, y: p.y + 30 - fmod(t, 1) * 20))
        }
    }
}

extension Reaction {
    var mood: Mood {
        switch self {
        case .love: .love
        case .wow: .wow
        case .spicy: .spicy
        case .cozy: .cozy
        case .tidy: .tidy
        }
    }
}

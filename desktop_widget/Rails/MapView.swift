// MapView — the world map: the land, the railways and flight paths, the cities, the cat's
// marker, and the train or plane on its way. Click a city to go there.

import SwiftUI

enum Stage {
    static let size = CGSize(width: 1000, height: 640)
    /// The part of the stage the map fills, under the top bar and over the caption.
    static let map = CGRect(x: 0, y: 46, width: 1000, height: 540)

    static func point(_ lon: Double, _ lat: Double) -> CGPoint {
        CGPoint(x: map.minX + (lon - World.west) / (World.east - World.west) * map.width,
                y: map.minY + (World.north - lat) / (World.north - World.south) * map.height)
    }
    static func point(_ city: City) -> CGPoint {
        let p = point(city.lon, city.lat)
        let n = nudge[city.id] ?? (0, 0)
        return CGPoint(x: p.x + n.0, y: p.y + n.1)
    }

    /// Pushes apart the cities that sit almost on top of each other, so each is easy to click.
    static let nudge: [String: (Double, Double)] = [
        "london": (-16, -10), "paris": (10, -2), "bordeaux": (-12, 10), "rome": (8, 6),
        "tokyo": (6, -2), "kyoto": (-3, 6), "seoul": (-4, -2),
    ]
}

struct MapView: View {
    @ObservedObject var trip: Trip
    let date: Date
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        Canvas { context, _ in
            var c = context
            c.scaleBy(x: scale, y: scale)
            MapArt.draw(trip: trip, accent: accent, in: c)
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let p):
                let id = city(at: p)
                if trip.hover != id.map(AnyHashable.init) { trip.hover = id.map(AnyHashable.init) }
                (id == nil || trip.journey != nil ? NSCursor.arrow : NSCursor.pointingHand).set()
            case .ended:
                trip.hover = nil
                NSCursor.arrow.set()
            }
        }
        .onTapGesture(coordinateSpace: .local) { p in
            guard trip.journey == nil, let id = city(at: p) else { return }
            trip.travel(to: id)
        }
    }

    private func city(at p: CGPoint) -> String? {
        let q = CGPoint(x: p.x / scale, y: p.y / scale)
        let near = World.cities.map { ($0.id, hypot(Stage.point($0).x - q.x, Stage.point($0).y - q.y)) }
            .min { $0.1 < $1.1 }
        return near.flatMap { $0.1 < 18 ? $0.0 : nil }
    }
}

enum MapArt {
    static let ocean = (RGB(hex: 0x9FD3DE), RGB(hex: 0x7FBFD2))
    static let land = RGB(hex: 0xEFE3BD)
    static let shore = RGB(hex: 0xCDB57F)
    /// Set CATRAILS_PREVIEW=1 to show a wish at every city, for checking the layout; nothing is saved.
    static let preview = ProcessInfo.processInfo.environment["CATRAILS_PREVIEW"] != nil

    /// Where a city's wish bubble sits, from its dot: clear of its label and its neighbours.
    static func bubbleOffset(_ id: String) -> (dx: Double, dy: Double) {
        switch id {
        case "london": (-30, -34)
        case "paris": (32, -30)
        case "bordeaux": (-50, -4)
        case "rome": (0, 44)
        case "istanbul": (24, -30)
        case "tokyo": (30, 26)
        case "kyoto": (-34, 22)
        case "seoul": (-26, -30)
        case "newyork": (26, -28)
        case "atlanta": (-30, -26)
        case "delhi": (28, -26)
        case "mumbai": (-30, -8)
        case "cairo": (34, 34)
        case "marrakech": (-44, -2)
        case "lima", "mexicocity", "mendoza": (-34, -14)
        default: (24, -28)
        }
    }
    static let rail = Color(red: 0.55, green: 0.36, blue: 0.24)

    static func draw(trip: Trip, accent: Color, in c: GraphicsContext) {
        let clock = trip.clock
        if let painted = Art.image("map-world") {
            // The painted map covers the whole stage, painted over the land shapes drawn below
            // (rendered by tools/map_reference.py), so the cities still sit where they belong.
            c.draw(painted, in: CGRect(origin: .zero, size: Stage.size))
        } else {
            drawLand(clock: clock, in: c)
        }
        drawRest(trip: trip, accent: accent, in: c)
    }

    /// The sea and the land drawn in code, for when there is no painted map.
    static func drawLand(clock: Double, in c: GraphicsContext) {
        let r = Stage.map
        c.fill(Path(CGRect(origin: .zero, size: Stage.size)),
               with: .linearGradient(Gradient(colors: [ocean.0.color, ocean.1.color]), startPoint: .zero, endPoint: CGPoint(x: 0, y: Stage.size.height)))
        // Little waves, in the same places each time, bobbing gently.
        for i in 0..<70 {
            let x = Double((i * 137) % 1000), y = r.minY + Double((i * 89 + i * i * 3) % Int(r.height))
            let bob = sin(clock * 0.8 + Double(i)) * 1.5
            var wave = Path()
            wave.move(to: CGPoint(x: x, y: y + bob))
            wave.addQuadCurve(to: CGPoint(x: x + 8, y: y + bob), control: CGPoint(x: x + 4, y: y - 4 + bob))
            wave.addQuadCurve(to: CGPoint(x: x + 16, y: y + bob), control: CGPoint(x: x + 12, y: y + 4 + bob))
            c.stroke(wave, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }

        for shape in World.land {
            let path = smooth(shape.map { Stage.point($0.0, $0.1) })
            var shadow = c
            shadow.translateBy(x: 2, y: 3)
            shadow.fill(path, with: .color(Color.black.opacity(0.08)))
            c.fill(path, with: .color(land.color))
            c.stroke(path, with: .color(shore.color), lineWidth: 1.6)
        }
    }

    static func drawRest(trip: Trip, accent: Color, in c: GraphicsContext) {
        let clock = trip.clock
        // The routes.
        let hovered = trip.journey == nil ? ((trip.hover?.base as? String) ?? (trip.focus?.base as? String)) : nil
        let planned = hovered.map { trip.route(to: $0) } ?? []
        let plannedLinks = Set(zip(planned, planned.dropFirst()).compactMap { World.link($0, $1) })
        for link in World.links where !plannedLinks.contains(link) { drawLink(link, lit: false, accent: accent, in: c) }
        for link in plannedLinks { drawLink(link, lit: true, accent: accent, in: c) }

        // The cities.
        for city in World.cities {
            let p = Stage.point(city)
            let visited = trip.saved.visited.contains(city.id)
            let lit = city.id == hovered
            let size = lit ? 9.0 : 7.0
            c.fill(Paint.disc(p.x, p.y + 1.5, size + 1), with: .color(Color.black.opacity(0.15)))
            c.fill(Paint.disc(p.x, p.y, size + 1.5), with: .color(.white))
            c.fill(Paint.disc(p.x, p.y, size - 1), with: .color(visited ? accent : Color(red: 0.6, green: 0.7, blue: 0.75)))
            if visited { Paint.sparkle(at: p, size: 4, color: .white, in: c) }
        }

        // Cats' wishes: a little bubble with the dish, ringed where it's in the satchel.
        for (id, wish) in MapArt.preview ? Dictionary(uniqueKeysWithValues: World.cities.map { ($0.id, $0.dishes[0].id) }) : trip.saved.wishes {
            let p = Stage.point(World.city(id))
            let carrying = trip.saved.satchel.contains(wish)
            // Where the cat is, its badge stands in for the bubble (the wish shows at the table).
            if trip.journey == nil && id == trip.saved.here { continue }
            let o = MapArt.bubbleOffset(id)
            let b = CGPoint(x: p.x + o.dx, y: p.y + o.dy)
            var tail = Path()
            tail.move(to: p); tail.addLine(to: b)
            c.stroke(tail, with: .color(Color.black.opacity(0.12)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            c.stroke(tail, with: .color(.white), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            c.fill(Paint.disc(b.x, b.y, 19), with: .color(.white))
            c.stroke(Paint.disc(b.x, b.y, 19), with: .color(carrying ? accent : Color.black.opacity(0.15)), lineWidth: carrying ? 3 : 1)
            var d = c
            d.translateBy(x: b.x, y: b.y + 2)
            d.scaleBy(x: 0.32, y: 0.32)
            Paint.dish(World.dish(wish), in: d)
        }
        // The names, last, on a soft pill so a line or a bubble never runs through one.
        for city in World.cities {
            let p = Stage.point(city)
            let visited = trip.saved.visited.contains(city.id)
            let lit = city.id == hovered
            let label = c.resolve(Text(city.name)
                .font(.system(size: lit ? 13 : 11, weight: visited || lit ? .bold : .medium, design: .rounded))
                .foregroundStyle(Paint.ink.opacity(visited || lit ? 1 : 0.7)))
            let place = labelPlace(city.id)
            let at = CGPoint(x: p.x + place.dx, y: p.y + place.dy)
            let m = label.measure(in: CGSize(width: 300, height: 40))
            let box = CGRect(x: at.x - m.width * place.anchor.x - 4, y: at.y - m.height * place.anchor.y - 1, width: m.width + 8, height: m.height + 2)
            c.fill(Path(roundedRect: box, cornerRadius: box.height / 2), with: .color(Color(red: 0.97, green: 0.94, blue: 0.86).opacity(0.75)))
            c.draw(label, at: at, anchor: place.anchor)
        }
        // Where the treats in the satchel come from: faint, so you can see where to fetch more.

        // The cat: where it is, or on its way.
        if let j = trip.journey {
            let t = min(1, (clock - j.legStart) / j.length)
            let eased = t * t * (3 - 2 * t)
            let (p, angle) = along(j.link, from: j.from, to: j.to, t: eased)
            var v = c
            v.translateBy(x: p.x, y: p.y)
            v.rotate(by: .radians(angle))
            if j.link.mode == .train {
                // Keep the train upright whichever way it runs.
                if cos(angle) < 0 { v.scaleBy(x: 1, y: -1) }
                if !sprite("vehicle-train", length: 50, in: v, lift: 10) {
                    v.translateBy(x: 0, y: 2)
                    v.scaleBy(x: 0.9, y: 0.9)
                    Paint.train(clock: clock, in: v)
                } else {
                    // From the top of the painted chimney.
                    Paint.steam(at: CGPoint(x: 19.5, y: -17), clock: clock, in: v)
                }
            } else if !sprite("vehicle-plane", length: 40, in: v, shadow: true, heading: angle) {
                v.scaleBy(x: 1.2, y: 1.2)
                Paint.plane(in: v)
            }
            vignette(trip: trip, journey: j, in: c)
        } else {
            // You are here: a pulsing ring on the dot, and the cat in a badge on a pin.
            let p = Stage.point(trip.here)
            for k in 0..<2 {
                let t = (clock * 0.7 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                c.stroke(Paint.disc(p.x, p.y, 10 + t * 16), with: .color(accent.opacity(0.8 * (1 - t))), lineWidth: 3)
            }
            c.stroke(Paint.disc(p.x, p.y, 10), with: .color(accent), lineWidth: 3)
            // It hangs where this city's wish bubble would, which is clear of every name and neighbour.
            let o = bubbleOffset(trip.here.id)
            let b = CGPoint(x: p.x + o.dx, y: p.y + o.dy + sin(clock * 2.5) * 2)
            let reach = hypot(o.dx, o.dy)
            var pin = Path()
            pin.move(to: CGPoint(x: p.x + o.dx / reach * 10, y: p.y + o.dy / reach * 10)); pin.addLine(to: b)
            c.stroke(pin, with: .color(accent), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            c.fill(Paint.disc(b.x, b.y + 1.5, 19), with: .color(Color.black.opacity(0.18)))
            c.fill(Paint.disc(b.x, b.y, 19), with: .color(.white))
            c.stroke(Paint.disc(b.x, b.y, 19), with: .color(accent), lineWidth: 3)
            var h = c
            h.translateBy(x: b.x, y: b.y + 4)
            h.scaleBy(x: 0.36, y: 0.36)
            Paint.head(trip.saved.coat, mood: .happy, clock: clock, wearing: trip.wearing, in: h)
        }

        if let id = hovered { tooltip(trip: trip, id: id, accent: accent, in: c) }
    }

    /// Draws a painted vehicle, pointing right and centred on the origin, `length` long. `lift`
    /// raises it so the wheels, not the middle, run along the line. `heading` is how far `c` is already
    /// turned, so the shadow falls the same way whichever way the plane flies. False if there's no picture.
    static func sprite(_ name: String, length: Double, in c: GraphicsContext, lift: Double = 0, shadow: Bool = false, heading: Double = 0) -> Bool {
        guard let (image, _) = Art.picture(name) else { return false }
        let box = CGRect(x: -length / 2, y: -length / 2 - lift, width: length, height: length)
        let at = Art.place(name, in: box, centred: true)
        if shadow {
            // A plane flies over the map, so its shadow falls a little way off.
            var s = c
            s.opacity = 0.18
            s.addFilter(.colorMultiply(.black))
            s.draw(image, in: at.offsetBy(dx: 5 * cos(heading) + 7 * sin(heading), dy: 7 * cos(heading) - 5 * sin(heading)))
        }
        c.draw(image, in: at)
        return true
    }

    /// Draws a painted view filling `b`'s height and sliding left at `speed` points a second,
    /// repeated with every other copy mirrored, so the edges meet even if the picture doesn't tile.
    /// False if there's no picture.
    static func scroll(_ name: String, in c: GraphicsContext, _ b: CGRect, speed: Double, clock: Double) -> Bool {
        guard let (image, size) = Art.picture(name), size.height > 0 else { return false }
        let w = size.width * b.height / size.height
        let shift = (clock * speed).truncatingRemainder(dividingBy: 2 * w)
        var x = b.minX - shift
        var flip = false
        while x < b.maxX {
            if x + w > b.minX {
                var d = c
                if flip {
                    d.translateBy(x: 2 * x + w, y: 0)
                    d.scaleBy(x: -1, y: 1)
                }
                // A little wider than its place, so no hairline shows where two copies meet.
                d.draw(image, in: CGRect(x: x, y: b.minY, width: w, height: b.height).insetBy(dx: -0.5, dy: 0))
            }
            x += w
            flip.toggle()
        }
        return true
    }

    /// Where a city's name goes, so the crowded ones (Europe, Japan, the US east coast) don't overlap.
    static func labelPlace(_ id: String) -> (dx: Double, dy: Double, anchor: UnitPoint) {
        switch id {
        case "london": (-11, -6, .trailing)
        case "paris": (11, 6, .leading)
        case "bordeaux": (0, 17, .center)
        case "rome": (0, 16, .center)
        case "atlanta": (-11, 2, .trailing)
        case "newyork": (11, -4, .leading)
        case "seoul": (-11, 0, .trailing)
        case "kyoto": (0, 16, .center)
        case "tokyo": (11, -6, .leading)
        case "delhi": (-11, 0, .trailing)
        case "istanbul": (11, -2, .leading)
        default: (0, 16, .center)
        }
    }

    /// A closed, softened outline through the points.
    static func smooth(_ pts: [CGPoint]) -> Path {
        var path = Path()
        guard pts.count > 2 else { return path }
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        path.move(to: mid(pts[pts.count - 1], pts[0]))
        for i in 0..<pts.count {
            path.addQuadCurve(to: mid(pts[i], pts[(i + 1) % pts.count]), control: pts[i])
        }
        path.closeSubpath()
        return path
    }

    /// The bend of a flight path: a curve that bows away from the equator.
    static func control(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
        let m = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let d = hypot(b.x - a.x, b.y - a.y)
        var nx = -(b.y - a.y) / d, ny = (b.x - a.x) / d
        if ny > 0 { nx = -nx; ny = -ny }
        return CGPoint(x: m.x + nx * d * 0.18, y: m.y + ny * d * 0.18)
    }

    static func drawLink(_ link: Link, lit: Bool, accent: Color, in c: GraphicsContext) {
        let a = Stage.point(World.city(link.a)), b = Stage.point(World.city(link.b))
        var path = Path()
        path.move(to: a)
        if link.mode == .train {
            path.addLine(to: b)
            c.stroke(path, with: .color(lit ? accent : rail.opacity(0.7)), style: StrokeStyle(lineWidth: lit ? 8 : 6, dash: [1.6, 4]))
            c.stroke(path, with: .color(lit ? accent : rail), lineWidth: lit ? 2.6 : 1.8)
        } else {
            path.addQuadCurve(to: b, control: control(a, b))
            c.stroke(path, with: .color(lit ? accent : .white.opacity(0.85)),
                     style: StrokeStyle(lineWidth: lit ? 3 : 1.8, lineCap: .round, dash: [6, 6]))
        }
    }

    /// Where along a link the vehicle is, and which way it faces.
    static func along(_ link: Link, from: City, to: City, t: Double) -> (CGPoint, Double) {
        let a = Stage.point(from), b = Stage.point(to)
        if link.mode == .train {
            return (CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), atan2(b.y - a.y, b.x - a.x))
        }
        let k = control(a, b)
        let u = 1 - t
        let p = CGPoint(x: u * u * a.x + 2 * u * t * k.x + t * t * b.x, y: u * u * a.y + 2 * u * t * k.y + t * t * b.y)
        let d = CGPoint(x: 2 * u * (k.x - a.x) + 2 * t * (b.x - k.x), y: 2 * u * (k.y - a.y) + 2 * t * (b.y - k.y))
        return (p, atan2(d.y, d.x))
    }

    /// The card by a city under the pointer: where it is and how to get there.
    static func tooltip(trip: Trip, id: String, accent: Color, in c: GraphicsContext) {
        let city = World.city(id)
        let p = Stage.point(city)
        let stops = trip.route(to: id)
        let how: String
        if id == trip.saved.here {
            how = "\(trip.saved.name) is here. Click to sit down."
        } else if stops.count == 2, let link = World.link(stops[0], stops[1]) {
            let km = Int(World.distance(trip.here, city).rounded())
            how = "\(link.mode == .train ? "By train" : "By plane"), \(km.formatted()) km"
        } else {
            how = "\(stops.count - 1) hops, by way of \(stops.dropFirst().dropLast().map { World.city($0).name }.joined(separator: ", "))"
        }
        let tasted = city.dishes.filter { trip.saved.tasted.contains($0.id) }.count
        let cost = trip.fare(stops)
        var lines = [
            Text(city.name).font(.system(size: 15, weight: .bold, design: .rounded)),
            Text(how).font(.system(size: 11, weight: .medium, design: .rounded)),
        ]
        if id != trip.saved.here {
            lines.append(Text("Fare \(cost) 🐟" + (cost > trip.saved.coins ? ", \(cost - trip.saved.coins) more than you have" : ""))
                .font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(cost > trip.saved.coins ? Color.red : Paint.ink))
        }
        if let wish = trip.saved.wishes[id] {
            let dish = World.dish(wish)
            lines.append(Text("\(city.cat.name) wishes for \(dish.asWish) from \(World.home(of: wish).name)" + (trip.saved.satchel.contains(wish) ? " (packed!)" : ""))
                .font(.system(size: 10.5, weight: .semibold, design: .rounded)).foregroundStyle(accent))
        } else if trip.saved.granted.contains(id) {
            lines.append(Text("\(city.cat.name)'s wish granted ♥").font(.system(size: 10.5, weight: .semibold, design: .rounded)).foregroundStyle(accent))
        } else if !trip.saved.friends.contains(id) {
            lines.append(Text(trip.saved.visited.contains(id) ? "A cat here you haven't met" : "Not visited yet").font(.system(size: 10.5, design: .rounded)).foregroundStyle(accent))
        }
        let wanted = city.dishes.filter { d in trip.saved.wishes.values.contains(d.id) }.map(\.inWords)
        if !wanted.isEmpty {
            lines.append(Text("Has the \(wanted.joined(separator: " and ")) a cat wishes for").font(.system(size: 10.5, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.7)))
        } else if trip.saved.visited.contains(id) {
            lines.append(Text("\(tasted) of 3 dishes tasted").font(.system(size: 10.5, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.6)))
        }
        let w = 280.0, h = 18 + Double(lines.count) * 16
        var x = p.x + 18, y = p.y - h / 2
        if x + w > Stage.size.width - 8 { x = p.x - 18 - w }
        y = min(max(y, Stage.map.minY + 6), Stage.map.maxY - h - 6)
        let card = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 12)
        c.fill(card.offsetBy(dx: 0, dy: 3), with: .color(.black.opacity(0.12)))
        c.fill(card, with: .color(Color(red: 1, green: 0.99, blue: 0.96)))
        for (i, line) in lines.enumerated() {
            c.draw(i == 0 ? line.foregroundColor(Paint.ink) : line, at: CGPoint(x: x + 14, y: y + 16 + Double(i) * 16), anchor: .leading)
        }
    }

    /// The little window in the corner while travelling: the cat looking out at the view.
    static func vignette(trip: Trip, journey j: Trip.Journey, in context: GraphicsContext) {
        let clock = trip.clock
        let frame = CGRect(x: 20, y: Stage.map.maxY - 190, width: 260, height: 170)
        var c = context
        let card = Path(roundedRect: frame, cornerRadius: 18)
        c.fill(card.offsetBy(dx: 0, dy: 4), with: .color(.black.opacity(0.15)))
        let train = j.link.mode == .train
        c.fill(card, with: .color(train ? Color(red: 0.62, green: 0.3, blue: 0.26) : Color(red: 0.93, green: 0.93, blue: 0.95)))
        let window = train ? Path(roundedRect: frame.insetBy(dx: 16, dy: 14).offsetBy(dx: 0, dy: -12), cornerRadius: 10)
                           : Path(roundedRect: CGRect(x: frame.minX + 70, y: frame.minY + 14, width: 120, height: 118), cornerRadius: 50)
        var view = c
        view.clip(to: window)
        let b = window.boundingRect
        if train {
            view.fill(Path(b), with: .linearGradient(Gradient(colors: [Color(red: 0.7, green: 0.86, blue: 0.95), Color(red: 0.95, green: 0.93, blue: 0.85)]),
                                                     startPoint: CGPoint(x: 0, y: b.minY), endPoint: CGPoint(x: 0, y: b.maxY)))
            // The painted countryside sliding by, or far hills and near hills drawn in code; then fence posts rushing by.
            let painted = scroll("view-countryside", in: view, b, speed: 45, clock: clock)
            for (speed, height, shade) in painted ? [] : [(20.0, 40.0, 0.55), (60, 26, 0.45)] {
                var hills = Path()
                hills.move(to: CGPoint(x: b.minX, y: b.maxY))
                for x in stride(from: b.minX, through: b.maxX + 4, by: 4) {
                    let u = (x + clock * speed) / 40
                    hills.addLine(to: CGPoint(x: x, y: b.maxY - height - sin(u) * 8 - sin(u * 2.3) * 5))
                }
                hills.addLine(to: CGPoint(x: b.maxX, y: b.maxY)); hills.closeSubpath()
                view.fill(hills, with: .color(Color(red: 0.3, green: shade + 0.1, blue: 0.3)))
            }
            let span = 34.0
            for i in 0..<10 {
                let x = b.minX + fmod(Double(i) * span - clock * 180, span * 10) + (fmod(Double(i) * span - clock * 180, span * 10) < 0 ? span * 10 : 0)
                view.fill(Paint.rect(x, b.maxY - 26, 3, 26), with: .color(Color(red: 0.45, green: 0.32, blue: 0.22)))
            }
        } else {
            view.fill(Path(b), with: .linearGradient(Gradient(colors: [Color(red: 0.45, green: 0.7, blue: 0.95), Color(red: 0.8, green: 0.9, blue: 1)]),
                                                     startPoint: CGPoint(x: 0, y: b.minY), endPoint: CGPoint(x: 0, y: b.maxY)))
            // Clouds drifting past, and a soft deck of them below, so it looks like flying over them.
            // (A positive modulo: the clock keeps growing, and fmod alone goes negative.)
            func wrap(_ v: Double, _ m: Double) -> Double { let r = v.truncatingRemainder(dividingBy: m); return r < 0 ? r + m : r }
            func puff(_ x: Double, _ y: Double, _ k: Double, _ color: Color, in c: GraphicsContext) {
                var cloud = Path()
                for (dx, dy, rr) in [(0.0, 0.0, 14.0), (14, -6, 12), (26, 2, 11), (12, 6, 12), (-12, 4, 9)] {
                    cloud.addEllipse(in: CGRect(x: x + (dx - rr) * k, y: y + (dy - rr) * k, width: 2 * rr * k, height: 2 * rr * k))
                }
                c.fill(cloud, with: .color(color))
            }
            // The painted sky drifts slowly behind the clouds drawn in code, which stand in for it without a picture.
            let painted = scroll("view-clouds", in: view, b, speed: 12, clock: clock)
            // In front of the painting they are blurred, creamy and see-through, so they sit with it.
            var near = view
            if painted { near.addFilter(.blur(radius: 3)) }
            let cloud = painted ? Color(red: 1, green: 0.97, blue: 0.91).opacity(0.62) : .white.opacity(0.9)
            for i in 0..<(painted ? 3 : 6) {
                let k = 0.6 + Double((i * 29) % 5) * 0.15
                let x = b.minX - 50 + wrap(Double(i) * 47 - clock * (18 + k * 14), b.width + 100)
                let y = b.minY + 18 + Double((i * 37) % 60)
                puff(x, y, painted ? k * 1.15 : k, cloud, in: near)
            }
            for i in 0..<(painted ? 0 : 8) {
                let x = b.minX - 40 + wrap(Double(i) * 30 - clock * 50, b.width + 80)
                puff(x, b.maxY - 12 + Double(i % 3) * 4, 1.2, .white, in: view)
            }
            // The tip of the wing.
            var wing = Path()
            wing.move(to: CGPoint(x: b.maxX + 4, y: b.maxY - 40)); wing.addLine(to: CGPoint(x: b.maxX - 52, y: b.maxY - 50))
            wing.addLine(to: CGPoint(x: b.maxX - 58, y: b.maxY - 46)); wing.addLine(to: CGPoint(x: b.maxX + 4, y: b.maxY - 26)); wing.closeSubpath()
            view.fill(wing, with: .color(Color(red: 0.86, green: 0.87, blue: 0.91)))
            view.stroke(wing, with: .color(Color(red: 0.6, green: 0.62, blue: 0.7)), lineWidth: 1)
            view.fill(Paint.disc(b.maxX - 54, b.maxY - 48, 2.2), with: .color(Color(red: 0.9, green: 0.3, blue: 0.3)))
        }
        // The cat, from behind the sill, with its head turned to the view.
        var cat = c
        cat.clip(to: card)
        cat.translateBy(x: frame.minX + (train ? 70 : 64), y: frame.maxY + 30)
        cat.scaleBy(x: 0.95, y: 0.95)
        Paint.cat(trip.saved.coat, mood: .calm, clock: clock, wearing: trip.wearing, in: cat)
        c.fill(Paint.rect(frame.minX, frame.maxY - 28, frame.width, 4), with: .color(.black.opacity(0.1)))
        var words = train ? "\(trip.saved.name) watches the countryside go by" : "\(trip.saved.name) gazes at the clouds"
        if let m = j.meal {
            // The tray table, with the meal on it, or the two to choose from.
            c.fill(Path(roundedRect: CGRect(x: frame.minX + 118, y: frame.maxY - 44, width: 132, height: 14), cornerRadius: 4), with: .color(Color(red: 0.55, green: 0.57, blue: 0.62)))
            if let k = m.chosen {
                var d = c
                d.translateBy(x: frame.minX + 184, y: frame.maxY - 58)
                d.scaleBy(x: 0.55, y: 0.55)
                Paint.dish(m.options[k], eaten: min(1, (clock - m.at) / (Trip.dinnerEat * 0.85)), in: d)
                words = "\(trip.saved.name) enjoys dinner in the air"
            } else {
                words = "Dinner is served! What will \(trip.saved.name) have?"
            }
        }
        let label = c.resolve(Text(words).font(.system(size: 11.5, weight: .semibold, design: .rounded)).foregroundStyle(Paint.ink))
        let w = label.measure(in: CGSize(width: 400, height: 30)).width + 24
        let pill = CGRect(x: frame.midX - w / 2, y: frame.minY - 30, width: w, height: 22)
        c.fill(Path(roundedRect: pill, cornerRadius: 11), with: .color(Color(red: 1, green: 0.98, blue: 0.94)))
        c.draw(label, at: CGPoint(x: pill.midX, y: pill.midY))
    }
}

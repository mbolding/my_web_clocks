// RailsWindow — the one window: the welcome screen, the map or a city, the bar along the
// top with the journal's counts, the caption along the bottom, and the journal over it all.

import SwiftUI

struct RailsWindow: View {
    @ObservedObject var trip: Trip
    @AppStorage("accent", store: Accent.defaults) private var accent = Accent.orange

    var body: some View {
        GeometryReader { space in
            let scale = min(space.size.width / Stage.size.width, space.size.height / Stage.size.height)
            TimelineView(.animation) { timeline in
                ZStack {
                    switch trip.screen {
                    case .welcome: Welcome(trip: trip, scale: scale)
                    case .map:
                        MapView(trip: trip, date: timeline.date, scale: scale)
                        DinnerCart(trip: trip, scale: scale)
                    case .city: CityView(trip: trip, date: timeline.date, scale: scale)
                    case .shift: ShiftView(trip: trip, date: timeline.date, scale: scale)
                    case .quiz: QuizView(trip: trip, scale: scale, clock: trip.clock)
                    }
                    if trip.screen != .welcome {
                        TopBar(trip: trip, scale: scale)
                        if trip.screen != .shift && trip.screen != .quiz { CaptionBar(trip: trip, scale: scale, clock: trip.clock) }
                    }
                    if trip.showJournal {
                        Color.black.opacity(0.35).onTapGesture { trip.showJournal = false }
                        Journal(trip: trip, clock: trip.clock)
                            .frame(width: 900 * scale, height: 590 * scale)
                    }
                    BadgeToast(trip: trip, scale: scale)
                    if let id = trip.postcard, trip.screen != .welcome {
                        Color.black.opacity(0.35).onTapGesture { trip.closePostcard() }
                        Postcard(trip: trip, city: World.city(id), scale: scale)
                    }
                }
                .frame(width: Stage.size.width * scale, height: Stage.size.height * scale)
                .clipped()
                .onChange(of: timeline.date) { _, date in trip.tick(date) }
            }
            .position(x: space.size.width / 2, y: space.size.height / 2)
        }
        .background(Color(red: 0.25, green: 0.2, blue: 0.2))
        .frame(minWidth: 860, minHeight: 550)
        .environment(\.accent, accent.color)
        .environment(\.colorScheme, .light)
        .tint(accent.color)
    }
}

/// The counts along the top, and the buttons for the map and the journal.
struct TopBar: View {
    @ObservedObject var trip: Trip
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 14 * scale) {
            if trip.screen == .quiz {
                Button { trip.endQuiz() } label: { Label(trip.quiz?.over == true ? "Collect" : "Leave the quiz", systemImage: "xmark") }
                    .buttonStyle(Pill(scale: scale))
                    .help("Back to the trip")
            } else if trip.screen == .shift {
                Button { trip.endShift() } label: { Label("Apron off", systemImage: "xmark") }
                    .buttonStyle(Pill(scale: scale))
                    .help("Stop the shift early, without the tips")
                Text("A shift at the café").font(.system(size: 20 * scale, weight: .heavy, design: .rounded)).foregroundStyle(Paint.ink)
            } else if trip.screen == .city {
                Button { trip.screen = .map; trip.focus = nil } label: {
                    Label("Map", systemImage: "map.fill")
                }
                .buttonStyle(Pill(scale: scale, lit: trip.focus == AnyHashable(CityItem.back)))
                VStack(alignment: .leading, spacing: 0) {
                    Text(trip.here.name).font(.system(size: 22 * scale, weight: .heavy, design: .rounded))
                    Text(trip.here.country).font(.system(size: 11 * scale, weight: .medium, design: .rounded)).opacity(0.7)
                }
                .foregroundStyle(Paint.ink)
            } else {
                Text("Cat on the Rails").font(.system(size: 20 * scale, weight: .heavy, design: .rounded)).foregroundStyle(Paint.ink)
            }
            Spacer()
            HStack(spacing: 4 * scale) {
                Text("🐟")
                Text("\(trip.saved.coins)").monospacedDigit()
            }
            .font(.system(size: 16 * scale, weight: .heavy, design: .rounded))
            .foregroundStyle(Paint.ink)
            .padding(.horizontal, 10 * scale).padding(.vertical, 4 * scale)
            .background(Color.black.opacity(0.06), in: Capsule())
            .help("Fish coins, for fares and for packing treats")
            Satchel(trip: trip, scale: scale)
            if trip.screen == .map || trip.screen == .city {
                Button { trip.startQuiz() } label: { Label("Quiz", systemImage: "questionmark.bubble.fill") }
                    .buttonStyle(Pill(scale: scale, lit: trip.focus == AnyHashable(CityItem.quiz)))
                    .help("Where's it from? Guess the city for ten dishes and drinks, for fish coins")
                    .disabled(trip.journey != nil)
            }
            count("seal.fill", trip.stickers, World.cities.count, "Stickers")
            count("fork.knife", trip.tastedCount, World.allDishes.count, "Dishes tasted")
            count("heart.fill", trip.saved.granted.count, World.cities.count, "Wishes granted")
            Button { trip.showJournal = true; trip.sounds.play(.page) } label: {
                Label("Journal", systemImage: "book.closed.fill")
            }
            .buttonStyle(Pill(scale: scale, lit: trip.focus == AnyHashable(CityItem.journal), filled: true))
        }
        .padding(.horizontal, 14 * scale)
        .frame(height: 46 * scale)
        .background(Color(red: 1, green: 0.98, blue: 0.94).opacity(0.93))
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func count(_ icon: String, _ n: Int, _ of: Int, _ help: String) -> some View {
        HStack(spacing: 4 * scale) {
            Image(systemName: icon).foregroundStyle(accent)
            Text("\(n)/\(of)").monospacedDigit().foregroundStyle(Paint.ink)
        }
        .font(.system(size: 12.5 * scale, weight: .semibold, design: .rounded))
        .help(help)
    }
}

/// The three treats being carried. Click one to give it to the cat here, or twice to snack on it.
struct Satchel: View {
    @ObservedObject var trip: Trip
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 3 * scale) {
            Image(systemName: "bag.fill").foregroundStyle(accent).font(.system(size: 13 * scale))
            ForEach(0..<Trip.satchelSize, id: \.self) { i in
                let id = i < trip.saved.satchel.count ? trip.saved.satchel[i] : nil
                let wanted = id.map { w in trip.saved.wishes.values.contains(w) } ?? false
                Button { trip.useSatchel(i) } label: {
                    Canvas { c, size in
                        if let id {
                            var d = c
                            d.translateBy(x: size.width / 2, y: size.height / 2 + 2)
                            d.scaleBy(x: size.width / 110, y: size.width / 110)
                            Paint.dish(World.dish(id), in: d)
                        }
                    }
                    .frame(width: 30 * scale, height: 30 * scale)
                    .background(Circle().fill(Color.black.opacity(0.06)))
                    .overlay(Circle().strokeBorder(wanted ? accent : .clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .disabled(id == nil)
                .help(id.map { tip(for: $0) } ?? "An empty spot in the satchel")
            }
        }
    }
}

extension Satchel {
    func tip(for w: String) -> String {
        let d = World.dish(w)
        let who: [String] = trip.saved.wishes.filter { $0.value == w }.map { (pair: (key: String, value: String)) -> String in
            let city = World.city(pair.key)
            return "\(city.cat.name) in \(city.name)"
        }
        let forWhom = who.isEmpty ? "" : ", for \(who.joined(separator: " and "))"
        return "\(d.name) from \(World.home(of: w).name)\(forWhom). Click the cat who wants it to give it; click here twice to snack on it."
    }
}

struct Pill: ButtonStyle {
    let scale: Double
    var lit = false
    var filled = false
    @Environment(\.accent) private var accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13 * scale, weight: .bold, design: .rounded))
            .padding(.horizontal, 12 * scale).padding(.vertical, 6 * scale)
            .foregroundStyle(filled ? Color.white : Paint.ink)
            .background(filled ? accent : Color.black.opacity(0.07), in: Capsule())
            .overlay(Capsule().strokeBorder(accent, style: StrokeStyle(lineWidth: lit ? 3 : 0, dash: [5, 4])))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .contentShape(Capsule())
    }
}

/// What just happened, or what to do, along the bottom.
struct CaptionBar: View {
    @ObservedObject var trip: Trip
    let scale: Double
    /// Passed in so the bar redraws as time passes, for captions that wait their turn.
    let clock: Double

    private var text: String {
        if let c = trip.caption, clock >= c.at { return c.text }
        if trip.caption != nil, let w = trip.waiting { return w }
        if trip.journey != nil { return "On the way…" }
        if trip.screen == .map { return "Click any city to travel there. Hover over one to see the way and the fare. Bubbles show what each cat wishes for." }
        return "Click a dish to taste it, Pack to carry some to a cat who wishes for it, or the sign to work a café shift."
    }

    var body: some View {
        let s: Double = scale
        let paper = Color(red: 1, green: 0.98, blue: 0.94).opacity(0.95)
        let label = Text(text)
            .font(.system(size: 13.5 * s, weight: .medium, design: .rounded))
            .foregroundStyle(Paint.ink)
            .multilineTextAlignment(.center)
            .lineLimit(2)
        let card = label
            .padding(.horizontal, 18 * s).padding(.vertical, 8 * s)
            .frame(maxWidth: 820 * s)
            .background(paper, in: RoundedRectangle(cornerRadius: 14 * s))
            .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
        let top = trip.screen == .city
        return card
            .padding(.bottom, 10 * s)
            .padding(.top, 56 * s)
            .frame(maxHeight: .infinity, alignment: top ? .top : .bottom)
            .allowsHitTesting(false)
    }
}

/// The start: name your cat and pick its coat.
struct Welcome: View {
    @ObservedObject var trip: Trip
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        ZStack {
            Canvas { c, size in
                var m = c
                m.scaleBy(x: scale, y: scale)
                m.opacity = 0.5
                MapArt.draw(trip: trip, accent: accent, in: m)
            }
            .allowsHitTesting(false)
            VStack(spacing: 14 * scale) {
                Text("Cat on the Rails").font(.system(size: 40 * scale, weight: .heavy, design: .rounded))
                Text("A trip round the world by train and plane, tasting the food in every city.")
                    .font(.system(size: 14 * scale, design: .rounded)).opacity(0.75)
                Text("Every cat you meet dreams of a treat from somewhere else. Earn fish coins in café shifts, pack treats, and plan a route that grants every wish.")
                    .font(.system(size: 12.5 * scale, design: .rounded)).opacity(0.65)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520 * scale)
                Canvas { c, size in
                    var k = c
                    k.translateBy(x: size.width / 2, y: size.height - 6 * scale)
                    k.scaleBy(x: 1.6 * scale, y: 1.6 * scale)
                    Paint.cat(trip.draftCoat, mood: .happy, clock: trip.clock, in: k)
                }
                .frame(width: 240 * scale, height: 190 * scale)
                HStack(spacing: 8 * scale) {
                    ForEach(Coat.choices) { coat in
                        Button { trip.draftCoat = coat; trip.sounds.play(.tap) } label: {
                            Canvas { c, size in
                                var h = c
                                h.translateBy(x: size.width / 2, y: size.height / 2 + 4 * scale)
                                h.scaleBy(x: 0.55 * scale, y: 0.55 * scale)
                                Paint.head(coat, mood: .calm, clock: 0, in: h)
                            }
                            .frame(width: 48 * scale, height: 48 * scale)
                            .background(Circle().fill(trip.draftCoat == coat ? accent.opacity(0.3) : Color.white.opacity(0.6)))
                            .overlay(Circle().strokeBorder(trip.draftCoat == coat ? accent : .clear, lineWidth: 3))
                        }
                        .buttonStyle(.plain)
                        .help(coat.name)
                    }
                }
                Text(trip.draftCoat.name).font(.system(size: 12 * scale, weight: .semibold, design: .rounded)).opacity(0.7)
                HStack(spacing: 10 * scale) {
                    Text("Name").font(.system(size: 15 * scale, weight: .bold, design: .rounded))
                    TextField("Biscuit", text: $trip.draftName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 18 * scale, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 12 * scale).padding(.vertical, 6 * scale)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 10 * scale))
                        .frame(width: 220 * scale)
                        .onSubmit { trip.start(name: trip.draftName, coat: trip.draftCoat) }
                }
                Button { trip.start(name: trip.draftName, coat: trip.draftCoat) } label: {
                    Text(trip.saved.started ? "Back to the trip" : "Off we go!")
                        .font(.system(size: 18 * scale, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 26 * scale).padding(.vertical, 10 * scale)
                        .background(accent, in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                Text("The keyboard or a game controller work too: arrows to choose, Return to pick, Escape to go back, J for the journal.")
                    .font(.system(size: 11 * scale, design: .rounded)).opacity(0.55)
            }
            .foregroundStyle(Paint.ink)
            .padding(30 * scale)
            .background(Color(red: 1, green: 0.98, blue: 0.94).opacity(0.95), in: RoundedRectangle(cornerRadius: 26 * scale))
            .shadow(color: .black.opacity(0.2), radius: 16, y: 6)
        }
    }
}

/// The cart on a long flight: two dishes from where the plane is going, to choose between.
struct DinnerCart: View {
    @ObservedObject var trip: Trip
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        if let j = trip.journey, let m = j.meal, m.chosen == nil {
            VStack(alignment: .leading, spacing: 8 * scale) {
                Text("Dinner service").font(.system(size: 15 * scale, weight: .heavy, design: .rounded))
                Text("A taste of \(j.to.name) before landing.").font(.system(size: 11.5 * scale, weight: .medium, design: .rounded)).opacity(0.75)
                HStack(spacing: 10 * scale) {
                    ForEach(Array(m.options.enumerated()), id: \.offset) { i, dish in
                        DinnerChoice(dish: dish, lit: trip.focus == AnyHashable(i), scale: scale) { trip.chooseDinner(i) }
                    }
                }
            }
            .foregroundStyle(Paint.ink)
            .padding(12 * scale)
            .background(Color(red: 1, green: 0.98, blue: 0.94), in: RoundedRectangle(cornerRadius: 16 * scale))
            .shadow(color: .black.opacity(0.18), radius: 6 * scale, y: 3 * scale)
            .position(x: 420 * scale, y: (Stage.map.maxY - 105) * scale)
            .transition(.scale.combined(with: .opacity))
        }
    }
}

struct DinnerChoice: View {
    let dish: Dish
    let lit: Bool
    let scale: Double
    let pick: () -> Void
    @Environment(\.accent) private var accent

    var body: some View {
        Button(action: pick) {
            VStack(spacing: 2 * scale) {
                Canvas { c, size in
                    var d = c
                    d.translateBy(x: size.width / 2, y: size.height / 2 + 4)
                    d.scaleBy(x: size.width / 120, y: size.width / 120)
                    Paint.dish(dish, in: d)
                }
                .frame(width: 84 * scale, height: 64 * scale)
                Text(dish.name)
                    .font(.system(size: 11.5 * scale, weight: .bold, design: .rounded))
                    .lineLimit(2).multilineTextAlignment(.center)
                    .frame(width: 100 * scale)
            }
            .padding(6 * scale)
            .background(Color.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 12 * scale))
            .overlay(RoundedRectangle(cornerRadius: 12 * scale).strokeBorder(accent, style: StrokeStyle(lineWidth: lit ? 3 : 0, dash: [5, 4])))
        }
        .buttonStyle(.plain)
        .help(dish.about)
    }
}

/// A city's food story, on a postcard with its landmark: a reward for the first visit.
struct Postcard: View {
    @ObservedObject var trip: Trip
    let city: City
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10 * scale) {
                Text("Greetings from \(city.name)!")
                    .font(.system(size: 24 * scale, weight: .heavy, design: .serif))
                Text(World.story(city.id))
                    .font(.system(size: 14 * scale, design: .serif))
                    .lineSpacing(3 * scale)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button { trip.closePostcard(); trip.sounds.play(.page) } label: { Text("Into the journal") }
                    .buttonStyle(Pill(scale: scale, filled: true))
                    .keyboardShortcut(.defaultAction)
            }
            .foregroundStyle(Paint.ink)
            .padding(24 * scale)
            .frame(width: 470 * scale, alignment: .leading)
            Rectangle().fill(Paint.ink.opacity(0.15)).frame(width: 1.5 * scale).padding(.vertical, 24 * scale)
            VStack(spacing: 10 * scale) {
                // The stamp: the landmark under the city's own sky, with a scalloped white edge.
                Canvas { c, size in
                    let r = CGRect(origin: .zero, size: size).insetBy(dx: 6, dy: 6)
                    var edge = Path(r.insetBy(dx: -6, dy: -6))
                    let step = 12.0
                    for x in stride(from: r.minX, through: r.maxX, by: step) {
                        edge.addEllipse(in: CGRect(x: x - 3.5, y: r.minY - 9.5, width: 7, height: 7))
                        edge.addEllipse(in: CGRect(x: x - 3.5, y: r.maxY + 2.5, width: 7, height: 7))
                    }
                    for y in stride(from: r.minY, through: r.maxY, by: step) {
                        edge.addEllipse(in: CGRect(x: r.minX - 9.5, y: y - 3.5, width: 7, height: 7))
                        edge.addEllipse(in: CGRect(x: r.maxX + 2.5, y: y - 3.5, width: 7, height: 7))
                    }
                    c.fill(edge, with: .color(.white), style: FillStyle(eoFill: true))
                    c.fill(Path(r), with: .linearGradient(Gradient(colors: [city.sky.0.color, city.sky.1.color]),
                                                         startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
                    var m = c
                    m.clip(to: Path(r))
                    if let (art, size) = Art.city(city.id) {
                        // The painted scene, cut down to the landmark, which sits left of centre.
                        let h = r.height, w = size.width * h / size.height
                        m.draw(art, in: CGRect(x: r.midX - w * 0.4, y: r.minY, width: w, height: h))
                    } else {
                        m.translateBy(x: r.midX, y: r.maxY - 6)
                        m.scaleBy(x: r.width / 300, y: r.width / 300)
                        Paint.landmark(city.landmark, tint: city.sky.0.mixed(city.sky.1, 0.3).darker(0.32), in: m)
                    }
                }
                .frame(width: 150 * scale, height: 170 * scale)
                .rotationEffect(.degrees(3))
                .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                Text(city.landmarkName).font(.system(size: 11 * scale, design: .serif)).italic()
                    .multilineTextAlignment(.center).foregroundStyle(Paint.ink.opacity(0.7))
                Spacer(minLength: 0)
                Text("\(city.cat.name) says \(city.hello)").font(.system(size: 12 * scale, weight: .semibold, design: .rounded))
                    .foregroundStyle(accent)
            }
            .padding(24 * scale)
            .frame(width: 230 * scale)
        }
        .frame(height: 370 * scale)
        .background(Color(red: 1, green: 0.98, blue: 0.93), in: RoundedRectangle(cornerRadius: 10 * scale))
        .overlay(RoundedRectangle(cornerRadius: 10 * scale).strokeBorder(Color(red: 0.8, green: 0.7, blue: 0.55), lineWidth: 2))
        .shadow(color: .black.opacity(0.3), radius: 16, y: 6)
        .rotationEffect(.degrees(-1))
    }
}

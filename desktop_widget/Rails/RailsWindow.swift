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
                    case .map: MapView(trip: trip, date: timeline.date, scale: scale)
                    case .city: CityView(trip: trip, date: timeline.date, scale: scale)
                    }
                    if trip.screen != .welcome {
                        TopBar(trip: trip, scale: scale)
                        CaptionBar(trip: trip, scale: scale)
                    }
                    if trip.showJournal {
                        Color.black.opacity(0.35).onTapGesture { trip.showJournal = false }
                        Journal(trip: trip, clock: trip.clock)
                            .frame(width: 900 * scale, height: 590 * scale)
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
            if trip.screen == .city {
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
            count("seal.fill", trip.stickers, World.cities.count, "Stickers")
            count("fork.knife", trip.tastedCount, World.allDishes.count, "Dishes tasted")
            count("flame.fill", trip.hotTasted, Trip.hotTotal, "Spice Trail")
            count("wineglass.fill", trip.saved.sipped.count, World.allPours.count, "Glasses")
            count("pawprint.fill", trip.saved.friends.count, World.cities.count, "Cat friends")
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

    private var text: String {
        if let c = trip.caption, trip.clock >= c.at { return c.text }
        if trip.journey != nil { return "On the way…" }
        if trip.screen == .map { return "Click any city to travel there. Hover over one to see the way." }
        return "Click a dish for \(trip.saved.name) to taste, the glass for a drink, or say hello to the local cat."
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
        return card
            .padding(.bottom, 10 * s)
            .frame(maxHeight: .infinity, alignment: .bottom)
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
                Text("A slow trip round the world by train and plane, tasting the food in every city.")
                    .font(.system(size: 14 * scale, design: .rounded)).opacity(0.75)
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

// Journal — the travel journal that fills up as you go: a sticker for every city, every dish
// tasted (with the Spice Trail), every glass, the cats you've befriended, and the miles.

import SwiftUI

struct Journal: View {
    @ObservedObject var trip: Trip
    let clock: Double
    @Environment(\.accent) private var accent

    static let tabs = ["Stickers", "Food", "Glasses", "Cat Friends", "Keepsakes", "Badges", "Travels"]
    static let paper = Color(red: 0.99, green: 0.96, blue: 0.89)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("\(trip.saved.name)'s Journal")
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(Paint.ink)
                Spacer()
                ForEach(Journal.tabs.indices, id: \.self) { i in
                    Button {
                        trip.journalTab = i
                        trip.sounds.play(.page)
                    } label: {
                        Text(Journal.tabs[i])
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(trip.journalTab == i ? accent : Color.black.opacity(0.06), in: Capsule())
                            .foregroundStyle(trip.journalTab == i ? Color.white : Paint.ink)
                    }
                    .buttonStyle(.plain)
                }
                Button { trip.showJournal = false } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 22)).foregroundStyle(Paint.ink.opacity(0.5))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .help("Close the journal")
                .padding(.leading, 6)
            }
            .padding(.horizontal, 22).padding(.top, 18).padding(.bottom, 12)
            Divider()
            ScrollView {
                Group {
                    switch trip.journalTab {
                    case 0: stickersPage
                    case 1: food
                    case 2: glasses
                    case 3: friendsPage
                    case 4: keepsakesPage
                    case 5: badgesPage
                    default: travels
                    }
                }
                .padding(22)
            }
        }
        .background(Journal.paper, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color(red: 0.75, green: 0.6, blue: 0.45), lineWidth: 3))
        .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
    }

    private func heading(_ title: String, _ count: Int, _ total: Int, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(title) · \(count) of \(total)").font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink)
            Text(note).font(.system(size: 12, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.65))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private let grid = [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 14, alignment: .top)]

    // MARK: Pages

    var stickersPage: some View {
        VStack(spacing: 16) {
            heading("Stickers", trip.stickers, World.cities.count, "One for every city you visit. Click one to read its postcard again.")
            LazyVGrid(columns: grid, spacing: 14) {
                ForEach(World.cities) { city in
                    let have = trip.saved.visited.contains(city.id)
                    // A city only passed through has its sticker, but its postcard waits for a stop there.
                    let read = trip.saved.postcards.contains(city.id)
                    Button { if read { trip.postcard = city.id; trip.sounds.play(.page) } } label: { sticker(city, have) }
                        .buttonStyle(.plain)
                        .help(read ? "Read the postcard from \(city.name)" : have ? "Stop in \(city.name) for its postcard" : "Visit \(city.name) for this sticker and its story")
                }
            }
        }
    }

    private func sticker(_ city: City, _ have: Bool) -> some View {
                    VStack(spacing: 4) {
                        Canvas { c, size in
                            let clip = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 14)
                            if !(have && Art.sticker(city.id) != nil) { c.clip(to: clip) }
                            if have, let art = Art.sticker(city.id) {
                                // A die-cut sticker brings its own white edge, so it sits on bare paper.
                                c.draw(art, in: Art.place("sticker-" + city.id, in: CGRect(origin: .zero, size: size).insetBy(dx: 0, dy: -4), centred: true))
                            } else if have, let (art, picture) = Art.city(city.id) {
                                // The painted scene, cut down to the landmark, which sits left of centre.
                                let w = picture.width * size.height / picture.height
                                c.draw(art, in: CGRect(x: size.width / 2 - w * 0.4, y: 0, width: w, height: size.height))
                            } else if have {
                                c.fill(clip, with: .linearGradient(Gradient(colors: [city.sky.0.color, city.sky.1.color]),
                                                                   startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                                var m = c
                                m.translateBy(x: size.width / 2, y: size.height - 8)
                                m.scaleBy(x: 0.4, y: 0.4)
                                Paint.landmark(city.landmark, tint: city.sky.0.mixed(city.sky.1, 0.3).darker(0.32), in: m)
                            } else {
                                c.fill(clip, with: .color(Color.black.opacity(0.05)))
                                c.draw(Text("?").font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.25)),
                                       at: CGPoint(x: size.width / 2, y: size.height / 2))
                            }
                        }
                        .frame(height: 100)
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white, lineWidth: have && Art.sticker(city.id) == nil ? 4 : 0))
                        .shadow(color: .black.opacity(have ? 0.15 : 0), radius: 3, y: 2)
                        .rotationEffect(.degrees(have ? Double((city.id.count * 7) % 7) - 3 : 0))
                        Text(city.name).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(have ? 1 : 0.4))
                        Text(have ? city.landmarkName : city.country).font(.system(size: 10.5, design: .rounded))
                            .foregroundStyle(Paint.ink.opacity(0.6)).multilineTextAlignment(.center).lineLimit(2)
                    }
    }

    var keepsakesPage: some View {
        VStack(spacing: 16) {
            heading("Keepsakes", trip.saved.keepsakes.count, Keepsake.all.count, "One from the little stall in every city. Click one to put it on or take it off: a hat and something round the neck can go together.")
            LazyVGrid(columns: grid, spacing: 14) {
                ForEach(Keepsake.all) { k in
                    let have = trip.owns(k), worn = trip.wears(k)
                    let city = World.city(k.city)
                    Button {
                        if have { trip.toggleWear(k); trip.sounds.play(.tap) }
                    } label: {
                        VStack(spacing: 4) {
                            Canvas { c, size in
                                if have {
                                    var w = c
                                    w.translateBy(x: size.width / 2, y: size.height - 2)
                                    w.scaleBy(x: 0.62, y: 0.62)
                                    Paint.cat(trip.saved.coat, mood: worn ? .happy : .calm, clock: clock + Double(k.id.count), wearing: [k], in: w)
                                } else {
                                    var w = c
                                    w.translateBy(x: size.width / 2, y: size.height / 2)
                                    w.scaleBy(x: 1.1, y: 1.1)
                                    w.opacity = 0.15
                                    Paint.keepsakeAlone(k, in: w)
                                }
                            }
                            .frame(height: 90)
                            Text(have ? k.name : "From \(city.name)").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(have ? 1 : 0.4))
                            Text(have ? city.name : "\(k.price) 🐟 at the stall").font(.system(size: 10.5, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.6))
                            if worn {
                                Text("✓ Wearing").font(.system(size: 10.5, weight: .bold, design: .rounded)).foregroundStyle(accent)
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity)
                        .background(Color.white.opacity(have ? 0.7 : 0.3), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(accent, lineWidth: worn ? 2.5 : 0))
                    }
                    .buttonStyle(.plain)
                    .help(have ? (worn ? "Take off the \(k.name.lowercased())" : "Wear the \(k.name.lowercased())") : "Sold at the stall in \(city.name)")
                }
            }
        }
    }

    var badgesPage: some View {
        VStack(spacing: 16) {
            heading("Badges", trip.saved.badges.count, Badge.all.count, "Milestones along the way: how far, how long, and every collection finished.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190, maximum: 260), spacing: 14)], spacing: 14) {
                ForEach(Badge.all) { b in
                    let have = trip.earned(b)
                    let p = b.progress(trip)
                    HStack(spacing: 10) {
                        BadgeMedal(badge: b, earned: have, size: 52)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(b.name).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(have ? 1 : 0.55))
                            Text(b.how).font(.system(size: 10.5, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.6)).lineLimit(2)
                            if !have {
                                HStack(spacing: 6) {
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color.black.opacity(0.08))
                                        Capsule().fill(accent.opacity(0.8)).frame(width: 64 * min(1, p.0 / p.1))
                                    }
                                    .frame(width: 64, height: 6)
                                    Text("\(Int(p.0).formatted()) of \(Int(p.1).formatted())").font(.system(size: 9.5, weight: .medium, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.5)).lineLimit(1).fixedSize()
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    var food: some View {
        VStack(spacing: 16) {
            heading("Dishes", trip.tastedCount, World.allDishes.count, "Every dish your cat has tasted, city by city.")
            spiceTrail
            ForEach(World.cities) { city in
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(city.name), \(city.country)").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.8))
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(city.dishes) { dish in dishCard(dish) }
                    }
                }
            }
        }
    }

    private var spiceTrail: some View {
        let hot = World.allDishes.filter { $0.spice > 0 }.sorted { $0.spice > $1.spice }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("🌶 Spice Trail").font(.system(size: 15, weight: .heavy, design: .rounded))
                Text("\(trip.hotTasted) of \(Trip.hotTotal) hot dishes tasted").font(.system(size: 12, design: .rounded))
                Spacer()
                Text(spiceTitle).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(accent)
            }
            .foregroundStyle(Paint.ink)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.08))
                    Capsule().fill(LinearGradient(colors: [.yellow, .orange, .red], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * Double(trip.hotTasted) / Double(max(1, Trip.hotTotal)))
                }
            }
            .frame(height: 10)
            Text(hot.filter { $0.spice == 3 }.map { dish in "\(dish.name) (\(World.cities.first { $0.dishes.contains(dish) }!.name))" }.joined(separator: " · ")
                 + " are the hottest of all.")
                .font(.system(size: 11, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.65))
        }
        .padding(14)
        .background(Color(red: 1, green: 0.9, blue: 0.82), in: RoundedRectangle(cornerRadius: 14))
    }

    private var spiceTitle: String {
        switch trip.hotTasted {
        case 0: "Mild Kitten"
        case 1..<6: "Curious Whiskers"
        case 6..<12: "Warm Paws"
        case 12..<Trip.hotTotal: "Fire Tail"
        default: "Spice Lion"
        }
    }

    private func dishCard(_ dish: Dish) -> some View {
        let have = trip.saved.tasted.contains(dish.id)
        return VStack(spacing: 4) {
            Canvas { c, size in
                var d = c
                d.translateBy(x: size.width / 2, y: size.height / 2 + 6)
                d.scaleBy(x: 0.8, y: 0.8)
                if have { Paint.dish(dish, in: d) } else { d.opacity = 0.18; Paint.dish(dish, in: d) }
            }
            .frame(height: 74)
            Text(have ? dish.name : "Not tasted yet").font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(have ? 1 : 0.4))
            if dish.spice > 0 {
                Canvas { c, size in
                    for i in 0..<3 { Paint.chilli(at: CGPoint(x: size.width / 2 - 12 + Double(i) * 12, y: size.height / 2), size: 11, lit: i < dish.spice, in: c) }
                }
                .frame(height: 14)
            }
            if have {
                Text(dish.about).font(.system(size: 10.5, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.65))
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(8)
        .background(Color.white.opacity(have ? 0.7 : 0.3), in: RoundedRectangle(cornerRadius: 12))
    }

    var glasses: some View {
        let wines = World.allPours.filter(\.isWine)
        return VStack(spacing: 16) {
            heading("Glasses", trip.saved.sipped.count, World.allPours.count,
                    "A glass with every meal: \(trip.saved.sipped.filter { id in wines.contains { $0.id == id } }.count) of \(wines.count) wines, and the local drinks where wine isn't the thing.")
            LazyVGrid(columns: grid, spacing: 14) {
                ForEach(World.cities.filter { World.pour($0.id) != nil }) { city in
                    let pour = World.pour(city.id)!
                    let have = trip.saved.sipped.contains(pour.id)
                    VStack(spacing: 4) {
                        Canvas { c, size in
                            var g = c
                            g.translateBy(x: size.width / 2, y: size.height / 2 + 6)
                            if !have { g.opacity = 0.2 }
                            Paint.pour(pour, full: have ? 0.85 : 0, in: g)
                        }
                        .frame(height: 76)
                        Text(have ? pour.name : "Not tried yet").font(.system(size: 12, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(have ? 1 : 0.4))
                        Text("\(city.name) · \(pour.kindName)").font(.system(size: 10.5, design: .rounded)).foregroundStyle(accent.opacity(have ? 1 : 0.5))
                        if have {
                            Text(pour.about).font(.system(size: 10.5, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.65))
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(Color.white.opacity(have ? 0.7 : 0.3), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    var friendsPage: some View {
        VStack(spacing: 16) {
            heading("Cat Friends", trip.saved.friends.count, World.cities.count, "Every city has a cat, and every cat wishes for a treat from somewhere else. \(trip.saved.granted.count) of \(World.cities.count) wishes granted.")
            LazyVGrid(columns: grid, spacing: 14) {
                ForEach(World.cities) { city in
                    let have = trip.saved.friends.contains(city.id)
                    VStack(spacing: 4) {
                        if have, let portrait = Art.cat(city.id) {
                            Canvas { c, size in
                                c.draw(portrait, in: Art.place("cat-" + city.id, in: CGRect(origin: .zero, size: size), centred: true))
                            }
                            .frame(height: 118)
                        } else {
                        Canvas { c, size in
                            var k = c
                            k.translateBy(x: size.width / 2, y: size.height - 4)
                            k.scaleBy(x: 0.72, y: 0.72)
                            if have {
                                Paint.cat(city.cat.coat, mood: .happy, clock: clock + Double(city.id.count), in: k)
                            } else {
                                k.opacity = 0.12
                                Paint.cat(.black, mood: .calm, clock: 0, in: k)
                            }
                        }
                        .frame(height: Art.cat(city.id) == nil ? 90 : 118)
                        }
                        Text(have ? city.cat.name : "Someone in \(city.name)").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Paint.ink.opacity(have ? 1 : 0.4))
                        if have {
                            Text("\(city.cat.coat.name), \(city.name)").font(.system(size: 10.5, weight: .semibold, design: .rounded)).foregroundStyle(accent)
                            Text(city.cat.note).font(.system(size: 10.5, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.65))
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            if let wish = trip.saved.wishes[city.id] {
                                Text("Wishes for \(World.dish(wish).asWish) from \(World.home(of: wish).name)")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded)).foregroundStyle(accent)
                                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            } else if trip.saved.granted.contains(city.id) {
                                Text("♥ Wish granted").font(.system(size: 10.5, weight: .bold, design: .rounded)).foregroundStyle(accent)
                            }
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(Color.white.opacity(have ? 0.7 : 0.3), in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    var travels: some View {
        let s = trip.saved
        let km = Int(s.km.rounded())
        return HStack(alignment: .top, spacing: 28) {
            VStack(spacing: 6) {
                Canvas { c, size in
                    var k = c
                    k.translateBy(x: size.width / 2, y: size.height - 6)
                    k.scaleBy(x: 1.3, y: 1.3)
                    Paint.cat(s.coat, mood: .happy, clock: clock, wearing: trip.wearing, in: k)
                }
                .frame(width: 180, height: 170)
                Text(s.name).font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundStyle(Paint.ink)
                Text(s.coat.name + " traveller").font(.system(size: 12, design: .rounded)).foregroundStyle(Paint.ink.opacity(0.6))
                Button("Change Cat…") { trip.changeCat() }.padding(.top, 6)
            }
            VStack(alignment: .leading, spacing: 12) {
                stat("tram.fill", "\(s.trains) train ride\(s.trains == 1 ? "" : "s")")
                stat("airplane", "\(s.flights) flight\(s.flights == 1 ? "" : "s")" + (s.dinners > 0 ? ", \(s.dinners) dinner\(s.dinners == 1 ? "" : "s") in the air" : ""))
                if s.longestTrip > 0 { stat("arrow.left.and.right", "Longest journey \(Int(s.longestTrip).formatted()) km" + (s.mostLegs > 1 ? ", up to \(s.mostLegs) legs at a time" : "")) }
                stat("map.fill", "\(km.formatted()) km travelled, \(Int((Double(km) / 40075 * 100).rounded()))% of the way round the world")
                stat("seal.fill", "\(trip.stickers) of \(World.cities.count) cities visited")
                stat("fork.knife", "\(trip.tastedCount) of \(World.allDishes.count) dishes tasted")
                stat("flame.fill", "\(trip.hotTasted) of \(Trip.hotTotal) hot dishes on the Spice Trail")
                stat("wineglass.fill", "\(s.sipped.count) of \(World.allPours.count) glasses")
                stat("pawprint.fill", "\(s.friends.count) of \(World.cities.count) cat friends")
                stat("heart.fill", "\(s.granted.count) of \(World.cities.count) wishes granted")
                stat("cup.and.saucer.fill", "\(s.shifts) café shift\(s.shifts == 1 ? "" : "s"), best \(s.bestShift) 🐟, longest run \(s.bestStreak)")
                stat("questionmark.bubble.fill", "\(s.quizzes) quiz round\(s.quizzes == 1 ? "" : "s"), best \(s.bestQuiz) of \(Quiz.length)")
                stat("gift.fill", "\(s.keepsakes.count) of \(Keepsake.all.count) keepsakes")
                stat("bag.fill", "\(s.coins) fish coins in the purse")
                if s.allGranted {
                    Text("💛 Every cat's wish granted!").font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(accent)
                }
                if s.celebrated {
                    Text("🎉 All the way round the world!").font(.system(size: 15, weight: .heavy, design: .rounded)).foregroundStyle(accent)
                }
                Button { trip.confirmNewTrip() } label: {
                    Label("Start a new trip…", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Color.black.opacity(0.07), in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 10)
                .help("Clear everything and start again (File ▸ New Trip, ⌘N)")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func stat(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).frame(width: 24).foregroundStyle(accent)
            Text(text).font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(Paint.ink)
        }
    }
}

extension Pour {
    var kindName: String {
        switch kind {
        case .red: "Red wine"
        case .white: "White wine"
        case .rose: "Rosé"
        case .sparkling: "Sparkling wine"
        case .sweet: "Sweet wine"
        case .other: "Local drink"
        }
    }
}

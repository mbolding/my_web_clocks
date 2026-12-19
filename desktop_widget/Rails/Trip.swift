// Trip — where the cat is, what it has seen and tasted, and the journey under way. Saved to
// the app's defaults after every change, so the trip carries on next time.

import SwiftUI

enum Screen: Equatable { case welcome, map, city }

/// What a city screen can point at, for the keyboard and the controller.
enum CityItem: Hashable {
    case dish(Int), pour, friend, back, journal
}

final class Trip: ObservableObject {
    struct Saved: Codable {
        var name = "Biscuit"
        var coat = Coat.orange
        var here = "london"
        var visited: [String] = []
        var tasted: [String] = []
        var sipped: [String] = []
        var friends: [String] = []
        var trains = 0, flights = 0
        var km = 0.0
        var started = false
        var celebrated = false
    }

    struct Journey {
        var legs: [Link]
        var stops: [String]
        var leg = 0
        var legStart: Double
        var from: City { World.city(stops[leg]) }
        var to: City { World.city(stops[leg + 1]) }
        var link: Link { legs[leg] }
        var length: Double { link.mode == .train ? 4.2 : 5.2 }
    }

    /// Something happening at the table: the cat eating, or meeting the local cat.
    struct Moment {
        enum Kind: Equatable { case dish(Dish), pour(Pour), friend }
        var kind: Kind
        var start: Double
        var first: Bool
        static let eat = 2.0, react = 2.6
    }

    @Published var saved = Saved() { didSet { save() } }
    @Published var screen: Screen = .welcome
    @Published var journey: Journey?
    @Published var moment: Moment?
    @Published var showJournal = false
    /// The name and coat being chosen on the welcome screen.
    @Published var draftName = "Biscuit"
    @Published var draftCoat = Coat.orange
    @Published var journalTab = 0
    /// A line at the foot of the screen, and when it went up.
    @Published var caption: (text: String, at: Double)?
    @Published var hover: AnyHashable?
    /// What the keyboard or controller is pointing at, if it has been used.
    @Published var focus: AnyHashable?
    @Published var muted = UserDefaults.standard.bool(forKey: "muted") {
        didSet { UserDefaults.standard.set(muted, forKey: "muted"); sounds.muted = muted }
    }

    private(set) var clock = 0.0
    private var lastDate: Date?
    let sounds = Sounds()
    let pads = Pads()

    init() {
        if let data = UserDefaults.standard.data(forKey: "trip"),
           let old = try? JSONDecoder().decode(Saved.self, from: data) {
            saved = old
        }
        sounds.muted = muted
        draftName = saved.name
        draftCoat = saved.coat
        screen = saved.started ? .map : .welcome
    }

    private func save() {
        if let data = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(data, forKey: "trip") }
    }

    var here: City { World.city(saved.here) }

    // MARK: Starting

    func start(name: String, coat: Coat) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        saved.name = trimmed.isEmpty ? "Biscuit" : String(trimmed.prefix(18))
        saved.coat = coat
        if !saved.started {
            saved.started = true
            arrive(at: saved.here)
        } else {
            screen = .map
        }
        sounds.play(.meow)
    }

    func newTrip() {
        let keep = (saved.name, saved.coat)
        saved = Saved()
        (saved.name, saved.coat) = keep
        journey = nil
        moment = nil
        showJournal = false
        screen = .welcome
    }

    func changeCat() {
        showJournal = false
        draftName = saved.name
        draftCoat = saved.coat
        screen = .welcome
    }

    // MARK: Ticking

    func tick(_ date: Date) {
        let dt = lastDate.map { min(0.1, date.timeIntervalSince($0)) } ?? 0
        lastDate = date
        clock += dt
        pads.poll(self)
        if var j = journey, clock - j.legStart >= j.length {
            let link = j.link
            let km = World.distance(j.from, j.to)
            saved.km += km
            if link.mode == .train { saved.trains += 1 } else { saved.flights += 1 }
            if j.leg + 1 < j.legs.count {
                j.leg += 1
                j.legStart = clock
                journey = j
                // Passing through: it counts as a visit.
                visit(j.from.id, quietly: true)
                sounds.play(j.link.mode == .train ? .chuff : .whoosh)
            } else {
                journey = nil
                arrive(at: j.to.id)
            }
        }
        if let m = moment, clock - m.start > Moment.eat + Moment.react + 0.4 {
            moment = nil
        }
        if let c = caption, clock - c.at > 7 { caption = nil }
    }

    // MARK: Travel

    /// The cities on the shortest way from here to there, counting stops, here first.
    func route(to id: String) -> [String] {
        var back: [String: String] = [saved.here: saved.here]
        var queue = [saved.here]
        while !queue.isEmpty {
            let at = queue.removeFirst()
            if at == id { break }
            for link in World.links(from: at) {
                let next = link.other(at)
                if back[next] == nil { back[next] = at; queue.append(next) }
            }
        }
        guard back[id] != nil else { return [] }
        var path = [id]
        while path[0] != saved.here { path.insert(back[path[0]]!, at: 0) }
        return path
    }

    func travel(to id: String) {
        guard journey == nil, id != saved.here else {
            if id == saved.here { screen = .city }
            return
        }
        let stops = route(to: id)
        guard stops.count > 1 else { return }
        let legs = zip(stops, stops.dropFirst()).compactMap { World.link($0, $1) }
        journey = Journey(legs: legs, stops: stops, legStart: clock)
        screen = .map
        moment = nil
        hover = nil
        focus = nil
        sounds.play(legs[0].mode == .train ? .chuff : .whoosh)
        let names = stops.dropFirst().map { World.city($0).name }
        say(stops.count > 2 ? "Off to \(names.last!), by way of \(names.dropLast().joined(separator: " and "))."
            : legs[0].mode == .train ? "All aboard for \(names[0])!" : "Up, up and away to \(names[0])!")
    }

    private func visit(_ id: String, quietly: Bool) {
        if !saved.visited.contains(id) { saved.visited.append(id) }
        saved.here = id
    }

    private func arrive(at id: String) {
        let new = !saved.visited.contains(id)
        visit(id, quietly: false)
        screen = .city
        focus = nil
        hover = nil
        sounds.play(.arrive)
        let city = World.city(id)
        say(new ? "Welcome to \(city.name)! A new sticker for the journal: \(city.landmarkName.lowercased())."
                : "Back in \(city.name).")
        if saved.visited.count == World.cities.count && !saved.celebrated {
            saved.celebrated = true
            say("Every city visited! \(saved.name) has been all the way round the world.")
        }
    }

    // MARK: At the table

    func taste(_ dish: Dish) {
        guard moment == nil else { return }
        let first = !saved.tasted.contains(dish.id)
        if first { saved.tasted.append(dish.id) }
        moment = Moment(kind: .dish(dish), start: clock, first: first)
        sounds.play(.nom)
        let name = saved.name
        let line: String
        switch dish.reaction {
        case .love: line = "\(name) loves the \(dish.name.lowercased())!"
        case .wow: line = "\(name) can't believe how good the \(dish.name.lowercased()) is!"
        case .spicy: line = "Hot hot hot! \(name)'s whiskers puff right out, then back for more \(dish.name.lowercased())."
        case .cozy: line = "\(name) has a warm, sleepy moment over the \(dish.name.lowercased())."
        case .tidy: line = "\(name) finishes the \(dish.name.lowercased()) and licks every crumb off a paw."
        }
        say(line + " " + dish.about, after: Moment.eat)
    }

    func sip(_ pour: Pour) {
        guard moment == nil else { return }
        let first = !saved.sipped.contains(pour.id)
        if first { saved.sipped.append(pour.id) }
        moment = Moment(kind: .pour(pour), start: clock, first: first)
        sounds.play(.clink)
        let line = pour.isWine
            ? "A glass of \(pour.name) for you, and a saucer of cream for \(saved.name). Cheers!"
            : "A \(pour.name) for you. \(saved.name) sniffs it and settles for a saucer of cream."
        say(line + " " + pour.about, after: 0.6)
    }

    func meet() {
        guard moment == nil else { return }
        let city = here
        let first = !saved.friends.contains(city.id)
        if first { saved.friends.append(city.id) }
        moment = Moment(kind: .friend, start: clock, first: first)
        sounds.play(.purr)
        say(first ? "\(city.cat.name) says \"\(city.hello)\" and touches noses with \(saved.name). A new friend for the journal!"
                  : "\(city.cat.name) is happy to see \(saved.name) again.", after: 0.5)
    }

    func say(_ text: String, after delay: Double = 0) {
        caption = (text, clock + delay)
    }

    func activate(_ item: CityItem) {
        let city = here
        switch item {
        case .dish(let i): if i < city.dishes.count { taste(city.dishes[i]) }
        case .pour: if let p = World.pour(city.id) { sip(p) }
        case .friend: meet()
        case .back: screen = .map; focus = nil
        case .journal: showJournal = true
        }
    }

    // MARK: Counting

    var stickers: Int { saved.visited.count }
    var tastedCount: Int { saved.tasted.count }
    var hotTasted: Int { saved.tasted.filter { (World.spice[$0] ?? 0) > 0 }.count }
    static let hotTotal = World.allDishes.filter { $0.spice > 0 }.count
}

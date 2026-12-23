// Trip — where the cat is, what it has seen and tasted, and the journey under way. Saved to
// the app's defaults after every change, so the trip carries on next time.

import SwiftUI
import AppKit

enum Screen: Equatable { case welcome, map, city, shift, quiz }

/// What a city screen can point at, for the keyboard and the controller.
enum CityItem: Hashable {
    case dish(Int), pack(Int), pour, friend, shift, shop, quiz, back, journal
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
        /// Fish coins, for fares and for packing treats.
        var coins = Trip.startingCoins
        /// The treats being carried, as dish ids, at most `satchelSize`.
        var satchel: [String] = []
        /// What each befriended cat has asked for, by city, as a dish id.
        var wishes: [String: String] = [:]
        /// The cities whose cat has had its wish.
        var granted: [String] = []
        var shifts = 0
        var bestShift = 0
        var bestStreak = 0
        var allGranted = false
        var quizzes = 0
        var bestQuiz = 0
        /// Meals chosen from the cart on long flights.
        var dinners = 0
        /// For the badges: the longest single journey in km, and the most legs in one.
        var longestTrip = 0.0
        var mostLegs = 0
        var badges: [String] = []
        var badgesSeeded = false
        /// The cities whose postcard has been read. A city first reached as a stop on the way
        /// somewhere keeps its postcard until the cat comes back and sits down there.
        var postcards: [String] = []
        var postcardsSeeded = true
        /// Keepsakes bought at the cities' stalls, and the ones being worn, one per place at most.
        var keepsakes: [String] = []
        var wearing: [String] = []

        init() {}

        // Read field by field, so a trip saved by an older version still loads.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let d = Saved()
            name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
            coat = try c.decodeIfPresent(Coat.self, forKey: .coat) ?? d.coat
            here = try c.decodeIfPresent(String.self, forKey: .here) ?? d.here
            visited = try c.decodeIfPresent([String].self, forKey: .visited) ?? []
            tasted = try c.decodeIfPresent([String].self, forKey: .tasted) ?? []
            sipped = try c.decodeIfPresent([String].self, forKey: .sipped) ?? []
            friends = try c.decodeIfPresent([String].self, forKey: .friends) ?? []
            trains = try c.decodeIfPresent(Int.self, forKey: .trains) ?? 0
            flights = try c.decodeIfPresent(Int.self, forKey: .flights) ?? 0
            km = try c.decodeIfPresent(Double.self, forKey: .km) ?? 0
            started = try c.decodeIfPresent(Bool.self, forKey: .started) ?? false
            celebrated = try c.decodeIfPresent(Bool.self, forKey: .celebrated) ?? false
            coins = try c.decodeIfPresent(Int.self, forKey: .coins) ?? d.coins
            satchel = try c.decodeIfPresent([String].self, forKey: .satchel) ?? []
            wishes = try c.decodeIfPresent([String: String].self, forKey: .wishes) ?? [:]
            granted = try c.decodeIfPresent([String].self, forKey: .granted) ?? []
            shifts = try c.decodeIfPresent(Int.self, forKey: .shifts) ?? 0
            bestShift = try c.decodeIfPresent(Int.self, forKey: .bestShift) ?? 0
            bestStreak = try c.decodeIfPresent(Int.self, forKey: .bestStreak) ?? 0
            allGranted = try c.decodeIfPresent(Bool.self, forKey: .allGranted) ?? false
            quizzes = try c.decodeIfPresent(Int.self, forKey: .quizzes) ?? 0
            bestQuiz = try c.decodeIfPresent(Int.self, forKey: .bestQuiz) ?? 0
            dinners = try c.decodeIfPresent(Int.self, forKey: .dinners) ?? 0
            longestTrip = try c.decodeIfPresent(Double.self, forKey: .longestTrip) ?? 0
            mostLegs = try c.decodeIfPresent(Int.self, forKey: .mostLegs) ?? 0
            badges = try c.decodeIfPresent([String].self, forKey: .badges) ?? []
            badgesSeeded = try c.decodeIfPresent(Bool.self, forKey: .badgesSeeded) ?? false
            postcards = try c.decodeIfPresent([String].self, forKey: .postcards) ?? []
            // A save from before postcards: count the cities already visited as read.
            postcardsSeeded = try c.decodeIfPresent(Bool.self, forKey: .postcardsSeeded) ?? false
            if !postcardsSeeded { postcards = visited; postcardsSeeded = true }
            keepsakes = try c.decodeIfPresent([String].self, forKey: .keepsakes) ?? []
            wearing = try c.decodeIfPresent([String].self, forKey: .wearing) ?? []
        }
    }

    static let startingCoins = 60
    static let satchelSize = 3
    static let packPrice = 4

    struct Journey {
        var legs: [Link]
        var stops: [String]
        var leg = 0
        var legStart: Double
        var from: City { World.city(stops[leg]) }
        var to: City { World.city(stops[leg + 1]) }
        var link: Link { legs[leg] }
        var length: Double { link.mode == .train ? 4.2 : 5.2 }
        /// Dinner service on a long flight: offered, then chosen and eaten.
        var meal: Meal?
        var dined = false
    }

    /// The cart comes round on flights at least this long, with two dishes from where the plane is going.
    static let dinnerKm = 4500.0
    static let dinnerEat = 2.6
    struct Meal {
        var options: [Dish]
        var chosen: Int?
        var at = 0.0
    }

    /// Something happening at the table: the cat eating, or meeting the local cat.
    struct Moment {
        enum Kind: Equatable { case dish(Dish), pour(Pour), friend, gift(Dish, Int), keepsake(String) }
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
    @Published var shift: Shift?
    @Published var quiz: Quiz?
    /// A treat clicked once in the satchel, waiting for a second click to be eaten.
    var snackArmed: (slot: Int, at: Double)?
    /// Where to go back to when the quiz is done.
    var quizFrom: Screen = .map
    /// The name and coat being chosen on the welcome screen.
    @Published var draftName = "Biscuit"
    @Published var draftCoat = Coat.orange
    @Published var journalTab = 0
    /// A city's food story, shown as a postcard: on the first visit, or from its journal sticker.
    @Published var postcard: String?
    /// Badges just earned, shown one at a time.
    @Published var toasts: [String] = []
    var toastAt: Double?
    /// A line at the foot of the screen, and when it went up.
    @Published var caption: (text: String, at: Double)?
    /// What the caption shows until a line that has to wait comes due.
    var waiting: String?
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
        for id in saved.friends where saved.wishes[id] == nil && !saved.granted.contains(id) {
            saved.wishes[id] = pickWish(for: id)
        }
        sounds.muted = muted
        draftName = saved.name
        draftCoat = saved.coat
        screen = saved.started ? .map : .welcome
    }

    private func save() {
        guard !MapArt.preview else { return }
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

    /// Asks first, since the whole journal goes.
    func confirmNewTrip() {
        let alert = NSAlert()
        alert.messageText = "Start a new trip?"
        alert.informativeText = "The journal, coins, satchel and cat friends will all be cleared, and you can pick a cat and a name again."
        alert.addButton(withTitle: "New Trip")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { newTrip() }
    }

    func newTrip() {
        postcard = nil
        toasts = []
        toastAt = nil
        let keep = (saved.name, saved.coat)
        saved = Saved()
        (saved.name, saved.coat) = keep
        draftName = keep.0
        draftCoat = keep.1
        journey = nil
        moment = nil
        shift = nil
        quiz = nil
        caption = nil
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
        let dt = lastDate.map { min(0.5, date.timeIntervalSince($0)) } ?? 0
        lastDate = date
        // Reading the journal in the middle of a shift stops the café's clock.
        if !(shift != nil && showJournal) { clock += dt }
        pads.poll(self)
        tickShift()
        tickDinner(dt)
        checkBadges()
        tickToasts()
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
                let total = zip(j.stops, j.stops.dropFirst()).reduce(0.0) { $0 + World.distance(World.city($1.0), World.city($1.1)) }
                saved.longestTrip = max(saved.longestTrip, total)
                saved.mostLegs = max(saved.mostLegs, j.legs.count)
                arrive(at: j.to.id)
            }
        }
        if let m = moment, clock - m.start > Moment.eat + Moment.react + 0.4 {
            moment = nil
        }
        if let c = caption, clock - c.at > 10 { caption = nil }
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
            if id == saved.here {
                screen = .city
                // Left unread, say by quitting with it open: bring it out again.
                if !saved.postcards.contains(id) { postcard = id }
            }
            return
        }
        let stops = route(to: id)
        guard stops.count > 1 else { return }
        let legs = zip(stops, stops.dropFirst()).compactMap { World.link($0, $1) }
        let cost = fare(stops)
        guard saved.coins >= cost else {
            sounds.play(.tap)
            say("The fare to \(World.city(id).name) is \(cost) fish coins and \(saved.name) has \(saved.coins). Work a café shift, or deliver a treat, to earn more.")
            return
        }
        saved.coins -= cost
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

    /// Fish coins for one leg: trains are cheap, planes dear, and further costs more.
    static func fare(_ link: Link) -> Int {
        let km = World.distance(World.city(link.a), World.city(link.b))
        return link.mode == .train ? 3 + Int((km / 200).rounded()) : 9 + Int((km / 100).rounded())
    }

    func fare(_ stops: [String]) -> Int {
        zip(stops, stops.dropFirst()).compactMap { World.link($0, $1) }.reduce(0) { $0 + Trip.fare($1) }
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
        // Only this city's own postcard, never one from a stop passed through on the way.
        let unread = !saved.postcards.contains(id)
        postcard = unread ? id : nil
        var line = new ? "Welcome to \(city.name)! A new sticker and a postcard for the journal: \(city.landmarkName.prefix(1).lowercased() + city.landmarkName.dropFirst())."
                 : unread ? "Back in \(city.name), and its postcard has been waiting for you."
                          : "Back in \(city.name)."
        if let wish = saved.wishes[id], saved.satchel.contains(wish) {
            line += " \(city.cat.name) can smell the \(World.dish(wish).inWords) in the satchel! Click \(city.cat.name) to give it."
        }
        if saved.visited.count == World.cities.count && !saved.celebrated {
            saved.celebrated = true
            line += " That's every city visited! \(saved.name) has been all the way round the world."
        }
        say(line)
    }

    // MARK: At the table

    /// Tasting or sipping can cut into another taste or sip (the cat happily switches plates),
    /// but not into meeting a cat or giving a treat.
    var canEat: Bool {
        guard let m = moment else { return true }
        switch m.kind { case .dish, .pour: return true; default: return false }
    }

    func taste(_ dish: Dish) {
        guard canEat else { return }
        let first = !saved.tasted.contains(dish.id)
        if first { saved.tasted.append(dish.id) }
        moment = Moment(kind: .dish(dish), start: clock, first: first)
        sounds.play(.nom)
        let name = saved.name
        let line: String
        switch dish.reaction {
        case .love: line = "\(name) loves the \(dish.inWords)!"
        case .wow: line = "\(name) can't get over the \(dish.inWords)!"
        case .spicy: line = "Hot hot hot! \(name)'s whiskers puff right out, then back for more \(dish.inWords)."
        case .cozy: line = "\(name) has a warm, sleepy moment over the \(dish.inWords)."
        case .tidy: line = "\(name) finishes the \(dish.inWords) and licks every crumb off a paw."
        }
        say(line + " " + dish.about, after: Moment.eat, meanwhile: "\(name) tucks into the \(dish.inWords)…")
    }

    func sip(_ pour: Pour) {
        guard canEat else { return }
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
        let cat = city.cat.name
        if !saved.friends.contains(city.id) {
            saved.friends.append(city.id)
            let wish = pickWish(for: city.id)
            saved.wishes[city.id] = wish
            moment = Moment(kind: .friend, start: clock, first: true)
            sounds.play(.purr)
            say("\(cat) says \"\(city.hello)\" and touches noses with \(saved.name). \(wishLine(city.id))", after: 0.5)
            return
        }
        if let wish = saved.wishes[city.id], let slot = saved.satchel.firstIndex(of: wish) {
            saved.satchel.remove(at: slot)
            let dish = World.dish(wish)
            let reward = Trip.reward(dish: dish, to: city)
            saved.coins += reward
            saved.wishes[city.id] = nil
            saved.granted.append(city.id)
            moment = Moment(kind: .gift(dish, reward), start: clock, first: true)
            sounds.play(.arrive)
            var line = "\(cat) is over the moon with the \(dish.inWords)! \(reward) fish coins, and a best friend for life."
            if saved.granted.count == World.cities.count && !saved.allGranted {
                saved.allGranted = true
                line += " Every cat's wish is granted! \(saved.name) is the most beloved traveller in the world."
            }
            say(line, after: 0.3)
            return
        }
        moment = Moment(kind: .friend, start: clock, first: false)
        sounds.play(.purr)
        say(saved.granted.contains(city.id) ? "\(cat) purrs and rubs against \(saved.name). Best friends." : wishLine(city.id), after: 0.5)
    }

    /// A dish from somewhere else for a city's cat to wish for, preferring ones no other cat wants yet.
    func pickWish(for id: String) -> String {
        let wanted = Set(saved.wishes.values)
        let choices = World.cities.filter { $0.id != id }.flatMap(\.dishes).map(\.id)
        let fresh = choices.filter { !wanted.contains($0) }
        return (fresh.isEmpty ? choices : fresh).randomElement() ?? choices[0]
    }

    func wishLine(_ id: String) -> String {
        guard let wish = saved.wishes[id] else { return "" }
        let dish = World.dish(wish)
        return "\(World.city(id).cat.name) dreams of \(dish.asWish) from \(World.home(of: wish).name). Bring some back for \(Trip.reward(dish: dish, to: World.city(id))) fish coins."
    }

    /// What a delivered treat is worth: more the further it came.
    static func reward(dish: Dish, to city: City) -> Int {
        29 + Int((World.distance(World.home(of: dish.id), city) / 58).rounded())
    }

    func pack(_ dish: Dish) {
        let wanted = Set(saved.wishes.values)
        var made = ""
        // Full, but packing something a cat wants: eat a treat nobody wants to make room.
        if saved.satchel.count >= Trip.satchelSize, wanted.contains(dish.id), saved.coins >= Trip.packPrice,
           let spare = saved.satchel.firstIndex(where: { !wanted.contains($0) }) {
            made = "\(saved.name) snacks on the \(World.dish(saved.satchel.remove(at: spare)).inWords) to make room. "
        }
        if saved.satchel.count >= Trip.satchelSize {
            say("The satchel is full. Click a treat in it, up in the corner, twice to snack on it and make room.")
            sounds.play(.tap)
        } else if saved.coins < Trip.packPrice {
            say("Packing a treat costs \(Trip.packPrice) fish coins. A café shift will earn some.")
            sounds.play(.tap)
        } else {
            saved.coins -= Trip.packPrice
            saved.satchel.append(dish.id)
            sounds.play(.clink)
            let who = saved.wishes.filter { $0.value == dish.id }.map { World.city($0.key).cat.name }
            say(made + "Packed \(dish.asWish) to go." + (who.isEmpty ? "" : " \(who.joined(separator: " and ")) will be thrilled!"))
        }
    }

    /// A click on a treat in the satchel: give it to the cat here if it's the one they wish for,
    /// otherwise snack on it, but only on a second click, so a treat isn't eaten by mistake.
    func useSatchel(_ slot: Int) {
        guard slot < saved.satchel.count else { return }
        let id = saved.satchel[slot]
        let dish = World.dish(id)
        if screen == .city, journey == nil, saved.friends.contains(saved.here), saved.wishes[saved.here] == id {
            moment = nil
            meet()
            return
        }
        if let armed = snackArmed, armed.slot == slot, clock - armed.at < 5 {
            snackArmed = nil
            snack(slot)
            return
        }
        snackArmed = (slot, clock)
        sounds.play(.tap)
        let who = saved.wishes.filter { $0.value == id }.map { World.city($0.key) }
        if let city = who.first {
            say("\(city.cat.name) in \(city.name) is waiting for the \(dish.inWords): click \(city.cat.name) there to give it. Click the treat again if \(saved.name) would rather snack on it.")
        } else {
            say("Nobody is wishing for the \(dish.inWords). Click it again to snack on it and make room.")
        }
    }

    func snack(_ slot: Int) {
        guard slot < saved.satchel.count else { return }
        let dish = World.dish(saved.satchel.remove(at: slot))
        sounds.play(.nom)
        say("\(saved.name) snacks on the \(dish.inWords) from the satchel. Room for another treat.")
    }

    /// Puts a line in the caption. One that has to wait leaves `meanwhile`, or what was there, showing.
    func say(_ text: String, after delay: Double = 0, meanwhile: String? = nil) {
        if delay > 0 { waiting = meanwhile ?? caption.flatMap { clock >= $0.at ? $0.text : waiting } } else { waiting = nil }
        caption = (text, clock + delay)
    }

    func activate(_ item: CityItem) {
        let city = here
        switch item {
        case .dish(let i): if i < city.dishes.count { taste(city.dishes[i]) }
        case .pour: if let p = World.pour(city.id) { sip(p) }
        case .pack(let i): if i < city.dishes.count { pack(city.dishes[i]) }
        case .friend: meet()
        case .shift: startShift()
        case .shop: shop()
        case .quiz: startQuiz()
        case .back: screen = .map; focus = nil
        case .journal: showJournal = true
        }
    }

    // MARK: Counting

    var stickers: Int { saved.visited.count }
    var tastedCount: Int { saved.tasted.count }
    var wishesKnown: Int { saved.wishes.count + saved.granted.count }
    var hotTasted: Int { saved.tasted.filter { (World.spice[$0] ?? 0) > 0 }.count }
    static let hotTotal = World.allDishes.filter { $0.spice > 0 }.count
}

// MARK: Dinner in the air

extension Trip {
    func tickDinner(_ dt: Double) {
        guard var j = journey, j.link.mode == .plane else { return }
        if j.meal == nil, !j.dined, World.distance(j.from, j.to) >= Trip.dinnerKm, clock - j.legStart >= j.length * 0.4 {
            j.meal = Meal(options: Array(j.to.dishes.shuffled().prefix(2)))
            focus = AnyHashable(0)
            sounds.play(.clink)
        }
        if let m = j.meal {
            if m.chosen == nil {
                j.legStart += dt        // the plane waits in the clouds while the cat makes up its mind
            } else if clock - m.at > Trip.dinnerEat {
                j.meal = nil
                j.dined = true
            }
        }
        journey = j
    }

    func chooseDinner(_ i: Int) {
        guard var j = journey, var m = j.meal, m.chosen == nil, m.options.indices.contains(i) else { return }
        m.chosen = i
        m.at = clock
        j.meal = m
        journey = j
        focus = nil
        saved.dinners += 1
        sounds.play(.nom)
        say("\(saved.name) picks the \(m.options[i].inWords), a taste of \(j.to.name) before landing, and eats every bite above the clouds.")
        save()
    }
}

// MARK: Postcards

extension Trip {
    /// Puts the postcard in the journal. A city passed through on the way keeps its own until
    /// the cat sits down there.
    func closePostcard() {
        if let id = postcard, !saved.postcards.contains(id) { saved.postcards.append(id) }
        postcard = nil
    }
}

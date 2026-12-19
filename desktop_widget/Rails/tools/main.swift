// A bot that plays Cat on the Rails through the game's own Trip, for checking the balance after
// a rules change. It plays whole trips with a few kinds of player and prints what happened.
// Build and run it with Rails/tools/playtest.sh. Nothing is saved: it runs in preview mode.

import Foundation

setenv("CATRAILS_PREVIEW", "1", 1)
if CommandLine.arguments.contains("edge") { runEdge(); exit(failures == 0 ? 0 : 1) }

struct Style {
    let name: String
    /// Seconds between clicks in a café shift, and the chance a click is the right dish.
    let react: Double
    let accuracy: Double
    /// Chance of a right answer in the quiz.
    let quiz: Double
    /// Picks quiz rounds over café shifts when short of coins.
    let prefersQuiz: Bool
    /// Packs every wished-for dish it sees, or only plans one errand at a time.
    let planner: Bool
}

struct Result {
    var minutes = 0.0, travelMin = 0.0, shiftMin = 0.0, quizMin = 0.0
    var shifts = 0, shiftCoins = 0, quizzes = 0, quizCoins = 0, deliveries = 0, deliveryCoins = 0
    var trips = 0, served = 0, missed = 0, fares = 0, packs = 0, peakCoins = 0, stuck = 0, finished = false
    var shiftEarnings: [Int] = []
    var badges: [String] = [], postcards: [String] = [], dinners = 0, toasts = 0
}

final class Bot {
    let trip = Trip()
    let style: Style
    var r = Result()
    var date = Date()

    init(style: Style) {
        self.style = style
        trip.muted = true
        trip.newTrip()
        trip.start(name: "Bot", coat: .orange)
    }

    var dinnerWait = 0.0, postcardWait = 0.0
    var lastToast: String?
    func run(_ seconds: Double) {
        var left = seconds
        while left > 0 {
            let dt = min(0.1, left)
            date += dt
            trip.tick(date)
            // Dinner on a long flight: a moment to read the menu, then pick one.
            if let m = trip.journey?.meal, m.chosen == nil {
                dinnerWait += dt
                if dinnerWait > style.react * 2 { trip.chooseDinner(Int.random(in: 0..<m.options.count)); dinnerWait = 0 }
            }
            // Read each postcard for a few seconds, then put it in the journal.
            if let id = trip.postcard {
                postcardWait += dt
                if postcardWait > style.react * 4 { r.postcards.append(id); trip.press(.ok); postcardWait = 0 }
            }
            if let first = trip.toasts.first, first != lastToast { r.toasts += 1; lastToast = first }
            left -= dt
        }
        r.minutes += seconds / 60
        r.peakCoins = max(r.peakCoins, trip.saved.coins)
    }

    /// Whatever a player does at a table: say hello, deliver, taste, sip, and pack what's wished for.
    func atTable() {
        let city = trip.here
        for _ in 0..<2 {
            let before = trip.saved.coins, had = trip.saved.granted.count
            trip.meet(); run(3)
            if trip.saved.granted.count > had { r.deliveryCoins += trip.saved.coins - before }
        }
        for d in city.dishes where !trip.saved.tasted.contains(d.id) { trip.taste(d); run(3.5) }
        if let p = World.pour(city.id), !trip.saved.sipped.contains(p.id) { trip.sip(p); run(3) }
        // Pack dishes that a cat wishes for and that aren't already in the satchel.
        let wanted = Set(trip.saved.wishes.values)
        for d in city.dishes where wanted.contains(d.id) && !trip.saved.satchel.contains(d.id) {
            if !style.planner && trip.saved.satchel.count >= 2 { break }
            if trip.saved.satchel.count >= Trip.satchelSize { break }
            while trip.saved.coins < Trip.packPrice { earn() }
            let before = trip.saved.coins
            trip.pack(d); run(1.5)
            if trip.saved.coins < before { r.packs += 1 }
        }
        run(6) // looking around
    }

    func earn() {
        if style.prefersQuiz { quiz() } else { shift() }
    }

    func shift() {
        let start = r.minutes
        trip.startShift()
        run(2.6)
        var next = 0.0
        while let s = trip.shift, !s.over {
            if next <= 0 {
                let city = World.city(s.city)
                let n = s.items(city)
                let waiting = s.customers.filter { $0.left == nil && !$0.waiting.isEmpty }
                    .sorted { $0.patienceLeft(trip.clock) < $1.patienceLeft(trip.clock) }
                if let c = waiting.first {
                    let right = c.waiting[0]
                    let pick = Double.random(in: 0...1) < style.accuracy ? right : (0..<n).filter { $0 != right }.randomElement()!
                    trip.serve(pick)
                }
                next = style.react * Double.random(in: 0.7...1.3)
            }
            run(0.1)
            next -= 0.1
        }
        let earned = trip.shift?.earned ?? 0
        r.served += trip.shift?.served ?? 0
        r.missed += trip.shift?.missed ?? 0
        trip.endShift()
        r.shifts += 1
        r.shiftCoins += earned
        r.shiftEarnings.append(earned)
        r.shiftMin += r.minutes - start
        run(4)
    }

    func quiz() {
        let start = r.minutes
        trip.startQuiz()
        while let q = trip.quiz, !q.over {
            run(5) // reading
            let item = q.current
            let pick = Double.random(in: 0...1) < style.quiz ? item.answer : item.options.filter { $0 != item.answer }.randomElement()!
            trip.answer(pick)
            run(3)
            trip.nextQuestion()
        }
        let earned = trip.quiz?.earned ?? 0
        trip.endQuiz()
        r.quizzes += 1
        r.quizCoins += earned
        r.quizMin += r.minutes - start
    }

    /// Where to go next: deliver what's in the satchel, then fetch what's wished for, then meet new cats.
    func target() -> String? {
        let here = trip.saved.here
        func cost(_ id: String) -> Int { trip.fare(trip.route(to: id)) }
        let wishes = trip.saved.wishes
        let deliver = wishes.filter { trip.saved.satchel.contains($0.value) }.map(\.key)
        if let best = deliver.min(by: { cost($0) < cost($1) }) { return best }
        let fetch = wishes.values.map { World.home(of: $0).id }.filter { $0 != here }
        let unmet = World.cities.map(\.id).filter { !trip.saved.friends.contains($0) && $0 != here }
        // A planner meets cats nearby before going far for a treat.
        let options = (fetch + unmet)
        return options.min(by: { cost($0) < cost($1) })
    }

    func play(limitMinutes: Double = 600) -> Result {
        atTable()
        while r.minutes < limitMinutes {
            if trip.saved.granted.count == World.cities.count { r.finished = true; break }
            guard let next = target() else {
                print("  stuck at \(trip.saved.here): satchel \(trip.saved.satchel), wishes \(trip.saved.wishes)")
                r.stuck += 1; break
            }
            let stops = trip.route(to: next)
            let fare = trip.fare(stops)
            var tries = 0
            while trip.saved.coins < fare { earn(); tries += 1; if tries > 30 { r.stuck += 1; break } }
            let start = r.minutes
            trip.travel(to: next)
            guard trip.journey != nil else { r.stuck += 1; break }
            r.fares += fare
            r.trips += 1
            while trip.journey != nil { run(0.5) }
            r.travelMin += r.minutes - start
            atTable()
            // Deliveries counted from the journal.
            r.deliveries = trip.saved.granted.count
        }
        run(8); r.badges = trip.saved.badges; r.dinners = trip.saved.dinners
        return r
    }
}

let styles = [
    Style(name: "Quick & careful planner", react: 0.7, accuracy: 0.97, quiz: 0.8, prefersQuiz: false, planner: true),
    Style(name: "Relaxed player", react: 1.3, accuracy: 0.9, quiz: 0.6, prefersQuiz: false, planner: false),
    Style(name: "Slow, makes mistakes", react: 2.0, accuracy: 0.75, quiz: 0.45, prefersQuiz: false, planner: false),
    Style(name: "Quiz lover", react: 1.0, accuracy: 0.9, quiz: 0.7, prefersQuiz: true, planner: true),
]

let runs = Int(CommandLine.arguments.dropFirst().first ?? "") ?? 5
for style in styles {
    var all: [Result] = []
    for _ in 0..<runs { all.append(Bot(style: style).play()) }
    func avg(_ f: (Result) -> Double) -> String { String(format: "%.0f", all.map(f).reduce(0, +) / Double(all.count)) }
    let shiftPay = all.flatMap(\.shiftEarnings)
    print("== \(style.name) (\(runs) games)")
    print("  finished \(all.filter(\.finished).count)/\(runs), stuck \(all.map(\.stuck).reduce(0, +))")
    print("  minutes \(avg { $0.minutes }) (travel \(avg { $0.travelMin }), café \(avg { $0.shiftMin }), quiz \(avg { $0.quizMin }))")
    print("  shifts \(avg { Double($0.shifts) }) paying \(shiftPay.isEmpty ? "-" : "\(shiftPay.min()!)–\(shiftPay.max()!), mean \(shiftPay.reduce(0, +) / shiftPay.count)")")
    print("  quizzes \(avg { Double($0.quizzes) }) paying \(avg { Double($0.quizCoins) }) in all")
    print("  trips \(avg { Double($0.trips) }), delivery coins \(avg { Double($0.deliveryCoins) }), customers served \(avg { Double($0.served) / Double(max(1, $0.shifts)) }) / missed \(avg { Double($0.missed) / Double(max(1, $0.shifts)) }) a shift")
    let earnedAll = all.flatMap(\.badges)
    let never = Badge.all.filter { b in !earnedAll.contains(b.id) }.map(\.name)
    let sometimes = Badge.all.filter { b in let n = all.filter { $0.badges.contains(b.id) }.count; return n > 0 && n < all.count }.map(\.name)
    print("  badges \(avg { Double($0.badges.count) }) of \(Badge.all.count), toasts \(avg { Double($0.toasts) }); never: \(never.isEmpty ? "none" : never.joined(separator: ", ")); only sometimes: \(sometimes.isEmpty ? "none" : sometimes.joined(separator: ", "))")
    print("  postcards \(avg { Double(Set($0.postcards).count) }) (repeats \(all.map { $0.postcards.count - Set($0.postcards).count }.reduce(0, +))), dinners \(avg { Double($0.dinners) })")
    print("  fares \(avg { Double($0.fares) }), packs \(avg { Double($0.packs) }), peak coins \(avg { Double($0.peakCoins) }), wishes granted \(avg { Double($0.deliveries) })")
}

// Edge cases, a keyboard-only game and a wandering player, for playtest.sh edge.

import Foundation

var failures = 0
func check(_ ok: Bool, _ what: String) {
    print("  \(ok ? "ok  " : "FAIL") \(what)")
    if !ok { failures += 1 }
}

extension Bot {
    /// Presses until `done` holds, at most `limit` times; true if it got there.
    func press(_ p: Press, until done: () -> Bool, limit: Int = 40) -> Bool {
        for _ in 0..<limit {
            if done() { return true }
            trip.press(p); run(0.15)
        }
        return done()
    }
    func focused(_ item: CityItem) -> Bool { trip.focus == AnyHashable(item) }
    func waitMoment() { while trip.moment != nil { run(0.2) } }
    func travel(_ id: String) {
        trip.saved.coins += 999
        trip.travel(to: id)
        while trip.journey != nil { run(0.5) }
        trip.saved.coins -= 999
    }
}

func runEdge() {
    let style = Style(name: "edge", react: 1, accuracy: 0.9, quiz: 0.7, prefersQuiz: false, planner: true)

    print("== Edge cases")
    do {
        let b = Bot(style: style)
        let t = b.trip
        check(t.screen == .city && t.saved.here == "london", "a new trip starts at the table in London")
        let coins = t.saved.coins
        t.startShift(); b.run(10); t.endShift()
        check(t.saved.coins == coins && t.screen == .city && t.shift == nil, "leaving a shift early pays nothing and goes back to the table")
        t.startQuiz(); t.answer(t.quiz!.current.answer); t.endQuiz()
        check(t.saved.coins == coins && t.screen == .city && t.quiz == nil, "leaving a quiz early pays nothing and goes back to the table")
        t.startQuiz()
        while let q = t.quiz, !q.over { t.answer(q.current.answer); t.nextQuestion() }
        let perfect = t.quiz!.earned
        t.endQuiz()
        check(t.saved.coins == coins + perfect, "a perfect quiz pays \(perfect)")
        // Satchel full.
        t.saved.coins = 100
        for d in t.here.dishes { t.pack(d) }
        t.pack(t.here.dishes[0])
        check(t.saved.satchel.count == Trip.satchelSize && t.saved.coins == 100 - 3 * Trip.packPrice, "a full satchel takes no fourth treat and charges for none")
        do {
            let keep = t.saved
            t.saved.wishes["paris"] = World.city("tokyo").dishes[0].id
            t.saved.satchel = t.here.dishes.map(\.id)
            b.travel("tokyo")
            t.saved.coins = 50
            t.pack(World.city("tokyo").dishes[0])
            check(t.saved.satchel.count == 3 && t.saved.satchel.contains(World.city("tokyo").dishes[0].id), "a full satchel makes room for a wished-for treat by eating one nobody wants")
            t.saved = keep
            b.travel("london")
        }
        // Snacking needs two clicks; giving needs one.
        t.useSatchel(0)
        check(t.saved.satchel.count == 3, "one click on a satchel treat doesn't eat it")
        t.useSatchel(0)
        check(t.saved.satchel.count == 2, "a second click does")
        t.useSatchel(0); b.run(6); t.useSatchel(0)
        check(t.saved.satchel.count == 2, "two clicks far apart don't eat it")
        // No coins.
        t.saved.coins = 0
        t.pack(t.here.dishes[0])
        check(t.saved.satchel.count == 2, "packing with no coins does nothing")
        t.travel(to: "sydney")
        check(t.journey == nil && t.caption?.text.contains("fare") == true, "travelling with no coins explains the fare")
        t.startShift()
        check(t.shift != nil, "a shift can always be started, so nobody is stuck")
        t.endShift()
        // A new trip in the middle of a journey.
        t.saved.coins = 500
        t.travel(to: "tokyo"); b.run(1)
        t.newTrip()
        check(t.journey == nil && t.screen == .welcome && t.saved.coins == Trip.startingCoins && t.saved.satchel.isEmpty, "a new trip mid-journey starts clean")
        t.start(name: "Again", coat: .tuxedo)
        check(t.screen == .city && t.saved.visited == ["london"], "and goes back to London")
        // Granting a wish: meet, carry, give from the satchel.
        t.meet(); b.waitMoment()
        let wish = t.saved.wishes["london"]!
        let home = World.home(of: wish).id
        t.saved.coins = 999
        t.travel(to: home); while t.journey != nil { b.run(0.5) }
        t.pack(World.dish(wish))
        t.travel(to: "london"); while t.journey != nil { b.run(0.5) }
        check(t.caption?.text.contains("smell") == true, "arriving with a wished-for treat says so")
        let before = t.saved.coins
        t.useSatchel(t.saved.satchel.firstIndex(of: wish)!)
        check(t.saved.granted == ["london"] && t.saved.coins > before, "clicking the treat in the satchel gives it to the cat who wished for it")
        t.meet(); b.waitMoment()
        check(t.saved.granted == ["london"], "meeting a granted cat again gives nothing twice")
    }

    print("== Postcards")
    do {
        let b = Bot(style: style)
        let t = b.trip
        t.closePostcard()
        t.saved.coins += 5000
        func go(_ id: String) { t.travel(to: id); while t.journey != nil { b.date += 0.1; t.tick(b.date); if t.journey?.meal?.chosen == nil { t.chooseDinner(0) } } }
        go("mumbai"); t.closePostcard()
        t.saved.visited.removeAll { $0 == "bangkok" }
        check(t.route(to: "sydney") == ["mumbai", "bangkok", "sydney"], "Mumbai to Sydney goes by way of Bangkok")
        go("sydney")
        check(t.postcard == "sydney", "Sydney's postcard opens in Sydney")
        t.closePostcard()
        check(t.postcard == nil, "and Bangkok's doesn't follow it there")
        check(t.saved.visited.contains("bangkok") && !t.saved.postcards.contains("bangkok"), "passing through Bangkok gives its sticker, not its postcard")
        go("bangkok")
        check(t.postcard == "bangkok", "a stop in Bangkok brings its postcard")
        t.postcard = nil; t.screen = .map; t.travel(to: "bangkok")
        check(t.postcard == "bangkok", "one left unread comes back at the table in the same city")
        t.closePostcard(); t.screen = .map; t.travel(to: "bangkok")
        check(t.postcard == nil, "and a read one doesn't")
    }

    print("== Keyboard and controller only")
    do {
        let b = Bot(style: style)
        let t = b.trip
        t.newTrip()
        check(t.screen == .welcome, "welcome screen")
        _ = b.press(.right, until: { t.draftCoat == .tuxedo }, limit: 12)
        t.press(.ok); b.run(1)
        check(t.screen == .city && t.saved.coat == .tuxedo, "pick a coat and start with the arrow keys and Return")
        check(t.postcard == "london", "London's postcard opens on arrival")
        t.press(.right); t.press(.ok)
        check(t.postcard == nil, "arrows do nothing behind it, and Return puts it in the journal")
        var reached: [String] = []
        for item in [CityItem.dish(0), .pack(0), .dish(1), .pack(1), .dish(2), .pack(2), .pour, .friend, .shift, .quiz, .journal, .back] {
            if b.press(.right, until: { b.focused(item) }) { reached.append("\(item)") }
        }
        check(reached.count == 12, "every table item can be reached with the arrows (\(reached.count) of 12)")
        _ = b.press(.right, until: { b.focused(.friend) }); t.press(.ok); b.waitMoment()
        check(t.saved.friends.contains("london"), "say hello with Return")
        _ = b.press(.right, until: { b.focused(.dish(1)) }); t.press(.ok); b.waitMoment()
        check(t.saved.tasted.contains(t.here.dishes[1].id), "taste a dish with Return")
        _ = b.press(.right, until: { b.focused(.quiz) }); t.press(.ok); b.run(0.5)
        check(t.screen == .quiz, "open the quiz from the table")
        while let q = t.quiz, !q.over {
            let target = q.current.options.firstIndex(of: q.current.answer)!
            t.press(.ok)                              // focus the first answer
            _ = b.press(.right, until: { (t.focus?.base as? Int) == target }, limit: 5)
            t.press(.ok); b.run(0.2); t.press(.ok); b.run(0.2)
        }
        check(t.quiz?.right == Quiz.length, "answer a whole quiz with the arrows (\(t.quiz?.right ?? -1) right)")
        t.press(.ok); b.run(0.3)
        check(t.screen == .city, "collect and go back to the table")
        _ = b.press(.right, until: { b.focused(.shift) }); t.press(.ok); b.run(3)
        check(t.screen == .shift, "start a shift")
        while let s = t.shift, !s.over {
            if let c = s.customers.filter({ $0.left == nil && !$0.waiting.isEmpty }).min(by: { $0.patienceLeft(t.clock) < $1.patienceLeft(t.clock) }) {
                t.press(.serve(c.waiting[0]))
            }
            b.run(1.0)
        }
        check((t.shift?.served ?? 0) > 10, "serve with the number keys (\(t.shift?.served ?? 0) served)")
        t.press(.ok); b.run(0.3)
        t.press(.back); b.run(0.3)
        check(t.screen == .map, "back to the map with Escape")
        _ = b.press(.right, until: { (t.focus?.base as? String) == "paris" })
        t.press(.ok)
        check(t.journey != nil, "pick Paris on the map with the arrows and go")
        while t.journey != nil { b.run(0.5) }
        check(t.saved.here == "paris" && t.screen == .city, "arrive at the table in Paris")
        check(t.postcard == "paris" && !World.story("paris").isEmpty, "a postcard with its story comes with the first visit to Paris")
        t.press(.back)
        t.saved.coins += 500
        t.press(.back); b.run(0.3)
        _ = b.press(.right, until: { (t.focus?.base as? String) == "newyork" }); t.press(.ok)
        var waited = 0.0
        while t.journey?.meal == nil && t.journey != nil { b.run(0.1) }
        while waited < 20 && t.journey?.meal?.chosen == nil { for _ in 0..<5 { b.date += 0.1; t.tick(b.date) }; waited += 0.5 }
        check(t.journey?.meal != nil && t.journey?.meal?.chosen == nil, "the dinner cart waits as long as it takes")
        t.press(.right); t.press(.ok)
        check(t.saved.dinners == 1, "choose dinner with the arrows and Return")
        while t.journey != nil { b.run(0.5) }
        check(t.saved.here == "newyork", "and the plane lands after dinner")
        b.run(0.2)
        check(t.saved.badges.contains("longhaul") && t.saved.badges.contains("km1000"), "a long flight earns the Long haul and First thousand badges")
        check(!t.toasts.isEmpty, "with a toast to say so")
        t.press(.ok)
        t.press(.journal); b.run(0.2)
        check(t.showJournal, "open the journal")
        t.press(.right); t.press(.right)
        t.press(.back)
        check(!t.showJournal, "turn its pages and close it")
    }

    print("== Wandering players: random routes, packing on a whim, snacking by mistake")
    for g in 0..<5 {
        let b = Bot(style: Style(name: "wander", react: 1.2, accuracy: 0.85, quiz: 0.6, prefersQuiz: g % 2 == 1, planner: false))
        let t = b.trip
        var trips = 0, minutes = 0.0
        while t.saved.granted.count < World.cities.count && b.r.minutes < 900 {
            b.atTable()
            if Double.random(in: 0...1) < 0.3, let d = t.here.dishes.randomElement() { t.pack(d) }
            if !t.saved.satchel.isEmpty, Double.random(in: 0...1) < 0.1 { t.useSatchel(0); t.useSatchel(0) }
            // Mostly it heads somewhere useful, but one trip in four goes anywhere.
            let next = Double.random(in: 0...1) < 0.75 ? (b.target() ?? World.cities.randomElement()!.id) : World.cities.filter { $0.id != t.saved.here }.randomElement()!.id
            let fare = t.fare(t.route(to: next))
            while t.saved.coins < fare { b.earn() }
            t.travel(to: next); trips += 1
            while t.journey != nil { b.run(0.5) }
            minutes = b.r.minutes
        }
        print(String(format: "  game %d: %@ in %.0f min, %d trips, %d shifts, %d quizzes, %d wishes", g + 1,
                     t.saved.granted.count == World.cities.count ? "finished" : "NOT finished", minutes, trips, b.r.shifts, b.r.quizzes, t.saved.granted.count))
        if t.saved.granted.count < World.cities.count { failures += 1 }
    }
    print(failures == 0 ? "All checks passed." : "\(failures) checks failed.")
}

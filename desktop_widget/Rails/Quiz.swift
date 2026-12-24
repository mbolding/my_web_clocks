// Quiz — "Where's it from?": a round of ten dishes and drinks, each with four cities to choose
// from. Right answers earn fish coins, more on a run, with a bonus for a perfect round. A
// wrong answer just shows the right one and what the dish is, so every round teaches a few.

import SwiftUI

struct Quiz {
    struct Question {
        let dish: Dish?
        let pour: Pour?
        let answer: String
        let options: [String]
        var name: String { dish?.name ?? pour?.name ?? "" }
        var about: String { dish?.about ?? pour?.about ?? "" }
    }

    static let length = 10
    static let perRight = 7, runBonus = 3, perfectBonus = 25

    var questions: [Question]
    var index = 0
    var picked: String?
    var right = 0
    var streak = 0
    var earned = 0
    var over = false
    var current: Question { questions[index] }

    init() {
        var qs: [Question] = []
        let dishes = World.allDishes.shuffled().prefix(Quiz.length - 2)
        let pours = World.cities.compactMap { c in World.pour(c.id).map { (c.id, $0) } }.shuffled().prefix(2)
        for d in dishes {
            let home = World.home(of: d.id).id
            qs.append(Question(dish: d, pour: nil, answer: home, options: Quiz.options(for: home)))
        }
        for (city, p) in pours {
            qs.append(Question(dish: nil, pour: p, answer: city, options: Quiz.options(for: city)))
        }
        questions = qs.shuffled()
    }

    /// The right city and three others: one nearby, to make it think, and two from anywhere.
    static func options(for answer: String) -> [String] {
        let home = World.city(answer)
        let others = World.cities.filter { $0.id != answer }
        let near = others.sorted { World.distance($0, home) < World.distance($1, home) }.prefix(3).randomElement()!
        let rest = others.filter { $0.id != near.id }.shuffled().prefix(2).map(\.id)
        return ([answer, near.id] + rest).shuffled()
    }
}

extension Trip {
    func startQuiz() {
        guard journey == nil, shift == nil else { return }
        showJournal = false
        moment = nil
        hover = nil
        focus = nil
        quizFrom = screen == .quiz ? quizFrom : screen
        quiz = Quiz()
        screen = .quiz
        sounds.play(.page)
    }

    func answer(_ city: String) {
        guard var q = quiz, q.picked == nil, !q.over else { return }
        q.picked = city
        if city == q.current.answer {
            q.right += 1
            q.streak += 1
            q.earned += Quiz.perRight + (q.streak >= 3 ? Quiz.runBonus : 0)
            sounds.play(.purr)
        } else {
            q.streak = 0
            sounds.play(.tap)
        }
        quiz = q
    }

    func nextQuestion() {
        guard var q = quiz else { return }
        if q.over { endQuiz(); return }
        guard q.picked != nil else { return }
        if q.index + 1 < q.questions.count {
            q.index += 1
            q.picked = nil
            sounds.play(.page)
        } else {
            q.over = true
            if q.right == q.questions.count { q.earned += Quiz.perfectBonus }
            saved.quizzes += 1
            saved.bestQuiz = max(saved.bestQuiz, q.right)
            sounds.play(.arrive)
        }
        quiz = q
    }

    func endQuiz() {
        if let q = quiz, q.over {
            saved.coins += q.earned
            say("\(q.right) of \(q.questions.count) right in the quiz: \(q.earned) fish coins.")
        }
        quiz = nil
        screen = saved.started ? (quizFrom == .city ? .city : .map) : .welcome
    }
}

struct QuizView: View {
    @ObservedObject var trip: Trip
    let scale: Double
    let clock: Double
    @Environment(\.accent) private var accent

    var body: some View {
        ZStack {
            Color(red: 0.98, green: 0.93, blue: 0.85)
            if let q = trip.quiz {
                if q.over { summary(q) } else { question(q) }
            }
        }
    }

    private func question(_ q: Quiz) -> some View {
        let item = q.current
        let s = scale
        return VStack(spacing: 14 * s) {
            HStack {
                Text("Where's it from?").font(.system(size: 26 * s, weight: .heavy, design: .rounded))
                Spacer()
                Text("\(q.index + 1) of \(q.questions.count)").font(.system(size: 15 * s, weight: .bold, design: .rounded)).opacity(0.6)
                Text("\(q.earned) 🐟").font(.system(size: 20 * s, weight: .heavy, design: .rounded)).padding(.leading, 14 * s)
            }
            HStack(spacing: 24 * s) {
                Canvas { c, size in
                    var d = c
                    d.translateBy(x: size.width / 2, y: size.height / 2 + 14 * s)
                    d.scaleBy(x: 2.1 * s, y: 2.1 * s)
                    if let dish = item.dish { Paint.dish(dish, in: d) }
                    if let pour = item.pour { d.scaleBy(x: 1.1, y: 1.1); Paint.pour(pour, full: 1, in: d) }
                }
                .frame(width: 280 * s, height: 220 * s)
                .background(Color.white.opacity(0.6), in: RoundedRectangle(cornerRadius: 24 * s))
                VStack(alignment: .leading, spacing: 8 * s) {
                    Text(item.name).font(.system(size: 28 * s, weight: .heavy, design: .rounded))
                    if let dish = item.dish, dish.spice > 0 {
                        Text(String(repeating: "🌶", count: dish.spice)).font(.system(size: 16 * s))
                    }
                    if q.picked != nil {
                        Text(item.about).font(.system(size: 14 * s, design: .rounded)).opacity(0.75)
                            .fixedSize(horizontal: false, vertical: true)
                        let home = World.city(item.answer)
                        Text(q.picked == item.answer ? "Yes! It's from \(home.name), \(home.country)." : "It's from \(home.name), \(home.country).")
                            .font(.system(size: 16 * s, weight: .bold, design: .rounded))
                            .foregroundStyle(q.picked == item.answer ? accent : Paint.ink)
                    } else {
                        Text(item.pour != nil ? "Which city pours this?" : "Which city is this dish from?")
                            .font(.system(size: 15 * s, design: .rounded)).opacity(0.7)
                    }
                    if q.streak >= 3 && q.picked == item.answer {
                        Text("\(q.streak) in a row! +\(Quiz.runBonus) bonus").font(.system(size: 13 * s, weight: .bold, design: .rounded)).foregroundStyle(accent)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Canvas { c, size in
                    var k = c
                    k.translateBy(x: size.width / 2, y: size.height - 4 * s)
                    k.scaleBy(x: 1.15 * s, y: 1.15 * s)
                    let mood: Mood = q.picked == nil ? .calm : (q.picked == item.answer ? .love : .wow)
                    Paint.cat(trip.saved.coat, mood: mood, clock: clock, wearing: trip.wearing, in: k)
                }
                .frame(width: 140 * s, height: 160 * s)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14 * s), GridItem(.flexible(), spacing: 14 * s)], spacing: 14 * s) {
                ForEach(Array(item.options.enumerated()), id: \.element) { i, id in
                    option(i, id, q)
                }
            }
            Button { trip.nextQuestion() } label: {
                Text(q.index + 1 < q.questions.count ? "Next" : "See how I did")
                    .font(.system(size: 17 * s, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 26 * s).padding(.vertical, 9 * s)
                    .background(accent, in: Capsule()).foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .opacity(q.picked == nil ? 0 : 1)
            .disabled(q.picked == nil)
        }
        .foregroundStyle(Paint.ink)
        .padding(.horizontal, 40 * s)
        .padding(.top, 60 * s)
        .padding(.bottom, 20 * s)
    }

    private func option(_ i: Int, _ id: String, _ q: Quiz) -> some View {
        let city = World.city(id)
        let s = scale
        let picked = q.picked
        let isAnswer = id == q.current.answer
        let fill: Color = picked == nil ? .white : (isAnswer ? Color(red: 0.75, green: 0.9, blue: 0.72) : (picked == id ? Color(red: 0.98, green: 0.8, blue: 0.78) : .white.opacity(0.5)))
        return Button { trip.answer(id) } label: {
            HStack(spacing: 10 * s) {
                Text("\(i + 1)").font(.system(size: 13 * s, weight: .heavy, design: .rounded)).opacity(0.4)
                VStack(alignment: .leading, spacing: 1 * s) {
                    Text(city.name).font(.system(size: 18 * s, weight: .bold, design: .rounded))
                    Text(city.country).font(.system(size: 12 * s, design: .rounded)).opacity(0.6)
                }
                Spacer()
                if picked != nil && isAnswer { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(red: 0.3, green: 0.6, blue: 0.3)) }
            }
            .padding(.horizontal, 16 * s).padding(.vertical, 10 * s)
            .frame(maxWidth: .infinity)
            .background(fill, in: RoundedRectangle(cornerRadius: 14 * s))
            .overlay(RoundedRectangle(cornerRadius: 14 * s).strokeBorder(trip.focus == AnyHashable(i) ? accent : .clear, style: StrokeStyle(lineWidth: 3, dash: [6, 4])))
            .contentShape(RoundedRectangle(cornerRadius: 14 * s))
        }
        .buttonStyle(.plain)
        .disabled(picked != nil)
        .foregroundStyle(Paint.ink)
    }

    private func summary(_ q: Quiz) -> some View {
        let s = scale
        let perfect = q.right == q.questions.count
        return VStack(spacing: 12 * s) {
            Canvas { c, size in
                var k = c
                k.translateBy(x: size.width / 2, y: size.height - 4 * s)
                k.scaleBy(x: 1.15 * s, y: 1.15 * s)
                Paint.cat(trip.saved.coat, mood: perfect ? .love : .happy, clock: clock, wearing: trip.wearing, in: k)
            }
            .frame(width: 180 * s, height: 160 * s)
            Text(perfect ? "A perfect round!" : "Round over").font(.system(size: 30 * s, weight: .heavy, design: .rounded))
            Text("\(q.right) of \(q.questions.count) right").font(.system(size: 18 * s, weight: .semibold, design: .rounded))
            if perfect { Text("+\(Quiz.perfectBonus) bonus for getting them all").font(.system(size: 14 * s, weight: .bold, design: .rounded)).foregroundStyle(accent) }
            Text("\(q.earned) 🐟").font(.system(size: 42 * s, weight: .heavy, design: .rounded)).foregroundStyle(accent)
            HStack(spacing: 14 * s) {
                Button { trip.endQuiz() } label: {
                    Text("Collect").font(.system(size: 17 * s, weight: .heavy, design: .rounded))
                        .padding(.horizontal, 24 * s).padding(.vertical, 9 * s)
                        .background(accent, in: Capsule()).foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                Button {
                    trip.endQuiz()
                    trip.startQuiz()
                } label: {
                    Text("Collect and play again").font(.system(size: 15 * s, weight: .bold, design: .rounded))
                        .padding(.horizontal, 18 * s).padding(.vertical, 9 * s)
                        .background(Color.black.opacity(0.07), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(Paint.ink)
    }
}

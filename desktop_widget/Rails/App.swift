// Cat on the Rails — a cozy trip round the world with your cat, by train and plane, tasting
// the food and drink in every city and filling a journal with stickers, dishes, glasses and
// cat friends. Nothing to lose and no hurry. Played with the mouse, or the keyboard or a game
// controller. An ordinary Mac app with a window, a menu bar and a Dock icon.

import SwiftUI
import AppKit

@main
struct RailsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var trip = Trip()

    init() {
        // CATRAILS_PREVIEW=<file.png>: draw the map with a wish at every city into a picture and
        // quit, for checking the layout of crowded places. Nothing is saved.
        if let out = ProcessInfo.processInfo.environment["CATRAILS_PREVIEW"], out.hasSuffix(".png") {
            MainActor.assumeIsolated {
                let trip = Trip()
                if let to = ProcessInfo.processInfo.environment["CATRAILS_PREVIEW_FLY"] {
                    trip.saved.coins += 9999
                    if let from = ProcessInfo.processInfo.environment["CATRAILS_PREVIEW_FROM"] { trip.saved.here = from }
                    trip.travel(to: to)
                    var d = Date()
                    let env = ProcessInfo.processInfo.environment
                    for _ in 0..<(Int(env["CATRAILS_PREVIEW_TICKS"] ?? "") ?? 25) { d += 0.1; trip.tick(d) }
                    if env["CATRAILS_PREVIEW_DINE"] != nil { trip.chooseDinner(0); for _ in 0..<12 { d += 0.1; trip.tick(d) } }
                }
                let card = ProcessInfo.processInfo.environment["CATRAILS_PREVIEW_CARD"]
                // CATRAILS_PREVIEW_SCREEN: welcome, city, taste, sip, hello, shop, shift, quiz, or shiftend and quizend, in place of the map.
                let env = ProcessInfo.processInfo.environment
                let show = env["CATRAILS_PREVIEW_SCREEN"] ?? "map"
                // CATRAILS_PREVIEW_WEAR=bowler,nazar: own and wear these keepsakes.
                if let wear = env["CATRAILS_PREVIEW_WEAR"] {
                    let ids = wear.split(separator: ",").map(String.init)
                    trip.saved.keepsakes = Keepsake.all.map(\.id)
                    trip.saved.wearing = ids
                }
                if show != "map" {
                    if let from = env["CATRAILS_PREVIEW_FROM"] { trip.saved.here = from }
                    trip.screen = show == "welcome" ? .welcome : .city
                    var d = Date()
                    trip.tick(d)
                    let dish = Int(env["CATRAILS_PREVIEW_DISH"] ?? "") ?? 0
                    switch show {
                    case "taste": trip.taste(trip.here.dishes[dish])
                    case "sip": if let p = World.pour(trip.here.id) { trip.sip(p) }
                    case "hello": trip.saved.friends.removeAll { $0 == trip.here.id }; trip.meet()
                    case "shift", "shiftend": trip.startShift()
                    case "quiz": trip.startQuiz()
                    case "shop": trip.saved.coins += 99; trip.shop()
                    case "quizend":
                        trip.startQuiz()
                        while let q = trip.quiz, !q.over { trip.answer(q.index == 3 ? q.current.options.first { $0 != q.current.answer }! : q.current.answer); trip.nextQuestion() }
                    default: break
                    }
                    for _ in 0..<(Int(env["CATRAILS_PREVIEW_TICKS"] ?? "") ?? 25) { d += 0.1; trip.tick(d) }
                    if show == "shiftend" {
                        for _ in 0..<700 {
                            d += 0.1; trip.tick(d)
                            if let s = trip.shift, let c = s.customers.first(where: { $0.left == nil && trip.clock - $0.arrived > 1 }), let w = c.waiting.first { trip.serve(w) }
                        }
                    }
                }
                let r = ImageRenderer(content: ZStack {
                    switch trip.screen {
                    case .welcome: Welcome(trip: trip, scale: 1)
                    case .map: MapView(trip: trip, date: Date(), scale: 1)
                    case .city: CityView(trip: trip, date: Date(), scale: 1)
                    case .shift: ShiftView(trip: trip, date: Date(), scale: 1)
                    case .quiz: QuizView(trip: trip, scale: 1, clock: trip.clock)
                    }
                    if show != "map" && trip.screen != .welcome {
                        TopBar(trip: trip, scale: 1)
                        if trip.screen == .city { CaptionBar(trip: trip, scale: 1, clock: trip.clock) }
                    }
                    DinnerCart(trip: trip, scale: 1)
                    if let card { Color.black.opacity(0.35); Postcard(trip: trip, city: World.city(card), scale: 1) }
                    if let tab = ProcessInfo.processInfo.environment["CATRAILS_PREVIEW_JOURNAL"].flatMap(Int.init) {
                        let _ = { trip.journalTab = tab; trip.checkBadges() }()
                        Group { if tab == 0 { Journal(trip: trip, clock: 0).stickersPage } else if tab == 1 { Journal(trip: trip, clock: 0).food } else if tab == 2 { Journal(trip: trip, clock: 0).glasses } else if tab == 3 { Journal(trip: trip, clock: 0).friendsPage } else if tab == 4 { Journal(trip: trip, clock: 0).keepsakesPage } else if tab == 6 { Journal(trip: trip, clock: 0).travels } else { Journal(trip: trip, clock: 0).badgesPage } }.padding(22).frame(width: 900).background(Journal.paper)
                    }
                    BadgeToast(trip: trip, scale: 1)
                }.frame(width: 1000, height: 640))
                r.scale = 2
                if let cg = r.cgImage { try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: out)) }
            }
            exit(0)
        }
    }

    var body: some Scene {
        Window("Cat on the Rails", id: "trip") {
            RailsWindow(trip: trip)
        }
        .defaultSize(width: 1100, height: 704)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Trip…") { trip.confirmNewTrip() }
                    .keyboardShortcut("n", modifiers: .command)
            }
            CommandMenu("Trip") {
                Button("Journal") { trip.showJournal.toggle() }
                    .keyboardShortcut("j", modifiers: .command)
                Button("World Map") { trip.showJournal = false; if trip.journey == nil, trip.saved.started { trip.screen = .map } }
                    .keyboardShortcut("m", modifiers: .command)
                Button("Where's It From? Quiz") { trip.startQuiz() }
                    .keyboardShortcut("k", modifiers: .command)
                Button("Change Cat…") { trip.changeCat() }
                Divider()
                Toggle("Sound", isOn: Binding(get: { !trip.muted }, set: { trip.muted = !$0 }))
                    .keyboardShortcut("m", modifiers: [.command, .shift])
            }
        }
    }

}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

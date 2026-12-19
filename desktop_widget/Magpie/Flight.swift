// Flight — a sitting of Magpie: which screen is up, the garden in play, the best score,
// and the moment-to-moment reading of the pad, the sounds and the sparkles.

import SwiftUI

final class Flight: ObservableObject {
    enum Phase { case title, playing, paused, nightOver, gameOver }

    /// Words that float up from where points were won.
    struct Spark {
        var at: Point
        var text: String?
        var age = 0.0
    }

    @Published private(set) var phase = Phase.title
    @Published var muted = UserDefaults.standard.bool(forKey: "muted") {
        didSet {
            chirps.muted = muted
            UserDefaults.standard.set(muted, forKey: "muted")
        }
    }
    @Published private(set) var best = UserDefaults.standard.integer(forKey: "best")
    private(set) var newBest = false
    private(set) var dawn = false
    let pads = Pads()

    // Read by the canvas every frame, so not worth publishing.
    private(set) var garden = Garden()
    private(set) var sparks: [Spark] = []
    private(set) var clock = 0.0

    private let chirps = Chirps()
    private var before = Buttons()
    private var last: Date?
    /// How long the screen has been up, so a press meant for the game doesn't skip it.
    private var shown = 0.0
    private var awake: NSObjectProtocol?

    init() {
        chirps.muted = muted
        pads.onDisconnect = { [weak self] in self?.pause() }
    }

    func pause() { if phase == .playing { go(.paused) } }
    func togglePause() { phase == .paused ? go(.playing) : pause() }
    func newGame() {
        garden = Garden()
        sparks = []
        newBest = false
        dawn = false
        go(.playing)
    }

    private func go(_ next: Phase) {
        phase = next
        shown = 0
        // A controller doesn't count as using the Mac, so keep the display on while playing.
        if next == .playing, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled],
                                                          reason: "Playing Magpie")
        } else if next != .playing, let token = awake {
            ProcessInfo.processInfo.endActivity(token)
            awake = nil
        }
    }

    /// Called for every frame on screen.
    func tick(_ date: Date) {
        let dt = min(max(date.timeIntervalSince(last ?? date), 0), 0.05)
        last = date
        clock += dt
        shown += dt
        let now = pads.read()
        let dash = now.dash && !before.dash, drop = now.drop && !before.drop
        let start = now.start && !before.start, select = now.select && !before.select
        before = now

        for i in sparks.indices { sparks[i].age += dt }
        sparks.removeAll { $0.age > 1 }

        switch phase {
        case .title:
            if dash || drop || start {
                pads.learnDash()
                // Read again, so the button's new meaning doesn't count as a fresh press.
                before = pads.read()
                newGame()
            }
        case .playing:
            if start || select { return go(.paused) }
            for event in garden.step(dt, steer: now.steer, dash: dash, drop: drop) {
                handle(event)
            }
        case .paused:
            if start || dash { go(.playing) }
            if select && shown > 0.3 { go(.title) }
        case .nightOver:
            if (dash || drop || start) && shown > 0.8 {
                garden.nextNight()
                go(.playing)
            }
        case .gameOver:
            if (dash || drop || start) && shown > 0.8 { newGame() }
            if select { go(.title) }
        }
    }

    private func handle(_ event: Event) {
        chirps.play(event)
        switch event {
        case .picked(let p), .dropped(let p): sparks.append(Spark(at: p))
        case .banked(_, let points): sparks.append(Spark(at: Garden.nest - Point(x: 0, y: 22), text: "+\(points)"))
        case .caught(let p): sparks.append(Spark(at: p, text: "caught!"))
        case .nightOver: go(.nightOver)
        case .gameOver:
            dawn = garden.feathers > 0
            newBest = garden.score > best
            if newBest {
                best = garden.score
                UserDefaults.standard.set(best, forKey: "best")
            }
            go(.gameOver)
        case .dashed, .spotted: break
        }
    }
}

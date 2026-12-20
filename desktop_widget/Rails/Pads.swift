// Pads — the keyboard and an optional game controller, for anyone who'd rather not use the
// mouse. The arrows (or D-pad) move a highlight between the things you can click, Return
// (or A) picks it, Escape (or B) goes back, and J (or Y, or Start) opens the journal.

import AppKit
import GameController

enum Press: Equatable { case left, right, up, down, ok, back, journal, serve(Int) }

final class Pads {
    private var controller: GCController?
    private var observers: [NSObjectProtocol] = []
    private var monitor: Any?
    private var queued: [Press] = []
    private var down = Set<String>()

    init() {
        for note in [Notification.Name.GCControllerDidConnect, .GCControllerDidDisconnect, .GCControllerDidBecomeCurrent] {
            observers.append(NotificationCenter.default.addObserver(forName: note, object: nil, queue: .main) { [weak self] _ in
                self?.controller = GCController.current ?? GCController.controllers().first
            })
        }
        controller = GCController.current ?? GCController.controllers().first
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return event }
            // Leave typing alone, as in the cat's name.
            if NSApp.keyWindow?.firstResponder is NSTextView { return event }
            let press: Press? = switch event.keyCode {
            case 123: .left
            case 124: .right
            case 125: .down
            case 126: .up
            case 36, 76, 49: .ok
            case 53: .back
            case 38: .journal
            case 18: .serve(0)
            case 19: .serve(1)
            case 20: .serve(2)
            case 21: .serve(3)
            default: nil
            }
            guard let press else { return event }
            self.queued.append(press)
            return nil
        }
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    /// Hands the trip whatever was pressed since last time.
    func poll(_ trip: Trip) {
        var presses = queued
        queued = []
        if let pad = controller?.physicalInputProfile {
            var now = Set<String>()
            for input in [GCInputDirectionPad, GCInputLeftThumbstick] {
                guard let way = pad.dpads[input] else { continue }
                if way.xAxis.value < -0.5 { now.insert("left") }
                if way.xAxis.value > 0.5 { now.insert("right") }
                if way.yAxis.value > 0.5 { now.insert("up") }
                if way.yAxis.value < -0.5 { now.insert("down") }
            }
            for (input, name) in [(GCInputButtonA, "ok"), (GCInputButtonB, "back"), (GCInputButtonY, "journal"),
                                  (GCInputButtonX, "journal"), (GCInputButtonMenu, "journal"), (GCInputButtonOptions, "back")] {
                if pad.buttons[input]?.isPressed == true { now.insert(name) }
            }
            for name in now.subtracting(down) {
                switch name {
                case "left": presses.append(.left)
                case "right": presses.append(.right)
                case "up": presses.append(.up)
                case "down": presses.append(.down)
                case "ok": presses.append(.ok)
                case "back": presses.append(.back)
                default: presses.append(.journal)
                }
            }
            down = now
        }
        for press in presses { trip.press(press) }
    }
}

extension Trip {
    func press(_ press: Press) {
        if postcard != nil {
            if [.ok, .back, .journal].contains(press) { closePostcard(); sounds.play(.page) }
            return
        }
        if showJournal {
            switch press {
            case .left: journalTab = (journalTab + Journal.tabs.count - 1) % Journal.tabs.count; sounds.play(.page)
            case .right: journalTab = (journalTab + 1) % Journal.tabs.count; sounds.play(.page)
            case .back, .journal, .ok: showJournal = false
            default: break
            }
            return
        }
        switch screen {
        case .quiz:
            guard let q = quiz else { return }
            if q.over {
                if press == .ok || press == .back { endQuiz() }
                return
            }
            let n = q.current.options.count
            let i = (focus?.base as? Int) ?? 0
            switch press {
            case .serve(let k): if k < n { answer(q.current.options[k]) }
            case .left, .up: if q.picked == nil { focus = AnyHashable((i + n - 1) % n) }
            case .right, .down: if q.picked == nil { focus = AnyHashable(focus == nil ? 0 : (i + 1) % n) }
            case .ok:
                if q.picked != nil { nextQuestion(); focus = nil }
                else if focus == nil { focus = AnyHashable(0) }
                else { answer(q.current.options[i]) }
            case .back: endQuiz()
            default: break
            }
        case .shift:
            guard let s = shift else { return }
            if s.over {
                if press == .ok || press == .back { endShift() }
                return
            }
            let n = s.items(here)
            let i = (focus?.base as? Int) ?? 0
            switch press {
            case .left, .up: focus = AnyHashable((i + n - 1) % n)
            case .right, .down: focus = AnyHashable(focus == nil ? 0 : (i + 1) % n)
            case .ok: if focus == nil { focus = AnyHashable(0) } else { serve(i) }
            case .serve(let k): if k < n { serve(k) }
            case .back: endShift()
            default: break
            }
        case .welcome:
            let coats = Coat.choices
            let i = coats.firstIndex(of: draftCoat) ?? 0
            switch press {
            case .left: draftCoat = coats[(i + coats.count - 1) % coats.count]; sounds.play(.tap)
            case .right: draftCoat = coats[(i + 1) % coats.count]; sounds.play(.tap)
            case .ok: start(name: draftName, coat: draftCoat)
            default: break
            }
        case .map:
            if let m = journey?.meal, m.chosen == nil {
                let i = (focus?.base as? Int) ?? 0
                switch press {
                case .left, .right, .up, .down: focus = AnyHashable(1 - i); sounds.play(.tap)
                case .ok: chooseDinner(i)
                case .serve(let k): chooseDinner(k)
                default: break
                }
                return
            }
            guard journey == nil else { return }
            let current = (focus?.base as? String) ?? saved.here
            switch press {
            case .left, .right:
                let order = World.cities.sorted { $0.lon < $1.lon }.map(\.id)
                step(order, from: current, by: press == .right ? 1 : -1)
            case .up, .down:
                let order = World.cities.sorted { $0.lat > $1.lat }.map(\.id)
                step(order, from: current, by: press == .down ? 1 : -1)
            case .ok: travel(to: current)
            case .back: break
            case .journal: showJournal = true
            default: break
            }
        case .city:
            let items: [CityItem] = [.dish(0), .pack(0), .dish(1), .pack(1), .dish(2), .pack(2), .pour, .friend, .shop, .shift, .quiz, .journal, .back]
            let current = focus?.base as? CityItem
            let i = current.flatMap { items.firstIndex(of: $0) }
            switch press {
            case .left, .up: focus = AnyHashable(items[((i ?? 0) + items.count - 1) % items.count]); sounds.play(.tap)
            case .right, .down: focus = AnyHashable(items[i.map { ($0 + 1) % items.count } ?? 0]); sounds.play(.tap)
            case .ok: if let current { activate(current) } else { focus = AnyHashable(items[0]) }
            case .back: screen = .map; focus = nil
            case .journal: showJournal = true
            default: break
            }
        }
    }

    private func step(_ order: [String], from id: String, by delta: Int) {
        let i = order.firstIndex(of: id) ?? 0
        focus = AnyHashable(order[(i + delta + order.count) % order.count])
        sounds.play(.tap)
    }
}

// Model — which view is showing and which day it's about, how to move through time, and the way
// back to wherever a click came in from.

import SwiftUI
import AppKit

enum Mode: String, CaseIterable, Identifiable {
    case day, week, month, year
    var id: Self { self }
    var name: String { rawValue.capitalized }
}

@MainActor
final class Planner: ObservableObject {
    static let shared = Planner()

    @Published var mode: Mode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "mode") }
    }
    /// The day the view is about; the week, month or year around it is what shows.
    @Published private(set) var anchor = Date().day0
    @Published private(set) var history: [(Mode, Date)] = []

    private var swipeTotal: CGFloat = 0
    private var swiped = false

    private init() {
        mode = Mode(rawValue: UserDefaults.standard.string(forKey: "mode") ?? "") ?? .week
        // A two-finger swipe sideways on the trackpad moves by a day, a week, a month or a year.
        NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { e in
            MainActor.assumeIsolated { Planner.shared.scroll(e) }
            return e
        }
    }

    // ---- moving ---------------------------------------------------------------

    /// Opens `mode` at `date` from a click, remembering where it came from for Back.
    func open(_ mode: Mode, _ date: Date) {
        history.append((self.mode, anchor))
        if history.count > 50 { history.removeFirst() }
        self.mode = mode
        anchor = date.day0
    }

    func back() {
        guard let (m, d) = history.popLast() else { return }
        mode = m
        anchor = d
    }

    func step(_ n: Int) {
        let unit: Calendar.Component = switch mode {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
        anchor = cal.date(byAdding: unit, value: n, to: anchor)!.day0
    }

    func today() { anchor = Date().day0 }

    var unitName: String {
        switch mode {
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        }
    }

    // ---- what shows -------------------------------------------------------------

    /// The days the view draws, which for a month is the whole grid of weeks around it.
    var range: (Date, Date) {
        switch mode {
        case .day: return (anchor, anchor.adding(days: 1))
        case .week: let s = weekStart(anchor); return (s, s.adding(days: 7))
        case .month:
            let m = monthStart(anchor), s = weekStart(m)
            let e = weekStart(cal.date(byAdding: .month, value: 1, to: m)!.adding(days: 6))
            return (s, e)
        case .year: let s = yearStart(anchor); return (s, cal.date(byAdding: .year, value: 1, to: s)!)
        }
    }

    /// The days the counts in the subtitle are about.
    var period: (Date, Date) {
        switch mode {
        case .month: let m = monthStart(anchor); return (m, cal.date(byAdding: .month, value: 1, to: m)!)
        default: return range
        }
    }

    /// Whether today is in what's showing, so Today has nothing to do.
    var showsToday: Bool {
        let (a, b) = period
        let t = Date()
        return t >= a && t < b
    }

    var title: String {
        switch mode {
        case .day: return anchor.formatted(.dateTime.weekday(.wide).month(.wide).day().year())
        case .week:
            let s = weekStart(anchor), e = s.adding(days: 6)
            let sameMonth = cal.isDate(s, equalTo: e, toGranularity: .month)
            let a = s.formatted(.dateTime.month(.abbreviated).day())
            let b = sameMonth ? e.formatted(.dateTime.day()) : e.formatted(.dateTime.month(.abbreviated).day())
            return "\(a) to \(b), \(e.formatted(.dateTime.year()))"
        case .month: return anchor.formatted(.dateTime.month(.wide).year())
        case .year: return anchor.formatted(.dateTime.year())
        }
    }

    /// "14 events, 22 h booked": plain numbers for what's showing.
    func summary(_ evs: [Ev]) -> String {
        let (a, b) = period
        let mine = evs.filter { $0.start < b && $0.end > a && !$0.declined }
        let days = daysBetween(a, b)
        let byDay = bucket(mine, from: a, days: days)
        let hours = byDay.reduce(0.0) { $0 + bookedHours($1.value, on: $1.key) }
        let n = mine.count
        return "\(n) event\(n == 1 ? "" : "s"), \(hoursText(hours)) booked"
    }

    // ---- trackpad -----------------------------------------------------------------

    private func scroll(_ e: NSEvent) {
        guard e.hasPreciseScrollingDeltas, e.momentumPhase.isEmpty,
              e.window != nil, e.window === NSApp.mainWindow else { return }
        if e.phase.contains(.began) { swipeTotal = 0; swiped = false }
        guard e.phase.contains(.changed) || e.phase.contains(.began) else { return }
        if abs(e.scrollingDeltaX) > abs(e.scrollingDeltaY) * 1.5 {
            // Which way the fingers went, whatever the natural scrolling setting.
            swipeTotal += e.isDirectionInvertedFromDevice ? e.scrollingDeltaX : -e.scrollingDeltaX
        }
        if !swiped && abs(swipeTotal) > 90 {
            swiped = true
            step(swipeTotal < 0 ? 1 : -1)
        }
    }
}

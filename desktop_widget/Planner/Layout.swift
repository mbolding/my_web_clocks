// Layout — dates, the paper-and-ink palette, short time labels, and the arithmetic the views
// share: overlapping events side by side in lanes, busy time merged into spans, events sorted
// into days.

import SwiftUI
import AppKit

let cal = Calendar.autoupdatingCurrent

extension Date {
    var day0: Date { cal.startOfDay(for: self) }
    func adding(days n: Int) -> Date { cal.date(byAdding: .day, value: n, to: self)! }
    /// Hours since local midnight of `day`, as a fraction (below 0 or above 24 for other days).
    func hours(from day: Date) -> Double { timeIntervalSince(day) / 3600 }
}

func weekStart(_ d: Date) -> Date { cal.dateInterval(of: .weekOfYear, for: d)!.start }
func monthStart(_ d: Date) -> Date { cal.dateInterval(of: .month, for: d)!.start }
func yearStart(_ d: Date) -> Date { cal.dateInterval(of: .year, for: d)!.start }
func daysBetween(_ a: Date, _ b: Date) -> Int { cal.dateComponents([.day], from: a.day0, to: b.day0).day! }

/// Weekday initials in the order the locale starts its week.
var weekdaySymbols: [String] {
    let s = cal.veryShortStandaloneWeekdaySymbols
    let f = cal.firstWeekday - 1
    return Array(s[f...] + s[..<f])
}

// ---- palette ----------------------------------------------------------------

/// Ink on paper, the PixelCal look, following the Mac's light or dark appearance.
enum Pal {
    static let paper = dynamic(0xFFFFF8, 0x1A1A19)
    static let ink = dynamic(0x111111, 0xE8E6DF)
    static let muted = dynamic(0x77756C, 0x8E8C85)
    static let hair = dynamic(0xD9D6CA, 0x3A3936)
    static let accent = dynamic(0xC21F1F, 0xFF6B5E)

    private static func dynamic(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { ap in
            let hex = ap.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

/// Serif figures that line up, for dates and hours.
func numFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
    .system(size: size, weight: weight, design: .serif).monospacedDigit()
}

// ---- time labels ------------------------------------------------------------

let uses24h = !(DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "").contains("a")

private let clockFormatter: DateFormatter = {
    let f = DateFormatter()
    f.timeStyle = .short
    f.dateStyle = .none
    return f
}()

/// "6:30 PM" or "18:30", the Mac's own style.
func clockText(_ d: Date) -> String { clockFormatter.string(from: d) }

/// Short times for small spaces: "6:30", "6p", "18:30".
func shortTime(_ d: Date) -> String {
    let c = cal.dateComponents([.hour, .minute], from: d)
    let h = c.hour!, m = c.minute!
    if uses24h { return String(format: "%d:%02d", h, m) }
    let h12 = (h + 11) % 12 + 1
    let ap = h < 12 ? "a" : "p"
    return m == 0 ? "\(h12)\(ap)" : String(format: "%d:%02d%@", h12, m, ap)
}

func hourLabel(_ h: Int) -> String {
    if uses24h { return String(format: "%02d", h % 24) }
    switch h % 24 {
    case 0: return "12a"
    case 12: return "noon"
    default: return "\((h + 11) % 12 + 1)\(h % 24 < 12 ? "a" : "p")"
    }
}

func durText(_ seconds: TimeInterval) -> String {
    let m = Int(seconds / 60)
    if m < 60 { return "\(m) m" }
    return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) m"
}

func hoursText(_ h: Double) -> String {
    let r = (h * 2).rounded() / 2
    return r == r.rounded() ? "\(Int(r)) h" : String(format: "%.1f h", r)
}

// ---- events in days -----------------------------------------------------------

extension Array where Element == Ev {
    /// Events that touch `day`.
    func on(_ day: Date) -> [Ev] {
        let a = day.day0, b = a.adding(days: 1)
        return filter { $0.start < b && $0.end > a }
    }
}

/// Events sorted into the days they touch, for `days` days from `from`.
func bucket(_ evs: [Ev], from: Date, days: Int) -> [Date: [Ev]] {
    var out: [Date: [Ev]] = [:]
    let first = from.day0, last = first.adding(days: days - 1)
    for e in evs {
        var d = Swift.max(e.start.day0, first)
        let end = Swift.min(e.end.addingTimeInterval(-1).day0, last)
        while d <= end {
            out[d, default: []].append(e)
            d = d.adding(days: 1)
        }
    }
    return out
}

/// Busy time on `day` as merged spans, leaving out declined and all-day events.
func busySpans(_ evs: [Ev], on day: Date) -> [(Date, Date)] {
    let a = day.day0, b = a.adding(days: 1)
    let spans = evs.filter { !$0.allDay && !$0.declined }
        .map { (Swift.max($0.start, a), Swift.min($0.end, b)) }
        .filter { $0.1 > $0.0 }
        .sorted { $0.0 < $1.0 }
    var merged: [(Date, Date)] = []
    for s in spans {
        if let last = merged.last, s.0 <= last.1 {
            merged[merged.count - 1].1 = Swift.max(last.1, s.1)
        } else {
            merged.append(s)
        }
    }
    return merged
}

func bookedHours(_ evs: [Ev], on day: Date) -> Double {
    busySpans(evs, on: day).reduce(0) { $0 + $1.1.timeIntervalSince($1.0) / 3600 }
}

/// An event placed in a day column: its visible start and end, clipped to the day, and its lane.
struct Placed: Identifiable {
    let ev: Ev
    let start: Date
    let end: Date
    let lane: Int
    let lanes: Int
    var id: String { ev.id }
}

/// Lays out one day's timed events: overlapping events share the width in lanes, the way paper
/// planners do. Very short events count as at least 20 minutes so their labels have room.
func layoutDay(_ evs: [Ev], _ day: Date) -> [Placed] {
    let a = day.day0, b = a.adding(days: 1)
    let items = evs.filter { !$0.allDay }.map { e -> (Ev, Date, Date) in
        let s = Swift.max(e.start, a)
        return (e, s, Swift.max(Swift.min(e.end, b), s.addingTimeInterval(20 * 60)))
    }.sorted { $0.1 < $1.1 }

    var out: [Placed] = []
    var cluster: [(Ev, Date, Date)] = []
    var lanesOf: [Int] = []
    var laneEnds: [Date] = []
    var clusterEnd = Date.distantPast

    func flush() {
        for (i, t) in cluster.enumerated() {
            out.append(Placed(ev: t.0, start: t.1, end: t.2, lane: lanesOf[i], lanes: laneEnds.count))
        }
        cluster = []; lanesOf = []; laneEnds = []; clusterEnd = .distantPast
    }

    for t in items {
        if !cluster.isEmpty && t.1 >= clusterEnd { flush() }
        if let lane = laneEnds.firstIndex(where: { $0 <= t.1 }) {
            laneEnds[lane] = t.2
            lanesOf.append(lane)
        } else {
            laneEnds.append(t.2)
            lanesOf.append(laneEnds.count - 1)
        }
        cluster.append(t)
        clusterEnd = Swift.max(clusterEnd, t.2)
    }
    flush()
    return out
}

/// "Saturday, December 5, 9:00 – 10:30 AM (1 h 30 m)", or the days of an all-day event.
func whenText(_ e: Ev) -> String {
    if e.allDay {
        let days = daysBetween(e.start, e.end)
        let first = e.start.formatted(.dateTime.weekday(.wide).month(.wide).day())
        if days <= 1 { return "\(first), all day" }
        let last = e.end.adding(days: -1).formatted(.dateTime.weekday(.wide).month(.wide).day())
        return "\(first) to \(last), \(days) days"
    }
    let date = e.start.formatted(.dateTime.weekday(.wide).month(.wide).day())
    let sameDay = cal.isDate(e.start, inSameDayAs: e.end.addingTimeInterval(-1))
    let to = sameDay ? clockText(e.end) : e.end.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    return "\(date), \(clockText(e.start)) to \(to) (\(durText(e.end.timeIntervalSince(e.start))))"
}

/// Shows the event in Calendar, where it can be changed. Planner itself only reads.
func openInCalendar(_ e: Ev) {
    let id = e.eventID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? e.eventID
    if let url = URL(string: "ical://ekevent/\(id)?method=show&options=more"), NSWorkspace.shared.open(url) { return }
    NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calendar.app"))
}

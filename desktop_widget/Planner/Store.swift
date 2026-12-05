// Store — the Mac's calendars, read through EventKit, which already holds every account set up
// in Calendar (iCloud, Google, Exchange and the rest) and expands repeating events. Planner
// reads them and never changes them; which calendars it hides is its own setting.

import SwiftUI
import EventKit

/// One occurrence of an event (repeating events come back once per occurrence).
struct Ev: Identifiable, Hashable {
    let id: String
    let eventID: String
    let title: String
    let start: Date
    let end: Date            // exclusive; for all-day events, midnight after the last day
    let allDay: Bool
    let location: String
    let notes: String
    let url: URL?
    let calendarID: String
    let calendarName: String
    let cgColor: CGColor
    let declined: Bool

    var color: Color { Color(cgColor: cgColor) }

    static func == (a: Ev, b: Ev) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    init(_ e: EKEvent) {
        let s = e.startDate ?? Date(), en = e.endDate ?? s
        allDay = e.isAllDay
        if allDay {
            // EventKit ends an all-day event at 23:59:59 of its last day; make it the midnight after.
            start = s.day0
            let e0 = en.day0
            let end = e0 == en ? en : e0.adding(days: 1)
            self.end = end > start ? end : start.adding(days: 1)
        } else {
            start = s
            end = en
        }
        eventID = e.eventIdentifier ?? UUID().uuidString
        id = "\(eventID)|\(s.timeIntervalSince1970)"
        let t = e.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        title = t.isEmpty ? "(no title)" : t
        location = e.location ?? ""
        notes = e.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        url = e.url
        calendarID = e.calendar?.calendarIdentifier ?? ""
        calendarName = e.calendar?.title ?? ""
        cgColor = e.calendar?.cgColor ?? CGColor(gray: 0.5, alpha: 1)
        declined = e.hasAttendees && e.attendees?.first(where: \.isCurrentUser)?.participantStatus == .declined
    }
}

struct CalInfo: Identifiable {
    let id: String
    let title: String
    let source: String
    let cgColor: CGColor
}

@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    enum Access { case asking, granted, denied }

    let ek = EKEventStore()
    @Published private(set) var access: Access = .asking
    @Published private(set) var calendars: [CalInfo] = []
    @Published var hidden: Set<String> {
        didSet { UserDefaults.standard.set(Array(hidden).sorted(), forKey: "hiddenCalendars") }
    }
    /// Bumped whenever the calendars change, so the views read the events again.
    @Published private(set) var revision = 0

    private var cache: [String: [Ev]] = [:]

    private init() {
        hidden = Set(UserDefaults.standard.stringArray(forKey: "hiddenCalendars") ?? [])
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: ek, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.changed() }
        }
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess:
            access = .granted
            loadCalendars()
        case .notDetermined:
            ek.requestFullAccessToEvents { granted, _ in
                Task { @MainActor in
                    let store = Store.shared
                    store.access = granted ? .granted : .denied
                    if granted { store.changed() }
                }
            }
        default:
            access = .denied
        }
    }

    /// Calendar's accounts sync on their own; this asks them to now, as Calendar's Refresh does.
    func refresh() {
        ek.refreshSourcesIfNecessary()
        changed()
    }

    private func changed() {
        cache.removeAll()
        loadCalendars()
        revision += 1
    }

    private func loadCalendars() {
        calendars = ek.calendars(for: .event)
            .map { CalInfo(id: $0.calendarIdentifier, title: $0.title, source: $0.source?.title ?? "Other", cgColor: $0.cgColor) }
            .sorted { ($0.source, $0.title) < ($1.source, $1.title) }
    }

    func toggle(_ c: CalInfo) {
        if hidden.contains(c.id) { hidden.remove(c.id) } else { hidden.insert(c.id) }
    }

    /// Occurrences between `from` and `to`, all-day events first, leaving out hidden calendars.
    func events(_ from: Date, _ to: Date) -> [Ev] {
        guard access == .granted else { return [] }
        let key = "\(from.timeIntervalSince1970)-\(to.timeIntervalSince1970)"
        let raw: [Ev]
        if let cached = cache[key] {
            raw = cached
        } else {
            let pred = ek.predicateForEvents(withStart: from, end: to, calendars: nil)
            raw = ek.events(matching: pred).map(Ev.init)
                .sorted { ($0.allDay ? 0 : 1, $0.start, $0.title) < ($1.allDay ? 0 : 1, $1.start, $1.title) }
            if cache.count > 16 { cache.removeAll() }
            cache[key] = raw
        }
        return hidden.isEmpty ? raw : raw.filter { !hidden.contains($0.calendarID) }
    }
}

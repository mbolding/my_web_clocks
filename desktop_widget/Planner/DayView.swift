// Day — a column of hours with events as tinted blocks, overlapping ones side by side, free time
// marked and a red line at the current time; and beside it, since a Mac window has the room,
// the day's events written out in full with their places and notes.

import SwiftUI

struct DayView: View {
    let day: Date
    let evs: [Ev]
    let now: Date

    var body: some View {
        let mine = evs.on(day)
        let allDay = mine.filter(\.allDay)
        let timed = mine.filter { !$0.allDay }
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if cal.isDate(day, inSameDayAs: now) {
                    Text(nowText(timed))
                        .font(.system(size: 12).italic())
                        .foregroundStyle(Pal.muted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                    Hairline()
                }
                if !allDay.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(allDay) { AllDayBar(ev: $0).frame(height: 18) }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    Hairline()
                }
                Timeline(day: day, evs: timed, now: now)
            }
            .frame(minWidth: 320, idealWidth: 480, maxWidth: 560)
            Hairline(vertical: true)
            Agenda(day: day, evs: mine)
                .frame(minWidth: 260, maxWidth: .infinity)
        }
    }

    /// What's on now, or how long until the next thing.
    private func nowText(_ timed: [Ev]) -> String {
        let live = timed.filter { !$0.declined }
        if let cur = live.first(where: { $0.start <= now && $0.end > now }) {
            return "now: \(cur.title), until \(clockText(cur.end))"
        }
        if let next = live.filter({ $0.start > now }).min(by: { $0.start < $1.start }) {
            return "next: \(next.title) in \(durText(next.start.timeIntervalSince(now)))"
        }
        return live.isEmpty ? "nothing booked today" : "nothing else today"
    }
}

private struct Timeline: View {
    let day: Date
    let evs: [Ev]
    let now: Date

    private let hourH: CGFloat = 54
    private let gutter: CGFloat = 50

    var body: some View {
        let placed = layoutDay(evs, day)
        let busy = busySpans(evs, on: day)
        let isToday = cal.isDate(day, inSameDayAs: now)
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                GeometryReader { geo in
                    let w = geo.size.width - gutter - 8
                    ZStack(alignment: .topLeading) {
                        VStack(spacing: 0) {
                            ForEach(0..<24, id: \.self) { Color.clear.frame(height: hourH).id($0) }
                        }
                        grid(busy: busy, width: geo.size.width)
                        ForEach(placed) { p in
                            let x = gutter + 4 + w * CGFloat(p.lane) / CGFloat(p.lanes)
                            let y = CGFloat(p.start.hours(from: day)) * hourH + 1
                            let h = CGFloat(p.end.timeIntervalSince(p.start) / 3600) * hourH - 2
                            EventBlock(ev: p.ev)
                                .frame(width: w / CGFloat(p.lanes) - 3, height: h)
                                .offset(x: x, y: y)
                        }
                        if isToday {
                            NowLine()
                                .frame(width: geo.size.width - gutter)
                                .offset(x: gutter, y: CGFloat(now.hours(from: day)) * hourH - 3.5)
                        }
                    }
                }
                .frame(height: 24 * hourH)
            }
            .onAppear { scroll(proxy, placed) }
            .onChange(of: day) { scroll(proxy, placed) }
        }
    }

    /// Opens at the morning, or an hour before now today.
    private func scroll(_ proxy: ScrollViewProxy, _ placed: [Placed]) {
        let first = placed.map { $0.start.hours(from: day) }.min() ?? 8
        let hour = cal.isDate(day, inSameDayAs: now) ? now.hours(from: day) - 1 : Swift.min(8, first - 0.5)
        proxy.scrollTo(Int(hour.rounded(.down)).clamped(0, 23), anchor: .top)
    }

    private func grid(busy: [(Date, Date)], width: CGFloat) -> some View {
        Canvas { ctx, size in
            for h in 0...24 {
                let y = CGFloat(h) * hourH
                ctx.fill(Path(CGRect(x: gutter, y: y, width: size.width - gutter, height: 1)), with: .color(Pal.hair))
                if (1...23).contains(h) {
                    ctx.draw(Text(hourLabel(h)).font(numFont(11)).foregroundStyle(Pal.muted),
                             at: CGPoint(x: gutter - 7, y: y), anchor: .trailing)
                }
            }
            // Free time in the working day (8 to 6), where there's half an hour or more.
            let workA = day.addingTimeInterval(8 * 3600), workB = day.addingTimeInterval(18 * 3600)
            var cursor = workA
            for (s, e) in busy + [(workB, workB)] {
                let a = Swift.max(cursor, workA), b = Swift.min(s, workB)
                if b.timeIntervalSince(a) >= 30 * 60 {
                    let y = CGFloat((a.hours(from: day) + b.hours(from: day)) / 2) * hourH
                    ctx.draw(Text("free " + durText(b.timeIntervalSince(a))).font(.system(size: 11).italic()).foregroundStyle(Pal.muted),
                             at: CGPoint(x: gutter + 12, y: y), anchor: .leading)
                }
                cursor = Swift.max(cursor, e)
            }
        }
        .frame(width: width, height: 24 * hourH)
        .allowsHitTesting(false)
    }
}

/// The day's events written out: time, title, place, calendar and the start of the notes.
private struct Agenda: View {
    let day: Date
    let evs: [Ev]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if evs.isEmpty {
                    Text("Nothing in the calendar.")
                        .font(.system(size: 13).italic())
                        .foregroundStyle(Pal.muted)
                        .padding(18)
                }
                ForEach(evs) { e in
                    Row(ev: e, day: day)
                    Hairline().padding(.leading, 18)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private struct Row: View {
        let ev: Ev
        let day: Date

        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(timeText)
                    .font(numFont(12))
                    .foregroundStyle(Pal.muted)
                    .frame(width: 92, alignment: .trailing)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Circle().fill(ev.color).frame(width: 8, height: 8)
                        Text(ev.title)
                            .font(.system(size: 14, weight: .semibold))
                            .strikethrough(ev.declined)
                            .foregroundStyle(ev.declined ? Pal.muted : Pal.ink)
                    }
                    Text(([ev.location, ev.calendarName] + (ev.declined ? ["declined"] : [])).filter { !$0.isEmpty }.joined(separator: ", "))
                        .font(.system(size: 12))
                        .foregroundStyle(Pal.muted)
                    if !ev.notes.isEmpty {
                        Text(ev.notes)
                            .font(.system(size: 12))
                            .foregroundStyle(Pal.ink.opacity(0.8))
                            .lineLimit(6)
                            .textSelection(.enabled)
                            .padding(.top, 2)
                    }
                    Button("Open in Calendar") { openInCalendar(ev) }
                        .buttonStyle(.link)
                        .font(.system(size: 11))
                        .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .padding(.trailing, 14)
        }

        private var timeText: String {
            if ev.allDay { return "all day" }
            let s = ev.start < day ? "…" : shortTime(ev.start)
            let e = ev.end > day.adding(days: 1) ? "…" : shortTime(ev.end)
            return "\(s)–\(e)"
        }
    }
}

extension Comparable {
    func clamped(_ lo: Self, _ hi: Self) -> Self { Swift.min(Swift.max(self, lo), hi) }
}

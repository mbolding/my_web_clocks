// Month and Year — the month as a grid of days, each with a small timeline of its busy hours and
// as many titles as fit; the year as twelve small months, each day a square shaded by the
// hours booked.

import SwiftUI

struct MonthView: View {
    let month: Date
    let range: (Date, Date)
    let evs: [Ev]
    let now: Date

    var body: some View {
        let first = range.0
        let weeks = daysBetween(range.0, range.1) / 7
        let byDay = bucket(evs, from: first, days: weeks * 7)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    Text(first.adding(days: i).formatted(.dateTime.weekday(.abbreviated)))
                        .font(.system(size: 12))
                        .foregroundStyle(Pal.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 5)
                }
            }
            Hairline()
            VStack(spacing: 1) {
                ForEach(0..<weeks, id: \.self) { w in
                    HStack(spacing: 1) {
                        ForEach(0..<7, id: \.self) { i in
                            let d = first.adding(days: w * 7 + i)
                            MonthCell(day: d,
                                      inMonth: cal.isDate(d, equalTo: month, toGranularity: .month),
                                      isToday: cal.isDate(d, inSameDayAs: now),
                                      evs: byDay[d] ?? [])
                        }
                    }
                }
            }
            .background(Pal.hair)
        }
    }
}

private struct MonthCell: View {
    let day: Date
    let inMonth: Bool
    let isToday: Bool
    let evs: [Ev]
    @EnvironmentObject private var planner: Planner

    var body: some View {
        GeometryReader { geo in
            let room = Swift.max(0, Int((geo.size.height - 34) / 15))
            let shown = evs.count > room ? Swift.max(0, room - 1) : evs.count
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(day.formatted(.dateTime.day()))
                        .font(numFont(13, isToday ? .semibold : .regular))
                        .foregroundStyle(isToday ? Pal.accent : (inMonth ? Pal.ink : Pal.muted))
                        .padding(.horizontal, 3)
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(isToday ? Pal.accent : .clear, lineWidth: 1.2))
                    BusyStrip(day: day, evs: evs).frame(height: 5)
                }
                ForEach(evs.prefix(shown)) { e in
                    HStack(spacing: 4) {
                        Rectangle().fill(e.color).frame(width: 3, height: 11)
                        Text(e.allDay ? e.title : "\(shortTime(e.start)) \(e.title)")
                            .font(.system(size: 11))
                            .strikethrough(e.declined)
                            .foregroundStyle(e.declined || !inMonth ? Pal.muted : Pal.ink)
                            .lineLimit(1)
                    }
                    .frame(height: 13)
                }
                if shown < evs.count {
                    Text("\(evs.count - shown) more")
                        .font(.system(size: 10).italic())
                        .foregroundStyle(Pal.muted)
                }
                Spacer(minLength: 0)
            }
            .padding(5)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .background(inMonth ? Pal.paper : Pal.paper.opacity(0.6))
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture { planner.open(.day, day) }
    }
}

/// The day's busy hours, 7 to 9, as ink on a hairline.
private struct BusyStrip: View {
    let day: Date
    let evs: [Ev]

    var body: some View {
        Canvas { ctx, size in
            let lo = 7.0, hi = 21.0
            ctx.fill(Path(CGRect(x: 0, y: size.height / 2 - 0.5, width: size.width, height: 1)), with: .color(Pal.hair))
            for (s, e) in busySpans(evs, on: day) {
                let a = (s.hours(from: day) - lo) / (hi - lo), b = (e.hours(from: day) - lo) / (hi - lo)
                let x0 = CGFloat(a.clamped(0, 1)) * size.width, x1 = CGFloat(b.clamped(0, 1)) * size.width
                if x1 > x0 { ctx.fill(Path(CGRect(x: x0, y: 0, width: Swift.max(1.5, x1 - x0), height: size.height)), with: .color(Pal.ink.opacity(0.7))) }
            }
        }
        .allowsHitTesting(false)
    }
}

// ---- year ---------------------------------------------------------------------

struct YearView: View {
    let year: Date
    let evs: [Ev]
    let now: Date

    var body: some View {
        let days = daysBetween(year, cal.date(byAdding: .year, value: 1, to: year)!)
        let byDay = bucket(evs, from: year, days: days)
        GeometryReader { geo in
            let cols = geo.size.width > geo.size.height * 1.1 ? 4 : 3
            let rows = 12 / cols
            let cellW = (geo.size.width - 24) / CGFloat(cols), cellH = (geo.size.height - 16) / CGFloat(rows)
            VStack(spacing: 0) {
                ForEach(0..<rows, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<cols, id: \.self) { c in
                            let m = cal.date(byAdding: .month, value: r * cols + c, to: year)!
                            MiniMonth(month: m, byDay: byDay, now: now)
                                .frame(width: cellW, height: cellH)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }
}

private struct MiniMonth: View {
    let month: Date
    let byDay: [Date: [Ev]]
    let now: Date
    @EnvironmentObject private var planner: Planner

    var body: some View {
        let first = weekStart(month)
        let side = 0.0
        GeometryReader { geo in
            let sq = Swift.min((geo.size.width - 16) / 7, (geo.size.height - 30) / 7)
            VStack(alignment: .leading, spacing: 0) {
                Text(month.formatted(.dateTime.month(.wide)))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(cal.isDate(month, equalTo: now, toGranularity: .month) ? Pal.accent : Pal.ink)
                    .padding(.bottom, 4)
                    .contentShape(Rectangle())
                    .onTapGesture { planner.open(.month, month) }
                    .help("Open \(month.formatted(.dateTime.month(.wide).year()))")
                HStack(spacing: 0) {
                    ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, s in
                        Text(s).font(.system(size: 9)).foregroundStyle(Pal.muted).frame(width: sq)
                    }
                }
                ForEach(0..<6, id: \.self) { w in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { i in
                            let d = first.adding(days: w * 7 + i)
                            if cal.isDate(d, equalTo: month, toGranularity: .month) {
                                DaySquare(day: d, evs: byDay[d] ?? [], isToday: cal.isDate(d, inSameDayAs: now))
                                    .frame(width: sq, height: sq)
                            } else {
                                Color.clear.frame(width: sq, height: sq)
                            }
                        }
                    }
                }
            }
            .padding(.leading, side)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
    }
}

private struct DaySquare: View {
    let day: Date
    let evs: [Ev]
    let isToday: Bool
    @EnvironmentObject private var planner: Planner

    var body: some View {
        let hours = bookedHours(evs, on: day)
        let allDay = evs.contains(where: \.allDay)
        // Darker is busier, from an hour to eight or more.
        let shade = hours <= 0 ? 0 : 0.12 + 0.73 * Swift.min(hours, 8) / 8
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 2)
                .fill(hours > 0 ? Pal.ink.opacity(shade) : Pal.hair.opacity(0.45))
                .padding(1.5)
            Text(day.formatted(.dateTime.day()))
                .font(numFont(8))
                .foregroundStyle(shade > 0.5 ? Pal.paper : Pal.muted)
                .frame(maxHeight: .infinity)
            if allDay {
                Rectangle().fill(Pal.accent).frame(height: 1.5).padding(.horizontal, 4).padding(.bottom, 2.5)
            }
            if isToday {
                RoundedRectangle(cornerRadius: 2).stroke(Pal.accent, lineWidth: 1.5).padding(0.75)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { planner.open(.day, day) }
        .help(tip(hours))
    }

    private func tip(_ hours: Double) -> String {
        let d = day.formatted(.dateTime.weekday(.wide).month().day())
        let n = evs.count
        if n == 0 { return d }
        return "\(d): \(n) event\(n == 1 ? "" : "s")\(hours > 0 ? ", \(hoursText(hours)) booked" : "")"
    }
}

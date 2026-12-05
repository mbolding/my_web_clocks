// Week — seven columns in one window, like a printed week planner. The hours run 7 to 9 unless
// something is earlier or later, all-day events lie along the top across the days they cover,
// and today's column is faintly tinted with a red line at the current time.

import SwiftUI

struct WeekView: View {
    let start: Date
    let evs: [Ev]
    let now: Date
    @EnvironmentObject private var planner: Planner

    private let gutter: CGFloat = 46
    private let barH: CGFloat = 18

    var body: some View {
        let days = (0..<7).map { start.adding(days: $0) }
        let timed = evs.filter { !$0.allDay }
        let bars = allDayLanes(evs.filter(\.allDay))
        let lanes = (bars.map(\.lane).max() ?? -1) + 1
        let (lo, hi) = hourRange(timed, days)
        GeometryReader { geo in
            let colW = (geo.size.width - gutter) / 7
            VStack(spacing: 0) {
                header(days, colW)
                Hairline()
                if lanes > 0 {
                    ZStack(alignment: .topLeading) {
                        ForEach(bars, id: \.ev.id) { b in
                            AllDayBar(ev: b.ev)
                                .frame(width: colW * CGFloat(b.last - b.first + 1) - 4, height: barH)
                                .offset(x: gutter + colW * CGFloat(b.first) + 2, y: CGFloat(b.lane) * (barH + 2) + 4)
                        }
                    }
                    .frame(width: geo.size.width, height: CGFloat(lanes) * (barH + 2) + 6, alignment: .topLeading)
                    Hairline()
                }
                GeometryReader { g in
                    let hourH = g.size.height / CGFloat(hi - lo)
                    ZStack(alignment: .topLeading) {
                        grid(days, lo: lo, hi: hi, colW: colW, hourH: hourH)
                        Color.clear.contentShape(Rectangle())
                            .gesture(SpatialTapGesture().onEnded { v in
                                let i = Int((v.location.x - gutter) / colW)
                                if (0..<7).contains(i) { planner.open(.day, days[i]) }
                            })
                        ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                            ForEach(layoutDay(timed.on(day), day)) { p in
                                let x = gutter + colW * CGFloat(i) + 1 + (colW - 3) * CGFloat(p.lane) / CGFloat(p.lanes)
                                let y = CGFloat(p.start.hours(from: day) - Double(lo)) * hourH + 1
                                let h = CGFloat(p.end.timeIntervalSince(p.start) / 3600) * hourH - 2
                                EventBlock(ev: p.ev, compact: true)
                                    .frame(width: (colW - 3) / CGFloat(p.lanes) - 1, height: Swift.max(h, 4))
                                    .offset(x: x, y: y)
                            }
                            if cal.isDate(day, inSameDayAs: now) {
                                let y = CGFloat(now.hours(from: day) - Double(lo)) * hourH
                                if y >= 0 && y <= g.size.height {
                                    NowLine().frame(width: colW).offset(x: gutter + colW * CGFloat(i), y: y - 3.5)
                                }
                            }
                        }
                    }
                    .clipped()
                }
            }
        }
    }

    private func header(_ days: [Date], _ colW: CGFloat) -> some View {
        HStack(spacing: 0) {
            Spacer().frame(width: gutter)
            ForEach(days, id: \.self) { d in
                let today = cal.isDate(d, inSameDayAs: now)
                let tone = today ? Pal.accent : Pal.ink
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(d.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.system(size: 12))
                        .foregroundStyle(today ? Pal.accent : Pal.muted)
                    Text(d.formatted(.dateTime.day()))
                        .font(numFont(20, today ? .semibold : .regular))
                        .foregroundStyle(tone)
                    Spacer(minLength: 0)
                    let h = bookedHours(evs, on: d)
                    if h > 0 {
                        Text(hoursText(h))
                            .font(numFont(10))
                            .foregroundStyle(Pal.muted)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
                .frame(width: colW, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { planner.open(.day, d) }
                .help("Open \(d.formatted(.dateTime.weekday(.wide).month().day()))")
            }
        }
    }

    private func grid(_ days: [Date], lo: Int, hi: Int, colW: CGFloat, hourH: CGFloat) -> some View {
        Canvas { ctx, size in
            if let i = days.firstIndex(where: { cal.isDate($0, inSameDayAs: now) }) {
                ctx.fill(Path(CGRect(x: gutter + colW * CGFloat(i), y: 0, width: colW, height: size.height)),
                         with: .color(Pal.accent.opacity(0.05)))
            }
            for h in lo...hi {
                let y = CGFloat(h - lo) * hourH
                ctx.fill(Path(CGRect(x: gutter, y: y, width: size.width - gutter, height: 1)), with: .color(Pal.hair))
                if h > lo && h < hi {
                    ctx.draw(Text(hourLabel(h)).font(numFont(11)).foregroundStyle(Pal.muted),
                             at: CGPoint(x: gutter - 7, y: y), anchor: .trailing)
                }
            }
            for i in 0...7 {
                let x = gutter + colW * CGFloat(i)
                ctx.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(Pal.hair))
            }
        }
        .allowsHitTesting(false)
    }

    /// 7 to 9, stretched to take in anything earlier or later.
    private func hourRange(_ timed: [Ev], _ days: [Date]) -> (Int, Int) {
        var lo = 7.0, hi = 21.0
        for (i, d) in days.enumerated() {
            for e in timed.on(d) {
                lo = Swift.min(lo, Swift.max(0, e.start.hours(from: days[i])))
                hi = Swift.max(hi, Swift.min(24, e.end.hours(from: days[i])))
            }
        }
        return (Int(lo.rounded(.down)), Int(hi.rounded(.up)))
    }

    private struct Bar { let ev: Ev; let first: Int; let last: Int; let lane: Int }

    /// All-day events as bars across their days, stacked so none overlap.
    private func allDayLanes(_ list: [Ev]) -> [Bar] {
        var laneEnds: [Int] = []
        var out: [Bar] = []
        for e in list.sorted(by: { $0.start < $1.start }) {
            let f = Swift.max(0, daysBetween(start, e.start))
            let l = Swift.min(6, daysBetween(start, e.end.addingTimeInterval(-1)))
            guard f <= l else { continue }
            if let lane = laneEnds.firstIndex(where: { $0 < f }) {
                laneEnds[lane] = l
                out.append(Bar(ev: e, first: f, last: l, lane: lane))
            } else {
                laneEnds.append(l)
                out.append(Bar(ev: e, first: f, last: l, lane: laneEnds.count - 1))
            }
        }
        return out
    }
}

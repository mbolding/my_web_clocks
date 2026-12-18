// EventViews — an event as a tinted block on a timeline, and the card with its particulars that
// opens when it's clicked.

import SwiftUI

/// An event's fill: its calendar colour, faint, so text stays ink on paper.
func fillOpacity(_ scheme: ColorScheme) -> Double { scheme == .dark ? 0.28 : 0.16 }

struct EventBlock: View {
    let ev: Ev
    var compact = false
    @State private var showing = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().fill(ev.color.opacity(fillOpacity(scheme)))
            Rectangle().fill(ev.color).frame(width: compact ? 2 : 3)
            VStack(alignment: .leading, spacing: 1) {
                Text(ev.title)
                    .font(.system(size: compact ? 11 : 13, weight: .semibold))
                    .strikethrough(ev.declined)
                    .foregroundStyle(ev.declined ? Pal.muted : Pal.ink)
                Text(detail)
                    .font(.system(size: compact ? 10 : 11))
                    .foregroundStyle(Pal.muted)
            }
            .padding(.leading, compact ? 5 : 7)
            .padding(.trailing, 2)
            .padding(.top, 2)
        }
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { openInCalendar(ev) }
        .onTapGesture { showing = true }
        .popover(isPresented: $showing, arrowEdge: .trailing) { EventCard(ev: ev) }
        .help("\(ev.title)\n\(shortTime(ev.start))–\(shortTime(ev.end))\(ev.location.isEmpty ? "" : "\n" + ev.location)")
    }

    private var detail: String {
        let t = "\(shortTime(ev.start))–\(shortTime(ev.end))"
        return ev.location.isEmpty ? t : "\(t)  \(ev.location)"
    }
}

/// A one-line all-day event: a bar of its colour across the days it covers.
struct AllDayBar: View {
    let ev: Ev
    @State private var showing = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 4) {
            Rectangle().fill(ev.color).frame(width: 3)
            Text(ev.title)
                .font(.system(size: 11, weight: .medium))
                .strikethrough(ev.declined)
                .foregroundStyle(ev.declined ? Pal.muted : Pal.ink)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .background(ev.color.opacity(fillOpacity(scheme)))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { openInCalendar(ev) }
        .onTapGesture { showing = true }
        .popover(isPresented: $showing, arrowEdge: .bottom) { EventCard(ev: ev) }
        .help(ev.title)
    }
}

/// An event's particulars: time and length, place, calendar and notes.
struct EventCard: View {
    let ev: Ev

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(ev.title)
                .font(.system(size: 17, weight: .semibold))
                .strikethrough(ev.declined)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            Text(whenText(ev))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !ev.location.isEmpty {
                Label(ev.location, systemImage: "mappin.and.ellipse")
                    .font(.system(size: 12))
                    .textSelection(.enabled)
            }
            Label {
                Text(ev.calendarName + (ev.declined ? ", declined" : ""))
            } icon: {
                Circle().fill(ev.color).frame(width: 9, height: 9)
            }
            .font(.system(size: 12))
            if let url = ev.url {
                Link(url.absoluteString, destination: url).font(.system(size: 12)).lineLimit(1)
            }
            if !ev.notes.isEmpty {
                Divider()
                ScrollView {
                    Text(ev.notes)
                        .font(.system(size: 12))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 220)
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Open in Calendar") { openInCalendar(ev) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 330)
    }
}

/// A thin rule in the paper's hairline colour.
struct Hairline: View {
    var vertical = false
    var body: some View {
        Rectangle().fill(Pal.hair).frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
    }
}

/// The red line and dot at the current time.
struct NowLine: View {
    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(Pal.accent).frame(height: 1.5)
            Circle().fill(Pal.accent).frame(width: 7, height: 7).offset(x: -3.5)
        }
        .frame(height: 7)
        .allowsHitTesting(false)
    }
}

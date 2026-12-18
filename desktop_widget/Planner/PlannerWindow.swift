// PlannerWindow — the calendars in a sidebar to show or hide, the toolbar to move through time
// and pick the view, and the view itself on paper.

import SwiftUI
import AppKit

struct PlannerWindow: View {
    @EnvironmentObject private var planner: Planner
    @EnvironmentObject private var store: Store
    @FocusState private var focused: Bool

    var body: some View {
        let (a, b) = planner.range
        let evs = store.events(a, b)
        NavigationSplitView {
            CalendarList()
                .navigationSplitViewColumnWidth(min: 170, ideal: 210, max: 300)
        } detail: {
            content(evs)
                .frame(minWidth: 620, minHeight: 440)
                .background(Pal.paper)
                .focusable()
                .focused($focused)
                .focusEffectDisabled()
                .onKeyPress(.leftArrow) { planner.step(-1); return .handled }
                .onKeyPress(.rightArrow) { planner.step(1); return .handled }
                .onKeyPress(.escape) { planner.back(); return .handled }
                .onAppear { focused = true }
        }
        .navigationTitle(planner.title)
        .navigationSubtitle(store.access == .granted ? planner.summary(evs) : "")
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button { planner.step(-1) } label: { Image(systemName: "chevron.left") }
                    .help("Previous \(planner.unitName)")
                Button { planner.today() } label: {
                    Text("Today").foregroundStyle(planner.showsToday ? Color.primary : Pal.accent)
                }
                .help("Go to today")
                Button { planner.step(1) } label: { Image(systemName: "chevron.right") }
                    .help("Next \(planner.unitName)")
            }
            ToolbarItem(placement: .principal) {
                Picker("View", selection: $planner.mode) {
                    ForEach(Mode.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
        }
    }

    @ViewBuilder
    private func content(_ evs: [Ev]) -> some View {
        switch store.access {
        case .asking:
            Text("Waiting for access to your calendars…")
                .foregroundStyle(Pal.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .denied:
            NoAccess()
        case .granted:
            TimelineView(.everyMinute) { t in
                let (a, b) = planner.range
                switch planner.mode {
                case .day: DayView(day: planner.anchor, evs: evs, now: t.date)
                case .week: WeekView(start: a, evs: evs, now: t.date)
                case .month: MonthView(month: monthStart(planner.anchor), range: (a, b), evs: evs, now: t.date)
                case .year: YearView(year: a, evs: evs, now: t.date)
                }
            }
        }
    }
}

/// Every calendar on the Mac by account, each with a checkbox to show or hide it in Planner.
private struct CalendarList: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let sources = Dictionary(grouping: store.calendars, by: \.source)
        List {
            ForEach(sources.keys.sorted(), id: \.self) { source in
                Section(source) {
                    ForEach(sources[source]!) { c in
                        Toggle(isOn: Binding(get: { !store.hidden.contains(c.id) }, set: { _ in store.toggle(c) })) {
                            Text(c.title).lineLimit(1)
                        }
                        .toggleStyle(.checkbox)
                        .tint(Color(cgColor: c.cgColor))
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .overlay {
            if store.access == .granted && store.calendars.isEmpty {
                Text("No calendars. Add accounts in Calendar's Settings.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
    }
}

private struct NoAccess: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 40))
                .foregroundStyle(Pal.muted)
            Text("Planner can't see your calendars")
                .font(.system(size: 17, weight: .semibold))
            Text("Turn on Planner under Privacy & Security, Calendars, with full access, then reopen it.")
                .font(.system(size: 13))
                .foregroundStyle(Pal.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 360)
            Button("Open Privacy Settings") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

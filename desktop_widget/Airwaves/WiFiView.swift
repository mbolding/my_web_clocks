// WiFiView — the Wi-Fi tab: a channel chart for each band, each network a trapezoid as wide as
// its channel and as tall as its signal, then every network in a table. Hovering a row picks
// its trapezoid out in the chart.

import SwiftUI

struct WiFiView: View {
    @EnvironmentObject private var wifi: WiFi
    @AppStorage("band") private var band = "all"
    @AppStorage("wifiOrder") private var order = "signal"
    @State private var hovered: String?

    var body: some View {
        let aps = wifi.aps
        let shown = band == "all" ? aps : aps.filter { $0.band.rawValue == band }
        let charts = band == "all" ? Band.allCases.filter { b in aps.contains { $0.band == b } }
                                   : Band(rawValue: band).map { [$0] } ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                TimelineView(.periodic(from: .now, by: 1)) { t in
                    let counts = Band.allCases.map { b in aps.filter { $0.band == b }.count }
                    let age = wifi.scannedAt.map { ", scanned \(ago(t.date.timeIntervalSince($0)))" } ?? ""
                    Text("\(aps.count) networks, \(counts[0]) on 2.4, \(counts[1]) on 5 and \(counts[2]) on 6 GHz\(age)\(wifi.scanning ? ", scanning…" : "")")
                        .font(numFont(13)).foregroundStyle(Pal.muted)
                }
                HStack(spacing: 28) {
                    TokenPicker(label: "band", options: ["all", "2.4", "5", "6"], selection: $band, suffix: "GHz")
                    TokenPicker(label: "order", options: ["signal", "name", "channel"], selection: $order)
                }
                .padding(.top, 8)
                WiFiNotes().padding(.top, 8)

                ForEach(charts) { b in
                    BandChart(band: b, aps: aps.filter { $0.band == b }, connected: wifi.link?.bssid, hovered: hovered)
                        .padding(.top, 18)
                }
                if !charts.isEmpty {
                    Hint("Height is signal, −100 to −30 dBm; width is the channel's width; red is the network this Mac is on.")
                        .padding(.top, 4)
                }

                SectionTitle("Networks")
                ApHeader()
                Hairline()
                ForEach(sorted(shown)) { ap in
                    ApRow(ap: ap, connected: ap.bssid != nil && ap.bssid == wifi.link?.bssid, hovered: hovered == ap.id)
                        .onHover { inside in
                            if inside { hovered = ap.id } else if hovered == ap.id { hovered = nil }
                        }
                    Hairline()
                }
                if aps.isEmpty && wifi.powerOn {
                    Hint(wifi.scanning ? "Listening for networks…" : "No networks heard yet.").padding(.top, 8)
                }
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 20)
        }
    }

    private func sorted(_ aps: [AP]) -> [AP] {
        switch order {
        case "name": aps.sorted { ($0.ssid == nil ? 1 : 0, $0.name.lowercased(), -$0.rssi) < ($1.ssid == nil ? 1 : 0, $1.name.lowercased(), -$1.rssi) }
        case "channel": aps.sorted { ($0.center, -$0.rssi) < ($1.center, -$1.rssi) }
        default: aps
        }
    }
}

/// Why something might be missing: Wi-Fi off, no Location access, a failed scan.
struct WiFiNotes: View {
    @EnvironmentObject private var wifi: WiFi

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !wifi.powerOn {
                Hint("Wi-Fi is turned off. Turn it on in Control Centre to see the networks around you.", color: Pal.accent)
            }
            if !wifi.locationOK {
                HStack(spacing: 10) {
                    Hint("macOS hides network names and addresses until Airwaves may use Location Services. It never asks where the Mac is.",
                         color: Pal.accent)
                    ActionText(text: wifi.location == .notDetermined ? "allow" : "location settings") { wifi.askForLocation() }
                }
            }
            if let e = wifi.error { Hint("The last scan failed: \(e)", color: Pal.accent) }
        }
    }
}

/// The classic Wi-Fi analyser picture for one band.
struct BandChart: View {
    let band: Band
    let aps: [AP]
    let connected: String?
    let hovered: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(band.rawValue) GHz, \(aps.count) network\(aps.count == 1 ? "" : "s")")
                .font(serif(14, .semibold)).foregroundStyle(Pal.ink)
            Canvas { ctx, size in
                let r = band.range
                let left: CGFloat = 0, right = size.width - 34
                let top: CGFloat = 16, bottom = size.height - 18
                func px(_ f: Double) -> CGFloat { left + CGFloat((f - r.lowerBound) / (r.upperBound - r.lowerBound)) * (right - left) }
                func py(_ dbm: Int) -> CGFloat { bottom - CGFloat(max(0, min(70, dbm + 100))) / 70 * (bottom - top) }

                // A faint rule every 20 dB, labelled at the right.
                for db in [-90, -70, -50, -30] {
                    let y = py(db)
                    ctx.fill(Path(CGRect(x: left, y: y, width: right - left, height: 0.5)), with: .color(Pal.hair.opacity(0.6)))
                    ctx.draw(Text("\(db)").font(numFont(10)).foregroundStyle(Pal.muted), at: CGPoint(x: right + 4, y: y), anchor: .leading)
                }
                ctx.fill(Path(CGRect(x: left, y: bottom, width: right - left, height: 1)), with: .color(Pal.hair))
                for ch in band.ticks {
                    let x = px(band.freq(Double(ch)))
                    ctx.fill(Path(CGRect(x: x - 0.5, y: bottom, width: 1, height: 4)), with: .color(Pal.muted))
                    ctx.draw(Text("\(ch)").font(numFont(10)).foregroundStyle(Pal.muted), at: CGPoint(x: x, y: bottom + 5), anchor: .top)
                }

                func trapezoid(_ ap: AP) -> Path {
                    let x0 = px(ap.lo), x1 = px(ap.hi), y = py(ap.rssi), ramp = (x1 - x0) * 0.12
                    var p = Path()
                    p.move(to: CGPoint(x: x0, y: bottom))
                    p.addLine(to: CGPoint(x: x0 + ramp, y: y))
                    p.addLine(to: CGPoint(x: x1 - ramp, y: y))
                    p.addLine(to: CGPoint(x: x1, y: bottom))
                    return p
                }
                // Weak first, so strong networks draw on top; then the chosen ones over them all.
                for ap in aps.sorted(by: { $0.rssi < $1.rssi }) {
                    ctx.stroke(trapezoid(ap), with: .color(Pal.ink.opacity(0.4)), lineWidth: 1)
                }
                for ap in aps where ap.bssid != nil && ap.bssid == connected {
                    let p = trapezoid(ap)
                    ctx.fill(p, with: .color(Pal.accent.opacity(0.08)))
                    ctx.stroke(p, with: .color(Pal.accent), lineWidth: 2)
                }
                if let h = aps.first(where: { $0.id == hovered }) {
                    let p = trapezoid(h)
                    ctx.fill(p, with: .color(Pal.ink.opacity(0.08)))
                    ctx.stroke(p, with: .color(Pal.ink), lineWidth: 2)
                }

                // Name the pointed-at row, this Mac's network and the strongest few. One access
                // point often broadcasts several names from the same spot, so those share a label
                // ("Home +2"); a label that would cover another moves up a line, with a hairline
                // down to its network, or is left out if there's no room.
                func samePlace(_ a: AP, _ b: AP) -> Bool {
                    abs(a.center - b.center) < 1 && a.width == b.width && abs(a.rssi - b.rssi) <= 3
                }
                let isMine: (AP) -> Bool = { $0.bssid != nil && $0.bssid == connected }
                var wanted: [AP] = []
                if let h = aps.first(where: { $0.id == hovered }) { wanted.append(h) }
                wanted += aps.filter(isMine)
                wanted += aps.prefix(6)
                var covered = Set<String>()
                var placed: [CGRect] = []
                for ap in wanted where !covered.contains(ap.id) {
                    let group = aps.filter { samePlace($0, ap) }
                    covered.formUnion(group.map(\.id))
                    let mine = group.contains(where: isMine)
                    let more = group.count > 1 ? " +\(group.count - 1)" : ""
                    let label = ctx.resolve(Text(String(ap.name.prefix(18)) + more)
                        .font(serif(11, group.contains { $0.id == hovered } ? .semibold : .regular))
                        .foregroundStyle(mine ? Pal.accent : Pal.ink))
                    let sz = label.measure(in: CGSize(width: 400, height: 40))
                    let x = min(max(px(ap.center), left + sz.width / 2), right - sz.width / 2)
                    let top0 = py(ap.rssi) - 3
                    for lift in 0..<4 {
                        let r = CGRect(x: x - sz.width / 2 - 3, y: top0 - sz.height - CGFloat(lift) * (sz.height + 1),
                                       width: sz.width + 6, height: sz.height)
                        guard r.minY >= 0 else { break }
                        if placed.contains(where: { $0.intersects(r) }) { continue }
                        placed.append(r)
                        if lift > 0 {
                            ctx.fill(Path(CGRect(x: px(ap.center) - 0.25, y: r.maxY, width: 0.5, height: top0 - r.maxY + 3)),
                                     with: .color(Pal.muted.opacity(0.6)))
                        }
                        ctx.draw(label, at: CGPoint(x: x, y: r.maxY), anchor: .bottom)
                        break
                    }
                }
            }
            .frame(height: 170)
        }
    }
}

private enum Col {
    static let dbm: CGFloat = 132, ch: CGFloat = 52, band: CGFloat = 52, width: CGFloat = 64
    static let std: CGFloat = 70, sec: CGFloat = 104, bssid: CGFloat = 138
}

struct ApHeader: View {
    var body: some View {
        HStack(spacing: 8) {
            Text("network").frame(maxWidth: .infinity, alignment: .leading)
            Text("signal").frame(width: Col.dbm, alignment: .leading)
            Text("channel").frame(width: Col.ch, alignment: .trailing)
            Text("GHz").frame(width: Col.band, alignment: .trailing)
            Text("width").frame(width: Col.width, alignment: .trailing)
            Text("standard").frame(width: Col.std, alignment: .leading).padding(.leading, 10)
            Text("security").frame(width: Col.sec, alignment: .leading)
            Text("address").frame(width: Col.bssid, alignment: .leading)
        }
        .font(serif(12)).italic().foregroundStyle(Pal.muted)
        .padding(.vertical, 4)
    }
}

struct ApRow: View {
    let ap: AP
    let connected: Bool
    let hovered: Bool

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                if connected { Rectangle().fill(Pal.accent).frame(width: 7, height: 7) }
                Text(ap.name).font(serif(14, connected ? .semibold : .regular))
                    .foregroundStyle(ap.ssid == nil ? Pal.muted : Pal.ink).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 8) {
                Text("\(ap.rssi)").font(numFont(13)).frame(width: 34, alignment: .trailing)
                SignalBar(dbm: Double(ap.rssi), color: connected ? Pal.accent : Pal.muted)
            }
            .frame(width: Col.dbm, alignment: .leading)
            Text("\(ap.channel)").font(numFont(13)).frame(width: Col.ch, alignment: .trailing)
            Text(ap.band.rawValue).font(numFont(13)).frame(width: Col.band, alignment: .trailing)
            Text("\(ap.width) MHz").font(numFont(13)).frame(width: Col.width, alignment: .trailing)
            Text(ap.standard).font(serif(13)).frame(width: Col.std, alignment: .leading).padding(.leading, 10)
            Text(ap.security).font(serif(13)).frame(width: Col.sec, alignment: .leading)
            Text(ap.bssid ?? "hidden").font(numFont(12)).italic().foregroundStyle(Pal.muted)
                .frame(width: Col.bssid, alignment: .leading).textSelection(.enabled)
        }
        .foregroundStyle(Pal.ink)
        .padding(.vertical, 6)
        .background(hovered ? Pal.hair.opacity(0.35) : .clear)
    }
}

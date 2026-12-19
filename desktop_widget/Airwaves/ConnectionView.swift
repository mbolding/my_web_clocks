// ConnectionView — the network this Mac is on: signal and noise over the last five minutes, the
// link's details, and the other networks that share its stretch of spectrum. It stands in for
// PixelAir's Cell tab, which charted the serving cell the same way.

import SwiftUI

struct ConnectionView: View {
    @EnvironmentObject private var wifi: WiFi

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let l = wifi.link {
                    linked(l)
                } else {
                    Text("Not on Wi-Fi").font(serif(28)).foregroundStyle(Pal.ink)
                    Hint(wifi.powerOn ? "This Mac isn't joined to a Wi-Fi network." : "Wi-Fi is turned off.")
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func linked(_ l: Link) -> some View {
        Text(l.ssid ?? "(name hidden)").font(serif(30)).foregroundStyle(Pal.ink)
        Text("joined on \(l.interface)\(l.band.map { ", \($0.rawValue) GHz channel \(l.channel)" } ?? "")")
            .font(numFont(13)).foregroundStyle(Pal.muted)
        WiFiNotes().padding(.top, 8)

        HStack(alignment: .firstTextBaseline, spacing: 36) {
            Figure(value: "\(l.rssi)", unit: "dBm", label: "signal", color: Pal.accent)
            Figure(value: "\(l.noise)", unit: "dBm", label: "noise")
            Figure(value: "\(l.rssi - l.noise)", unit: "dB", label: "signal to noise")
            Figure(value: l.txRate.formatted(.number.precision(.fractionLength(0))), unit: "Mbit/s", label: "transmit rate")
        }
        .padding(.top, 22)

        LinkChart(rssi: wifi.rssiHist, noise: wifi.noiseHist, capacity: WiFi.history)
            .frame(height: 200)
            .padding(.top, 18)
        Hint("Signal (red) and noise (grey) over the last five minutes, one reading a second; the space between them is the signal-to-noise ratio.")
            .padding(.top, 4)

        SectionTitle("The link")
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 18, verticalSpacing: 7) {
            fact("standard", l.phy)
            fact("channel", l.band.map { "\(l.channel) on \($0.rawValue) GHz, \(l.width) MHz wide" } ?? "\(l.channel)")
            fact("security", l.security)
            fact("access point", l.bssid ?? "hidden until Location is allowed")
            fact("transmit power", "\(l.txPower) mW")
            if let c = l.country, !c.isEmpty { fact("country code", c) }
            fact("Wi-Fi address", l.mac ?? "unknown")
            fact("IP addresses", l.addresses.isEmpty ? "none yet" : l.addresses.joined(separator: "\n"))
        }

        let near = neighbours(l)
        SectionTitle("Sharing the air")
        if near.isEmpty {
            Hint(wifi.aps.isEmpty ? "Waiting for a scan…" : "No other network overlaps this channel. It has the air to itself.")
        } else {
            Hint("\(near.count) other network\(near.count == 1 ? "" : "s") overlap this channel. Ones on the same primary channel take turns with it; ones that only partly overlap add interference.")
                .padding(.bottom, 6)
            ForEach(near) { ap in
                HStack(spacing: 10) {
                    Text(ap.name).font(serif(14)).foregroundStyle(ap.ssid == nil ? Pal.muted : Pal.ink).lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(ap.channel == l.channel ? "same channel" : "overlaps, channel \(ap.channel)")
                        .font(serif(12)).italic().foregroundStyle(Pal.muted)
                    Text("\(ap.rssi) dBm").font(numFont(13)).frame(width: 64, alignment: .trailing)
                    SignalBar(dbm: Double(ap.rssi))
                }
                .padding(.vertical, 5)
                Hairline()
            }
        }
    }

    private func fact(_ k: String, _ v: String) -> some View {
        GridRow {
            Text(k).font(serif(13)).italic().foregroundStyle(Pal.muted).gridColumnAlignment(.trailing)
            Text(v).font(numFont(13)).foregroundStyle(Pal.ink).textSelection(.enabled)
        }
    }

    /// Other access points whose channels overlap this one, strongest first.
    private func neighbours(_ l: Link) -> [AP] {
        guard let band = l.band else { return [] }
        return wifi.aps.filter { ap in
            ap.band == band && ap.bssid != l.bssid && ap.lo < l.hi && ap.hi > l.lo
        }
    }
}

private struct Figure: View {
    let value: String
    let unit: String
    let label: String
    var color: Color = Pal.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(numFont(34)).foregroundStyle(color)
                Text(unit).font(serif(13)).foregroundStyle(Pal.muted)
            }
            Text(label).font(serif(12)).italic().foregroundStyle(Pal.muted)
        }
    }
}

/// Signal and noise on one scale, −100 to −20 dBm, newest at the right.
struct LinkChart: View {
    let rssi: [Double]
    let noise: [Double]
    let capacity: Int

    var body: some View {
        Canvas { ctx, size in
            let right = size.width - 34, top: CGFloat = 6, bottom = size.height - 16
            let lo = -100.0, hi = -20.0
            func y(_ v: Double) -> CGFloat { bottom - CGFloat((max(lo, min(hi, v)) - lo) / (hi - lo)) * (bottom - top) }
            let step = right / CGFloat(capacity - 1)
            func x(_ i: Int, _ n: Int) -> CGFloat { right - step * CGFloat(n - 1 - i) }

            for db in stride(from: -100, through: -20, by: 20) {
                let yy = y(Double(db))
                ctx.fill(Path(CGRect(x: 0, y: yy, width: right, height: 0.5)), with: .color(Pal.hair))
                ctx.draw(Text("\(db)").font(numFont(10)).foregroundStyle(Pal.muted), at: CGPoint(x: right + 4, y: yy), anchor: .leading)
            }
            for m in 0...5 {
                let xx = right - step * CGFloat(m * 60)
                ctx.draw(Text(m == 0 ? "now" : "−\(m) min").font(numFont(10)).foregroundStyle(Pal.muted),
                         at: CGPoint(x: xx, y: bottom + 3), anchor: m == 0 ? .topTrailing : m == 5 ? .topLeading : .top)
            }

            let n = min(rssi.count, noise.count)
            guard n > 1 else { return }
            let r = Array(rssi.suffix(n)), z = Array(noise.suffix(n))
            var band = Path()
            band.move(to: CGPoint(x: x(0, n), y: y(r[0])))
            for i in 1..<n { band.addLine(to: CGPoint(x: x(i, n), y: y(r[i]))) }
            for i in stride(from: n - 1, through: 0, by: -1) { band.addLine(to: CGPoint(x: x(i, n), y: y(z[i]))) }
            band.closeSubpath()
            ctx.fill(band, with: .color(Pal.ink.opacity(0.05)))

            func line(_ v: [Double]) -> Path {
                var p = Path()
                for (i, val) in v.enumerated() {
                    let pt = CGPoint(x: x(i, n), y: y(val))
                    i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                }
                return p
            }
            ctx.stroke(line(z), with: .color(Pal.muted), lineWidth: 1)
            ctx.stroke(line(r), with: .color(Pal.accent), lineWidth: 1.5)
            let last = CGPoint(x: right, y: y(r[n - 1]))
            ctx.fill(Path(ellipseIn: CGRect(x: last.x - 3, y: last.y - 3, width: 6, height: 6)), with: .color(Pal.accent))
        }
    }
}

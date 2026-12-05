// BLEView — the Bluetooth tab: every device heard in the last two minutes, in a steady order,
// with its averaged signal and a sparkline of the last minute or so of packets.

import SwiftUI

struct BLEView: View {
    @EnvironmentObject private var ble: BLE
    @AppStorage("bleOrder") private var order = "first heard"

    var body: some View {
        // Read the clock unconditionally: if it were only read inside the filter, an empty first
        // list would never read it, and the tab would never redraw as devices arrive.
        let t = ble.now
        let recent = ble.devices.values.filter { t.timeIntervalSince($0.lastSeen) < 120 }
        let list = sorted(recent)
        let apple = recent.filter { $0.maker == "Apple" }.count
        let findMy = recent.filter { $0.kind?.hasPrefix("Find My") == true }.count

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(recent.count) devices heard in the last 2 minutes, \(apple) Apple\(findMy > 0 ? ", \(findMy) Find My" : "")")
                    .font(numFont(13)).foregroundStyle(Pal.muted)
                HStack {
                    TokenPicker(label: "order", options: ["first heard", "signal", "name"],
                                selection: Binding(get: { order }, set: { order = $0; ble.resort() }))
                    Spacer()
                    ActionText(text: ble.held ? "▶ live" : "‖ hold", color: ble.held ? Pal.accent : Pal.muted) { ble.held.toggle() }
                }
                .padding(.top, 8)
                if let n = ble.note { Hint(n, color: Pal.accent).padding(.top, 8) }
                Hint("Signal is averaged, and signal order re-sorts every 10 seconds. Many devices change their address every few minutes for privacy, so one phone or AirTag can show up more than once. macOS gives each device an identifier of its own instead of its address.")
                    .padding(.top, 8).padding(.bottom, 10)
                Hairline()
                ForEach(list, id: \.id) { d in
                    DevRow(d: d, now: t)
                    Hairline()
                }
                if recent.isEmpty && ble.note == nil {
                    Hint("Listening for Bluetooth devices…").padding(.top, 8)
                }
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 20)
        }
    }

    private func sorted(_ ds: [Dev]) -> [Dev] {
        switch order {
        case "signal":
            return ds.sorted { (ble.signalOrder[$0.id] ?? .max, $0.firstSeen) < (ble.signalOrder[$1.id] ?? .max, $1.firstSeen) }
        case "name":
            return ds.sorted { ($0.name == nil ? 1 : 0, $0.title.lowercased(), $0.firstSeen) < ($1.name == nil ? 1 : 0, $1.title.lowercased(), $1.firstSeen) }
        default:
            return ds.sorted { $0.firstSeen < $1.firstSeen }      // steady: new ones go to the bottom
        }
    }
}

private struct DevRow: View {
    let d: Dev
    let now: Date

    var body: some View {
        let stale = now.timeIntervalSince(d.lastSeen) > 15
        let ink = stale ? Pal.muted : Pal.ink
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(d.title).font(serif(14)).foregroundStyle(ink)
                let facts = [d.maker.flatMap { $0 == d.title ? nil : $0 },
                             d.kind.flatMap { $0 == d.title ? nil : $0 },
                             d.connectable ? "connectable" : nil,
                             d.tx.map { "transmits at \($0) dBm" }].compactMap { $0 }
                if !facts.isEmpty {
                    Text(facts.joined(separator: ", ")).font(numFont(12)).foregroundStyle(Pal.muted)
                }
                if !d.services.isEmpty {
                    Text(d.services.joined(separator: ", ")).font(serif(12)).foregroundStyle(Pal.muted)
                }
                Text("\(d.id.uuidString.prefix(8)), heard \(ago(now.timeIntervalSince(d.lastSeen)))")
                    .font(numFont(11)).italic().foregroundStyle(Pal.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(d.smooth.isNaN ? d.rssi : Int(d.smooth.rounded())) dBm").font(numFont(13)).foregroundStyle(ink)
                Spark(values: d.hist, capacity: BLE.history).frame(width: 120, height: 20)
            }
        }
        .padding(.vertical, 7)
    }
}

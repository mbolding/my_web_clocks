// BLE — a live Bluetooth LE scan while the Bluetooth tab shows, and what the advertisements
// mean: the maker from the company ID, Apple's message type, and common services. Like
// PixelAir, the list doesn't redraw per packet: signal is averaged, a clock redraws once a
// second, and signal order re-sorts only every ten seconds, so it can be read.

import SwiftUI
import CoreBluetooth

/// Bluetooth SIG company identifiers seen often enough to name.
let companies: [UInt16: String] = [
    0x004C: "Apple", 0x0006: "Microsoft", 0x00E0: "Google", 0x0075: "Samsung", 0x0087: "Garmin",
    0x0059: "Nordic Semiconductor", 0x000D: "Texas Instruments", 0x02E5: "Espressif", 0x0822: "Adafruit",
    0x0499: "Ruuvi", 0x0171: "Amazon", 0x0157: "Huami", 0x038F: "Xiaomi", 0x0310: "SGL Italia",
    0x00D2: "Bose", 0x012D: "Sony", 0x0002: "Intel", 0x01DA: "Logitech", 0x0131: "Cypress",
]

/// Common 16-bit service UUIDs.
let services: [UInt16: String] = [
    0x180A: "device info", 0x180D: "heart rate", 0x180F: "battery", 0x1812: "keyboard/mouse (HID)",
    0x181A: "environmental sensing", 0x1816: "cycling speed", 0x1818: "cycling power",
    0xFE2C: "Google Fast Pair", 0xFEAA: "Eddystone beacon", 0xFEED: "Tile", 0xFD5A: "Samsung SmartTag",
    0xFD6F: "exposure notification", 0xFE9F: "Google", 0xFD44: "Apple", 0xFCF1: "Google",
]

/// Apple puts a message type in the first byte after its company ID.
func appleKind(_ t: UInt8) -> String {
    switch t {
    case 0x02: "iBeacon"
    case 0x05: "AirDrop"
    case 0x06: "HomeKit accessory"
    case 0x07: "AirPods or Beats"
    case 0x08: "Hey Siri"
    case 0x09: "AirPlay target"
    case 0x0A: "AirPlay source"
    case 0x0C: "Handoff"
    case 0x0D, 0x0E: "Instant Hotspot"
    case 0x0F: "Nearby Action"
    case 0x10: "iPhone, iPad, Mac or Watch nearby"
    case 0x12: "Find My (an AirTag, or a device away from its owner)"
    default: String(format: "Apple message 0x%02X", t)
    }
}

func describe(_ u: CBUUID) -> String {
    let s = u.uuidString.uppercased()
    if s == "6E400001-B5A3-F393-E0A9-E50E24DCCA9E" { return "Nordic UART (Bluefruit, CircuitPython BLE)" }
    if s.count == 4, let short = UInt16(s, radix: 16) { return services[short] ?? String(format: "0x%04X", short) }
    return String(s.prefix(8)) + "…"
}

final class Dev {
    let id: UUID
    let firstSeen: Date
    var name: String?
    var rssi = -100
    var smooth = Double.nan
    var hist: [Double] = []
    var lastSeen = Date()
    var maker: String?
    var kind: String?
    var connectable = false
    var tx: Int?
    var services: [String] = []

    init(_ id: UUID) { self.id = id; firstSeen = Date() }
    var title: String { name ?? kind ?? maker ?? "unnamed device" }
}

final class BLE: NSObject, ObservableObject, CBCentralManagerDelegate {
    static let shared = BLE()
    static let history = 60

    /// Bumped once a second; the views read it, so they redraw on the clock and not per packet.
    @Published private(set) var now = Date()
    @Published private(set) var note: String?
    @Published var held = false
    @Published private(set) var signalOrder: [UUID: Int] = [:]

    private(set) var devices: [UUID: Dev] = [:]
    private var central: CBCentralManager?
    private var wanted = false
    private var clock: Timer?
    private var ticks = 0

    func setScanning(_ on: Bool) {
        wanted = on
        if on {
            if central == nil { central = CBCentralManager(delegate: self, queue: .main) } else { start() }
            if clock == nil {
                clock = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in BLE.shared.tick() }
            }
        } else {
            if central?.isScanning == true { central?.stopScan() }
            clock?.invalidate(); clock = nil
        }
    }

    private func start() {
        guard wanted, let c = central, c.state == .poweredOn, !c.isScanning else { return }
        c.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
    }

    private func tick() {
        guard !held else { return }
        if ticks % 10 == 0 { resort() }
        ticks += 1
        now = Date()
    }

    func resort() {
        let order = devices.values.sorted { ($0.smooth.isNaN ? -200 : $0.smooth) > ($1.smooth.isNaN ? -200 : $1.smooth) }
        signalOrder = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($0.element.id, $0.offset) })
    }

    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn: note = nil; start()
        case .poweredOff: note = "Bluetooth is off. Turn it on in Control Centre."
        case .unauthorized: note = "Airwaves isn't allowed to use Bluetooth. Turn it on under Privacy & Security, Bluetooth."
        case .unsupported: note = "This Mac has no Bluetooth LE."
        default: break
        }
    }

    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData ad: [String: Any], rssi RSSI: NSNumber) {
        let r = RSSI.intValue
        guard r < 20 else { return }            // 127 means the radio didn't measure it
        let d = devices[p.identifier] ?? { let n = Dev(p.identifier); devices[p.identifier] = n; return n }()
        d.rssi = r
        d.smooth = d.smooth.isNaN ? Double(r) : 0.85 * d.smooth + 0.15 * Double(r)
        d.hist.append(Double(r))
        if d.hist.count > Self.history { d.hist.removeFirst() }
        d.lastSeen = Date()
        d.connectable = (ad[CBAdvertisementDataIsConnectable] as? NSNumber)?.boolValue ?? false
        if let n = (ad[CBAdvertisementDataLocalNameKey] as? String) ?? p.name, !n.trimmingCharacters(in: .whitespaces).isEmpty {
            d.name = n
        }
        if let m = ad[CBAdvertisementDataManufacturerDataKey] as? Data, m.count >= 2 {
            let b = [UInt8](m)
            let id = UInt16(b[0]) | UInt16(b[1]) << 8
            d.maker = companies[id] ?? String(format: "company 0x%04X", id)
            if id == 0x004C, b.count > 2 { d.kind = appleKind(b[2]) }
        }
        var svc: [String] = []
        if let u = ad[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] { svc += u.map(describe) }
        if let s = ad[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] { svc += s.keys.map(describe) }
        if !svc.isEmpty {
            var seen = Set<String>()
            d.services = svc.filter { seen.insert($0).inserted }
        }
        if let tx = ad[CBAdvertisementDataTxPowerLevelKey] as? NSNumber { d.tx = tx.intValue }
    }
}

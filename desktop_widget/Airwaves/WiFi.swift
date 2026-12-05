// WiFi — the networks in range and the one this Mac is on, from CoreWLAN. A scan runs every
// 20 seconds while the Wi-Fi or Connection tab shows (macOS doesn't throttle scans the way
// Android does), and the link's signal and noise are read once a second for the last five
// minutes. macOS hides network names and addresses from apps without Location access, so
// Airwaves asks for it; it never asks where the Mac is.

import SwiftUI
import CoreWLAN
import CoreLocation

enum Band: String, CaseIterable, Identifiable {
    case b24 = "2.4", b5 = "5", b6 = "6"
    var id: Self { self }

    /// The stretch of spectrum its chart covers, in MHz.
    var range: ClosedRange<Double> {
        switch self {
        case .b24: 2400...2495
        case .b5: 5150...5895
        case .b6: 5925...7125
        }
    }
    var ticks: [Int] {
        switch self {
        case .b24: [1, 6, 11]
        case .b5: [36, 52, 100, 116, 132, 149, 165]
        case .b6: [1, 37, 69, 101, 133, 165, 197, 229]
        }
    }
    func freq(_ ch: Double) -> Double {
        switch self {
        case .b24: ch == 14 ? 2484 : 2407 + 5 * ch
        case .b5: 5000 + 5 * ch
        case .b6: 5950 + 5 * ch
        }
    }
    init?(_ b: CWChannelBand) {
        switch b {
        case .band2GHz: self = .b24
        case .band5GHz: self = .b5
        case .band6GHz: self = .b6
        default: return nil
        }
    }
}

func widthMHz(_ w: CWChannelWidth) -> Int {
    switch w {
    case .width40MHz: 40
    case .width80MHz: 80
    case .width160MHz: 160
    default: 20
    }
}

/// The centre of a channel `width` wide whose primary 20 MHz channel is `ch`, in channel
/// numbers. 5 and 6 GHz bond channels in fixed blocks; 2.4 GHz could go either way, so it
/// guesses the side with room.
func centerChannel(_ ch: Int, width: Int, band: Band) -> Double {
    let n = width / 5
    guard n > 4 else { return Double(ch) }
    switch band {
    case .b24: return Double(ch <= 7 ? ch + 2 : ch - 2)
    case .b5:
        let base = ch >= 149 ? 149 : 36
        let start = base + (ch - base) / n * n
        return Double(start) + Double(n - 4) / 2
    case .b6:
        let start = 1 + (ch - 1) / n * n
        return Double(start) + Double(n - 4) / 2
    }
}

func standardName(_ supports: (CWPHYMode) -> Bool) -> String {
    if let be = CWPHYMode(rawValue: 7), supports(be) { return "Wi-Fi 7" }
    if supports(.mode11ax) { return "Wi-Fi 6" }
    if supports(.mode11ac) { return "Wi-Fi 5" }
    if supports(.mode11n) { return "Wi-Fi 4" }
    return "legacy"
}

func phyName(_ m: CWPHYMode) -> String {
    switch m.rawValue {
    case 7: "Wi-Fi 7 (802.11be)"
    case 6: "Wi-Fi 6 (802.11ax)"
    case 5: "Wi-Fi 5 (802.11ac)"
    case 4: "Wi-Fi 4 (802.11n)"
    case 3: "802.11g"
    case 2: "802.11b"
    case 1: "802.11a"
    default: "unknown"
    }
}

func securityName(_ s: CWSecurity) -> String {
    switch s {
    case .none: "open"
    case .WEP, .dynamicWEP: "WEP"
    case .wpaPersonal, .wpaPersonalMixed: "WPA"
    case .wpa2Personal, .personal: "WPA2"
    case .wpa3Personal: "WPA3"
    case .wpa3Transition: "WPA2/WPA3"
    case .wpaEnterprise, .wpaEnterpriseMixed, .wpa2Enterprise, .enterprise, .wpa3Enterprise: "Enterprise"
    case .OWE, .oweTransition: "enhanced open"
    default: "?"
    }
}

/// One access point heard in a scan.
struct AP: Identifiable, Hashable {
    let id: String
    let ssid: String?
    let bssid: String?
    let rssi: Int
    let noise: Int
    let band: Band
    let channel: Int
    let width: Int
    let center: Double          // MHz
    let standard: String
    let security: String

    var name: String { ssid.flatMap { $0.isEmpty ? nil : $0 } ?? "(hidden)" }
    var lo: Double { center - Double(width) / 2 }
    var hi: Double { center + Double(width) / 2 }

    init?(_ n: CWNetwork, index: Int) {
        guard let ch = n.wlanChannel, let band = Band(ch.channelBand) else { return nil }
        ssid = n.ssid
        bssid = n.bssid
        rssi = n.rssiValue
        noise = n.noiseMeasurement
        self.band = band
        channel = ch.channelNumber
        width = widthMHz(ch.channelWidth)
        center = band.freq(centerChannel(ch.channelNumber, width: width, band: band))
        standard = standardName { n.supportsPHYMode($0) }
        let order: [CWSecurity] = [.wpa3Enterprise, .wpa2Enterprise, .enterprise, .wpaEnterprise, .wpa3Transition,
                                   .wpa3Personal, .OWE, .oweTransition, .wpa2Personal, .personal, .wpaPersonal,
                                   .WEP, .dynamicWEP, .none]
        security = order.first { n.supportsSecurity($0) }.map(securityName) ?? "?"
        id = bssid ?? "\(ssid ?? "")|\(band.rawValue)|\(channel)|\(index)"
    }
}

/// The network this Mac is joined to, read straight from the interface.
struct Link {
    let ssid: String?
    let bssid: String?
    let rssi: Int
    let noise: Int
    let txRate: Double
    let txPower: Int
    let phy: String
    let band: Band?
    let channel: Int
    let width: Int
    let security: String
    let interface: String
    let mac: String?
    let country: String?
    let addresses: [String]

    var lo: Double { center - Double(width) / 2 }
    var hi: Double { center + Double(width) / 2 }
    var center: Double {
        guard let band else { return 0 }
        return band.freq(centerChannel(channel, width: width, band: band))
    }
}

final class WiFi: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = WiFi()
    static let history = 300

    @Published private(set) var aps: [AP] = []
    @Published private(set) var scannedAt: Date?
    @Published private(set) var scanning = false
    @Published private(set) var link: Link?
    @Published private(set) var rssiHist: [Double] = []
    @Published private(set) var noiseHist: [Double] = []
    @Published private(set) var powerOn = true
    @Published private(set) var location: CLAuthorizationStatus = .notDetermined
    @Published private(set) var error: String?

    private let client = CWWiFiClient.shared()
    private var iface: CWInterface? { client.interface() }
    private let queue = DispatchQueue(label: "airwaves.scan", qos: .userInitiated)
    private let locator = CLLocationManager()
    private var scanTimer: Timer?
    private var linkTimer: Timer?

    var locationOK: Bool { location == .authorizedAlways || location == .authorized }

    private override init() {
        super.init()
        locator.delegate = self
        location = locator.authorizationStatus
        if location == .notDetermined { locator.requestWhenInUseAuthorization() }
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        DispatchQueue.main.async {
            self.location = m.authorizationStatus
            if self.locationOK { self.readCached(); self.sample(); if self.scanTimer != nil { self.scanNow() } }
        }
    }

    func askForLocation() {
        if location == .notDetermined {
            locator.requestWhenInUseAuthorization()
        } else {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
        }
    }

    func setActive(link on: Bool, scans: Bool) {
        if on, linkTimer == nil {
            sample()
            linkTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in WiFi.shared.sample() }
        } else if !on {
            linkTimer?.invalidate(); linkTimer = nil
        }
        if scans, scanTimer == nil {
            if aps.isEmpty { readCached() }
            scanNow()
            scanTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { _ in WiFi.shared.scanNow() }
        } else if !scans {
            scanTimer?.invalidate(); scanTimer = nil
        }
    }

    /// What macOS already heard, so the list isn't empty while the first scan runs.
    private func readCached() {
        guard let nets = iface?.cachedScanResults(), !nets.isEmpty else { return }
        publish(Array(nets))
    }

    func scanNow() {
        guard !scanning, let iface else { return }
        guard iface.powerOn() else { powerOn = false; return }
        scanning = true
        queue.async {
            var found: [CWNetwork] = []
            var err: String?
            do { found = Array(try iface.scanForNetworks(withSSID: nil)) } catch { err = error.localizedDescription }
            DispatchQueue.main.async {
                self.scanning = false
                self.error = err
                if err == nil { self.publish(found) }
            }
        }
    }

    private func publish(_ nets: [CWNetwork]) {
        aps = nets.enumerated().compactMap { AP($0.element, index: $0.offset) }.sorted { $0.rssi > $1.rssi }
        scannedAt = Date()
    }

    func sample() {
        guard let i = iface else { link = nil; return }
        powerOn = i.powerOn()
        guard powerOn, i.wlanChannel() != nil, i.rssiValue() != 0 else {
            link = nil; rssiHist = []; noiseHist = []; return
        }
        let ch = i.wlanChannel()
        let name = i.interfaceName ?? "en0"
        let l = Link(ssid: i.ssid(), bssid: i.bssid(), rssi: i.rssiValue(), noise: i.noiseMeasurement(),
                     txRate: i.transmitRate(), txPower: i.transmitPower(), phy: phyName(i.activePHYMode()),
                     band: ch.flatMap { Band($0.channelBand) }, channel: ch?.channelNumber ?? 0,
                     width: ch.map { widthMHz($0.channelWidth) } ?? 20, security: securityName(i.security()),
                     interface: name, mac: i.hardwareAddress(), country: i.countryCode(),
                     addresses: addresses(of: name))
        link = l
        rssiHist.append(Double(l.rssi)); noiseHist.append(Double(l.noise))
        if rssiHist.count > Self.history { rssiHist.removeFirst(rssiHist.count - Self.history) }
        if noiseHist.count > Self.history { noiseHist.removeFirst(noiseHist.count - Self.history) }
    }
}

/// The IPv4 and IPv6 addresses on an interface, as text.
func addresses(of name: String) -> [String] {
    var out: [String] = []
    var head: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&head) == 0, let first = head else { return [] }
    defer { freeifaddrs(head) }
    for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
        let i = p.pointee
        guard String(cString: i.ifa_name) == name, let sa = i.ifa_addr else { continue }
        let fam = Int32(sa.pointee.sa_family)
        guard fam == AF_INET || fam == AF_INET6 else { continue }
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        if getnameinfo(sa, socklen_t(sa.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
            out.append(String(cString: host))
        }
    }
    return out
}

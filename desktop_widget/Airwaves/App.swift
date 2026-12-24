// Airwaves — the radio around this Mac, in ink on paper: every Wi-Fi network in range drawn on
// its channel the way a Wi-Fi analyser does, the network this Mac is on with its signal and
// noise over the last five minutes, and the Bluetooth devices nearby, named from what they
// advertise. A Mac take on PixelAir for Android (a Mac has no NFC or cellular modem, so those
// tabs became Connection). An ordinary app with a window, a menu bar and a Dock icon. It only
// listens: nothing is sent anywhere.

import SwiftUI
import AppKit

@main
struct AirwavesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Airwaves", id: "main") {
            AirWindow()
                .environmentObject(Air.shared)
                .environmentObject(WiFi.shared)
                .environmentObject(BLE.shared)
        }
        .defaultSize(width: 1000, height: 780)
        .commands { AirCommands() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationDidFinishLaunching(_ notification: Notification) { Air.shared.update() }
}

struct AirCommands: Commands {
    @ObservedObject private var air = Air.shared
    @ObservedObject private var ble = BLE.shared

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}

        CommandGroup(before: .sidebar) {
            ForEach(Array(Tab.allCases.enumerated()), id: \.element) { i, tab in
                Toggle(tab.name, isOn: Binding(get: { air.tab == tab }, set: { _ in air.tab = tab }))
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
            }
            Divider()
            Button("Scan Wi-Fi Now") { WiFi.shared.scanNow() }
                .keyboardShortcut("r", modifiers: .command)
            Button(ble.held ? "Resume Bluetooth List" : "Hold Bluetooth List") { ble.held.toggle() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
            Divider()
        }
    }
}

enum Tab: String, CaseIterable, Identifiable {
    case wifi, connection, bluetooth
    var id: Self { self }
    var name: String {
        switch self {
        case .wifi: "Wi-Fi"
        case .connection: "Connection"
        case .bluetooth: "Bluetooth"
        }
    }
}

/// Which tab shows, and whether the window can be seen at all. Like PixelAir, only what's on
/// screen scans: Wi-Fi scans for the Wi-Fi and Connection tabs, Bluetooth for its own tab,
/// and nothing while the window is hidden, minimised or covered.
final class Air: ObservableObject {
    static let shared = Air()

    @Published var tab: Tab {
        didSet { UserDefaults.standard.set(tab.rawValue, forKey: "tab"); update() }
    }

    private init() {
        tab = Tab(rawValue: UserDefaults.standard.string(forKey: "tab") ?? "") ?? .wifi
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeOcclusionStateNotification,
                                               object: nil, queue: .main) { _ in Air.shared.update() }
    }

    var visible: Bool { NSApp?.occlusionState.contains(.visible) ?? true }

    func update() {
        let v = visible
        WiFi.shared.setActive(link: v, scans: v && tab != .bluetooth)
        BLE.shared.setScanning(v && tab == .bluetooth)
    }
}

struct AirWindow: View {
    @EnvironmentObject private var air: Air
    @EnvironmentObject private var wifi: WiFi
    @EnvironmentObject private var ble: BLE

    var body: some View {
        Group {
            switch air.tab {
            case .wifi: WiFiView()
            case .connection: ConnectionView()
            case .bluetooth: BLEView()
            }
        }
        .frame(minWidth: 860, minHeight: 520)
        .background(Pal.paper)
        .navigationTitle("Airwaves")
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Tab", selection: $air.tab) {
                    ForEach(Tab.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            ToolbarItem(placement: .primaryAction) {
                if air.tab == .bluetooth {
                    Button { ble.held.toggle() } label: {
                        Image(systemName: ble.held ? "play.fill" : "pause.fill")
                    }
                    .help(ble.held ? "Resume the live list" : "Hold the list still")
                } else {
                    Button { wifi.scanNow() } label: { Image(systemName: "arrow.clockwise") }
                        .help("Scan for Wi-Fi networks now")
                        .disabled(wifi.scanning)
                }
            }
        }
    }

    private var subtitle: String {
        switch air.tab {
        case .wifi: return wifi.aps.isEmpty ? "" : "\(wifi.aps.count) networks"
        case .connection: return wifi.link.map { $0.ssid ?? "connected" } ?? "not connected"
        case .bluetooth: return ""
        }
    }
}

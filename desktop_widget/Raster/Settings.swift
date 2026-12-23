// The saver's settings, and the window for them that System Settings opens from its Options
// button. They're kept with ScreenSaverDefaults, because savers run in a sandbox, so each Mac
// has its own.

import AppKit
import ScreenSaver
import SwiftUI

struct Settings: Equatable {
    var parts = Set(Part.allCases)
    /// How long a part stays, in seconds. The scroller always stays until its message is done.
    var stay = 22.0
    /// The scroller's messages; with none, it uses its own.
    var messages: [String] = []
    /// Whether the time burns in the flames.
    var time = true

    static let stays = 10.0...60.0
    /// Posted when they're saved, to whichever process is showing the preview.
    static let changed = Notification.Name("com.mbolding.rastertime.settings")

    private static var store: UserDefaults? {
        ScreenSaverDefaults(forModuleWithName: Bundle(for: RasterTimeView.self).bundleIdentifier ?? "com.mbolding.rastertime")
    }

    static func load() -> Settings {
        var settings = Settings()
        guard let store else { return settings }
        store.synchronize()
        // The parts left out are what's kept, so that a new one is on until you say otherwise.
        let left = Set(store.stringArray(forKey: "PartsLeftOut") ?? [])
        let kept = settings.parts.filter { !left.contains($0.key) }
        if !kept.isEmpty { settings.parts = kept }
        if let stay = store.object(forKey: "Stay") as? Double { settings.stay = min(max(stay, stays.lowerBound), stays.upperBound) }
        settings.messages = clean((store.stringArray(forKey: "Messages") ?? []).joined(separator: "\n"))
        if let time = store.object(forKey: "TimeInFlames") as? Bool { settings.time = time }
        return settings
    }

    func save() {
        guard let store = Self.store else { return }
        store.set(Part.allCases.filter { !parts.contains($0) }.map(\.key), forKey: "PartsLeftOut")
        store.set(stay, forKey: "Stay")
        store.set(messages, forKey: "Messages")
        store.set(time, forKey: "TimeInFlames")
        store.synchronize()
        DistributedNotificationCenter.default().postNotificationName(Self.changed, object: nil, userInfo: nil, deliverImmediately: true)
    }

    /// Messages from text with one to a line: in capitals, without what the font can't draw,
    /// and short enough for the texture they go in.
    static func clean(_ text: String) -> [String] {
        let swaps: [Character: String] = ["’": "'", "‘": "'", "–": "-", "—": "-", "…": "...", "♥": "*", "❤": "*", "\t": " "]
        let known = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,!?:-'/* ")
        return text.split(whereSeparator: \.isNewline).compactMap { line in
            let plain = line.map { swaps[$0] ?? String($0) }.joined()
                .folding(options: .diacriticInsensitive, locale: nil).uppercased()
            let message = String(plain.filter(known.contains).prefix(400)).trimmingCharacters(in: .whitespaces)
            return message.isEmpty ? nil : message
        }
    }
}

extension Part {
    /// Its name in the saved settings; don't change these.
    var key: String { String(describing: self) }

    var name: String {
        switch self {
        case .stars: return "Stars and title"
        case .copper: return "Copper scroller"
        case .plasma: return "Plasma"
        case .tunnel: return "Tunnel"
        case .rotozoom: return "Cats"
        case .blobs: return "Metaballs"
        case .glass: return "Glass solid"
        case .twister: return "Twister"
        case .fire: return "Fire"
        }
    }
}

// MARK: The window

/// A window for the settings, for a host to show as a sheet.
final class SettingsWindow: NSWindow {
    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 460, height: 480), styleMask: [.titled], backing: .buffered, defer: false)
        title = "Raster Time"
        isReleasedWhenClosed = false
    }

    /// Fills it in afresh from what's saved.
    func fill() {
        let view = NSHostingView(rootView: SettingsView(settings: .load()) { [weak self] in self?.dismiss() })
        contentView = view
        setContentSize(view.fittingSize)
    }

    override var canBecomeKey: Bool { true }

    private func dismiss() {
        if let sheetParent {
            sheetParent.endSheet(self)
        } else {
            NSApp.endSheet(self)
            orderOut(nil)
        }
    }
}

private struct SettingsView: View {
    @State private var settings: Settings
    @State private var text: String
    private let done: () -> Void

    init(settings: Settings, done: @escaping () -> Void) {
        _settings = State(initialValue: settings)
        _text = State(initialValue: settings.messages.joined(separator: "\n"))
        self.done = done
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Parts").font(.headline)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: 6) {
                    ForEach(Part.allCases, id: \.self) { part in
                        Toggle(part.name, isOn: Binding(get: { settings.parts.contains(part) },
                                                        set: { if $0 { settings.parts.insert(part) } else { settings.parts.remove(part) } }))
                    }
                }
                .toggleStyle(.checkbox)
                Toggle("Show the time in the flames", isOn: $settings.time)
                    .toggleStyle(.checkbox)
                    .disabled(!settings.parts.contains(.fire))
                    .padding(.top, 4)
                if settings.parts.isEmpty { note("Choose at least one.") }
            }

            HStack {
                Text("Each stays")
                Slider(value: $settings.stay, in: Settings.stays)
                Text("\(Int(settings.stay.rounded())) seconds").monospacedDigit().frame(width: 80, alignment: .trailing)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Scroller messages").font(.headline)
                TextEditor(text: $text)
                    .font(.system(.body, design: .monospaced))
                    .frame(height: 90)
                    .overlay(Rectangle().strokeBorder(.separator))
                note("One to a line, shown in capitals. It knows letters, digits and . , ! ? : - ' / and * is a heart. Leave this empty for its own messages.")
            }

            HStack {
                Button("Defaults") { settings = Settings(); text = "" }
                Spacer()
                Button("Cancel", action: done).keyboardShortcut(.cancelAction)
                Button("Done") {
                    settings.stay = settings.stay.rounded()
                    settings.messages = Settings.clean(text)
                    settings.save()
                    done()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(settings.parts.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
    }

    private func note(_ words: String) -> some View {
        Text(words).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

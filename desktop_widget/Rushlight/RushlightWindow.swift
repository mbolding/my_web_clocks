// RushlightWindow — the one window: the cellar with its readings along the top, the cards
// that come up over it, and a status bar that says whether a controller is connected.

import SwiftUI

struct RushlightWindow: View {
    @ObservedObject var delve: Delve
    @AppStorage("accent", store: Accent.defaults) private var accent = Accent.orange
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            TimelineView(.animation) { timeline in
                CellarView(delve: delve, date: timeline.date)
                    .onChange(of: timeline.date) { _, date in delve.tick(date) }
            }
            StatusBar(pads: delve.pads, delve: delve)
        }
        .background(Color(red: 0.03, green: 0.025, blue: 0.06))
        .frame(minWidth: 640, minHeight: 430)
        .environment(\.accent, accent.color)
        .environment(\.colorScheme, .dark)
        .tint(accent.color)
        .onChange(of: scenePhase) { _, phase in if phase != .active { delve.stop() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in delve.stop() }
    }
}

/// The cellar, scaled to fit, with the readings over it and a card when not playing.
struct CellarView: View {
    let delve: Delve
    /// Only here to be different each frame, or SwiftUI would see nothing to redraw.
    let date: Date
    @Environment(\.accent) private var accent

    var body: some View {
        GeometryReader { space in
            let scale = min(space.size.width / Paint.size.width, space.size.height / Paint.size.height)
            ZStack {
                Canvas { context, _ in
                    var c = context
                    c.scaleBy(x: scale, y: scale)
                    Paint.scene(delve, accent: accent, in: c)
                }
                if delve.phase != .title { Readings(delve: delve, scale: scale, date: date) }
                if delve.phase != .playing {
                    Color.black.opacity(0.35)
                    Card(delve: delve, pads: delve.pads, scale: scale, date: date)
                }
            }
            .frame(width: Paint.size.width * scale, height: Paint.size.height * scale)
            .clipped()
            .position(x: space.size.width / 2, y: space.size.height / 2)
        }
    }
}

/// Hearts, oil, bread, the floor and the score, then any news lower down.
struct Readings: View {
    let delve: Delve
    let scale: Double
    /// Delve is a plain reference here, so without a new date each frame SwiftUI would see
    /// nothing changed and keep the first hearts, oil and score it drew.
    let date: Date
    @Environment(\.accent) private var accent

    var body: some View {
        let cellar = delve.cellar
        VStack(spacing: 0) {
            HStack(spacing: 10 * scale) {
                HStack(spacing: 1 * scale) {
                    ForEach(0..<cellar.maxHealth, id: \.self) { i in
                        picture(.heart).saturation(i < cellar.health ? 1 : 0).opacity(i < cellar.health ? 1 : 0.35)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("\(cellar.health) of \(cellar.maxHealth) health")
                HStack(spacing: 3 * scale) {
                    picture(.oil)
                    Capsule().fill(.black.opacity(0.5))
                        .frame(width: 52 * scale, height: 5 * scale)
                        .overlay(alignment: .leading) {
                            Capsule().fill(accent).frame(width: 52 * scale * cellar.oil / Cellar.maxOil)
                        }
                }
                .accessibilityElement()
                .accessibilityLabel("Oil \(Int(cellar.oil)) percent")
                HStack(spacing: 3 * scale) {
                    picture(.bread)
                    Text("\(cellar.bread)")
                }
                .accessibilityElement()
                .accessibilityLabel("\(cellar.bread) bread")
                Spacer()
                Text("Cellar \(cellar.floor) of \(Cellar.floors)")
                Text("\(cellar.score)")
            }
            .frame(height: 22 * scale)
            .padding(.horizontal, 8 * scale)
            .background(LinearGradient(colors: [.black.opacity(0.7), .clear], startPoint: .top, endPoint: .bottom))
            Spacer()
            if let boss = cellar.boss, boss.health < Foe.Kind.snuffer.health || cellar.rooms[1].holds(Spot(cellar.hero)) {
                VStack(spacing: 2 * scale) {
                    Text("The Snuffer")
                    Capsule().fill(.black.opacity(0.6))
                        .frame(width: 180 * scale, height: 5 * scale)
                        .overlay(alignment: .leading) {
                            Capsule().fill(.red).frame(width: 180 * scale * Double(boss.health) / Double(Foe.Kind.snuffer.health))
                        }
                }
                .padding(.bottom, 6 * scale)
            }
            if delve.newsAge < 3 && delve.phase == .playing {
                Text(delve.news)
                    .font(.system(size: 11 * scale, weight: .bold, design: .rounded))
                    .padding(.horizontal, 10 * scale)
                    .padding(.vertical, 4 * scale)
                    .background(.black.opacity(0.6), in: Capsule())
                    .opacity(min(1, (3 - delve.newsAge) * 2))
                    .padding(.bottom, 12 * scale)
            }
        }
        .font(.system(size: 9.5 * scale, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(.white)
    }

    private func picture(_ sprite: Sprite) -> some View {
        Image(decorative: sprite.image, scale: 1).interpolation(.none).resizable()
            .frame(width: Double(sprite.image.width) * scale, height: Double(sprite.image.height) * scale)
    }
}

/// What comes up between goes: the title, pause and the two endings.
struct Card: View {
    let delve: Delve
    @ObservedObject var pads: Pads
    let scale: Double
    /// As in Readings: a new date each frame, so the score and such are never stale.
    let date: Date
    @Environment(\.accent) private var accent

    private var pad: Bool { pads.name != nil }
    private func say(_ onPad: String, _ onKeys: String) -> String { pad ? onPad : onKeys }
    /// Only an Xbox pad is sure to have these as it calls them.
    private var left: String { pads.isXbox ? "LT" : "L" }
    private var right: String { pads.isXbox ? "RT" : "R" }

    var body: some View {
        VStack(spacing: 6 * scale) {
            switch delve.phase {
            case .title, .playing:
                heading("Rushlight")
                Text("Carry your light down five cellars to the cold hearth at the bottom. Light every brazier on a floor to open the stairs.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.85))
                controls
                if delve.best > 0 { Text("Best score \(delve.best)").foregroundStyle(.white.opacity(0.7)) }
                prompt("Press \(say("A", "Space")) to start")
            case .paused:
                heading("Paused")
                controls
                prompt(say("Menu to carry on, View to give up", "Return to carry on, Esc to give up"))
            case .died:
                heading("Your light went out")
                ending
                prompt("Press \(say("A", "Space")) to try again")
            case .won:
                heading("The hearth is lit")
                Text("Down and done in \(Int(delve.cellar.time) / 60):\(String(format: "%02d", Int(delve.cellar.time) % 60)).")
                ending
                prompt("Press \(say("A", "Space")) to go again")
            }
        }
        .font(.system(size: 9.5 * scale, design: .rounded))
        .foregroundStyle(.white)
        .padding(14 * scale)
        .frame(maxWidth: 310 * scale)
        .background(Color(red: 0.09, green: 0.07, blue: 0.13).opacity(0.93), in: RoundedRectangle(cornerRadius: 12 * scale))
    }

    @ViewBuilder private var ending: some View {
        Text("You scored \(delve.cellar.score)\(delve.phase == .died ? " and reached cellar \(delve.cellar.floor)" : "").")
        Text(delve.newBest ? "That's your best yet." : "Your best is \(delve.best).")
            .foregroundStyle(.white.opacity(0.7))
    }

    /// Each control, which lights up as it's used, to see that the controller gets through.
    private var controls: some View {
        let held = pads.held
        return SwiftUI.Grid(alignment: .leading, horizontalSpacing: 14 * scale, verticalSpacing: 4 * scale) {
            GridRow {
                control(say(pads.isXbox ? "Left stick" : "Stick or D-pad", "Arrows"), "walk", held.walk.length > 0)
                control(say("A", "Space"), "strike", held.strike)
            }
            GridRow {
                control(say("Right stick", "WASD"), say("aim", "also walk"), pad ? held.aim.length > 0 : held.walk.length > 0)
                control(say("B", "X"), "dodge", held.dodge)
            }
            GridRow {
                control(say(left, "Shift"), "raise the lantern", held.raise > 0, held.raise)
                control(say("X", "E"), "eat bread, to heal", held.eat)
            }
            GridRow {
                control(say(right, "C"), "throw fire", held.fire)
                control(say("Y", "Tab"), "map", held.map)
            }
        }
        .padding(.vertical, 4 * scale)
    }

    private func control(_ name: String, _ what: String, _ on: Bool, _ amount: Double = 1) -> some View {
        HStack(spacing: 5 * scale) {
            Text(name)
                .font(.system(size: 8.5 * scale, weight: .bold, design: .rounded))
                .padding(.horizontal, 5 * scale)
                .padding(.vertical, 2 * scale)
                .background(on ? accent.opacity(0.35 + 0.65 * amount) : .white.opacity(0.16), in: Capsule())
            Text(what).foregroundStyle(.white.opacity(0.85))
        }
        .accessibilityElement(children: .combine)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 23 * scale, weight: .heavy, design: .serif))
    }

    private func prompt(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5 * scale, weight: .bold, design: .rounded))
            .foregroundStyle(accent)
            .padding(.top, 3 * scale)
    }
}

/// Whether a controller is connected, along the bottom, with how to connect one if not.
struct StatusBar: View {
    @ObservedObject var pads: Pads
    @ObservedObject var delve: Delve
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "gamecontroller.fill")
                .foregroundStyle(pads.name == nil ? Color.white.opacity(0.35) : accent)
            if let name = pads.name {
                Text("\(name) connected\(pads.rumble.works ? "" : ", no rumble")")
            } else {
                Text("No controller, using the keyboard")
                Button("Bluetooth Settings…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
                }
                .buttonStyle(.link)
                .focusable(false)
                .help("Plug an Xbox controller in with a USB cable, or hold its pair button and connect it here")
            }
            Spacer()
            if pads.rumble.works {
                toggle(!delve.still, "waveform", "waveform.slash", "rumble") { delve.still.toggle() }
            }
            toggle(!delve.muted, "speaker.wave.2.fill", "speaker.slash.fill", "sound") { delve.muted.toggle() }
        }
        .font(.callout)
        .foregroundStyle(.white.opacity(0.8))
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(.black.opacity(0.35))
    }

    private func toggle(_ on: Bool, _ yes: String, _ no: String, _ what: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Image(systemName: on ? yes : no) }
            .buttonStyle(.plain)
            .focusable(false)
            .help("Turn the \(what) \(on ? "off" : "on")")
            .accessibilityLabel("Turn the \(what) \(on ? "off" : "on")")
    }
}

// MagpieWindow — the one window: the garden with its score line, the cards that come up over
// it, and a status bar that says whether a controller is connected.

import SwiftUI

struct MagpieWindow: View {
    @ObservedObject var flight: Flight
    @ObservedObject var pads: Pads
    @AppStorage("accent", store: Accent.defaults) private var accent = Accent.orange
    @Environment(\.scenePhase) private var scenePhase

    init(flight: Flight) {
        self.flight = flight
        pads = flight.pads
    }

    var body: some View {
        VStack(spacing: 0) {
            TimelineView(.animation) { timeline in
                GardenView(flight: flight, date: timeline.date)
                    .onChange(of: timeline.date) { _, date in flight.tick(date) }
            }
            StatusBar(pads: pads, flight: flight)
        }
        .background(Color(red: 0.05, green: 0.07, blue: 0.11))
        .frame(minWidth: 600, minHeight: 470)
        .environment(\.accent, accent.color)
        .environment(\.colorScheme, .dark)
        .tint(accent.color)
        .onChange(of: scenePhase) { _, phase in if phase != .active { flight.pause() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in flight.pause() }
    }
}

/// The garden, scaled to fit, with the score line over the sky and a card when not playing.
struct GardenView: View {
    let flight: Flight
    /// Only here to be different each frame, or SwiftUI would see nothing to redraw.
    let date: Date
    @Environment(\.accent) private var accent

    var body: some View {
        GeometryReader { space in
            let scale = min(space.size.width / Paint.size.width, space.size.height / Paint.size.height)
            let garden = flight.garden
            ZStack {
                Canvas { context, _ in
                    var c = context
                    c.scaleBy(x: scale, y: scale)
                    Paint.scene(garden, sparks: flight.sparks, clock: flight.clock, accent: accent, in: c)
                }
                if flight.phase != .title {
                    HStack(spacing: 18 * scale) {
                        Text("\(garden.score)")
                        Text("Night \(garden.night)")
                        Spacer()
                        Text("Nest \(garden.banked) of \(garden.quota)")
                        HStack(spacing: 2 * scale) {
                            ForEach(0..<Garden.maxFeathers, id: \.self) { i in
                                Image(systemName: "bird.fill").opacity(i < garden.feathers ? 1 : 0.2)
                            }
                        }
                        .accessibilityElement()
                        .accessibilityLabel("\(garden.feathers) lives left")
                    }
                    .font(.system(size: 12 * scale, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.7), radius: 2)
                    .padding(.horizontal, 10 * scale)
                    .frame(height: Paint.sky * scale)
                    .frame(maxHeight: .infinity, alignment: .top)
                }
                if flight.phase != .playing {
                    Color.black.opacity(0.35)
                    Card(flight: flight, pads: flight.pads, scale: scale)
                }
            }
            .frame(width: Paint.size.width * scale, height: Paint.size.height * scale)
            .clipped()
            .position(x: space.size.width / 2, y: space.size.height / 2)
        }
    }
}

/// What comes up between flights: the title, pause, the end of a night, the end of a game.
struct Card: View {
    let flight: Flight
    @ObservedObject var pads: Pads
    let scale: Double
    @Environment(\.accent) private var accent

    private var pad: Bool { pads.name != nil }
    private var dash: String { pad ? "A" : "Z" }
    private var drop: String { pad ? "B" : "X" }
    private var start: String { pad ? "Start" : "Return" }
    private var select: String { pad ? "Select" : "Esc" }

    var body: some View {
        VStack(spacing: 8 * scale) {
            switch flight.phase {
            case .title, .playing:
                heading("Magpie")
                Text("Bring enough shiny things to your nest before dawn. The more you carry, the slower you fly, but a big haul scores far more. Owls chase what they see. Bushes hide you.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.85))
                PadPicture(held: pads.held, scale: scale)
                    .padding(.vertical, 2 * scale)
                VStack(spacing: 3 * scale) {
                    Text("\(pad ? "D-pad" : "Arrows") to fly, **\(dash)** to dash, **\(drop)** to drop a shiny and distract an owl")
                    if flight.best > 0 { Text("Best score \(flight.best)").foregroundStyle(.white.opacity(0.7)) }
                }
                prompt("Press \(dash) to start")
            case .paused:
                heading("Paused")
                prompt("\(start) to carry on, \(select) to give up")
            case .nightOver:
                heading("Night \(flight.garden.night) done")
                Text("\(flight.garden.bonus) points for the time left. Score \(flight.garden.score).")
                prompt("Press \(dash) for the next night")
            case .gameOver:
                heading(flight.dawn ? "Dawn came first" : "The owls win")
                Text("You scored \(flight.garden.score) and reached night \(flight.garden.night).")
                Text(flight.newBest ? "That's your best yet." : "Your best is \(flight.best).")
                    .foregroundStyle(.white.opacity(0.7))
                prompt("Press \(dash) to play again")
            }
        }
        .font(.system(size: 10.5 * scale, design: .rounded))
        .foregroundStyle(.white)
        .padding(18 * scale)
        .frame(maxWidth: 330 * scale)
        .background(Color(red: 0.08, green: 0.1, blue: 0.18).opacity(0.93), in: RoundedRectangle(cornerRadius: 14 * scale))
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 25 * scale, weight: .heavy, design: .rounded))
    }

    private func prompt(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12 * scale, weight: .bold, design: .rounded))
            .foregroundStyle(accent)
            .padding(.top, 4 * scale)
    }
}

/// A little pad that lights up with what's pressed, to see that the controller gets through.
struct PadPicture: View {
    let held: Buttons
    let scale: Double
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 20 * scale) {
            Grid(horizontalSpacing: 1 * scale, verticalSpacing: 1 * scale) {
                GridRow { gap; key(held.steer.y < 0); gap }
                GridRow { key(held.steer.x < 0); key(false); key(held.steer.x > 0) }
                GridRow { gap; key(held.steer.y > 0); gap }
            }
            HStack(spacing: 7 * scale) {
                button("Select", held.select, 10)
                button("Start", held.start, 10)
            }
            HStack(spacing: 7 * scale) {
                button("Drop", held.drop, 18)
                button("Dash", held.dash, 18)
            }
        }
        .padding(.horizontal, 22 * scale)
        .padding(.vertical, 8 * scale)
        .background(.white.opacity(0.08), in: Capsule())
        .accessibilityHidden(true)
    }

    private var gap: some View { Color.clear.frame(width: 11 * scale, height: 11 * scale) }
    private func key(_ on: Bool) -> some View {
        RoundedRectangle(cornerRadius: 2 * scale).fill(on ? accent : .white.opacity(0.3))
            .frame(width: 11 * scale, height: 11 * scale)
    }
    private func button(_ name: String, _ on: Bool, _ size: Double) -> some View {
        VStack(spacing: 3 * scale) {
            Circle().fill(on ? accent : .white.opacity(0.3)).frame(width: size * scale, height: size * scale)
            Text(name).font(.system(size: 7.5 * scale, design: .rounded)).foregroundStyle(.white.opacity(0.7))
        }
    }
}

/// Whether a controller is connected, along the bottom, with how to connect one if not.
struct StatusBar: View {
    @ObservedObject var pads: Pads
    @ObservedObject var flight: Flight
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "gamecontroller.fill")
                .foregroundStyle(pads.name == nil ? Color.white.opacity(0.35) : accent)
            if let name = pads.name {
                Text("\(name) connected")
            } else {
                Text("No controller, using the keyboard")
                Button("Bluetooth Settings…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
                }
                .buttonStyle(.link)
                .focusable(false)
                .help("On an 8BitDo Zero 2, press A and Start to turn it on, hold Select for 3 seconds, then connect to Wireless Controller")
            }
            Spacer()
            Button { flight.muted.toggle() } label: {
                Image(systemName: flight.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
            }
            .buttonStyle(.plain)
            .focusable(false)
            .help(flight.muted ? "Turn the sound on" : "Turn the sound off")
            .accessibilityLabel(flight.muted ? "Turn the sound on" : "Turn the sound off")
        }
        .font(.callout)
        .foregroundStyle(.white.opacity(0.8))
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(.black.opacity(0.35))
    }
}

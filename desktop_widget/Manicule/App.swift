// Manicule — a plain text editor for Markdown files, with light syntax colouring
// and no preview. An ordinary document app, like Map Browser is an ordinary app: New,
// Open, Save, Revert, recent files and window tabs all come from DocumentGroup.

import SwiftUI

@main
@MainActor
enum Main {
    static func main() {
        // The tagline command, which scripts use, is this program too.
        if CommandLine.arguments.dropFirst().first == Remote.flag { exit(Remote.command(Array(CommandLine.arguments.dropFirst(2)))) }
        ManiculeApp.main()
    }
}

struct ManiculeApp: App {
    init() {
        Reopening.start()
        EditorModel.startServing()
    }

    var body: some Scene {
        DocumentGroup(newDocument: { MarkdownDocument() }) { file in
            EditorView(document: file.document, file: file.fileURL)
        }
        .defaultSize(width: 760, height: 820)
        .commands {
            TextEditingCommands()
            TextSizeCommands()
            TagLineCommands()
            CommandGroup(replacing: .help) {
                Button("Manicule Help") { Help.open() }
                    .keyboardShortcut("?", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
        }
    }
}

struct TextSizeCommands: Commands {
    @AppStorage("fontSize") private var fontSize = 13.0

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Button("Make Text Bigger") { fontSize = min(fontSize + 1, 36) }
                .keyboardShortcut("=", modifiers: .command)
            Button("Make Text Smaller") { fontSize = max(fontSize - 1, 9) }
                .keyboardShortcut("-", modifiers: .command)
            Button("Make Text Normal Size") { fontSize = 13 }
                .keyboardShortcut("0", modifiers: .command)
            Divider()
        }
    }
}

struct TagLineCommands: Commands {
    @FocusedObject private var model: EditorModel?
    @AppStorage(TagLine.shownKey) private var isShown = true

    var body: some Commands {
        CommandGroup(before: .toolbar) {
            Toggle("Tag Line", isOn: $isShown)
            Button("Go to Tag Line") { model?.focusTag() }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(model == nil)
            Button("Run Selection or Code") { model?.runAtCursor() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(model == nil)
            Button("Stop Command") { model?.stop() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(model?.running == nil)
            Divider()
        }
    }
}

struct SettingsView: View {
    @AppStorage("fontSize") private var fontSize = 13.0
    @AppStorage("monospaced") private var monospaced = true
    @AppStorage("accent", store: Accent.defaults) private var accent = Accent.orange
    @AppStorage(Reopening.key) private var reopens = true

    var body: some View {
        Form {
            Picker("Font", selection: $monospaced) {
                Text("Monospaced").tag(true)
                Text("System").tag(false)
            }
            Stepper(value: $fontSize, in: 9...36) {
                LabeledContent("Size", value: "\(Int(fontSize)) pt")
            }
            // The same colour the widgets share, so changing it here recolours them too.
            Picker("Accent color", selection: $accent) {
                ForEach(Accent.allCases) { accent in
                    Label { Text(accent.name) } icon: { Image(nsImage: accent.swatch) }
                        .tag(accent)
                }
            }
            Toggle("Reopen documents after quitting", isOn: $reopens)
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .fixedSize()
    }
}

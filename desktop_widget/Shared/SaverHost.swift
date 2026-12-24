// SaverHost — loads a built .saver the way macOS does, to try it without installing it.
// build.sh compiles this on its own and uses it to draw a saver's thumbnail and for --run.
//   SaverHost <x.saver>                        run it in a window; ⌃⌘F for full screen, ⌘, for its settings
//   SaverHost <x.saver> --thumbnails <dir>     write thumbnail.png and thumbnail@2x.png
//   SaverHost <x.saver> --still <file.png> <part> <seconds> [width height]
//                                              write a picture of one part
// The pictures come from a stillWith: method on the saver's view class, as Raster's has.

import AppKit
import ScreenSaver

@main
struct SaverHost {
    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("SaverHost: \(message)\n".utf8))
        exit(1)
    }

    @MainActor static func main() {
        let arguments = CommandLine.arguments
        guard arguments.count > 1 else { fail("which saver?") }
        guard let bundle = Bundle(path: arguments[1]) else { fail("\(arguments[1]) isn't a bundle") }
        do { try bundle.loadAndReturnError() } catch { fail("couldn't load it: \(error)") }
        guard let type = bundle.principalClass as? ScreenSaverView.Type else { fail("its principal class isn't a ScreenSaverView") }

        switch arguments.dropFirst(2).first {
        case "--thumbnails":
            guard arguments.count > 3 else { fail("which folder?") }
            let part = bundle.object(forInfoDictionaryKey: "ThumbnailPart") as? Int ?? 0
            let seconds = bundle.object(forInfoDictionaryKey: "ThumbnailSeconds") as? Double ?? 8
            for (name, scale) in [("thumbnail", 1), ("thumbnail@2x", 2)] {
                // Drawn large and scaled down, so the fine detail is smoothed.
                write(still(type, part: part, seconds: seconds, width: 1080, height: 696),
                      to: arguments[3] + "/\(name).png", width: 90 * scale, height: 58 * scale)
            }
        case "--still":
            guard arguments.count > 5, let part = Int(arguments[4]), let seconds = Double(arguments[5]) else {
                fail("--still wants a file, a part and a number of seconds")
            }
            let width = arguments.count > 7 ? Int(arguments[6]) ?? 960 : 960
            let height = arguments.count > 7 ? Int(arguments[7]) ?? 600 : 600
            write(still(type, part: part, seconds: seconds, width: width, height: height), to: arguments[3], width: width, height: height)
        default:
            run(type, name: bundle.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Screen saver")
        }
    }

    static func still(_ type: ScreenSaverView.Type, part: Int, seconds: Double, width: Int, height: Int) -> NSImage {
        let selector = NSSelectorFromString("stillWith:")
        let options: NSDictionary = ["part": part, "seconds": seconds, "width": width, "height": height]
        guard (type as AnyObject).responds(to: selector),
              let image = (type as AnyObject).perform(selector, with: options)?.takeUnretainedValue() as? NSImage else {
            fail("it couldn't draw a still")
        }
        return image
    }

    static func write(_ image: NSImage, to path: String, width: Int, height: Int) {
        guard let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { fail("couldn't make \(path)") }
        context.interpolationQuality = .high
        context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let scaled = context.makeImage(),
              let png = NSBitmapImageRep(cgImage: scaled).representation(using: .png, properties: [:]) else { fail("couldn't make \(path)") }
        do { try png.write(to: URL(fileURLWithPath: path)) } catch { fail("couldn't write \(path): \(error)") }
    }

    @MainActor static func run(_ type: ScreenSaverView.Type, name: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let delegate = HostDelegate(type: type, name: name)
        app.delegate = delegate
        let menu = NSMenu(), item = NSMenuItem()
        item.submenu = NSMenu()
        item.submenu?.addItem(withTitle: "Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
            .keyEquivalentModifierMask = [.command, .control]
        item.submenu?.addItem(withTitle: "Settings…", action: #selector(HostDelegate.showSettings), keyEquivalent: ",")
        item.submenu?.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(item)
        let editItem = NSMenuItem(), edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        menu.addItem(editItem)
        app.mainMenu = menu
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class HostDelegate: NSObject, NSApplicationDelegate {
    private let type: ScreenSaverView.Type
    private let name: String
    private var window: NSWindow?

    init(type: ScreenSaverView.Type, name: String) {
        self.type = type
        self.name = name
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let frame = NSRect(x: 0, y: 0, width: 1120, height: 700)
        guard let view = type.init(frame: frame, isPreview: false) else { SaverHost.fail("its view wouldn't start") }
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
        window.title = name
        window.collectionBehavior = .fullScreenPrimary
        window.contentView = view
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        view.startAnimation()
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Shows the saver's settings as a sheet, as System Settings does.
    @objc func showSettings() {
        guard let window, window.attachedSheet == nil, let view = window.contentView as? ScreenSaverView,
              view.hasConfigureSheet, let sheet = view.configureSheet else { return NSSound.beep() }
        window.beginSheet(sheet) { _ in
            view.stopAnimation()
            view.startAnimation()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

import AppKit
import DroidQRCore
import SwiftUI

@main
struct DroidQRApp {
    @MainActor
    static func main() {
        let arguments = CommandLine.arguments

        if arguments.contains("--version") {
            print("DroidQR \(DroidQRVersion.version) build \(DroidQRVersion.build)")
            exit(0)
        }

        let application = NSApplication.shared

        if arguments.contains("--selftest") {
            application.setActivationPolicy(.prohibited)
            application.finishLaunching()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            exit(SelfTest.run())
        }

        if let index = arguments.firstIndex(of: "--render-shots") {
            application.setActivationPolicy(.prohibited)
            application.finishLaunching()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            let directory = arguments.count > index + 1 ? arguments[index + 1] : "dist/shots"
            exit(Reporter.renderShots(to: directory))
        }

        application.setActivationPolicy(.regular)

        let model = AppModel()
        let hosting = NSHostingView(rootView: RootView(model: model))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "DroidQR"
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width: 960, height: 640)
        window.contentView = hosting
        window.center()
        window.setFrameAutosaveName("DroidQR.MainWindow")

        let delegate = AppDelegate()
        delegate.window = window
        application.delegate = delegate

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        model.boot()

        if arguments.contains("--smoke") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                let ok = window.isVisible && window.contentView != nil
                print(ok ? "SMOKE OK" : "SMOKE FAILED")
                exit(ok ? 0 : 1)
            }
        }

        application.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            window?.makeKeyAndOrderFront(nil)
        }
        return true
    }
}

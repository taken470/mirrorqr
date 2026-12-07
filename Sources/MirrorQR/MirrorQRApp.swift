import AppKit
import MirrorQRCore
import SwiftUI

@main
struct MirrorQRApp {
    @MainActor
    static func main() {
        let arguments = CommandLine.arguments

        if arguments.contains("--version") {
            print("MirrorQR \(MirrorQRVersion.version) build \(MirrorQRVersion.build)")
            exit(0)
        }

        // `--lang ko` / `--lang en` 로 화면 언어를 고정할 수 있다 (점검·캡처용).
        if let index = arguments.firstIndex(of: "--lang"), arguments.count > index + 1 {
            if let language = AppLanguage(rawValue: arguments[index + 1].lowercased()) {
                L10n.setLanguage(language)
            }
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
        MainMenu.install()

        let model = AppModel()
        let hosting = NSHostingView(rootView: RootView(model: model))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = MirrorQRVersion.displayName
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width: 960, height: 640)
        window.contentView = hosting
        window.center()
        window.setFrameAutosaveName("MirrorQR.MainWindow")

        let delegate = AppDelegate()
        delegate.window = window
        application.delegate = delegate

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        model.boot()

        // 하루 한 번, 조용히 새 버전을 살펴본다 (오프라인·비공개 저장소면 그냥 넘어간다).
        if !arguments.contains("--smoke") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                Updater.shared.autoCheckIfDue()
            }
        }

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

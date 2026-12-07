import AppKit
import MirrorQRCore

/// 앱 메뉴 막대.
///
/// MirrorQR 은 AppKit 로 직접 띄우는 앱이라 기본 메뉴가 없다. 필요한 줄만 만들어 붙인다 —
/// `MirrorQR` 메뉴의 **업데이트 확인…** 과, 주소·코드 입력칸에서 ⌘C·⌘V 가 동작하도록
/// 편집 메뉴를 함께 둔다.
enum MainMenu {
    /// 「업데이트 확인…」 이 부를 대상. 메뉴가 살아 있는 동안 함께 산다.
    final class UpdateAction: NSObject {
        @objc func checkForUpdates(_ sender: Any?) {
            Updater.shared.checkForUpdates(interactive: true)
        }
    }

    private static let updateAction = UpdateAction()

    static let updateSelector = #selector(UpdateAction.checkForUpdates(_:))

    static var checkForUpdatesTitle: String {
        L10n.t("Check for Updates…", "업데이트 확인…")
    }

    static var windowMenuTitle: String {
        L10n.t("Window", "창")
    }

    @MainActor
    static func install() {
        let menu = build()
        NSApp.mainMenu = menu
        if let window = menu.items.first(where: { $0.submenu?.title == windowMenuTitle })?.submenu {
            NSApp.windowsMenu = window
        }
    }

    @MainActor
    static func build() -> NSMenu {
        let main = NSMenu()

        // MARK: 앱 메뉴 — 정보 · 업데이트 확인 · 가리기 · 종료
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let app = NSMenu()
        appItem.submenu = app
        app.addItem(
            withTitle: L10n.t("About MirrorQR", "MirrorQR 정보"),
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        app.addItem(.separator())
        let check = app.addItem(
            withTitle: checkForUpdatesTitle,
            action: updateSelector,
            keyEquivalent: "u"
        )
        check.target = updateAction
        app.addItem(.separator())
        app.addItem(
            withTitle: L10n.t("Hide MirrorQR", "MirrorQR 가리기"),
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        let hideOthers = app.addItem(
            withTitle: L10n.t("Hide Others", "기타 가리기"),
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        app.addItem(
            withTitle: L10n.t("Show All", "모두 보기"),
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        app.addItem(.separator())
        app.addItem(
            withTitle: L10n.t("Quit MirrorQR", "MirrorQR 종료"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        // MARK: 편집 메뉴 — 입력칸의 ⌘C · ⌘V · ⌘A
        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: L10n.t("Edit", "편집"))
        editItem.submenu = edit
        edit.addItem(withTitle: L10n.t("Undo", "실행 취소"), action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: L10n.t("Redo", "다시 실행"), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: L10n.t("Cut", "오려두기"), action: Selector(("cut:")), keyEquivalent: "x")
        edit.addItem(withTitle: L10n.t("Copy", "복사하기"), action: Selector(("copy:")), keyEquivalent: "c")
        edit.addItem(withTitle: L10n.t("Paste", "붙여넣기"), action: Selector(("paste:")), keyEquivalent: "v")
        edit.addItem(withTitle: L10n.t("Select All", "전체 선택"), action: Selector(("selectAll:")), keyEquivalent: "a")

        // MARK: 창 메뉴
        let windowItem = NSMenuItem()
        main.addItem(windowItem)
        let window = NSMenu(title: windowMenuTitle)
        windowItem.submenu = window
        window.addItem(
            withTitle: L10n.t("Minimize", "최소화"),
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        )
        window.addItem(
            withTitle: L10n.t("Zoom", "확대/축소"),
            action: #selector(NSWindow.performZoom(_:)),
            keyEquivalent: ""
        )
        window.addItem(.separator())
        window.addItem(
            withTitle: L10n.t("Bring All to Front", "모두 앞으로 가져오기"),
            action: #selector(NSApplication.arrangeInFront(_:)),
            keyEquivalent: ""
        )

        return main
    }
}

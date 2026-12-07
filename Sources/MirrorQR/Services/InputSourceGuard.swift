import AppKit
import Carbon
import Foundation
import MirrorQRCore

/// 미러링 창을 쓰는 동안만 맥 입력기를 영문(ABC)으로 바꾸고, 나가면 원래 입력기로 되돌린다.
///
/// 글자가 안 들어가던 원인은 macOS 한글 입력기(IME)였다 — 한글 입력기가 조합 중이면
/// 글쇠가 scrcpy 로 전달되지 않는다. 사용자가 매번 메뉴 막대에서 ABC 를 고르지 않도록
/// 미러링 창이 앞으로 오면 바꾸고, 다른 앱으로 넘어가거나 미러링이 끝나면 되돌린다.
/// 전환에 실패하면 앱이 경고 배너로 안내한다(이중 안전장치).
final class InputSourceGuard {
    private(set) var policy: InputSourceSwapGuard
    /// 화면·기록에 남길 소식.
    var onLog: ((String) -> Void)?
    /// 입력기가 바뀌었을 때 (배너 갱신용).
    var onStateChange: ((InputSourceState) -> Void)?

    private var scrcpyPID: pid_t?
    private var wasFrontmost = false
    private var observer: NSObjectProtocol?

    init(enabled: Bool = true) {
        policy = InputSourceSwapGuard(enabled: enabled)
    }

    var enabled: Bool { policy.enabled }

    func setEnabled(_ enabled: Bool) {
        let action = policy.setEnabled(enabled)
        if enabled {
            onLog?(L10n.t(
                "Mac input will switch to ABC while the mirror window is in front",
                "미러링 창을 쓰는 동안 맥 입력기를 ABC로 자동 전환합니다"
            ))
        } else {
            onLog?(L10n.t(
                "Auto input switch is off — use ABC manually",
                "자동 입력기 전환을 껐습니다 — 직접 ABC로 바꿔 주세요"
            ))
        }
        apply(action)
    }

    /// scrcpy 가 떴을 때 부른다.
    func begin(pid: pid_t) {
        scrcpyPID = pid
        wasFrontmost = false
        startObserving()
        pollFrontmost()
    }

    /// 미러링이 끝났을 때 부른다.
    func end() {
        apply(policy.mirroringDeactivated())
        scrcpyPID = nil
        wasFrontmost = false
        stopObserving()
    }

    /// 3초 점검 때마다 앞에 있는 앱을 확인한다 (알림을 놓쳐도 상태가 맞도록).
    func pollFrontmost() {
        guard let pid = scrcpyPID else { return }
        let frontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
        if frontmost, !wasFrontmost {
            wasFrontmost = true
            apply(policy.mirroringActivated(current: InputSourceMonitor.current()))
        } else if !frontmost, wasFrontmost {
            wasFrontmost = false
            apply(policy.mirroringDeactivated())
        }
    }

    // MARK: - 알림

    private func startObserving() {
        guard observer == nil else { return }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleActivation(notification)
        }
    }

    private func stopObserving() {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        observer = nil
    }

    private func handleActivation(_ notification: Notification) {
        guard let pid = scrcpyPID,
              let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
            return
        }
        if app.processIdentifier == pid {
            wasFrontmost = true
            apply(policy.mirroringActivated(current: InputSourceMonitor.current()))
        } else if wasFrontmost {
            wasFrontmost = false
            apply(policy.mirroringDeactivated())
        }
    }

    // MARK: - 실제 전환

    private func apply(_ action: InputSourceSwapAction) {
        switch action {
        case .none:
            break
        case .switchToASCII(let restoreTo):
            if selectASCII() {
                let restoreName = restoreTo.name.isEmpty ? restoreTo.id : restoreTo.name
                onLog?(L10n.t(
                    "Mac input switched to ABC — will restore to \(restoreName)",
                    "맥 입력기를 ABC로 바꿨습니다 — 나중에 \(restoreName)(으)로 되돌립니다"
                ))
            } else {
                policy.switchFailed()
                onLog?(L10n.t(
                    "Couldn't switch the Mac input source automatically — pick ABC in the menu bar",
                    "맥 입력기를 자동으로 바꾸지 못했습니다 — 메뉴 막대에서 ABC를 골라 주세요"
                ))
            }
        case .restore(let source):
            if select(source) {
                onLog?(L10n.t(
                    "Mac input restored to \(source.name)",
                    "맥 입력기를 \(source.name)(으)로 되돌렸습니다"
                ))
            }
        }
        onStateChange?(InputSourceMonitor.current())
    }

    @discardableResult
    private func select(_ source: InputSourceState) -> Bool {
        guard let list = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] else {
            return false
        }
        if !source.id.isEmpty {
            for candidate in list where InputSourceMonitor.string(candidate, kTISPropertyInputSourceID) == source.id {
                return TISSelectInputSource(candidate) == noErr
            }
        }
        if !source.name.isEmpty {
            for candidate in list where InputSourceMonitor.string(candidate, kTISPropertyLocalizedName) == source.name {
                return TISSelectInputSource(candidate) == noErr
            }
        }
        return false
    }

    @discardableResult
    private func selectASCII() -> Bool {
        guard let source = TISCopyCurrentASCIICapableKeyboardInputSource()?.takeRetainedValue() else {
            return false
        }
        return TISSelectInputSource(source) == noErr
    }
}

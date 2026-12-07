import Carbon
import Foundation
import MirrorQRCore

/// macOS 입력 소스(한/영)를 읽고, 바뀌면 알린다.
///
/// `TISCopyCurrentKeyboardInputSource` 는 읽기 전용 표준 API 라 별도 권한이 필요 없다.
/// 한글 입력기가 선택되어 있으면 macOS 가 글쇠를 IME 조합으로 붙잡아 scrcpy 로 글자가 가지 않는다.
final class InputSourceMonitor {
    var onChange: ((InputSourceState) -> Void)?
    private var observer: NSObjectProtocol?

    static func current() -> InputSourceState {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return .unknown
        }
        let id = string(source, kTISPropertyInputSourceID) ?? ""
        let name = string(source, kTISPropertyLocalizedName) ?? ""
        let ascii = bool(source, kTISPropertyInputSourceIsASCIICapable) ?? true
        return InputSourceState(id: id, name: name, isASCIICapable: ascii)
    }

    static func string(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }

    static func bool(_ source: TISInputSource, _ key: CFString) -> Bool? {
        guard let pointer = TISGetInputSourceProperty(source, key) else { return nil }
        let value = Unmanaged<CFBoolean>.fromOpaque(pointer).takeUnretainedValue()
        return CFBooleanGetValue(value)
    }

    func start() {
        stop()
        observer = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.onChange?(InputSourceMonitor.current())
        }
    }

    func stop() {
        if let observer {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
        observer = nil
    }

    deinit {
        stop()
    }
}

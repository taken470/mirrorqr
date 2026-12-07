import Foundation

/// macOS 입력 소스(한/영) 상태. 미러링 중 글자가 안 들어가는 가장 흔한 원인이다.
///
/// 한글(2벌식) 같은 비ASCII 입력 소스가 선택되어 있으면 macOS 가 글쇠를 IME 조합(markedText)으로
/// 붙잡아, scrcpy 로 글자 키가 전달되지 않는다. 숫자·괄호는 들어가는데 글자만 안 들어가는 증상이
/// 정확히 이 경우다. 그래서 앱이 입력 소스를 읽어(읽기 전용, 권한 불필요) 안내 배너를 띄우고,
/// 미러링 창을 앞으로 가져오면 영문(ASCII)으로 바꿨다가 돌아설 때 원래 입력기로 되돌린다.
public struct InputSourceState: Equatable {
    public let id: String
    public let name: String
    public let isASCIICapable: Bool

    public init(id: String, name: String, isASCIICapable: Bool) {
        self.id = id
        self.name = name
        self.isASCIICapable = isASCIICapable
    }

    /// 읽지 못했을 때. 배너를 띄우지 않는 쪽으로 둔다.
    public static let unknown = InputSourceState(id: "", name: "", isASCIICapable: true)
    /// 미러링용 ABC(영문) — 전환 실패 시 되돌아갈 기본값.
    public static let ascii = InputSourceState(id: "com.apple.keylayout.ABC", name: "ABC", isASCIICapable: true)
}

public enum InputSourcePolicy {
    /// 지금 입력기로 글자 키가 폰에 닿지 않을 수 있는지.
    public static func shouldWarn(_ state: InputSourceState) -> Bool {
        guard !state.id.isEmpty || !state.name.isEmpty else { return false }
        return !state.isASCIICapable
    }

    /// 한국어 입력기인지 (안내 문구를 고르는 데 쓴다).
    public static func isKorean(_ state: InputSourceState) -> Bool {
        let id = state.id.lowercased()
        return id.contains("korean") || id.contains("2set") || id.contains("3set")
            || id.contains("gureum") || id.contains("han2")
    }
}

/// 미러링 창을 앞으로 가져왔을 때 입력기를 영문으로 바꾸고, 나갈 때 되돌리는 규칙.
///
/// Carbon API 를 직접 부르지 않는 순수 상태 기계라 단위 테스트로 전이를 모두 확인한다.
/// 실제 전환은 앱 계층(`InputSourceGuard`)이 이 결정에 따라 `TISSelectInputSource` 를 부른다.
public enum InputSourceSwapAction: Equatable {
    case none
    /// 영문으로 바꾼다. `restoreTo` 는 나중에 되돌릴 입력기.
    case switchToASCII(restoreTo: InputSourceState)
    /// `restoreTo` 입력기로 되돌린다.
    case restore(InputSourceState)
}

public struct InputSourceSwapGuard: Equatable {
    /// 사용자가 켜고 끄는 설정 (기본 켜짐).
    public private(set) var enabled: Bool
    /// 영문으로 바꾸기 전의 입력기. nil 이면 지금은 바꾼 상태가 아니다.
    public private(set) var saved: InputSourceState?

    public init(enabled: Bool = true) {
        self.enabled = enabled
    }

    public var hasSavedSource: Bool { saved != nil }

    /// 설정을 바꾼다. 끄면 바꿔 두었던 입력기를 바로 되돌린다.
    public mutating func setEnabled(_ enabled: Bool) -> InputSourceSwapAction {
        self.enabled = enabled
        guard !enabled else { return .none }
        return consumeRestore()
    }

    /// 사용자가 미러링 창을 클릭해 앞으로 가져왔다.
    public mutating func mirroringActivated(current: InputSourceState) -> InputSourceSwapAction {
        guard enabled else { return .none }
        guard InputSourcePolicy.shouldWarn(current) else {
            // 이미 영문이면 기억해 둘 것이 없다. (직전에 바꿔 둔 것이 있으면 그대로 둔다)
            return .none
        }
        saved = current
        return .switchToASCII(restoreTo: current)
    }

    /// 다른 맥 앱으로 넘어갔거나 미러링이 끝났다.
    public mutating func mirroringDeactivated() -> InputSourceSwapAction {
        consumeRestore()
    }

    /// 전환에 실패했다 — 기억을 지우고 배너로 안내한다.
    public mutating func switchFailed() {
        saved = nil
    }

    private mutating func consumeRestore() -> InputSourceSwapAction {
        guard let saved else { return .none }
        self.saved = nil
        return .restore(saved)
    }
}

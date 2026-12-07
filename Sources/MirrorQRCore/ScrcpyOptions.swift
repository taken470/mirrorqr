import Foundation

/// scrcpy 키보드 입력 방식.
///
/// - `uhid`: 폰이 실제 물리 키보드로 인식한다. 폰의 한글 입력기(삼성 키보드·Gboard)가 그대로 동작해
///   Shift+Space 한/영 전환이 되지만, 기기에 따라 글자 입력이 멈추는 사례가 있다(HyperOS 실기기 확인).
/// - `sdk`: Android API 수준으로 키 이벤트를 주입한다. 어디서나 안정적이지만 ASCII 중심이라
///   한글 입력은 폰의 IME 조합으로만 된다.
/// 그래서 둘을 화면에서 골라 끄고 켤 수 있게 한다.
public enum KeyboardMode: String, CaseIterable, Identifiable, Equatable {
    case uhid
    case sdk

    public var id: String { rawValue }

    /// scrcpy 에 넘기는 `--keyboard=` 값.
    public var flagValue: String { rawValue }

    /// 화면에 크게 보이는 이름.
    public var title: String {
        switch self {
        case .uhid: return "UHID"
        case .sdk: return "SDK"
        }
    }

    /// 선택 버튼 아래 보조 설명.
    public var shortLabel: String {
        switch self {
        case .uhid: return L10n.t("Shift+Space EN/KR", "Shift+Space 한/영")
        case .sdk: return L10n.t("Most stable", "안정 호환")
        }
    }

    public var detail: String {
        switch self {
        case .uhid:
            return L10n.t(
                "The phone sees a real keyboard. EN/KR switching works as on the phone.",
                "폰이 실제 키보드로 인식합니다. 한/영 전환이 그대로 됩니다."
            )
        case .sdk:
            return L10n.t(
                "Try this when characters don't arrive. Stable on most phones.",
                "글자가 안 들어갈 때 바꿔 보세요. 대부분의 기기에서 안정적입니다."
            )
        }
    }

    public var summaryLabel: String {
        L10n.t("Keyboard \(title)", "키보드 \(title)")
    }
}

/// scrcpy 실행 옵션. 화면의 토글과 실제 명령줄이 1:1로 맞도록 여기서만 만든다.
public struct ScrcpyOptions: Equatable {
    public var turnScreenOff: Bool
    public var alwaysOnTop: Bool
    public var stayAwake: Bool
    public var keyboardMode: KeyboardMode
    /// 창을 작게 줄여 써도 글자가 자글자글해지지 않게 한다 (원본 해상도 · 16M · OpenGL).
    /// 폰 원본 해상도를 16Mbps 로 받고 OpenGL 밉맵 축소 보정을 쓴다. 끄면 scrcpy 기본값으로 돌아간다.
    public var crispSmallWindow: Bool

    public init(
        turnScreenOff: Bool = false,
        alwaysOnTop: Bool = true,
        stayAwake: Bool = true,
        keyboardMode: KeyboardMode = .uhid,
        crispSmallWindow: Bool = true
    ) {
        self.turnScreenOff = turnScreenOff
        self.alwaysOnTop = alwaysOnTop
        self.stayAwake = stayAwake
        self.keyboardMode = keyboardMode
        self.crispSmallWindow = crispSmallWindow
    }

    public func arguments(serial: String? = nil) -> [String] {
        var arguments = ["--keyboard=\(keyboardMode.flagValue)"]
        if crispSmallWindow {
            // 해상도를 줄이지 않는다 — 폰 원본 해상도 그대로 받아야 작은 창에서도 한글 획이 살아 있다.
            // (`--max-size` 를 넣으면 2712px 세로 폰이 가로 576px 로 반 토막 나 글자가 뭉개진다.)
            arguments.append("--video-bit-rate=16M")
            // macOS 의 기본 렌더러(metal)는 SDL3 에서 트라이리니어·미프맵 축소 필터링을 하지 못해
            // 창을 작게 줄이면 글자 가로획이 빠지고 깨진다 (Genymobile/scrcpy#40, PR #3895).
            // OpenGL 쪽은 4.1 Core Profile 에서 미프맵·트라이리니어가 자동으로 켜지므로
            // `--no-mipmaps` 는 넣지 않는다 (넣으면 오히려 꺼져 글자가 다시 깨진다).
            arguments.append("--render-driver=opengl")
        }
        if turnScreenOff { arguments.append("--turn-screen-off") }
        if alwaysOnTop { arguments.append("--always-on-top") }
        if stayAwake { arguments.append("--stay-awake") }
        if let serial, !serial.isEmpty {
            arguments.append("--serial=\(serial)")
        }
        return arguments
    }

    public func commandLine(executable: String = "scrcpy", serial: String? = nil) -> String {
        ShellQuote.join(executable: executable, arguments: arguments(serial: serial))
    }

    public func summary() -> String {
        var parts: [String] = [keyboardMode.summaryLabel]
        if turnScreenOff { parts.append(L10n.t("Phone screen off", "폰 화면 끔")) }
        if alwaysOnTop { parts.append(L10n.t("Always on top", "항상 위")) }
        if stayAwake { parts.append(L10n.t("Stay awake", "화면 꺼짐 방지")) }
        if crispSmallWindow { parts.append(L10n.t("Sharp small window", "선명한 작은 창")) }
        return parts.joined(separator: " · ")
    }
}

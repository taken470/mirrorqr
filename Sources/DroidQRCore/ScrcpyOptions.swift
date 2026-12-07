import Foundation

/// scrcpy 실행 옵션. 화면의 토글과 실제 명령줄이 1:1로 맞도록 여기서만 만든다.
public struct ScrcpyOptions: Equatable {
    public var turnScreenOff: Bool
    public var alwaysOnTop: Bool
    public var stayAwake: Bool
    public var keyboardMode: String

    public init(turnScreenOff: Bool = false, alwaysOnTop: Bool = true, stayAwake: Bool = true, keyboardMode: String = "uhid") {
        self.turnScreenOff = turnScreenOff
        self.alwaysOnTop = alwaysOnTop
        self.stayAwake = stayAwake
        self.keyboardMode = keyboardMode
    }

    /// `--keyboard=uhid` 는 키 입력을 실제 물리 키보드처럼(UHID) 보내
    /// 폰의 한글 입력기(천지인·Gboard)가 그대로 동작하게 한다.
    public func arguments(serial: String? = nil) -> [String] {
        var arguments = ["--keyboard=\(keyboardMode)"]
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
        var parts: [String] = ["키보드 UHID"]
        if turnScreenOff { parts.append("폰 화면 끔") }
        if alwaysOnTop { parts.append("항상 위") }
        if stayAwake { parts.append("화면 꺼짐 방지") }
        return parts.joined(separator: " · ")
    }
}

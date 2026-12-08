import Foundation

/// 안드로이드가 입력 주입(`INJECT_EVENTS`)을 막아, 화면은 보이는데 마우스·키보드가
/// 폰에 닿지 않는 상태인지 로그에서 알아본다.
///
/// 샤오미·포코·레드미(HyperOS/MIUI)는 「USB 디버깅(보안 설정)」을 켜고 **한 번 재부팅**하지
/// 않으면 이 권한을 주지 않는다. scrcpy 는 그때 아래 두 줄 중 하나를 남긴다.
///
///     [server] ERROR: Could not invoke method
///     Caused by: java.lang.SecurityException: Injecting input events requires the caller … to have the INJECT_EVENTS permission.
///     Make sure you have enabled "USB debugging (Security Settings)" and then rebooted your device.
///
/// 키보드가 안 들어가는 다른 원인(맥 입력기 한글 상태)은 `InputSourcePolicy` 가 따로 본다.
public enum InputInjectionBlock {
    /// 로그에 나타나는 표지. 소문자로 바꿔 비교한다.
    public static let markers: [String] = [
        "inject_events",
        "injecting input events",
        "usb debugging (security setting",
        "usb debugging(security setting"
    ]

    /// 글(로그 한 덩어리·실패 문구)에 입력 주입 차단의 흔적이 있는지.
    public static func isBlocked(in text: String) -> Bool {
        guard !text.isEmpty else { return false }
        let lower = text.lowercased()
        return markers.contains { lower.contains($0) }
    }

    /// 여러 줄(화면에 뜬 경고·오류) 중 하나라도 차단 문구인지.
    public static func isBlocked(in lines: [String]) -> Bool {
        lines.contains { isBlocked(in: $0) }
    }

    /// 차단 문구가 있는 첫 줄 (없으면 nil).
    ///
    /// scrcpy 의 `WARN:`/`ERROR:` 접두사는 "Could not invoke method" 줄에만 붙고, 진짜 원인인
    /// `Caused by: java.lang.SecurityException: … INJECT_EVENTS permission.` 줄에는 붙지 않는다.
    /// 그래서 `ScrcpyLog.highlights` 만 보면 놓친다 — 로그 원문에서 직접 찾는다.
    public static func detectingLine(in text: String) -> String? {
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, isBlocked(in: line) else { continue }
            return line.count > 240 ? String(line.prefix(240)) + "…" : line
        }
        return nil
    }

    /// 배너 제목 — 증상과 대상 기기를 한눈에.
    public static var title: String {
        L10n.t(
            "Mouse & keyboard blocked (Xiaomi/POCO)",
            "마우스·키보드가 막혔습니다 (샤오미/POCO)"
        )
    }

    /// 배너 본문 — 폰에서 할 일.
    public static var detail: String {
        L10n.t(
            "Enable 'USB debugging (Security Settings)' in Developer options, reboot your phone once, then check the switch is still ON — some POCO/Xiaomi phones turn it off by themselves on a reboot.",
            "폰 개발자 옵션에서 「USB 디버깅(보안 설정)」을 켜고 폰을 1회 재부팅해 주세요. 재부팅 뒤 그 스위치가 다시 꺼져 있지 않은지 확인하세요 — 샤오미·포코는 재부팅하면 저절로 꺼지는 경우가 있습니다."
        )
    }

    /// 배너 아래 덧붙이는 설정 경로 (버튼 옆에 작게).
    public static var path: String {
        L10n.t(
            "Settings › Additional settings › Developer options › USB debugging (Security settings) → reboot → check it is still ON",
            "설정 › 추가 설정 › 개발자 옵션 › USB 디버깅(보안 설정) → 재부팅 → 다시 켜져 있는지 확인"
        )
    }

    /// 배너 버튼 — 앱 안 안내(처음 설정)로 데려간다.
    public static var actionTitle: String {
        L10n.t("Open first setup", "처음 설정 열기")
    }
}

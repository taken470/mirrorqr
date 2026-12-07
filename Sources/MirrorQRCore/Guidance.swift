import Foundation

/// 화면에 그대로 띄우는 안내 문장 중, 문구 자체가 지켜져야 하는 것들.
///
/// QR 페어링 경고와 「폰 화면 끄고 미러링」 안내는 초보자가 가장 자주 틀리는 지점이라
/// 문장을 화면 코드에 흩어 두지 않고 여기에 한 번만 적는다. `--selftest` 가 두 언어 모두
/// 핵심 낱말이 들어 있는지 확인한다.
public enum Guidance {
    // MARK: QR 페어링 — 일반 카메라 앱으로 스캔하는 실수 막기

    public static let qrScanEnglish =
        "Do NOT use the normal Camera app. You MUST open Settings > Developer options > Wireless debugging > Pair device with QR code on your phone to scan."
    public static let qrScanKorean =
        "반드시 폰의 설정 > 개발자 옵션 > 무선 디버깅 > QR 코드로 기기 페어링 메뉴를 열어서 스캔해야 합니다."

    /// 지금 언어의 문장.
    public static var qrScanPrimary: String { L10n.t(qrScanEnglish, qrScanKorean) }
    /// 반대 언어의 문장 (두 언어를 함께 보여 준다).
    public static var qrScanSecondary: String { L10n.t(qrScanKorean, qrScanEnglish) }
    public static var qrScanTitle: String {
        L10n.t("Scan it from Wireless debugging only", "무선 디버깅 메뉴에서만 스캔하세요")
    }

    // MARK: 폰 화면 끄고 미러링 (`--turn-screen-off`)

    /// 옵션이 실제로 하는 일.
    public static var screenOffHeadline: String {
        L10n.t(
            "The phone screen turns off by itself — the Mac keeps showing it",
            "폰 화면만 꺼지고 맥 창에는 그대로 보입니다"
        )
    }

    public static var screenOffBody: String {
        L10n.t(
            "With this on, the phone's screen stays black from the moment mirroring starts. You never need to touch the phone — do not press its physical power button.",
            "미러링을 시작하는 순간 폰 화면만 꺼진 채로 미러링됩니다. 폰을 만질 필요가 없으니 물리 전원 버튼은 누르지 마세요."
        )
    }

    public static var screenOffPowerButton: String {
        L10n.t(
            "Pressing the phone's power button wakes Android to the lock screen, so the mirror window goes black (locked) too. Use the mirror window instead.",
            "폰의 전원 버튼을 누르면 안드로이드가 잠금 화면으로 넘어가 미러링 창도 검게(잠금 화면) 됩니다. 창 안에서 켜고 끄세요."
        )
    }

    public static var screenOffShortcut: String {
        L10n.t(
            "In the mirror window: Option (Alt) + O turns the phone screen off · Option (Alt) + Shift + O turns it back on.",
            "미러링 창에서 Option(Alt)+O = 폰 화면 끄기 · Option(Alt)+Shift+O = 다시 켜기."
        )
    }

    public static var screenOffWireless: String {
        L10n.t(
            "Over Wi-Fi, scrcpy's “stay awake” has no effect (Android only honours it while charging over USB). If the phone locks by itself, press Option + Shift + O in the mirror window.",
            "무선(와이파이) 연결에서는 scrcpy 의 「화면 꺼짐 방지」가 동작하지 않습니다(안드로이드는 USB 충전 중에만 지킵니다). 폰이 스스로 잠기면 창에서 Option+Shift+O 를 누르세요."
        )
    }

    public static var screenOffNeedsRestart: String {
        L10n.t(
            "Changed while mirroring? Close and start mirroring again for this to apply.",
            "미러링 중에 바꿨다면 「닫기」 뒤 다시 시작해야 적용됩니다."
        )
    }

    public static var stayAwakeSuggestion: String {
        L10n.t("Also keep the phone awake", "화면 꺼짐 방지도 함께 켜기")
    }
}

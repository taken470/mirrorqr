import Foundation

/// 앱의 세 화면. 사이드바 순서는 처음 설정을 마쳤는지에 따라 바뀐다.
///
/// - 첫 실행(페어링·연결 이력 없음): `1. 처음 설정 → 2. QR 페어링 → 3. 연결`
/// - 페어링이나 연결을 한 번이라도 마친 뒤: `1. 연결 → 2. QR 페어링 → 3. 처음 설정`
///
/// 순서를 화면(RootView)이 아니라 여기서 정해 두어, 단위 테스트와 `--selftest` 가 같은 규칙을
/// 확인할 수 있게 한다.
public enum AppSection: String, CaseIterable, Identifiable, Equatable {
    case connect
    case pairing
    case guide

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .connect: return L10n.t("Connect", "연결")
        case .pairing: return L10n.t("QR Pairing", "QR 페어링")
        case .guide: return L10n.t("First setup", "처음 설정")
        }
    }

    public var symbol: String {
        switch self {
        case .connect: return "rectangle.on.rectangle"
        case .pairing: return "qrcode"
        case .guide: return "list.number"
        }
    }

    public var subtitle: String {
        switch self {
        case .connect:
            return L10n.t(
                "Show the phone on your Mac and type with the Mac keyboard.",
                "폰 화면을 맥에 띄우고 키보드로 조작합니다."
            )
        case .pairing:
            return L10n.t(
                "Pair wireless debugging with a single QR code.",
                "QR 한 장으로 무선 디버깅을 연결합니다."
            )
        case .guide:
            return L10n.t(
                "Every tap you need on the phone, numbered in order.",
                "폰에서 눌러야 할 곳을 번호 순서로 정리했습니다."
            )
        }
    }

    /// 사이드바에 세울 순서. `hasDeviceHistory` 는 페어링 성공 또는 기기 연결 이력이 있는지.
    public static func order(hasDeviceHistory: Bool) -> [AppSection] {
        hasDeviceHistory ? [.connect, .pairing, .guide] : [.guide, .pairing, .connect]
    }

    /// 그 순서에서 몇 번째인지 (1부터).
    public func step(hasDeviceHistory: Bool) -> Int {
        (Self.order(hasDeviceHistory: hasDeviceHistory).firstIndex(of: self) ?? 0) + 1
    }
}

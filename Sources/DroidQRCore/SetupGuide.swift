import Foundation

/// 안내 한 단계. 화면에는 ①②③ 번호가 붙는다.
public struct SetupStep: Identifiable, Equatable {
    public let number: Int
    public let title: String
    public let detail: String
    public let path: String?
    public let command: String?

    public init(number: Int, title: String, detail: String, path: String? = nil, command: String? = nil) {
        self.number = number
        self.title = title
        self.detail = detail
        self.path = path
        self.command = command
    }

    public var id: Int { number }
    public var badge: String { SetupGuide.circled(number) }
}

public struct SetupSection: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let summary: String
    public let symbol: String
    public let steps: [SetupStep]

    public init(id: String, title: String, summary: String, symbol: String, steps: [SetupStep]) {
        self.id = id
        self.title = title
        self.summary = summary
        self.symbol = symbol
        self.steps = steps
    }
}

/// 폰 기종. 메뉴 이름이 기기마다 달라서, 고른 기종에 맞는 말로 안내한다.
public enum DeviceBrand: String, CaseIterable, Identifiable, Equatable {
    case samsung
    case xiaomi
    case other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .samsung: return "삼성 갤럭시"
        case .xiaomi: return "샤오미 · 포코"
        case .other: return "기타 안드로이드"
        }
    }

    public var shortTitle: String {
        switch self {
        case .samsung: return "삼성"
        case .xiaomi: return "샤오미·포코"
        case .other: return "기타"
        }
    }

    public var symbol: String {
        switch self {
        case .samsung: return "s.circle"
        case .xiaomi: return "x.circle"
        case .other: return "circle.grid.2x2"
        }
    }

    /// 설정 앱에서 개발자 옵션을 켜는 메뉴 이름 (기기마다 다르다).
    public var buildNumberLabel: String {
        switch self {
        case .samsung: return "빌드번호"
        case .xiaomi: return "OS 버전"
        case .other: return "빌드번호"
        }
    }

    public var buildNumberPath: String {
        switch self {
        case .samsung: return "설정 › 휴대전화 정보 › 소프트웨어 정보 › 빌드번호"
        case .xiaomi: return "설정 › 내 기기 › OS 버전"
        case .other: return "설정 › 휴대전화 정보 › 빌드번호"
        }
    }

    public var developerOptionsPath: String {
        switch self {
        case .samsung: return "설정 › 개발자 옵션"
        case .xiaomi: return "설정 › 추가 설정 › 개발자 옵션"
        case .other: return "설정 › 시스템 › 개발자 옵션"
        }
    }

    /// 모델 이름으로 기종을 짐작한다. (SM_G973N → 삼성, 2311DRK48G · POCO · Redmi → 샤오미)
    public static func guess(model: String?) -> DeviceBrand {
        guard let model, !model.isEmpty else { return .other }
        let upper = model.uppercased().replacingOccurrences(of: "_", with: " ")
        if upper.hasPrefix("SM ") || upper.contains("SAMSUNG") || upper.hasPrefix("SAMSUNG") {
            return .samsung
        }
        if upper.contains("POCO") || upper.contains("REDMI") || upper.hasPrefix("MI ") || upper.hasPrefix("MI-") {
            return .xiaomi
        }
        // 샤오미 내부 모델명은 숫자 4자리로 시작한다 (예: 2311DRK48G, 2211133C).
        let digits = upper.prefix(4)
        if digits.count == 4, digits.allSatisfy({ $0.isNumber }) {
            return .xiaomi
        }
        return .other
    }
}

/// 폰에서 눌러야 하는 곳을 번호 순서로 정리한 안내문.
///
/// v1.1.0 부터는 맥에 설치할 것이 없다(adb·scrcpy 가 앱 안에 들어 있음).
/// 그래서 안내는 폰 설정만 다루고, 기종(brand)에 따라 메뉴 이름을 맞춰 준다.
public enum SetupGuide {
    /// ① ~ ⑳, 그 뒤는 (21) 처럼 표기한다.
    private static let circledNumbers: [String] = [
        "①", "②", "③", "④", "⑤", "⑥", "⑦", "⑧", "⑨", "⑩",
        "⑪", "⑫", "⑬", "⑭", "⑮", "⑯", "⑰", "⑱", "⑲", "⑳"
    ]

    public static func circled(_ number: Int) -> String {
        if number >= 1, number <= circledNumbers.count {
            return circledNumbers[number - 1]
        }
        return "(\(number))"
    }

    private struct DraftStep {
        let title: String
        let detail: String
        let path: String?
    }

    private struct DraftSection {
        let id: String
        let title: String
        let summary: String
        let symbol: String
        let steps: [DraftStep]
    }

    /// 기종에 맞춘 안내 전체. 번호는 ①부터 빈틈없이 이어진다.
    public static func sections(for brand: DeviceBrand) -> [SetupSection] {
        var number = 0
        return drafts(for: brand).map { draft in
            let steps = draft.steps.map { step -> SetupStep in
                number += 1
                return SetupStep(number: number, title: step.title, detail: step.detail, path: step.path)
            }
            return SetupSection(
                id: draft.id,
                title: draft.title,
                summary: draft.summary,
                symbol: draft.symbol,
                steps: steps
            )
        }
    }

    public static func stepCount(for brand: DeviceBrand) -> Int {
        sections(for: brand).reduce(0) { $0 + $1.steps.count }
    }

    /// 번호가 1부터 빈틈없이 이어지는지 (안내문이 어긋나지 않았는지 확인용).
    public static func isNumberingContinuous(_ sections: [SetupSection]) -> Bool {
        let numbers = sections.flatMap { $0.steps.map(\.number) }
        return numbers == Array(1...max(numbers.count, 1))
    }

    // MARK: - 기종별 본문

    private static func drafts(for brand: DeviceBrand) -> [DraftSection] {
        [
            developerSection(brand),
            debuggingSection(brand),
            wirelessStabilitySection(brand),
            quickTileSection(brand),
            pairingSection(brand),
            keyboardSection(brand)
        ]
    }

    private static func developerSection(_ brand: DeviceBrand) -> DraftSection {
        let firstDetail: String
        switch brand {
        case .samsung:
            firstDetail = "설정 → 휴대전화 정보 → 소프트웨어 정보로 들어가 「빌드번호」를 빠르게 7번 누릅니다. 화면 잠금 비밀번호를 물으면 입력하세요. \"개발자 모드가 설정되었습니다\"가 뜨면 성공입니다."
        case .xiaomi:
            firstDetail = "설정 → 내 기기로 들어가 「OS 버전」을 빠르게 7번 누릅니다. HyperOS 이전(MIUI) 폰이라면 「MIUI 버전」을 7번 누르면 됩니다. \"개발자 옵션이 이미 켜져 있습니다\" 같은 안내가 뜨면 이미 켜진 것입니다."
        case .other:
            firstDetail = "설정 → 휴대전화 정보(또는 「기기 정보」)로 들어가 「빌드번호」를 빠르게 7번 누릅니다. \"개발자 모드가 설정되었습니다\"가 뜨면 성공입니다."
        }

        let secondDetail: String
        switch brand {
        case .samsung:
            secondDetail = "설정 목록 맨 아래(또는 「시스템 › 고급」)의 「개발자 옵션」으로 들어가 맨 위 스위치를 켭니다."
        case .xiaomi:
            secondDetail = "설정 → 추가 설정 → 개발자 옵션으로 들어가 맨 위 스위치를 켭니다. 「USB 디버깅」이 이미 켜져 있으면 그대로 두세요."
        case .other:
            secondDetail = "설정의 「시스템」(또는 「고급 설정」) 안에 있는 「개발자 옵션」으로 들어가 맨 위 스위치를 켭니다."
        }

        return DraftSection(
            id: "developer",
            title: "개발자 옵션 켜기",
            summary: "폰 설정에 숨은 메뉴를 꺼냅니다. 한 번만 하면 됩니다.",
            symbol: "wrench.and.screwdriver",
            steps: [
                DraftStep(
                    title: "\(brand.buildNumberLabel)을 7번 탭",
                    detail: firstDetail,
                    path: brand.buildNumberPath
                ),
                DraftStep(
                    title: "개발자 옵션 스위치 켜기",
                    detail: secondDetail,
                    path: brand.developerOptionsPath
                )
            ]
        )
    }

    private static func debuggingSection(_ brand: DeviceBrand) -> DraftSection {
        let securityDetail: String
        switch brand {
        case .samsung:
            securityDetail = "삼성은 이 항목이 없는 경우가 많습니다. 있으면 켜고, 없으면 그냥 다음 단계로 넘어갑니다. (맥 키보드 글자가 안 들어가면 이 항목을 찾아 켜세요.)"
        case .xiaomi:
            securityDetail = "이 항목이 꺼져 있으면 맥 키보드의 글자가 폰에 들어가지 않습니다. 켜면 폰 계정 비밀번호나 지문을 물을 수 있습니다. 「USB 디버깅(보안 설정)」이 안 보이면 개발자 옵션의 검색(돋보기)에서 「보안 설정」으로 찾아보세요."
        case .other:
            securityDetail = "기기에 따라 「USB 디버깅(보안 설정)」 또는 「USB 디버깅 허용(보안 설정)」으로 보입니다. 있으면 켭니다. 이 항목이 키보드 입력에 필요합니다."
        }

        return DraftSection(
            id: "debugging",
            title: "디버깅 3가지 켜기",
            summary: "무선 연결과 맥 키보드 입력에 각각 필요합니다.",
            symbol: "ant",
            steps: [
                DraftStep(
                    title: "USB 디버깅 켜기",
                    detail: "USB 케이블로 한 번 연결해 두면 연결이 가장 안정적입니다. 케이블을 꽂으면 폰에 「USB 디버깅을 허용하시겠습니까?」 창이 뜨는데, 「항상 허용」을 체크하고 허용을 누릅니다.",
                    path: "개발자 옵션 › USB 디버깅"
                ),
                DraftStep(
                    title: "USB 디버깅(보안 설정) 켜기",
                    detail: securityDetail,
                    path: "개발자 옵션 › USB 디버깅(보안 설정)"
                ),
                DraftStep(
                    title: "무선 디버깅 켜기",
                    detail: "같은 와이파이에서 케이블 없이 연결합니다. 처음 켜면 「이 네트워크에서 항상 허용」을 체크해 두면 다음부터 묻지 않습니다.",
                    path: "개발자 옵션 › 무선 디버깅"
                )
            ]
        )
    }

    private static func wirelessStabilitySection(_ brand: DeviceBrand) -> DraftSection {
        let wifiStep: DraftStep
        let powerStep: DraftStep
        switch brand {
        case .samsung:
            wifiStep = DraftStep(
                title: "Wi-Fi를 「휴대전화 MAC」으로",
                detail: "설정 → 연결 → Wi-Fi → 현재 연결된 네트워크 → 고급 설정에서 MAC 주소 유형을 「휴대전화 MAC」으로 바꿉니다. 「무작위 MAC」이면 공유기가 폰을 새 기기로 보고 연결이 끊길 수 있습니다.",
                path: "설정 › 연결 › Wi-Fi › 고급 설정 › MAC 주소 유형"
            )
            powerStep = DraftStep(
                title: "절전 모드 끄기",
                detail: "배터리 절약(절전)이 켜지면 무선 디버깅이 스스로 꺼집니다. 설정 → 배터리에서 절전을 끄거나, 미러링하는 동안은 충전기를 꽂아 두세요.",
                path: "설정 › 배터리 › 절전"
            )
        case .xiaomi:
            wifiStep = DraftStep(
                title: "Wi-Fi를 「기기 MAC 사용」으로",
                detail: "설정 → Wi-Fi → 현재 연결된 네트워크 → 개인정보 보호(또는 고급 설정)에서 「기기 MAC 사용」을 고릅니다. 「무작위 MAC 사용」이면 포트가 바뀌고 무선 디버깅이 꺼지기 쉽습니다. (HyperOS 실기기에서 확인한 해결책입니다.)",
                path: "설정 › Wi-Fi › (현재 네트워크) › 개인정보 보호 › 기기 MAC 사용"
            )
            powerStep = DraftStep(
                title: "절전·배터리 최적화 풀기",
                detail: "배터리 절약이 켜지면 무선 디버깅이 스스로 꺼집니다. 설정 → 배터리에서 절전을 끄고, 미러링하는 동안은 충전기를 꽂아 두세요. 또한 개발자 옵션의 「무선 디버깅 자동 해제」가 있으면 끕니다.",
                path: "설정 › 배터리 › 절전"
            )
        case .other:
            wifiStep = DraftStep(
                title: "같은 와이파이에 계속 있게",
                detail: "폰과 맥이 같은 와이파이에 있어야 합니다. 폰이 다른 와이파이로 바뀌거나 VPN이 켜지면 연결이 끊깁니다. 공유기의 「기기 간 통신 차단(AP 격리)」도 꺼져 있어야 합니다. 공유기가 폰을 자꾸 새 기기로 보면 Wi-Fi 고급 설정에서 MAC 주소 유형을 「휴대전화 MAC」으로 바꿔 보세요.",
                path: "설정 › Wi-Fi"
            )
            powerStep = DraftStep(
                title: "절전 모드 끄기",
                detail: "배터리 절약이 켜지면 무선 디버깅이 스스로 꺼집니다. 미러링하는 동안은 충전기를 꽂아 두세요.",
                path: "설정 › 배터리 › 절전"
            )
        }

        return DraftSection(
            id: "stable",
            title: "무선 디버깅이 자꾸 꺼질 때",
            summary: "연결이 됐다가 끊기거나 포트가 바뀌면 대개 이 두 가지 때문입니다.",
            symbol: "wifi.exclamationmark",
            steps: [wifiStep, powerStep]
        )
    }

    private static func quickTileSection(_ brand: DeviceBrand) -> DraftSection {
        let tileDetail = "개발자 옵션 안의 「빠른 설정 개발자 타일」에서 「무선 디버깅」 타일을 켠 뒤, 알림 패널을 두 번 내려 「편집(연필)」을 누르고 아래쪽 타일 목록의 「무선 디버깅」을 위로 끌어다 놓습니다."
        return DraftSection(
            id: "tile",
            title: "빠른 설정에 무선 디버깅 달기",
            summary: "알림 패널에서 한 번 눌러 켜고 끕니다. 필요할 때만 하세요.",
            symbol: "square.grid.2x2",
            steps: [
                DraftStep(
                    title: "무선 디버깅 타일 추가",
                    detail: tileDetail,
                    path: "개발자 옵션 › 빠른 설정 개발자 타일 › 무선 디버깅"
                ),
                DraftStep(
                    title: "알림 패널에서 한 번에 켜고 끄기",
                    detail: "이제 알림 패널의 버튼으로 무선 디버깅을 켜고 끕니다. 보안을 위해 평소에는 꺼 두고, 쓸 때만 켜는 것이 좋습니다. 길게 누르면 무선 디버깅 화면이 열려 QR 페어링도 바로 됩니다.",
                    path: "빠른 설정 › 무선 디버깅"
                )
            ]
        )
    }

    private static func pairingSection(_ brand: DeviceBrand) -> DraftSection {
        DraftSection(
            id: "pairing",
            title: "QR로 한 번만 페어링",
            summary: "이 앱의 「QR 페어링」 화면과 함께 진행합니다.",
            symbol: "qrcode.viewfinder",
            steps: [
                DraftStep(
                    title: "QR 코드로 기기 페어링 누르기",
                    detail: "무선 디버깅 화면에서 「QR 코드로 기기 페어링」을 누르고, 이 앱의 QR을 폰 카메라로 비춥니다. 몇 초 안에 자동으로 페어링되고 연결까지 이어집니다. QR이 안 되면 같은 화면의 「페어링 코드로 기기 페어링」에서 IP·포트·6자리 코드를 이 앱에 직접 적어도 됩니다.",
                    path: "개발자 옵션 › 무선 디버깅 › QR 코드로 기기 페어링"
                )
            ]
        )
    }

    private static func keyboardSection(_ brand: DeviceBrand) -> DraftSection {
        DraftSection(
            id: "keyboard",
            title: "맥 키보드로 한/영 전환",
            summary: "미러링 창에서 한국어를 그대로 입력합니다.",
            symbol: "keyboard",
            steps: [
                DraftStep(
                    title: "폰에 한국어 키보드 두기",
                    detail: "폰 설정의 언어·입력에서 한국어 키보드(삼성 키보드·Gboard)가 켜져 있는지 확인합니다. 미러링 창에서 Shift+Space를 누르면 폰의 한/영이 바뀝니다.",
                    path: "설정 › 일반 › 키보드 목록 및 기본값"
                ),
                DraftStep(
                    title: "글자가 안 들어가면 키보드 방식을 바꾸기",
                    detail: "이 앱 「연결」 화면의 연결 옵션에서 키보드를 「SDK (안정 호환)」으로 바꿔 보세요. 그래도 안 되면 Gboard 설정 → 물리 키보드 → 「입력 언어 전환」이 Shift+Space인지 확인합니다. 안 되면 Ctrl+Space로 바꿔 시도해 보세요.",
                    path: "Gboard › 설정 › 물리 키보드 › 입력 언어 전환"
                )
            ]
        )
    }
}

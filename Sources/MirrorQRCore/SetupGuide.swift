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
        case .samsung: return L10n.t("Samsung Galaxy", "삼성 갤럭시")
        case .xiaomi: return L10n.t("Xiaomi · POCO", "샤오미 · 포코")
        case .other: return L10n.t("Other Android", "기타 안드로이드")
        }
    }

    public var shortTitle: String {
        switch self {
        case .samsung: return L10n.t("Samsung", "삼성")
        case .xiaomi: return L10n.t("Xiaomi·POCO", "샤오미·포코")
        case .other: return L10n.t("Other", "기타")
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
        case .samsung: return L10n.t("Build number", "빌드번호")
        case .xiaomi: return L10n.t("OS version", "OS 버전")
        case .other: return L10n.t("Build number", "빌드번호")
        }
    }

    public var buildNumberPath: String {
        switch self {
        case .samsung:
            return L10n.t(
                "Settings › About phone › Software information › Build number",
                "설정 › 휴대전화 정보 › 소프트웨어 정보 › 빌드번호"
            )
        case .xiaomi:
            return L10n.t("Settings › About phone › OS version", "설정 › 내 기기 › OS 버전")
        case .other:
            return L10n.t("Settings › About phone › Build number", "설정 › 휴대전화 정보 › 빌드번호")
        }
    }

    public var developerOptionsPath: String {
        switch self {
        case .samsung:
            return L10n.t("Settings › Developer options", "설정 › 개발자 옵션")
        case .xiaomi:
            return L10n.t("Settings › Additional settings › Developer options", "설정 › 추가 설정 › 개발자 옵션")
        case .other:
            return L10n.t("Settings › System › Developer options", "설정 › 시스템 › 개발자 옵션")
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
/// 맥에 설치할 것이 없다(adb·scrcpy 가 앱 안에 들어 있음). 그래서 안내는 폰 설정만 다루고,
/// 기종(brand)에 따라 메뉴 이름을 맞춰 준다. 문장은 시스템 언어(영/한)를 따른다.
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
            firstDetail = L10n.t(
                "Open Settings → About phone → Software information and tap “Build number” seven times quickly. Enter your screen-lock code if asked. “Developer mode has been enabled” means it worked.",
                "설정 → 휴대전화 정보 → 소프트웨어 정보로 들어가 「빌드번호」를 빠르게 7번 누릅니다. 화면 잠금 비밀번호를 물으면 입력하세요. \\\"개발자 모드가 설정되었습니다\\\"가 뜨면 성공입니다."
            )
        case .xiaomi:
            firstDetail = L10n.t(
                "Open Settings → About phone and tap “OS version” seven times quickly. On MIUI (before HyperOS) tap “MIUI version” seven times. A message like “Developer options are already enabled” means it was already on.",
                "설정 → 내 기기로 들어가 「OS 버전」을 빠르게 7번 누릅니다. HyperOS 이전(MIUI) 폰이라면 「MIUI 버전」을 7번 누르면 됩니다. \\\"개발자 옵션이 이미 켜져 있습니다\\\" 같은 안내가 뜨면 이미 켜진 것입니다."
            )
        case .other:
            firstDetail = L10n.t(
                "Open Settings → About phone (or “Device information”) and tap “Build number” seven times quickly. “Developer mode has been enabled” means it worked.",
                "설정 → 휴대전화 정보(또는 「기기 정보」)로 들어가 「빌드번호」를 빠르게 7번 누릅니다. \\\"개발자 모드가 설정되었습니다\\\"가 뜨면 성공입니다."
            )
        }

        let secondDetail: String
        switch brand {
        case .samsung:
            secondDetail = L10n.t(
                "Open “Developer options” at the bottom of the Settings list (or under System › Advanced) and turn on the switch at the top.",
                "설정 목록 맨 아래(또는 「시스템 › 고급」)의 「개발자 옵션」으로 들어가 맨 위 스위치를 켭니다."
            )
        case .xiaomi:
            secondDetail = L10n.t(
                "Open Settings → Additional settings → Developer options and turn on the switch at the top. If “USB debugging” is already on, leave it on.",
                "설정 → 추가 설정 → 개발자 옵션으로 들어가 맨 위 스위치를 켭니다. 「USB 디버깅」이 이미 켜져 있으면 그대로 두세요."
            )
        case .other:
            secondDetail = L10n.t(
                "Open “Developer options” inside Settings › System (or Advanced settings) and turn on the switch at the top.",
                "설정의 「시스템」(또는 「고급 설정」) 안에 있는 「개발자 옵션」으로 들어가 맨 위 스위치를 켭니다."
            )
        }

        return DraftSection(
            id: "developer",
            title: L10n.t("Turn on Developer options", "개발자 옵션 켜기"),
            summary: L10n.t(
                "Reveals a hidden menu in the phone's settings. You only do this once.",
                "폰 설정에 숨은 메뉴를 꺼냅니다. 한 번만 하면 됩니다."
            ),
            symbol: "wrench.and.screwdriver",
            steps: [
                DraftStep(
                    title: brand.buildNumberLabel + L10n.t(" — tap 7 times", "을 7번 탭"),
                    detail: firstDetail,
                    path: brand.buildNumberPath
                ),
                DraftStep(
                    title: L10n.t("Turn on the Developer options switch", "개발자 옵션 스위치 켜기"),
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
            securityDetail = L10n.t(
                "Many Galaxy phones don't have this item. Turn it on if it is there; if not, just continue. (Look for it when Mac keyboard input does nothing.)",
                "삼성은 이 항목이 없는 경우가 많습니다. 있으면 켜고, 없으면 그냥 다음 단계로 넘어갑니다. (맥 키보드 글자가 안 들어가면 이 항목을 찾아 켜세요.)"
            )
        case .xiaomi:
            securityDetail = L10n.t(
                "If this switch is off, characters typed on the Mac keyboard never reach the phone. Turning it on may ask for your account password or fingerprint. If you can't see it, search “security” in the magnifier at the top of Developer options.",
                "이 항목이 꺼져 있으면 맥 키보드의 글자가 폰에 들어가지 않습니다. 켜면 폰 계정 비밀번호나 지문을 물을 수 있습니다. 「USB 디버깅(보안 설정)」이 안 보이면 개발자 옵션의 검색(돋보기)에서 「보안 설정」으로 찾아보세요."
            )
        case .other:
            securityDetail = L10n.t(
                "Depending on the phone it appears as “USB debugging (Security settings)” or “Allow USB debugging (Security settings)”. Turn it on if present — keyboard input needs it.",
                "기기에 따라 「USB 디버깅(보안 설정)」 또는 「USB 디버깅 허용(보안 설정)」으로 보입니다. 있으면 켭니다. 이 항목이 키보드 입력에 필요합니다."
            )
        }

        return DraftSection(
            id: "debugging",
            title: L10n.t("Turn on three debugging switches", "디버깅 3가지 켜기"),
            summary: L10n.t(
                "Wireless connection and Mac keyboard input each need one.",
                "무선 연결과 맥 키보드 입력에 각각 필요합니다."
            ),
            symbol: "ant",
            steps: [
                DraftStep(
                    title: L10n.t("Turn on USB debugging", "USB 디버깅 켜기"),
                    detail: L10n.t(
                        "Plugging the USB cable in once is the most reliable start. When the phone asks “Allow USB debugging?”, tick “Always allow from this computer” and tap Allow.",
                        "USB 케이블로 한 번 연결해 두면 연결이 가장 안정적입니다. 케이블을 꽂으면 폰에 「USB 디버깅을 허용하시겠습니까?」 창이 뜨는데, 「항상 허용」을 체크하고 허용을 누릅니다."
                    ),
                    path: L10n.t("Developer options › USB debugging", "개발자 옵션 › USB 디버깅")
                ),
                DraftStep(
                    title: L10n.t("Turn on “USB debugging (Security settings)”", "USB 디버깅(보안 설정) 켜기"),
                    detail: securityDetail,
                    path: L10n.t(
                        "Developer options › USB debugging (Security settings)",
                        "개발자 옵션 › USB 디버깅(보안 설정)"
                    )
                ),
                DraftStep(
                    title: L10n.t("Turn on Wireless debugging", "무선 디버깅 켜기"),
                    detail: L10n.t(
                        "Connects over the same Wi-Fi without a cable. When it first asks, tick “Always allow on this network” so it stops asking.",
                        "같은 와이파이에서 케이블 없이 연결합니다. 처음 켜면 「이 네트워크에서 항상 허용」을 체크해 두면 다음부터 묻지 않습니다."
                    ),
                    path: L10n.t("Developer options › Wireless debugging", "개발자 옵션 › 무선 디버깅")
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
                title: L10n.t("Set Wi-Fi to “Phone MAC”", "Wi-Fi를 「휴대전화 MAC」으로"),
                detail: L10n.t(
                    "Open Settings → Connections → Wi-Fi → the connected network → Advanced settings and change MAC address type to “Phone MAC”. With “Randomized MAC” the router treats the phone as a new device and the connection can drop.",
                    "설정 → 연결 → Wi-Fi → 현재 연결된 네트워크 → 고급 설정에서 MAC 주소 유형을 「휴대전화 MAC」으로 바꿉니다. 「무작위 MAC」이면 공유기가 폰을 새 기기로 보고 연결이 끊길 수 있습니다."
                ),
                path: L10n.t(
                    "Settings › Connections › Wi-Fi › Advanced settings › MAC address type",
                    "설정 › 연결 › Wi-Fi › 고급 설정 › MAC 주소 유형"
                )
            )
            powerStep = DraftStep(
                title: L10n.t("Turn off power saving", "절전 모드 끄기"),
                detail: L10n.t(
                    "Battery saving turns wireless debugging off by itself. Turn power saving off in Settings → Battery, or keep the phone charging while mirroring.",
                    "배터리 절약(절전)이 켜지면 무선 디버깅이 스스로 꺼집니다. 설정 → 배터리에서 절전을 끄거나, 미러링하는 동안은 충전기를 꽂아 두세요."
                ),
                path: L10n.t("Settings › Battery › Power saving", "설정 › 배터리 › 절전")
            )
        case .xiaomi:
            wifiStep = DraftStep(
                title: L10n.t("Set Wi-Fi to “Use device MAC”", "Wi-Fi를 「기기 MAC 사용」으로"),
                detail: L10n.t(
                    "Open Settings → Wi-Fi → the connected network → Privacy (or Advanced) and choose “Use device MAC”. With “Use randomized MAC” the port keeps changing and wireless debugging drops easily. (This is the fix we confirmed on a HyperOS phone.)",
                    "설정 → Wi-Fi → 현재 연결된 네트워크 → 개인정보 보호(또는 고급 설정)에서 「기기 MAC 사용」을 고릅니다. 「무작위 MAC 사용」이면 포트가 바뀌고 무선 디버깅이 꺼지기 쉽습니다. (HyperOS 실기기에서 확인한 해결책입니다.)"
                ),
                path: L10n.t(
                    "Settings › Wi-Fi › (current network) › Privacy › Use device MAC",
                    "설정 › Wi-Fi › (현재 네트워크) › 개인정보 보호 › 기기 MAC 사용"
                )
            )
            powerStep = DraftStep(
                title: L10n.t("Turn off battery optimization", "절전·배터리 최적화 풀기"),
                detail: L10n.t(
                    "Battery saving turns wireless debugging off by itself. Turn power saving off in Settings → Battery and keep the phone charging while mirroring. Also turn off “Turn off wireless debugging automatically” in Developer options if it exists.",
                    "배터리 절약이 켜지면 무선 디버깅이 스스로 꺼집니다. 설정 → 배터리에서 절전을 끄고, 미러링하는 동안은 충전기를 꽂아 두세요. 또한 개발자 옵션의 「무선 디버깅 자동 해제」가 있으면 끕니다."
                ),
                path: L10n.t("Settings › Battery › Power saving", "설정 › 배터리 › 절전")
            )
        case .other:
            wifiStep = DraftStep(
                title: L10n.t("Stay on the same Wi-Fi", "같은 와이파이에 계속 있게"),
                detail: L10n.t(
                    "The phone and the Mac must be on the same Wi-Fi. If the phone switches networks or a VPN turns on, the connection drops. The router's “client isolation (AP isolation)” must be off too. If the router keeps seeing the phone as a new device, try changing the MAC address type to “Phone MAC” in Wi-Fi advanced settings.",
                    "폰과 맥이 같은 와이파이에 있어야 합니다. 폰이 다른 와이파이로 바뀌거나 VPN이 켜지면 연결이 끊깁니다. 공유기의 「기기 간 통신 차단(AP 격리)」도 꺼져 있어야 합니다. 공유기가 폰을 자꾸 새 기기로 보면 Wi-Fi 고급 설정에서 MAC 주소 유형을 「휴대전화 MAC」으로 바꿔 보세요."
                ),
                path: L10n.t("Settings › Wi-Fi", "설정 › Wi-Fi")
            )
            powerStep = DraftStep(
                title: L10n.t("Turn off power saving", "절전 모드 끄기"),
                detail: L10n.t(
                    "Battery saving turns wireless debugging off by itself. Keep the phone charging while mirroring.",
                    "배터리 절약이 켜지면 무선 디버깅이 스스로 꺼집니다. 미러링하는 동안은 충전기를 꽂아 두세요."
                ),
                path: L10n.t("Settings › Battery › Power saving", "설정 › 배터리 › 절전")
            )
        }

        return DraftSection(
            id: "stable",
            title: L10n.t("When wireless debugging keeps turning off", "무선 디버깅이 자꾸 꺼질 때"),
            summary: L10n.t(
                "Connections that drop or change port almost always come down to these two.",
                "연결이 됐다가 끊기거나 포트가 바뀌면 대개 이 두 가지 때문입니다."
            ),
            symbol: "wifi.exclamationmark",
            steps: [wifiStep, powerStep]
        )
    }

    private static func quickTileSection(_ brand: DeviceBrand) -> DraftSection {
        let tileDetail = L10n.t(
            "In Developer options turn on “Quick settings developer tiles › Wireless debugging”, then pull down the notification shade twice, tap the pencil (edit) icon and drag “Wireless debugging” up from the tile list.",
            "개발자 옵션 안의 「빠른 설정 개발자 타일」에서 「무선 디버깅」 타일을 켠 뒤, 알림 패널을 두 번 내려 「편집(연필)」을 누르고 아래쪽 타일 목록의 「무선 디버깅」을 위로 끌어다 놓습니다."
        )
        return DraftSection(
            id: "tile",
            title: L10n.t("Add Wireless debugging to Quick settings", "빠른 설정에 무선 디버깅 달기"),
            summary: L10n.t(
                "One tap in the notification shade to turn it on and off. Keep it off when you don't need it.",
                "알림 패널에서 한 번 눌러 켜고 끕니다. 필요할 때만 하세요."
            ),
            symbol: "square.grid.2x2",
            steps: [
                DraftStep(
                    title: L10n.t("Add the Wireless debugging tile", "무선 디버깅 타일 추가"),
                    detail: tileDetail,
                    path: L10n.t(
                        "Developer options › Quick settings developer tiles › Wireless debugging",
                        "개발자 옵션 › 빠른 설정 개발자 타일 › 무선 디버깅"
                    )
                ),
                DraftStep(
                    title: L10n.t("Turn it on and off from the shade", "알림 패널에서 한 번에 켜고 끄기"),
                    detail: L10n.t(
                        "From now on use the tile in the notification shade. For safety keep it off and turn it on only when you need it. Long-press the tile to open the wireless debugging screen and pair with a QR code right away.",
                        "이제 알림 패널의 버튼으로 무선 디버깅을 켜고 끕니다. 보안을 위해 평소에는 꺼 두고, 쓸 때만 켜는 것이 좋습니다. 길게 누르면 무선 디버깅 화면이 열려 QR 페어링도 바로 됩니다."
                    ),
                    path: L10n.t("Quick settings › Wireless debugging", "빠른 설정 › 무선 디버깅")
                )
            ]
        )
    }

    private static func pairingSection(_ brand: DeviceBrand) -> DraftSection {
        DraftSection(
            id: "pairing",
            title: L10n.t("Pair once with a QR code", "QR로 한 번만 페어링"),
            summary: L10n.t(
                "Do this together with the “QR Pairing” screen in this app.",
                "이 앱의 「QR 페어링」 화면과 함께 진행합니다."
            ),
            symbol: "qrcode.viewfinder",
            steps: [
                DraftStep(
                    title: L10n.t("Tap “Pair device with QR code”", "QR 코드로 기기 페어링 누르기"),
                    detail: L10n.t(
                        "On the Wireless debugging screen tap “Pair device with QR code” and point the phone's camera at this app's QR. It pairs and connects within a few seconds. If the QR does not work, use “Pair device with pairing code” on the same screen and type the IP, port and 6-digit code into this app.",
                        "무선 디버깅 화면에서 「QR 코드로 기기 페어링」을 누르고, 이 앱의 QR을 폰 카메라로 비춥니다. 몇 초 안에 자동으로 페어링되고 연결까지 이어집니다. QR이 안 되면 같은 화면의 「페어링 코드로 기기 페어링」에서 IP·포트·6자리 코드를 이 앱에 직접 적어도 됩니다."
                    ),
                    path: L10n.t(
                        "Developer options › Wireless debugging › Pair device with QR code",
                        "개발자 옵션 › 무선 디버깅 › QR 코드로 기기 페어링"
                    )
                )
            ]
        )
    }

    private static func keyboardSection(_ brand: DeviceBrand) -> DraftSection {
        let permissionDetail: String
        let permissionPath: String
        switch brand {
        case .xiaomi:
            permissionDetail = L10n.t(
                "HyperOS can swallow keyboard input while mouse and touch still work. In Developer options scroll to the bottom and tick “Turn off permission monitoring”. Then reopen the mirroring window.",
                "HyperOS 는 마우스·터치는 되는데 키보드 글자만 막는 경우가 있습니다. 개발자 옵션 맨 아래의 「권한 모니터링 사용 안 함」을 체크한 뒤 미러링 창을 다시 열어 보세요."
            )
            permissionPath = L10n.t(
                "Developer options › Turn off permission monitoring (bottom of the list)",
                "개발자 옵션 › 권한 모니터링 사용 안 함"
            )
        case .samsung:
            permissionDetail = L10n.t(
                "Galaxy phones usually don't have this item — skip it. If mouse works but the keyboard doesn't, go back and check “USB debugging (Security settings)”.",
                "삼성은 이 항목이 대개 없으니 건너뜁니다. 마우스는 되는데 키보드만 안 되면 「USB 디버깅(보안 설정)」을 다시 확인하세요."
            )
            permissionPath = L10n.t("Developer options", "개발자 옵션")
        case .other:
            permissionDetail = L10n.t(
                "If Developer options has “Turn off permission monitoring”, tick it. Some phones block keyboard input without it.",
                "개발자 옵션에 「권한 모니터링 사용 안 함」이 있으면 체크합니다. 이 항목이 없으면 키보드 입력이 막히는 기종이 있습니다."
            )
            permissionPath = L10n.t(
                "Developer options › Turn off permission monitoring",
                "개발자 옵션 › 권한 모니터링 사용 안 함"
            )
        }

        return DraftSection(
            id: "keyboard",
            title: L10n.t("Type with the Mac keyboard", "맥 키보드로 한/영 전환"),
            summary: L10n.t(
                "Type into the mirroring window as if it were a Mac app.",
                "미러링 창에서 한국어를 그대로 입력합니다."
            ),
            symbol: "keyboard",
            steps: [
                DraftStep(
                    title: L10n.t("Keep a keyboard on the phone", "폰에 키보드 두기"),
                    detail: L10n.t(
                        "Make sure a keyboard for the language you type (Samsung Keyboard, Gboard) is enabled in the phone's language & input settings. In the mirroring window, Shift+Space switches the phone's input language.",
                        "폰 설정의 언어·입력에서 쓰는 언어의 키보드(삼성 키보드·Gboard)가 켜져 있는지 확인합니다. 미러링 창에서 Shift+Space를 누르면 폰의 한/영이 바뀝니다."
                    ),
                    path: L10n.t(
                        "Settings › General management › Keyboard list and default",
                        "설정 › 일반 › 키보드 목록 및 기본값"
                    )
                ),
                DraftStep(
                    title: L10n.t("Set the Mac input source to ABC (English)", "맥 입력기를 ABC(영문)으로"),
                    detail: L10n.t(
                        "Check the input menu in the macOS menu bar. While a Korean input source is composing, keys can be swallowed before they reach the phone. Switch to ABC (English) and click once inside the mirroring window — Ctrl+Space cycles input sources.",
                        "맥 메뉴 막대의 입력 소스를 확인합니다. 한글 입력기가 조합 중이면 키가 폰에 닿기 전에 먹힐 수 있습니다. 「ABC(영문)」로 바꾸고 미러링 창 안을 한 번 클릭하세요. Ctrl+Space 로 입력 소스를 바꿀 수 있습니다."
                    ),
                    path: L10n.t(
                        "macOS › System Settings › Keyboard › Input Sources › ABC",
                        "macOS › 시스템 설정 › 키보드 › 입력 소스 › ABC"
                    )
                ),
                DraftStep(
                    title: L10n.t("Turn off “Permission monitoring”", "권한 모니터링 사용 안 함"),
                    detail: permissionDetail,
                    path: permissionPath
                ),
                DraftStep(
                    title: L10n.t("If characters still don't arrive, change the keyboard mode", "글자가 안 들어가면 키보드 방식을 바꾸기"),
                    detail: L10n.t(
                        "In this app's Connect screen switch Keyboard to “SDK (stable)”. If that still fails, open Gboard → Settings → Physical keyboard → “Input language switch” and set it to Shift+Space, or try Ctrl+Space.",
                        "이 앱 「연결」 화면의 연결 옵션에서 키보드를 「SDK (안정 호환)」으로 바꿔 보세요. 그래도 안 되면 Gboard 설정 → 물리 키보드 → 「입력 언어 전환」이 Shift+Space인지 확인합니다. 안 되면 Ctrl+Space로 바꿔 시도해 보세요."
                    ),
                    path: L10n.t(
                        "Gboard › Settings › Physical keyboard › Input language switch",
                        "Gboard › 설정 › 물리 키보드 › 입력 언어 전환"
                    )
                )
            ]
        )
    }
}

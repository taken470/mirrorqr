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

/// 폰·맥에서 눌러야 하는 곳을 번호 순서로 정리한 안내문.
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

    public static let phoneSections: [SetupSection] = [
        SetupSection(
            id: "developer",
            title: "개발자 옵션 켜기",
            summary: "폰 설정에 숨은 메뉴를 먼저 꺼냅니다. 한 번만 하면 됩니다.",
            symbol: "wrench.and.screwdriver",
            steps: [
                SetupStep(
                    number: 1,
                    title: "빌드번호를 7번 탭",
                    detail: "설정 → 휴대전화 정보 → 소프트웨어 정보로 들어가 「빌드번호」를 빠르게 7번 누릅니다. \"개발자 모드가 설정되었습니다\"가 뜨면 성공입니다.",
                    path: "설정 › 휴대전화 정보 › 소프트웨어 정보 › 빌드번호"
                ),
                SetupStep(
                    number: 2,
                    title: "개발자 옵션 스위치 켜기",
                    detail: "설정 맨 아래(또는 시스템 › 고급)의 「개발자 옵션」으로 들어가 맨 위 스위치를 켭니다.",
                    path: "설정 › 시스템 › 개발자 옵션"
                )
            ]
        ),
        SetupSection(
            id: "debugging",
            title: "디버깅 3가지 켜기",
            summary: "USB·무선 연결과 맥 키보드 입력에 각각 필요합니다.",
            symbol: "ant",
            steps: [
                SetupStep(
                    number: 3,
                    title: "USB 디버깅 켜기",
                    detail: "USB 케이블로 처음 연결할 때 필요합니다. 케이블을 꽂으면 폰에 뜨는 「USB 디버깅을 허용하시겠습니까?」에서 허용을 누릅니다.",
                    path: "개발자 옵션 › USB 디버깅"
                ),
                SetupStep(
                    number: 4,
                    title: "USB 디버깅(보안 설정) 켜기",
                    detail: "맥 키보드의 키 입력을 폰에 넣으려면 이 권한이 필요합니다. 기기에 따라 「USB 디버깅 허용(보안 설정)」으로 보이거나 삼성처럼 별도 항목이 없을 수 있습니다.",
                    path: "개발자 옵션 › USB 디버깅(보안 설정)"
                ),
                SetupStep(
                    number: 5,
                    title: "무선 디버깅 켜기",
                    detail: "같은 와이파이에서 케이블 없이 연결합니다. 처음 켜면 「이 네트워크에서 항상 허용」을 체크해 두면 다음부터 묻지 않습니다.",
                    path: "개발자 옵션 › 무선 디버깅"
                )
            ]
        ),
        SetupSection(
            id: "tile",
            title: "빠른 설정에 무선 디버깅 버튼 달기",
            summary: "알림 패널에서 한 번 눌러 켜고 끕니다. 보안을 위해 평소에는 꺼 두기 좋습니다.",
            symbol: "square.grid.2x2",
            steps: [
                SetupStep(
                    number: 6,
                    title: "개발자 타일 켜기",
                    detail: "개발자 옵션 안의 「빠른 설정 개발자 타일」로 들어가 「무선 디버깅」 타일을 켭니다.",
                    path: "개발자 옵션 › 빠른 설정 개발자 타일 › 무선 디버깅"
                ),
                SetupStep(
                    number: 7,
                    title: "알림 패널에 끌어다 놓기",
                    detail: "화면 위에서 두 번 내려 빠른 설정을 열고 「편집」(연필)을 누른 뒤, 아래쪽 타일 목록의 「무선 디버깅」을 위쪽 패널로 끌어다 놓고 완료를 누릅니다.",
                    path: "빠른 설정 › 편집(연필) › 무선 디버깅 타일 끌어다 놓기"
                ),
                SetupStep(
                    number: 8,
                    title: "한 번 눌러 켜고 끄기",
                    detail: "이제 알림 패널의 버튼을 한 번 눌러 무선 디버깅을 켜고 끕니다. 길게 누르면 무선 디버깅 화면이 바로 열려 QR 페어링도 할 수 있습니다.",
                    path: "빠른 설정 › 무선 디버깅"
                )
            ]
        ),
        SetupSection(
            id: "pairing",
            title: "QR로 한 번만 페어링",
            summary: "이 앱의 QR 페어링 화면과 함께 진행합니다.",
            symbol: "qrcode.viewfinder",
            steps: [
                SetupStep(
                    number: 9,
                    title: "QR 코드로 기기 페어링 누르기",
                    detail: "무선 디버깅 화면에서 「QR 코드로 기기 페어링」을 누르고, 이 앱의 QR 페어링 화면에 있는 QR을 폰 카메라로 비춥니다. 몇 초 안에 자동으로 페어링됩니다.",
                    path: "개발자 옵션 › 무선 디버깅 › QR 코드로 기기 페어링"
                )
            ]
        ),
        SetupSection(
            id: "keyboard",
            title: "맥 키보드로 한/영 전환",
            summary: "미러링 창에서 한국어를 그대로 입력합니다.",
            symbol: "keyboard",
            steps: [
                SetupStep(
                    number: 10,
                    title: "폰에 한국어 키보드 두기",
                    detail: "폰 설정의 언어·입력에서 한국어 키보드가 켜져 있는지 확인합니다. 미러링 창에서 Shift+Space를 누르면 폰의 한/영이 바뀝니다.",
                    path: "설정 › 일반 › 키보드 목록 및 기본값"
                ),
                SetupStep(
                    number: 11,
                    title: "입력 언어 전환 단축키 확인",
                    detail: "Gboard라면 Gboard 설정 → 물리 키보드 → 「입력 언어 전환」이 Shift+Space로 되어 있는지 봅니다. 안 되면 Ctrl+Space로 바꿔 시도해 보세요.",
                    path: "Gboard › 설정 › 물리 키보드 › 입력 언어 전환"
                )
            ]
        )
    ]

    public static let macSections: [SetupSection] = [
        SetupSection(
            id: "tools",
            title: "맥에 도구 두 개 설치",
            summary: "이 앱은 설치된 adb·scrcpy를 자동으로 찾아 씁니다.",
            symbol: "terminal",
            steps: [
                SetupStep(
                    number: 12,
                    title: "터미널 열기",
                    detail: "Spotlight(⌘+Space)에서 「터미널」을 열거나, 이 앱의 설치 안내에서 「터미널로 설치」를 누릅니다.",
                    path: "응용 프로그램 › 유틸리티 › 터미널"
                ),
                SetupStep(
                    number: 13,
                    title: "Homebrew로 설치",
                    detail: "아래 명령을 붙여 넣고 Enter. scrcpy와 adb(platform-tools)가 함께 설치됩니다.",
                    command: "brew install scrcpy android-platform-tools"
                ),
                SetupStep(
                    number: 14,
                    title: "앱에서 다시 확인",
                    detail: "설치가 끝나면 이 앱의 연결 화면에서 「도구 다시 찾기」를 누릅니다. /opt/homebrew/bin, /usr/local/bin, PATH를 차례로 뒤져 자동으로 잡습니다.",
                    path: "DroidQR › 연결 › 도구 다시 찾기"
                )
            ]
        )
    ]

    public static var allSections: [SetupSection] { phoneSections + macSections }

    public static var stepCount: Int {
        allSections.reduce(0) { $0 + $1.steps.count }
    }

    /// 번호가 1부터 빈틈없이 이어지는지 (안내문이 어긋나지 않았는지 확인용).
    public static func isNumberingContinuous(_ sections: [SetupSection]) -> Bool {
        let numbers = sections.flatMap { $0.steps.map(\.number) }
        return numbers == Array(1...max(numbers.count, 1))
    }
}

import Foundation

/// 앱 안 「처음 설정」의 자주 묻는 질문 한 항목.
///
/// 같은 내용을 `FAQ.md` · `FAQ.ko.md` 에도 적어 두었다(저장소 문서). 화면과 문서가
/// 서로 다른 말을 하지 않도록, 문장은 모두 `L10n.t(영어, 한국어)` 로 두 언어를 함께 적는다.
/// `--selftest` 와 단위 시험이 항목 수·핵심 낱말을 두 언어로 확인한다.
public struct FAQItem: Identifiable, Equatable {
    public let id: String
    public let symbol: String
    /// 접혀 있을 때 보이는 질문.
    public let question: String
    /// 질문 아래 한 줄 요약(접힌 상태에서도 보인다).
    public let summary: String
    /// 펼쳤을 때의 설명 문단.
    public let paragraphs: [String]
    /// 번호가 붙는 해결 순서. 비어 있으면 순서 없이 문단만 보여 준다.
    public let steps: [String]
    /// 화면에 고정폭으로 보여 줄 설정 경로(있으면).
    public let path: String?

    public init(
        id: String,
        symbol: String,
        question: String,
        summary: String,
        paragraphs: [String],
        steps: [String] = [],
        path: String? = nil
    ) {
        self.id = id
        self.symbol = symbol
        self.question = question
        self.summary = summary
        self.paragraphs = paragraphs
        self.steps = steps
        self.path = path
    }
}

/// 자주 묻는 질문 — 기기별 설정 경로와 실기에서 겪은 증상별 해결책.
///
/// 실기(샤오미 HyperOS · POCO · 갤럭시)에서 확인한 내용만 적는다. 원인을 알 수 없는
/// 증상은 원인을 단정하지 않고 확인 순서를 적는다.
public enum FAQ {
    public static var title: String { L10n.t("Frequently asked questions", "자주 묻는 질문") }

    public static var subtitle: String {
        L10n.t(
            "Setup paths for each phone maker, and the fixes we confirmed on real devices. Tap a question to open it.",
            "제조사별 설정 경로와 실기에서 확인한 해결책입니다. 질문을 누르면 펼쳐집니다."
        )
    }

    public static var documentHint: String {
        L10n.t(
            "The same answers, longer, with screens of the phone menus: FAQ.md in the repository.",
            "같은 내용을 폰 메뉴 화면과 함께 더 길게 적은 문서: 저장소의 FAQ.ko.md"
        )
    }

    /// 기기별 설정(제조사 3종) → 키보드·마우스 문의(상황별 3가지) → 그 밖의 증상 → 쓰는 법 팁.
    public static var items: [FAQItem] {
        [samsungSetup, xiaomiSetup, pixelSetup,
         inputBlocked, lettersOnly, keyboardSuddenly,
         protocolFault, blackScreen, screenOff,
         fileTransfer, smallWindowQuality]
    }

    // MARK: - 1. 제조사별 설정

    private static var samsungSetup: FAQItem {
        FAQItem(
            id: "setup-samsung",
            symbol: "s.circle",
            question: L10n.t(
                "Samsung Galaxy — where do I turn on Developer options and Wireless debugging?",
                "삼성 갤럭시 — 개발자 옵션과 무선 디버깅은 어디서 켜나요?"
            ),
            summary: L10n.t(
                "Build number ×7 → Developer options → USB debugging · Wireless debugging",
                "빌드번호 7번 → 개발자 옵션 → USB 디버깅 · 무선 디버깅"
            ),
            paragraphs: [
                L10n.t(
                    "1) Settings › About phone › Software information › tap “Build number” seven times quickly. Enter the screen-lock code if asked; “Developer mode has been enabled” means it worked.",
                    "① 설정 › 휴대전화 정보 › 소프트웨어 정보에서 「빌드번호」를 빠르게 7번 누릅니다. 화면 잠금 암호를 물으면 입력하세요. 「개발자 모드가 설정되었습니다」가 뜨면 성공입니다."
                ),
                L10n.t(
                    "2) Settings › Developer options (bottom of the list, or System › Advanced) — turn the switch at the top on.",
                    "② 설정 › 개발자 옵션(목록 맨 아래, 또는 시스템 › 고급)에서 맨 위 스위치를 켭니다."
                ),
                L10n.t(
                    "3) Turn on “USB debugging” and “Wireless debugging”. When the phone asks “Allow USB debugging?”, tick “Always allow from this computer”.",
                    "③ 「USB 디버깅」과 「무선 디버깅」을 켭니다. 「USB 디버깅을 허용하시겠습니까?」 창이 뜨면 「항상 허용」을 체크합니다."
                ),
                L10n.t(
                    "4) “USB debugging (Security settings)” usually does not exist on Galaxy phones — skip it. Turn it on only if your phone has it.",
                    "④ 삼성은 「USB 디버깅(보안 설정)」 항목이 없는 경우가 많으니 건너뜁니다. 기기에 있으면 켭니다."
                ),
                L10n.t(
                    "5) Wi-Fi that keeps dropping: Settings › Connections › Wi-Fi › current network › Advanced settings › MAC address type › “Phone MAC”.",
                    "⑤ 연결이 자꾸 끊기면 설정 › 연결 › Wi-Fi › 현재 네트워크 › 고급 설정 › MAC 주소 유형을 「휴대전화 MAC」으로 바꿉니다."
                )
            ],
            steps: [],
            path: L10n.t(
                "Settings › About phone › Software information › Build number",
                "설정 › 휴대전화 정보 › 소프트웨어 정보 › 빌드번호"
            )
        )
    }

    private static var xiaomiSetup: FAQItem {
        FAQItem(
            id: "setup-xiaomi",
            symbol: "x.circle",
            question: L10n.t(
                "Xiaomi · POCO · Redmi (HyperOS / MIUI) — where are the developer menus?",
                "샤오미 · 포코 · 레드미(HyperOS·MIUI) — 개발자 메뉴는 어디에 있나요?"
            ),
            summary: L10n.t(
                "OS version ×7 → Additional settings › Developer options → security debugging + reboot",
                "OS 버전 7번 → 추가 설정 › 개발자 옵션 → 보안 설정 켜고 재부팅"
            ),
            paragraphs: [
                L10n.t(
                    "1) Settings › About phone › tap “OS version” seven times quickly. On MIUI (before HyperOS) it is “MIUI version”. “Developer options are already enabled” means it was already on.",
                    "① 설정 › 내 기기에서 「OS 버전」을 빠르게 7번 누릅니다. HyperOS 이전(MIUI) 폰은 「MIUI 버전」입니다. 「개발자 옵션이 이미 켜져 있습니다」가 뜨면 이미 켜진 것입니다."
                ),
                L10n.t(
                    "2) Settings › Additional settings › Developer options — turn the switch at the top on.",
                    "② 설정 › 추가 설정 › 개발자 옵션에서 맨 위 스위치를 켭니다."
                ),
                L10n.t(
                    "3) Turn on “USB debugging”, then “USB debugging (Security settings)” — this is the one that lets the Mac's mouse and keyboard work. It may ask for your Mi Account password or fingerprint. If you can't find it, search “security” with the magnifier at the top of Developer options.",
                    "③ 「USB 디버깅」을 켜고, 이어서 「USB 디버깅(보안 설정)」을 켭니다. 이 항목이 맥의 마우스·키보드가 폰에 닿게 하는 열쇠입니다. 켤 때 Mi 계정 비밀번호나 지문을 물을 수 있습니다. 안 보이면 개발자 옵션 위쪽 돋보기에서 「보안 설정」으로 검색하세요."
                ),
                L10n.t(
                    "4) Reboot the phone once after turning that switch on — Android only grants INJECT_EVENTS after a reboot. Wireless debugging turns itself off on reboot, so turn it back on afterwards.",
                    "④ 그 스위치를 켠 뒤 폰을 1회 재부팅합니다. 안드로이드는 재부팅 뒤에야 INJECT_EVENTS 권한을 넘겨줍니다. 재부팅하면 무선 디버깅이 꺼지므로 다시 켜야 합니다."
                ),
                L10n.t(
                    "5) After the reboot, open Developer options again and check that “USB debugging (Security settings)” is still ON. Some POCO and Xiaomi phones switch it off by themselves on a reboot — if it is off, turn it on again (no second reboot needed) and turn Wireless debugging back on.",
                    "⑤ 재부팅 뒤 개발자 옵션으로 돌아가 「USB 디버깅(보안 설정)」이 아직 켜져 있는지 확인합니다. 일부 포코·샤오미 기기는 재부팅하면 이 스위치가 저절로 꺼집니다. 꺼져 있으면 다시 켜고(두 번째 재부팅은 필요 없습니다) 무선 디버깅도 다시 켭니다."
                ),
                L10n.t(
                    "6) Developer options, bottom of the list: tick “Turn off permission monitoring” — HyperOS can swallow keyboard letters without it.",
                    "⑥ 개발자 옵션 맨 아래의 「권한 모니터링 사용 안 함」을 체크합니다. 이것이 없으면 HyperOS가 키보드 글자를 막는 경우가 있습니다."
                ),
                L10n.t(
                    "7) Wi-Fi: Settings › Wi-Fi › current network › Privacy (or Advanced) › “Use device MAC” — not “Use randomized MAC”. Otherwise the port changes and wireless debugging drops.",
                    "⑦ Wi-Fi: 설정 › Wi-Fi › 현재 네트워크 › 개인정보 보호(또는 고급) › 「기기 MAC 사용」. 「무작위 MAC 사용」이면 포트가 바뀌고 무선 디버깅이 끊깁니다."
                ),
                L10n.t(
                    "8) Battery: Settings › Battery › turn power saving off, and keep “Turn off wireless debugging automatically” off in Developer options if your phone has it.",
                    "⑧ 배터리: 설정 › 배터리에서 절전을 끄고, 개발자 옵션의 「무선 디버깅 자동 해제」가 있으면 끕니다."
                )
            ],
            steps: [],
            path: L10n.t(
                "Settings › Additional settings › Developer options › USB debugging (Security settings)",
                "설정 › 추가 설정 › 개발자 옵션 › USB 디버깅(보안 설정)"
            )
        )
    }

    private static var pixelSetup: FAQItem {
        FAQItem(
            id: "setup-pixel",
            symbol: "circle.grid.2x2",
            question: L10n.t(
                "Google Pixel (and other stock Android) — where are the menus?",
                "구글 픽셀(기타 순정 안드로이드) — 메뉴는 어디에 있나요?"
            ),
            summary: L10n.t(
                "Build number ×7 → System › Developer options → USB debugging · Wireless debugging",
                "빌드번호 7번 → 시스템 › 개발자 옵션 → USB 디버깅 · 무선 디버깅"
            ),
            paragraphs: [
                L10n.t(
                    "1) Settings › About phone › tap “Build number” seven times quickly, then enter your PIN.",
                    "① 설정 › 휴대전화 정보에서 「빌드번호」를 빠르게 7번 누른 뒤 PIN을 입력합니다."
                ),
                L10n.t(
                    "2) Settings › System › Developer options — turn the switch at the top on.",
                    "② 설정 › 시스템 › 개발자 옵션에서 맨 위 스위치를 켭니다."
                ),
                L10n.t(
                    "3) Turn on “USB debugging” and “Wireless debugging”. Pixel has no “USB debugging (Security settings)” item — nothing more is needed for input.",
                    "③ 「USB 디버깅」과 「무선 디버깅」을 켭니다. 픽셀에는 「USB 디버깅(보안 설정)」 항목이 없고, 입력에 그 밖의 설정은 필요 없습니다."
                ),
                L10n.t(
                    "4) Wireless debugging › “Pair device with QR code” — scan this app's QR from that screen, not from the camera app.",
                    "④ 무선 디버깅 › 「QR 코드로 기기 페어링」에서 이 앱의 QR을 비춥니다. 카메라 앱이 아니라 그 화면에서 스캔해야 합니다."
                ),
                L10n.t(
                    "5) Wi-Fi keeps dropping: Settings › Network & internet › Internet › the network's gear › Privacy › “Use device MAC”.",
                    "⑤ 연결이 자꾸 끊기면 설정 › 네트워크 및 인터넷 › 인터넷 › 네트워크 톱니 › 개인정보 보호 › 「기기 MAC 사용」."
                )
            ],
            steps: [],
            path: L10n.t(
                "Settings › System › Developer options › Wireless debugging",
                "설정 › 시스템 › 개발자 옵션 › 무선 디버깅"
            )
        )
    }

    // MARK: - 2. 증상별 해결

    private static var inputBlocked: FAQItem {
        FAQItem(
            id: "input-blocked",
            symbol: "exclamationmark.triangle.fill",
            question: L10n.t(
                "Keyboard not working ① — neither the mouse nor the keyboard works (Xiaomi / POCO / Redmi)",
                "키보드가 안 돼요 ① — 마우스도 안 되고 키보드도 안 될 때 (샤오미·포코·레드미)"
            ),
            summary: L10n.t(
                "Android blocked INJECT_EVENTS — turn on “USB debugging (Security settings)”, reboot once",
                "안드로이드가 INJECT_EVENTS를 막았습니다 — 「USB 디버깅(보안 설정)」 켜고 1회 재부팅"
            ),
            paragraphs: [
                L10n.t(
                    "The mirror window draws the phone perfectly, but clicks and keys never reach it. In ~/Library/Logs/MirrorQR/scrcpy.log the line is “Injecting input events requires the caller … to have the INJECT_EVENTS permission.” — Android's own security rule, not a MirrorQR fault.",
                    "미러링 창에 폰 화면은 그대로 나오는데 클릭과 키가 폰에 닿지 않습니다. ~/Library/Logs/MirrorQR/scrcpy.log 에 “Injecting input events requires the caller … to have the INJECT_EVENTS permission.” 줄이 남습니다. 안드로이드의 보안 규칙이며 MirrorQR의 고장이 아닙니다."
                ),
                L10n.t(
                    "MirrorQR watches for that line and shows an orange banner at the top of Connect when it appears. Once input works again, keep Keyboard mode on UHID (the default) — the phone sees a real USB keyboard, which is the most reliable for Hangul switching.",
                    "MirrorQR는 이 줄을 감지해 「연결」 화면 위에 주황색 배너를 띄웁니다. 입력이 살아난 뒤에도 키보드 방식은 UHID(기본값)을 권장합니다 — 폰이 실제 USB 키보드로 인식해 한/영 전환이 가장 잘 됩니다."
                )
            ],
            steps: [
                L10n.t(
                    "Settings › Additional settings › Developer options › turn on “USB debugging (Security settings)”. It is a different switch from “USB debugging”.",
                    "설정 › 추가 설정 › 개발자 옵션에서 「USB 디버깅(보안 설정)」을 켭니다. 「USB 디버깅」과는 다른 스위치입니다."
                ),
                L10n.t(
                    "Reboot the phone once. The permission is only granted after a reboot.",
                    "폰을 1회 재부팅합니다. 이 권한은 재부팅 뒤에만 넘어옵니다."
                ),
                L10n.t(
                    "After the reboot, open Developer options again and check that “USB debugging (Security settings)” is still ON. Some POCO/Xiaomi phones switch it off by themselves when they restart — if it is off, turn it on again (no second reboot needed).",
                    "재부팅 뒤 개발자 옵션으로 돌아가 「USB 디버깅(보안 설정)」이 아직 켜져 있는지 확인합니다. 일부 포코·샤오미 기기는 재부팅하면서 이 스위치를 저절로 꺼 버립니다. 꺼져 있으면 다시 켜면 됩니다(두 번째 재부팅은 필요 없습니다)."
                ),
                L10n.t(
                    "After the reboot, turn Wireless debugging back on (the reboot switches it off) and connect again.",
                    "재부팅 뒤 무선 디버깅을 다시 켜고(재부팅하면 꺼집니다) 연결합니다."
                ),
                L10n.t(
                    "If letters still don't arrive after that, tick “Turn off permission monitoring” at the bottom of Developer options and reopen the window.",
                    "그래도 글자가 안 들어가면 개발자 옵션 맨 아래 「권한 모니터링 사용 안 함」을 체크하고 창을 다시 엽니다."
                )
            ],
            path: L10n.t(
                "Settings › Additional settings › Developer options › USB debugging (Security settings)",
                "설정 › 추가 설정 › 개발자 옵션 › USB 디버깅(보안 설정)"
            )
        )
    }

    private static var lettersOnly: FAQItem {
        FAQItem(
            id: "letters-only",
            symbol: "keyboard",
            question: L10n.t(
                "Keyboard not working ② — the mouse works but letters don't type (Korean/English keyboard)",
                "키보드가 안 돼요 ② — 마우스는 되는데 글자만 안 칠 때 (한/영 키보드)"
            ),
            summary: L10n.t(
                "Mac input source ABC + Shift+Space inside the mirror window; UHID ↔ SDK if needed",
                "맥 입력기 ABC + 창 안에서 Shift+Space, 안 되면 UHID ↔ SDK 전환"
            ),
            paragraphs: [
                L10n.t(
                    "Numbers and brackets go through but Hangul or Latin letters do not: macOS is holding the keys inside its Korean IME, so scrcpy never receives them.",
                    "숫자·괄호는 들어가는데 한글이나 영문 글자만 안 들어간다면, macOS가 한글 입력기 안에서 키를 붙잡아 scrcpy에 넘기지 않는 상태입니다."
                ),
                L10n.t(
                    "UHID sends a real USB keyboard to the phone (best Hangul switching); SDK uses Android's keyboard API and is worth trying when an app ignores UHID. Change it in Connection options › Keyboard mode on the Connect screen.",
                    "UHID는 폰에 실제 USB 키보드로 인식되어 한/영 전환이 가장 잘 됩니다. SDK는 안드로이드 키보드 API를 쓰며, 특정 앱이 UHID를 무시할 때 시도할 만합니다. 「연결」 화면의 연결 옵션 › 키보드 방식에서 바꿉니다."
                )
            ],
            steps: [
                L10n.t(
                    "Set the Mac input source to “ABC” (English) in the menu bar, or macOS › System Settings › Keyboard › Input Sources › ABC.",
                    "맥 메뉴 막대에서 입력기를 「ABC」(영문)로 바꿉니다. 또는 macOS › 시스템 설정 › 키보드 › 입력 소스 › ABC."
                ),
                L10n.t(
                    "Switch Korean/English inside the phone with Shift+Space in the mirror window — not with the Mac input method.",
                    "폰의 한/영 전환은 미러링 창 안에서 Shift+Space로 합니다. 맥 입력기로 바꾸지 않습니다."
                ),
                L10n.t(
                    "If it still doesn't type, change Keyboard mode from UHID to SDK (stable) — or the other way round — and try again in the window.",
                    "그래도 안 되면 키보드 방식을 UHID → SDK(안정 호환)로, 또는 반대로 바꿔 창에서 다시 시도합니다."
                ),
                L10n.t(
                    "On HyperOS also tick “Turn off permission monitoring”; in Gboard check Physical keyboard › Input language switch is Shift+Space.",
                    "HyperOS는 「권한 모니터링 사용 안 함」도 체크하고, Gboard는 물리 키보드 › 입력 언어 전환이 Shift+Space인지 확인합니다."
                )
            ],
            path: L10n.t(
                "macOS › System Settings › Keyboard › Input Sources › ABC",
                "macOS › 시스템 설정 › 키보드 › 입력 소스 › ABC"
            )
        )
    }

    /// 잘 되다가 갑자기 글자만 안 칠 때 — 다른 앱을 누르거나 맥 한/영 키를 잘못 누른 경우.
    private static var keyboardSuddenly: FAQItem {
        FAQItem(
            id: "keyboard-suddenly",
            symbol: "character.cursor.ibeam",
            question: L10n.t(
                "Keyboard not working ③ — it worked, then letters suddenly stopped",
                "키보드가 안 돼요 ③ — 잘 되다가 갑자기 글자만 안 칠 때"
            ),
            summary: L10n.t(
                "Another app or a stray Caps Lock put the Mac back on Korean — set the menu bar to ABC again",
                "다른 앱을 눌렀거나 Caps Lock이 맥 입력기를 한글로 바꾼 것 — 메뉴 막대를 다시 ABC로"
            ),
            paragraphs: [
                L10n.t(
                    "Mouse and scroll still work and the mirror window is fine, but letters stopped arriving mid-session. The Mac input source changed under you: clicking another app (KakaoTalk, a browser, the mirror window itself after leaving it) or pressing the Mac's Korean/English key — Caps Lock with a Korean keyboard, or Ctrl+Space — puts the menu bar back on Korean, and from that moment macOS swallows the letters again.",
                    "미러링 도중 마우스와 스크롤은 그대로인데 글자만 안 들어가기 시작한 경우입니다. 맥 입력기가 도중에 바뀐 것입니다. 카톡·브라우저 등 다른 앱을 클릭했거나, 맥의 한/영 키(한글 키보드에서는 Caps Lock, 또는 Ctrl+Space)를 무심코 눌러 메뉴 막대 입력기가 한글로 돌아가면, 그 순간부터 macOS가 글자를 다시 붙잡습니다."
                ),
                L10n.t(
                    "MirrorQR switches the Mac input to ABC while the mirror window is in front, but it cannot stop you (or another app) changing it back. Numbers and brackets will still type — that is the sign.",
                    "MirrorQR는 미러링 창을 쓰는 동안 맥 입력기를 스스로 ABC로 바꾸지만, 그 뒤에 다른 앱이나 직접 한글로 바꾸는 것까지 막지는 못합니다. 이때 숫자·괄호는 들어가고 글자만 안 들어가면 이 경우입니다."
                )
            ],
            steps: [
                L10n.t(
                    "Look at the menu bar: the input icon shows 한 (or 漢) instead of A/ABC.",
                    "메뉴 막대의 입력 메뉴를 보세요. A/ABC 대신 「한」(또는 漢)이 보이면 한글 상태입니다."
                ),
                L10n.t(
                    "Click the mirror window once, then set the menu bar input source back to “ABC” (English). Ctrl+Space cycles it.",
                    "미러링 창 안을 한 번 클릭한 뒤, 메뉴 막대 입력기를 다시 「ABC」(영문)로 바꿉니다. Ctrl+Space로도 돌릴 수 있습니다."
                ),
                L10n.t(
                    "Use Shift+Space inside the mirror window for Korean/English on the phone — never the Mac input method.",
                    "폰의 한/영 전환은 미러링 창 안에서 Shift+Space로 합니다. 맥 입력기로 바꾸지 않습니다."
                ),
                L10n.t(
                    "Keep Connection options › “Auto-switch Mac input to ABC” on (it is by default) so returning to the window puts ABC back, and avoid Caps Lock while mirroring.",
                    "연결 옵션 › 「맥 입력기 자동 영문(ABC) 전환」(기본 켜짐)을 켜 두면 창으로 돌아올 때 ABC로 되돌아갑니다. 미러링 중에는 Caps Lock을 누르지 마세요."
                )
            ],
            path: L10n.t(
                "macOS menu bar › input menu › ABC (Ctrl+Space cycles)",
                "macOS 메뉴 막대 › 입력 메뉴 › ABC (Ctrl+Space로 전환)"
            )
        )
    }

    // MARK: - 3. 그 밖의 증상

    private static var protocolFault: FAQItem {
        FAQItem(
            id: "protocol-fault",
            symbol: "bolt.horizontal.circle.fill",
            question: L10n.t(
                "QR pairing drops at once with “protocol fault”",
                "QR 페어링이 protocol fault 로 바로 끊길 때"
            ),
            summary: L10n.t(
                "Scan from Wireless debugging · use device MAC · allow Local Network · Restart adb",
                "무선 디버깅에서 스캔 · 기기 MAC · 로컬 네트워크 허용 · adb 재시작"
            ),
            paragraphs: [
                L10n.t(
                    "The code reads, then pairing ends in 0 seconds with “error: protocol fault (couldn't read status message): Undefined error: 0”. Either the phone is not the one answering, the network hides the phone, or an old adb daemon is holding the port.",
                    "QR은 읽히는데 페어링이 0초 만에 “error: protocol fault (couldn't read status message): Undefined error: 0”으로 끝납니다. 응답한 기기가 폰이 아니거나, 네트워크가 폰을 가리거나, 예전 adb 데몬이 포트를 잡고 있는 경우입니다."
                ),
                L10n.t(
                    "Since v1.2.7 the app restarts adb (kill-server → 0.5 s → start-server) and retries the pair once by itself, logging each step in Recent log.",
                    "v1.2.7부터는 앱이 adb를 스스로 다시 시작(kill-server → 0.5초 → start-server)하고 한 번 더 페어링하며, 과정을 「최근 기록」에 남깁니다."
                )
            ],
            steps: [
                L10n.t(
                    "Scan from the phone: Settings › Developer options › Wireless debugging › “Pair device with QR code”. Never from the normal camera app — it reads the code but cannot pair.",
                    "폰의 설정 › 개발자 옵션 › 무선 디버깅 › 「QR 코드로 기기 페어링」에서 스캔합니다. 일반 카메라 앱은 코드를 읽기만 하고 페어링하지 못합니다."
                ),
                L10n.t(
                    "Wi-Fi: choose “Use device MAC” (Galaxy: “Phone MAC”) under the network's Privacy/Advanced settings instead of randomized MAC, so the port stops changing.",
                    "Wi-Fi: 현재 네트워크의 개인정보 보호/고급 설정에서 「기기 MAC 사용」(갤럭시는 「휴대전화 MAC」)을 골라 포트가 바뀌지 않게 합니다."
                ),
                L10n.t(
                    "Mac: System Settings › Privacy & Security › Local Network › allow MirrorQR, then quit and reopen the app.",
                    "맥: 시스템 설정 › 개인정보 보호 및 보안 › 로컬 네트워크에서 MirrorQR를 허용한 뒤 앱을 껐다 켭니다."
                ),
                L10n.t(
                    "Sidebar › Mac tools › “Restart adb”, then try the QR again. Alternative: “Pair with IP · code” on the Pairing screen, or plug the phone in over USB once and let it connect.",
                    "사이드바 › 맥 도구 › 「adb 재시작」을 누른 뒤 QR을 다시 시도합니다. 또는 「QR 페어링」 화면의 「IP · 코드로 직접 페어링」, 폰을 USB로 한 번 연결해 연결시키는 방법도 있습니다."
                ),
                L10n.t(
                    "Router: same Wi-Fi for phone and Mac, no VPN, and “client isolation (AP isolation)” off.",
                    "공유기: 폰과 맥이 같은 와이파이, VPN 없음, 「기기 간 통신 차단(AP 격리)」 꺼짐."
                )
            ],
            path: L10n.t(
                "macOS › System Settings › Privacy & Security › Local Network › MirrorQR",
                "macOS › 시스템 설정 › 개인정보 보호 및 보안 › 로컬 네트워크 › MirrorQR"
            )
        )
    }

    private static var blackScreen: FAQItem {
        FAQItem(
            id: "black-screen",
            symbol: "rectangle.fill",
            question: L10n.t(
                "Netflix, OTT and banking apps show a black screen with sound or subtitles only",
                "넷플릭스·OTT·은행 앱 화면이 까맣고 자막·소리만 나올 때"
            ),
            summary: L10n.t(
                "DRM / FLAG_SECURE — every mirroring tool shows black. This is normal.",
                "DRM / FLAG_SECURE — 모든 미러링 도구가 검게 나옵니다. 정상 동작입니다."
            ),
            paragraphs: [
                L10n.t(
                    "These apps mark their windows FLAG_SECURE, so Android refuses to let any screen-capture path read them. scrcpy receives a black frame while audio and (in some players) subtitles still arrive.",
                    "이 앱들은 창에 FLAG_SECURE를 걸어 안드로이드가 어떤 화면 캡처 경로로도 읽지 못하게 합니다. scrcpy는 검은 화면을 받고, 소리와 (일부 플레이어의) 자막은 그대로 옵니다."
                ),
                L10n.t(
                    "It is not a MirrorQR bug and there is no setting that turns it off — the same happens with USB cables, other mirroring apps and Android's own screen recorder. Watch those apps on the phone itself; everything else mirrors normally.",
                    "MirrorQR의 결함이 아니고 끄는 설정도 없습니다. USB 케이블, 다른 미러링 앱, 안드로이드 기본 화면 녹화도 똑같습니다. 그런 앱은 폰에서 직접 보고, 나머지는 그대로 미러링하면 됩니다."
                )
            ],
            steps: [],
            path: nil
        )
    }

    private static var screenOff: FAQItem {
        FAQItem(
            id: "screen-off",
            symbol: "moon.fill",
            question: L10n.t(
                "I want the phone screen off and to watch only on the Mac",
                "폰 화면을 끄고 맥에서만 보고 싶을 때"
            ),
            summary: L10n.t(
                "Option (Alt) + O in the mirror window; Option + Shift + O turns it back on",
                "미러링 창에서 Option(Alt)+O, 다시 켜기는 Option+Shift+O"
            ),
            paragraphs: [
                L10n.t(
                    "Turn on Connection options › “Turn the phone screen off” before starting, or press Option (Alt) + O inside the mirror window at any time. The phone stays black from that moment and the Mac window keeps showing it.",
                    "시작 전에 연결 옵션 › 「폰 화면 끄고 미러링」을 켜거나, 미러링 창에서 언제든 Option(Alt)+O를 누릅니다. 그 순간부터 폰만 검게 꺼지고 맥 창에는 그대로 보입니다."
                ),
                L10n.t(
                    "Do not press the phone's physical power button: it wakes Android to the lock screen and the mirror window goes black (locked) too. Use Option (Alt) + Shift + O to turn the phone screen back on.",
                    "폰의 물리 전원 버튼은 누르지 마세요. 안드로이드가 잠금 화면으로 넘어가 미러링 창도 검게(잠금 화면) 됩니다. 폰 화면을 다시 켜려면 Option(Alt)+Shift+O를 누릅니다."
                ),
                L10n.t(
                    "Over Wi-Fi, “Stay awake” has no effect (Android honours it only while charging over USB). If the phone locks by itself, press Option (Alt) + Shift + O.",
                    "무선(와이파이)에서는 「화면 꺼짐 방지」가 동작하지 않습니다(안드로이드는 USB 충전 중에만 지킵니다). 폰이 스스로 잠기면 Option(Alt)+Shift+O를 누르세요."
                )
            ],
            steps: [],
            path: L10n.t("Mirror window › Option (Alt) + O", "미러링 창 › Option(Alt)+O")
        )
    }

    // MARK: - 3. 쓰는 법

    private static var fileTransfer: FAQItem {
        FAQItem(
            id: "file-transfer",
            symbol: "arrow.up.doc",
            question: L10n.t(
                "How do I send a file from the Mac to the phone?",
                "맥에서 폰으로 파일을 보내려면?"
            ),
            summary: L10n.t(
                "Drop it anywhere on the window — it lands in /sdcard/Download",
                "창 아무 곳에나 끌어다 놓으면 /sdcard/Download 에 저장됩니다"
            ),
            paragraphs: [
                L10n.t(
                    "Drag files from Finder onto the mirror window (or the drop zone on Connect) — dropping anywhere on the window works — or press “Choose files…”. Each file's name, turn (2 / 4), size and progress bar appear as it goes, with ✓ when it lands.",
                    "파인더에서 파일을 미러링 창(또는 「연결」 화면의 드롭존)으로 끌어다 놓습니다. 창 아무 곳에 놓아도 되고, 「파일 고르기…」를 눌러도 됩니다. 파일명·순번(2 / 4)·크기·진행률이 표시되고, 완료되면 ✓가 붙습니다."
                ),
                L10n.t(
                    "Files are saved to /sdcard/Download on the phone — open the phone's “Files” app › Downloads to see them. Several files go one after another; Clear appears once everything has gone through.",
                    "파일은 폰의 /sdcard/Download 에 저장됩니다. 폰의 「파일」 앱 › 다운로드에서 확인하세요. 여러 파일은 차례로 전송되고, 다 보내면 「지우기」가 나타납니다."
                )
            ],
            steps: [],
            path: "/sdcard/Download"
        )
    }

    private static var smallWindowQuality: FAQItem {
        FAQItem(
            id: "small-window-quality",
            symbol: "sparkles",
            question: L10n.t(
                "The small window looks blurry — how do I make text sharp?",
                "작은 창이 흐릿할 때 — 글자를 또렷하게 하려면?"
            ),
            summary: L10n.t(
                "Keep “Crisp small window (HEVC · OpenGL)” on; full resolution, 24 Mbps",
                "「선명한 작은 창(HEVC·OpenGL)」을 켜 두세요 — 원본 해상도·24Mbps"
            ),
            paragraphs: [
                L10n.t(
                    "Connection options › “Crisp small window (HEVC · OpenGL)” keeps the phone's native resolution, encodes H.265 at 24 Mbps and turns on OpenGL mipmap filtering. Shrinking the window then keeps text crisp instead of shimmering.",
                    "연결 옵션 › 「선명한 작은 창(HEVC·OpenGL)」은 폰의 원본 해상도를 유지하고 H.265를 24Mbps로 보내며 OpenGL 밉맵 보정을 켭니다. 창을 줄여도 글자가 흐려지지 않고 또렷하게 남습니다."
                ),
                L10n.t(
                    "If the phone can't encode H.265, MirrorQR falls back to H.264 once by itself (it remembers that phone). A 1× external monitor has a physical limit no setting can pass: a 4K phone screen shown at quarter size cannot be pixel-perfect — open the window larger for fine text.",
                    "폰이 H.265를 인코딩하지 못하면 앱이 그 폰을 기억하고 H.264로 한 번 자동 전환합니다. 1배율 외장 모니터에는 어떤 설정으로도 넘을 수 없는 물리 픽셀 한계가 있습니다. 4K 폰 화면을 1/4 크기로 보면 완벽할 수 없으니, 작은 글씨를 볼 때는 창을 키우세요."
                ),
                L10n.t(
                    "Wireless quality varies with Wi-Fi; a USB cable gives the steadiest picture if the window keeps stuttering.",
                    "무선 화질은 와이파이에 따라 달라집니다. 창이 자꾸 끊기면 USB 케이블 연결이 가장 안정적입니다."
                )
            ],
            steps: [],
            path: L10n.t(
                "Connect › Connection options › Crisp small window (HEVC · OpenGL)",
                "연결 › 연결 옵션 › 선명한 작은 창(HEVC·OpenGL)"
            )
        )
    }
}

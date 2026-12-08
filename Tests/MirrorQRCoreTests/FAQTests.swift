import XCTest
@testable import MirrorQRCore

/// v1.2.8 — 입력 주입(INJECT_EVENTS) 자동 감지 · 앱 안 FAQ · 저장소 문서(FAQ.md / FAQ.ko.md).
final class FAQTests: XCTestCase {
    override func tearDown() {
        L10n.setLanguage(.en)
        super.tearDown()
    }

    // MARK: 입력 주입 차단 감지

    /// 샤오미·포코 실기에서 나온 두 줄 (scrcpy 5.x / Android 13·14).
    private let xiaomiLog = """
    [server] ERROR: Could not invoke method
    java.lang.reflect.InvocationTargetException
    \tat com.genymobile.scrcpy.wrappers.InputManager.injectInputEvent(InputManager.java:37)
    Caused by: java.lang.SecurityException: Injecting input events requires the caller (or the source of the instrumentation, if any) to have the INJECT_EVENTS permission.
    \tat android.os.Parcel.createExceptionOrNull(Parcel.java:3011)
    """

    func testDetectsInjectEventsFromRealLog() {
        XCTAssertTrue(InputInjectionBlock.isBlocked(in: xiaomiLog))
        XCTAssertTrue(
            InputInjectionBlock.isBlocked(
                in: "Make sure you have enabled \"USB debugging (Security Settings)\" and then rebooted your device."
            )
        )
    }

    func testDetectsLowercaseAndSettingsVariants() {
        XCTAssertTrue(
            InputInjectionBlock.isBlocked(in: "enable \"USB debugging (Security settings)\" and reboot")
        )
        XCTAssertTrue(InputInjectionBlock.isBlocked(in: "inject_events permission denied"))
    }

    func testIgnoresNormalAndUnrelatedLines() {
        XCTAssertFalse(InputInjectionBlock.isBlocked(in: ""))
        XCTAssertFalse(InputInjectionBlock.isBlocked(in: "INFO: Renderer: opengl"))
        XCTAssertFalse(InputInjectionBlock.isBlocked(in: "ERROR: Could not find any USB device"))
        XCTAssertFalse(InputInjectionBlock.isBlocked(in: "ERROR: Could not load disconnected icon"))
        XCTAssertFalse(
            InputInjectionBlock.isBlocked(in: "WARN: Your device does not support audio capture")
        )
    }

    func testDetectsInsideWarnErrorEntries() {
        let entries = ScrcpyLog.highlights(in: xiaomiLog)
        XCTAssertEqual(entries.count, 1)
        XCTAssertEqual(entries.first?.text, "[server] ERROR: Could not invoke method")
        // 원인 줄(`Caused by: …`)에는 WARN/ERROR 접두사가 없어 highlights 로는 잡히지 않는다.
        // 그래서 앱은 로그 원문에서 찾는다 — 그 길을 시험한다.
        XCTAssertFalse(InputInjectionBlock.isBlocked(in: entries.map(\.text)))
        let found = InputInjectionBlock.detectingLine(in: xiaomiLog)
        XCTAssertNotNil(found)
        XCTAssertTrue(found?.contains("INJECT_EVENTS") == true)
        XCTAssertTrue(found?.hasPrefix("Caused by:") == true)
        XCTAssertNil(InputInjectionBlock.detectingLine(in: "INFO: Renderer: opengl"))
        XCTAssertTrue(
            InputInjectionBlock.isBlocked(in: ["WARN: enable USB debugging (Security settings) then reboot"])
        )
    }

    func testBannerTextInBothLanguages() {
        L10n.setLanguage(.ko)
        XCTAssertTrue(InputInjectionBlock.title.contains("마우스"))
        XCTAssertTrue(InputInjectionBlock.title.uppercased().contains("POCO"))
        XCTAssertTrue(InputInjectionBlock.detail.contains("USB 디버깅(보안 설정)"))
        XCTAssertTrue(InputInjectionBlock.detail.contains("재부팅"))
        XCTAssertTrue(InputInjectionBlock.detail.contains("다시 꺼져 있지 않은지"), "재부팅 뒤 스위치 재확인")
        XCTAssertTrue(InputInjectionBlock.path.contains("추가 설정"))

        L10n.setLanguage(.en)
        XCTAssertTrue(InputInjectionBlock.title.contains("Mouse & keyboard"))
        XCTAssertTrue(InputInjectionBlock.detail.contains("USB debugging (Security Settings)"))
        XCTAssertTrue(InputInjectionBlock.detail.lowercased().contains("reboot"))
        XCTAssertTrue(InputInjectionBlock.detail.contains("still ON"), "재부팅 뒤 스위치 재확인")
        XCTAssertTrue(InputInjectionBlock.path.contains("Additional settings"))
    }

    // MARK: 앱 안 FAQ

    func testFAQHasTenUniqueItems() {
        XCTAssertEqual(FAQ.items.count, 11)
        XCTAssertEqual(Set(FAQ.items.map(\.id)).count, FAQ.items.count)
        for item in FAQ.items {
            XCTAssertFalse(item.question.isEmpty, item.id)
            XCTAssertFalse(item.summary.isEmpty, item.id)
            XCTAssertFalse(item.paragraphs.isEmpty, item.id)
            XCTAssertFalse(item.symbol.isEmpty, item.id)
        }
    }

    func testFAQKeepsAStableOrder() {
        XCTAssertEqual(
            FAQ.items.map(\.id),
            [
                "setup-samsung", "setup-xiaomi", "setup-pixel",
                "input-blocked", "letters-only", "keyboard-suddenly",
                "protocol-fault", "black-screen", "screen-off",
                "file-transfer", "small-window-quality"
            ]
        )
    }

    func testFAQContentsInBothLanguages() {
        for language in AppLanguage.allCases {
            L10n.setLanguage(language)
            let text = FAQ.items.map { item in
                [item.question, item.summary, item.paragraphs.joined(separator: " "),
                 item.steps.joined(separator: " "), item.path ?? ""].joined(separator: " ")
            }.joined(separator: "\n").lowercased()

            let korean = language == .ko
            XCTAssertTrue(text.contains("inject_events"), "\(language.rawValue) INJECT_EVENTS")
            XCTAssertTrue(text.contains("shift+space"), "\(language.rawValue) Shift+Space")
            XCTAssertTrue(text.contains("protocol fault"), "\(language.rawValue) protocol fault")
            XCTAssertTrue(text.contains("uhid"), "\(language.rawValue) UHID")
            XCTAssertTrue(text.contains("flag_secure"), "\(language.rawValue) FLAG_SECURE")
            XCTAssertTrue(text.contains("option"), "\(language.rawValue) Option")
            XCTAssertTrue(text.contains("/sdcard/download"), "\(language.rawValue) Download path")
            XCTAssertTrue(text.contains(korean ? "보안 설정" : "security settings"), "\(language.rawValue) security switch")
            XCTAssertTrue(text.contains(korean ? "로컬 네트워크" : "local network"), "\(language.rawValue) local network")
            XCTAssertTrue(text.contains(korean ? "기기 mac 사용" : "use device mac"), "\(language.rawValue) device MAC")
            XCTAssertTrue(text.contains(korean ? "추가 설정" : "additional settings"), "\(language.rawValue) Xiaomi path")
            XCTAssertTrue(text.contains(korean ? "권한 모니터링" : "permission monitoring"), "\(language.rawValue) permission monitoring")
            XCTAssertTrue(text.contains(korean ? "재부팅" : "reboot"), "\(language.rawValue) reboot")
            XCTAssertTrue(text.contains(korean ? "픽셀" : "pixel"), "\(language.rawValue) Pixel setup")
        }
    }

    func testKeyboardQuestionsAreGroupedAndBranched() {
        let ids = FAQ.items.map(\.id)
        guard let first = ids.firstIndex(of: "input-blocked") else {
            return XCTFail("키보드 ①이 없습니다")
        }
        XCTAssertEqual(safeIndex(ids, first + 1), "letters-only")
        XCTAssertEqual(safeIndex(ids, first + 2), "keyboard-suddenly")

        L10n.setLanguage(.ko)
        let korean = FAQ.items.filter { $0.id.hasPrefix("keyboard") || $0.id == "letters-only" || $0.id == "input-blocked" }
        XCTAssertEqual(korean.count, 3)
        XCTAssertTrue(korean[0].question.contains("키보드가 안 돼요 ①"))
        XCTAssertTrue(korean[1].question.contains("②"))
        XCTAssertTrue(korean[2].question.contains("③"))
        XCTAssertTrue(korean[0].paragraphs.joined().contains("UHID"), "UHID 권장 안내")
        let suddenly = korean[2].paragraphs.joined() + korean[2].steps.joined()
        XCTAssertTrue(suddenly.contains("Caps Lock"), "갑자기 안 될 때 — Caps Lock")
        XCTAssertTrue(suddenly.contains("한글"), "갑자기 안 될 때 — 입력기가 한글로 바뀜")
        XCTAssertTrue(suddenly.contains("ABC"), "갑자기 안 될 때 — ABC로 되돌리기")
        XCTAssertTrue(suddenly.contains("Shift + Space") || suddenly.contains("Shift+Space"), "창 안 Shift+Space")

        L10n.setLanguage(.en)
        let english = FAQ.items.filter { $0.id == "keyboard-suddenly" }
        XCTAssertEqual(english.count, 1)
        XCTAssertTrue(english[0].question.contains("①") == false)
        XCTAssertTrue(english[0].summary.contains("Caps Lock"))
    }

    func testFaultStepsStayInOrder() {
        L10n.setLanguage(.ko)
        guard let fault = FAQ.items.first(where: { $0.id == "protocol-fault" }) else {
            return XCTFail("protocol fault 항목이 없습니다")
        }
        XCTAssertEqual(fault.steps.count, 5)
        XCTAssertTrue(fault.steps[0].contains("QR 코드로 기기 페어링"))
        XCTAssertTrue(fault.steps[1].contains("기기 MAC"))
        XCTAssertTrue(fault.steps[2].contains("로컬 네트워크"))
        XCTAssertTrue(fault.steps[3].contains("adb 재시작"))
        XCTAssertTrue(fault.path?.contains("로컬 네트워크") == true)

        guard let blocked = FAQ.items.first(where: { $0.id == "input-blocked" }) else {
            return XCTFail("입력 차단 항목이 없습니다")
        }
        XCTAssertEqual(blocked.steps.count, 5)
        XCTAssertTrue(blocked.steps[0].contains("USB 디버깅(보안 설정)"))
        XCTAssertTrue(blocked.steps[1].contains("재부팅"))
        XCTAssertTrue(blocked.steps[2].contains("아직 켜져 있는지"), "재부팅 뒤 보안 스위치 다시 확인 단계")
        XCTAssertTrue(blocked.steps[2].contains("저절로 꺼"), "일부 포코·샤오미는 재부팅하면 저절로 꺼짐")
    }

    // MARK: 저장소 문서

    private func safeIndex<T>(_ items: [T], _ index: Int) -> T? {
        index >= 0 && index < items.count ? items[index] : nil
    }

    private var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // Tests/MirrorQRCoreTests
            .deletingLastPathComponent()   // Tests
            .deletingLastPathComponent()   // 저장소 루트
    }

    private func read(_ name: String) throws -> String {
        try String(contentsOf: repositoryRoot.appendingPathComponent(name), encoding: .utf8)
    }

    func testFAQDocumentsExistWithAllSections() throws {
        for (file, keywords) in [
            ("FAQ.md", ["INJECT_EVENTS", "Shift+Space", "protocol fault", "FLAG_SECURE", "/sdcard/Download"]),
            ("FAQ.ko.md", ["INJECT_EVENTS", "Shift+Space", "protocol fault", "FLAG_SECURE", "/sdcard/Download"])
        ] {
            let body = try read(file)
            XCTAssertGreaterThan(body.count, 4000, "\(file) 가 너무 짧습니다")
            XCTAssertEqual(
                body.components(separatedBy: "\n### ").count - 1, 9,
                "\(file) 의 질문 항목이 9개가 아닙니다"
            )
            for branch in ["#### 4-1.", "#### 4-2.", "#### 4-3."] {
                XCTAssertTrue(body.contains(branch), "\(file) 에 \(branch) 갈래가 없습니다")
            }
            XCTAssertTrue(body.contains("Caps Lock"), "\(file) 에 Caps Lock 안내가 없습니다")
            for keyword in keywords {
                XCTAssertTrue(body.contains(keyword), "\(file) 에 \(keyword) 가 없습니다")
            }
        }
        let korean = try read("FAQ.ko.md")
        XCTAssertTrue(korean.contains("자주 묻는 질문"))
        XCTAssertTrue(korean.contains("삼성 갤럭시"))
        XCTAssertTrue(korean.contains("픽셀"))
    }

    func testReadmesLinkToFAQ() throws {
        let english = try read("README.md")
        XCTAssertTrue(english.contains("FAQ.md"))
        let korean = try read("README.ko.md")
        XCTAssertTrue(korean.contains("FAQ.ko.md"))
    }
}

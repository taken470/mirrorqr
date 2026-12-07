import XCTest
@testable import MirrorQRCore

final class ConfigTests: XCTestCase {
    override func setUp() {
        super.setUp()
        // 안내문 문장은 시스템 언어를 따른다 — 시험은 한국어로 고정해 확인한다.
        L10n.setLanguage(.ko)
    }

    func testScrcpyArguments() {
        let options = ScrcpyOptions(turnScreenOff: false, alwaysOnTop: true, stayAwake: true)
        XCTAssertEqual(options.keyboardMode, .uhid)
        XCTAssertEqual(options.videoCodec, .h265)
        XCTAssertEqual(
            options.arguments(serial: "192.168.0.42:37123"),
            [
                "--keyboard=uhid",
                "--video-codec=h265",
                "--video-bit-rate=24M",
                "--render-driver=opengl",
                "--always-on-top",
                "--stay-awake",
                "--serial=192.168.0.42:37123"
            ]
        )

        let bare = ScrcpyOptions(turnScreenOff: false, alwaysOnTop: false, stayAwake: false)
        XCTAssertEqual(
            bare.arguments(),
            ["--keyboard=uhid", "--video-codec=h265", "--video-bit-rate=24M", "--render-driver=opengl"]
        )

        let all = ScrcpyOptions(turnScreenOff: true, alwaysOnTop: true, stayAwake: true)
        XCTAssertEqual(
            all.arguments(),
            [
                "--keyboard=uhid",
                "--video-codec=h265",
                "--video-bit-rate=24M",
                "--render-driver=opengl",
                "--turn-screen-off",
                "--always-on-top",
                "--stay-awake"
            ]
        )
        XCTAssertTrue(all.summary().contains("UHID"))
        XCTAssertTrue(all.commandLine(executable: "/Applications/MirrorQR.app/Contents/Resources/tools/scrcpy").hasSuffix("--stay-awake"))
    }

    func testScrcpyCrispSmallWindow() {
        // 기본은 켜짐 — 창을 줄여도 글자가 또렷하다.
        XCTAssertTrue(ScrcpyOptions().crispSmallWindow)
        let crisp = ScrcpyOptions(crispSmallWindow: true).arguments()
        // 해상도를 줄이면(예: --max-size=1280) 세로가 긴 폰이 가로 576px 로 반 토막 나 글자가 뭉개진다.
        // 폰 원본 해상도를 그대로 받는다.
        XCTAssertFalse(crisp.contains { $0.hasPrefix("--max-size") })
        XCTAssertTrue(crisp.contains("--video-codec=h265"))
        XCTAssertTrue(crisp.contains("--video-bit-rate=24M"))
        // macOS 기본 렌더러(metal)는 작은 창에서 글자 가로획을 빠뜨린다 — OpenGL 로 바꾼다.
        XCTAssertTrue(crisp.contains("--render-driver=opengl"))
        // OpenGL 에서는 미프맵이 자동으로 켜지므로 직접 끄면 안 된다.
        XCTAssertFalse(crisp.contains("--no-mipmaps"))

        // H.265 인코더가 없는 기기는 같은 설정으로 H.264 만 바꿔 다시 시도한다.
        let h264 = ScrcpyOptions(crispSmallWindow: true).withVideoCodec(.h264)
        XCTAssertTrue(h264.arguments().contains("--video-codec=h264"))
        XCTAssertFalse(h264.arguments().contains("--video-codec=h265"))
        XCTAssertTrue(h264.arguments().contains("--video-bit-rate=24M"))
        XCTAssertTrue(h264.arguments().contains("--render-driver=opengl"))

        // 원본 고해상도를 1:1로 쓰고 싶으면 끌 수 있다.
        let native = ScrcpyOptions(crispSmallWindow: false)
        XCTAssertFalse(native.crispSmallWindow)
        let arguments = native.arguments()
        XCTAssertFalse(arguments.contains { $0.hasPrefix("--max-size") })
        XCTAssertFalse(arguments.contains { $0.hasPrefix("--video-bit-rate") })
        XCTAssertFalse(arguments.contains { $0.hasPrefix("--video-codec") })
        XCTAssertFalse(arguments.contains { $0.hasPrefix("--render-driver") })
        XCTAssertEqual(arguments, ["--keyboard=uhid", "--always-on-top", "--stay-awake"])
    }

    func testScrcpyKeyboardModeSwitch() {
        let sdk = ScrcpyOptions(keyboardMode: .sdk)
        XCTAssertEqual(sdk.arguments(serial: "1.2.3.4:5555").first, "--keyboard=sdk")
        XCTAssertTrue(sdk.commandLine().contains("--keyboard=sdk"))
        XCTAssertTrue(sdk.summary().contains("SDK"))
        XCTAssertEqual(KeyboardMode.uhid.flagValue, "uhid")
        XCTAssertEqual(KeyboardMode.sdk.flagValue, "sdk")
        XCTAssertEqual(KeyboardMode.allCases.count, 2)
        XCTAssertFalse(KeyboardMode.uhid.shortLabel.isEmpty)
        XCTAssertFalse(KeyboardMode.sdk.detail.isEmpty)
    }

    func testToolSearchCandidates() {
        let candidates = ToolSearch.candidatePaths(
            for: "adb",
            home: "/Users/me",
            pathDirectories: ["/usr/bin", "/opt/homebrew/bin", "/usr/bin"]
        )
        XCTAssertEqual(candidates.first, "/usr/bin/adb")
        XCTAssertEqual(Set(candidates).count, candidates.count, "중복이 없어야 함")
        XCTAssertTrue(candidates.contains("/opt/homebrew/bin/adb"))
        XCTAssertTrue(candidates.contains("/usr/local/bin/adb"))
        XCTAssertTrue(candidates.contains("/opt/local/bin/adb"))
        XCTAssertTrue(candidates.contains("/Users/me/Library/Android/sdk/platform-tools/adb"))

        let scrcpy = ToolSearch.candidatePaths(for: "scrcpy", home: "/Users/me", pathDirectories: [])
        XCTAssertEqual(scrcpy.first, "/opt/homebrew/bin/scrcpy")
        XCTAssertFalse(scrcpy.contains { $0.contains("platform-tools") })
    }

    func testBundledToolsComeFirst() {
        let directory = "/Applications/MirrorQR.app/Contents/Resources/tools"
        let candidates = ToolSearch.candidatePaths(
            for: "scrcpy",
            home: "/Users/me",
            pathDirectories: ["/usr/bin"],
            bundledDirectory: directory
        )
        XCTAssertTrue(candidates.contains("\(directory)/scrcpy"), "공통 파일도 후보에 있다")
        #if arch(arm64)
        XCTAssertEqual(candidates.first, "\(directory)/scrcpy-arm64")
        #elseif arch(x86_64)
        XCTAssertEqual(candidates.first, "\(directory)/scrcpy-x86_64")
        #endif
        if let bundledIndex = candidates.firstIndex(of: "\(directory)/scrcpy"),
           let homebrewIndex = candidates.firstIndex(of: "/opt/homebrew/bin/scrcpy") {
            XCTAssertLessThan(bundledIndex, homebrewIndex, "번들 도구가 시스템 설치보다 앞선다")
        }
        XCTAssertTrue(candidates.contains("/opt/homebrew/bin/scrcpy"), "시스템 설치는 폴백으로 남는다")
        XCTAssertEqual(Set(candidates).count, candidates.count, "중복이 없어야 함")
    }

    func testFirstExecutable() {
        let found = ToolSearch.firstExecutable(in: ["/a", "/b", "/c"]) { $0 == "/b" }
        XCTAssertEqual(found, "/b")
        XCTAssertNil(ToolSearch.firstExecutable(in: ["/a"]) { _ in false })
    }

    func testSplitPath() {
        XCTAssertEqual(ToolSearch.splitPath("/usr/bin:/opt/homebrew/bin:"), ["/usr/bin", "/opt/homebrew/bin"])
        XCTAssertEqual(ToolSearch.splitPath(""), [])
    }

    func testShellQuote() {
        XCTAssertEqual(ShellQuote.quote("/opt/homebrew/bin/scrcpy"), "/opt/homebrew/bin/scrcpy")
        XCTAssertEqual(ShellQuote.quote("a b"), "'a b'")
        XCTAssertEqual(ShellQuote.quote("it's"), "'it'\\''s'")
        XCTAssertEqual(ShellQuote.quote(""), "''")
        XCTAssertEqual(
            ShellQuote.join(executable: "scrcpy", arguments: ["--serial=192.168.0.42:37123"]),
            "scrcpy --serial=192.168.0.42:37123"
        )
    }

    func testSetupGuideNumbering() {
        XCTAssertEqual(SetupGuide.circled(1), "①")
        XCTAssertEqual(SetupGuide.circled(9), "⑨")
        XCTAssertEqual(SetupGuide.circled(10), "⑩")
        XCTAssertEqual(SetupGuide.circled(20), "⑳")
        XCTAssertEqual(SetupGuide.circled(21), "(21)")
        for brand in DeviceBrand.allCases {
            let sections = SetupGuide.sections(for: brand)
            XCTAssertTrue(SetupGuide.isNumberingContinuous(sections), "\(brand) 번호 연속")
            XCTAssertEqual(SetupGuide.stepCount(for: brand), 14, "\(brand) 단계 수")
            XCTAssertTrue(sections.allSatisfy { !$0.steps.isEmpty })
        }
    }

    func testSetupGuideCoversRequiredItems() {
        let text = guideText(for: .samsung) + "\n" + guideText(for: .xiaomi) + "\n" + guideText(for: .other)
        XCTAssertTrue(text.contains("빌드번호"))
        XCTAssertTrue(text.contains("OS 버전"))
        XCTAssertTrue(text.contains("7번"))
        XCTAssertTrue(text.contains("USB 디버깅"))
        XCTAssertTrue(text.contains("보안 설정"))
        XCTAssertTrue(text.contains("무선 디버깅"))
        XCTAssertTrue(text.contains("빠른 설정"))
        XCTAssertTrue(text.contains("Shift+Space"))
        XCTAssertTrue(text.contains("기기 MAC"))
        XCTAssertFalse(text.contains("brew"), "맥 도구 설치는 안내에서 빠진다")
        XCTAssertFalse(text.contains("Homebrew"))
        XCTAssertFalse(text.contains("터미널"))
    }

    func testSetupGuideInEnglish() {
        L10n.setLanguage(.en)
        let text = guideText(for: .samsung) + "\n" + guideText(for: .xiaomi) + "\n" + guideText(for: .other)
        XCTAssertTrue(text.contains("Build number"))
        XCTAssertTrue(text.contains("OS version"))
        XCTAssertTrue(text.contains("seven times"))
        XCTAssertTrue(text.contains("USB debugging"))
        XCTAssertTrue(text.contains("Security settings"))
        XCTAssertTrue(text.contains("Wireless debugging"))
        XCTAssertTrue(text.contains("Quick settings"))
        XCTAssertTrue(text.contains("Shift+Space"))
        XCTAssertTrue(text.contains("ABC"), "맥 입력기 ABC 안내")
        XCTAssertTrue(text.contains("Phone MAC"))
        XCTAssertTrue(text.lowercased().contains("permission monitoring"))
        XCTAssertFalse(text.contains("brew"))
        XCTAssertFalse(text.lowercased().contains("homebrew"))
        // 한글이 섞여 나오지 않는다 (영문 화면에 한국어가 새지 않도록)
        XCTAssertFalse(text.contains("설정"))
        XCTAssertFalse(text.contains("무선"))
    }

    func testSetupGuideDiffersPerBrand() {
        XCTAssertTrue(guideText(for: .samsung).contains("휴대전화 정보 › 소프트웨어 정보"))
        XCTAssertTrue(guideText(for: .xiaomi).contains("내 기기 › OS 버전"))
        XCTAssertTrue(guideText(for: .xiaomi).contains("추가 설정 › 개발자 옵션"))
        XCTAssertTrue(guideText(for: .samsung).contains("휴대전화 MAC"))
        XCTAssertNotEqual(guideText(for: .samsung), guideText(for: .xiaomi))
    }

    private func guideText(for brand: DeviceBrand) -> String {
        SetupGuide.sections(for: brand)
            .flatMap { section in section.steps.map { "\($0.title) \($0.detail) \($0.path ?? "") \($0.command ?? "")" } }
            .joined(separator: "\n")
    }
}

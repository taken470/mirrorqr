import XCTest
@testable import DroidQRCore

final class ConfigTests: XCTestCase {
    func testScrcpyArguments() {
        let options = ScrcpyOptions(turnScreenOff: false, alwaysOnTop: true, stayAwake: true)
        XCTAssertEqual(
            options.arguments(serial: "192.168.0.42:37123"),
            ["--keyboard=uhid", "--always-on-top", "--stay-awake", "--serial=192.168.0.42:37123"]
        )

        let bare = ScrcpyOptions(turnScreenOff: false, alwaysOnTop: false, stayAwake: false)
        XCTAssertEqual(bare.arguments(), ["--keyboard=uhid"])

        let all = ScrcpyOptions(turnScreenOff: true, alwaysOnTop: true, stayAwake: true)
        XCTAssertEqual(
            all.arguments(),
            ["--keyboard=uhid", "--turn-screen-off", "--always-on-top", "--stay-awake"]
        )
        XCTAssertTrue(all.summary().contains("키보드 UHID"))
        XCTAssertTrue(all.commandLine(executable: "/opt/homebrew/bin/scrcpy").hasSuffix("--stay-awake"))
    }

    func testToolSearchCandidates() {
        let candidates = ToolSearch.candidatePaths(
            for: "adb",
            home: "/Users/yeonhwa",
            pathDirectories: ["/usr/bin", "/opt/homebrew/bin", "/usr/bin"]
        )
        XCTAssertEqual(candidates.first, "/usr/bin/adb")
        XCTAssertEqual(Set(candidates).count, candidates.count, "중복이 없어야 함")
        XCTAssertTrue(candidates.contains("/opt/homebrew/bin/adb"))
        XCTAssertTrue(candidates.contains("/usr/local/bin/adb"))
        XCTAssertTrue(candidates.contains("/opt/local/bin/adb"))
        XCTAssertTrue(candidates.contains("/Users/yeonhwa/Library/Android/sdk/platform-tools/adb"))

        let scrcpy = ToolSearch.candidatePaths(for: "scrcpy", home: "/Users/yeonhwa", pathDirectories: [])
        XCTAssertEqual(scrcpy.first, "/opt/homebrew/bin/scrcpy")
        XCTAssertFalse(scrcpy.contains { $0.contains("platform-tools") })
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
        XCTAssertTrue(SetupGuide.isNumberingContinuous(SetupGuide.allSections))
        XCTAssertEqual(SetupGuide.stepCount, 14)
        XCTAssertEqual(SetupGuide.phoneSections.reduce(0) { $0 + $1.steps.count }, 11)
        XCTAssertEqual(SetupGuide.macSections.reduce(0) { $0 + $1.steps.count }, 3)
    }

    func testSetupGuideCoversRequiredItems() {
        let text = SetupGuide.allSections
            .flatMap { section in section.steps.map { "\($0.title) \($0.detail) \($0.path ?? "") \($0.command ?? "")" } }
            .joined(separator: "\n")
        XCTAssertTrue(text.contains("빌드번호"))
        XCTAssertTrue(text.contains("7번"))
        XCTAssertTrue(text.contains("USB 디버깅"))
        XCTAssertTrue(text.contains("보안 설정"))
        XCTAssertTrue(text.contains("무선 디버깅"))
        XCTAssertTrue(text.contains("빠른 설정"))
        XCTAssertTrue(text.contains("Shift+Space"))
        XCTAssertTrue(text.contains("brew install scrcpy android-platform-tools"))
        XCTAssertTrue(SetupGuide.allSections.allSatisfy { !$0.steps.isEmpty })
    }
}

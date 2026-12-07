import XCTest
@testable import MirrorQRCore

/// 키보드 안정화에 쓰는 진단 규칙 — adb 충돌 · scrcpy 경고 · 설정 이전 · 맥 입력기.
final class DiagnosticsTests: XCTestCase {
    // MARK: - 다른 adb 와의 충돌

    func testAdbConflictDetection() {
        let mismatch = AdbConflictDetector.detect(in: """
        adb server version (41) doesn't match this client (39); killing...
        * daemon started successfully
        """)
        XCTAssertTrue(mismatch.isDetected)
        XCTAssertTrue(mismatch.evidence.first?.contains("doesn't match this client") == true)

        XCTAssertTrue(AdbConflictDetector.detect(in: "error: could not install *smartsocket* listener: Address already in use").isDetected)
        XCTAssertTrue(AdbConflictDetector.detect(in: "cannot connect to daemon at tcp:5037").isDetected)
        XCTAssertTrue(AdbConflictDetector.detect(in: "failed to start daemon: error: protocol fault").isDetected)

        XCTAssertFalse(AdbConflictDetector.detect(in: "List of devices attached\nR58M12ABCDE\tdevice").isDetected)
        XCTAssertFalse(AdbConflictDetector.detect(in: "").isDetected)
        XCTAssertEqual(AdbConflict.none.evidence, [])
    }

    func testForeignAdbProcesses() {
        let ps = """
          123 /opt/homebrew/bin/adb -L tcp:5037 fork-server server
          124 /opt/homebrew/bin/adb start-server
          456 /Applications/MirrorQR.app/Contents/Resources/tools/adb -L tcp:5037 fork-server server
          789 /usr/bin/grep adb
          790 /bin/ps -Ao pid=,command=
        """
        let foreign = AdbConflictDetector.foreignProcesses(
            inPS: ps,
            excluding: ["/Applications/MirrorQR.app/Contents/Resources/tools/adb"]
        )
        XCTAssertEqual(foreign.count, 2)
        XCTAssertTrue(foreign.allSatisfy { $0.contains("/opt/homebrew/bin/adb") })

        XCTAssertTrue(AdbConflictDetector.foreignProcesses(
            inPS: ps,
            excluding: ["/opt/homebrew/bin/adb", "/Applications/MirrorQR.app/Contents/Resources/tools/adb"]
        ).isEmpty)
    }

    // MARK: - scrcpy 경고 · 오류

    func testScrcpyHighlights() {
        let output = """
        INFO: scrcpy 5.0.1 <https://github.com/Genymobile/scrcpy>
        WARN: Could not open audio device
        ERROR: Could not find any USB device
        [server] WARN: input injection failed
        DEBUG: ignoring this line
        """
        let entries = ScrcpyLog.highlights(in: output)
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries[0].severity, .warn)
        XCTAssertEqual(entries[1].severity, .error)
        XCTAssertEqual(entries[2].severity, .warn)
        XCTAssertTrue(entries[1].text.hasPrefix("ERROR:"))

        XCTAssertTrue(ScrcpyLog.highlights(in: "INFO: nothing").isEmpty)
        XCTAssertEqual(ScrcpyLog.severity(of: "ERROR: boom"), .error)
        XCTAssertEqual(ScrcpyLog.severity(of: "WARN: hmm"), .warn)
        XCTAssertNil(ScrcpyLog.severity(of: "INFO: fine"))

        // 같은 줄이 두 번 들어와도 한 번만
        let repeated = ScrcpyLog.highlights(in: "WARN: same\nWARN: same\n")
        XCTAssertEqual(repeated.count, 1)

        let many = (1...60).map { ScrcpyLog.Entry(severity: .warn, text: "WARN: \($0)") }
        XCTAssertEqual(ScrcpyLog.trimmed(many, limit: 40).count, 40)
        XCTAssertEqual(ScrcpyLog.trimmed(many, limit: 40).last?.text, "WARN: 60")
    }

    func testScrcpyIconMessagesAreBenign() {
        // scrcpy 는 아이콘을 못 찾으면 ERROR 줄을 남긴다 — 동작과는 무관하다.
        let noise = """
        ERROR: Could not open icon image: /Applications/MirrorQR.app/Contents/Resources/tools/icons/scrcpy.png
        ERROR: Could not load icon
        ERROR: Could not load disconnected icon
        WARN: Could not set window icon: Invalid window
        """
        XCTAssertTrue(ScrcpyLog.highlights(in: noise).isEmpty, "아이콘 메시지는 화면에 뜨지 않는다")
        XCTAssertNil(ScrcpyLog.severity(of: "ERROR: Could not load disconnected icon"))
        XCTAssertTrue(ScrcpyLog.isBenign("ERROR: Could not load disconnected icon"))
        XCTAssertTrue(ScrcpyLog.isBenign("ERROR: Could not open icon image: /tmp/icons/disconnected.png"))

        // 기기·서버 쪽 진짜 오류는 그대로 남는다.
        XCTAssertFalse(ScrcpyLog.isBenign("ERROR: Could not find any USB device"))
        XCTAssertFalse(ScrcpyLog.isBenign("ERROR: Could not listen on port 27183"))
        XCTAssertEqual(ScrcpyLog.severity(of: "ERROR: Could not find any USB device"), .error)
        XCTAssertEqual(ScrcpyLog.highlights(in: noise + "\nERROR: Could not find any USB device\n").count, 1)
    }

    func testScrcpyLogTailReadsOnlyNewBytes() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("mirrorqr-tests-\(UUID().uuidString).log")
        try "INFO: start\nWARN: first\n".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        var tail = ScrcpyLog.Tail()
        XCTAssertTrue(tail.readNew(from: url).contains("WARN: first"))
        XCTAssertEqual(tail.readNew(from: url), "")

        let handle = try FileHandle(forWritingTo: url)
        handle.seekToEndOfFile()
        handle.write(Data("ERROR: later\n".utf8))
        try handle.close()

        let chunk = tail.readNew(from: url)
        XCTAssertTrue(chunk.contains("ERROR: later"))
        XCTAssertFalse(chunk.contains("WARN: first"), "이미 읽은 줄은 다시 오지 않는다")

        tail.reset()
        XCTAssertTrue(tail.readNew(from: url).contains("WARN: first"))
    }

    // MARK: - 설정 이전 (DroidQR → MirrorQR)

    func testSettingsMigrationCopiesLegacyKeys() {
        let suite = "mirrorqr.tests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else {
            return XCTFail("UserDefaults suite 를 만들지 못했습니다")
        }
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.removePersistentDomain(forName: suite)

        defaults.set(true, forKey: "droidqr.alwaysOnTop")
        defaults.set("sdk", forKey: "droidqr.keyboardMode")
        defaults.set("192.168.0.126:45337", forKey: "droidqr.lastDevice")

        let copied = SettingsMigration.migrate(into: defaults, fromLegacySuite: nil)
        XCTAssertTrue(copied.contains("mirrorqr.alwaysOnTop"))
        XCTAssertEqual(defaults.object(forKey: "mirrorqr.alwaysOnTop") as? Bool, true)
        XCTAssertEqual(defaults.string(forKey: "mirrorqr.keyboardMode"), "sdk")
        XCTAssertEqual(defaults.string(forKey: "mirrorqr.lastDevice"), "192.168.0.126:45337")

        // 새 키가 있으면 옛 값으로 덮지 않는다.
        defaults.set(false, forKey: "mirrorqr.alwaysOnTop")
        _ = SettingsMigration.migrate(into: defaults, fromLegacySuite: nil)
        XCTAssertEqual(defaults.object(forKey: "mirrorqr.alwaysOnTop") as? Bool, false)

        // 두 번째 실행에서는 옮길 것이 없다.
        XCTAssertTrue(SettingsMigration.migrate(into: defaults, fromLegacySuite: nil).isEmpty)
    }

    func testSettingsMigrationFromLegacySuite() {
        let oldSuite = "kr.yeonhwa.droidqr.tests.\(UUID().uuidString)"
        let newSuite = "mirrorqr.tests.\(UUID().uuidString)"
        guard let old = UserDefaults(suiteName: oldSuite),
              let current = UserDefaults(suiteName: newSuite) else {
            return XCTFail("UserDefaults suite 를 만들지 못했습니다")
        }
        defer {
            old.removePersistentDomain(forName: oldSuite)
            current.removePersistentDomain(forName: newSuite)
        }
        old.set(true, forKey: "droidqr.hasPairedBefore")
        old.set("xiaomi", forKey: "droidqr.deviceBrand")

        let copied = SettingsMigration.migrate(into: current, fromLegacySuite: oldSuite)
        XCTAssertTrue(copied.contains("mirrorqr.hasPairedBefore"))
        XCTAssertEqual(current.object(forKey: "mirrorqr.hasPairedBefore") as? Bool, true)
        XCTAssertEqual(current.string(forKey: "mirrorqr.deviceBrand"), "xiaomi")
    }

    // MARK: - 맥 → 폰 파일 전송

    func testFileTransferPaths() {
        XCTAssertEqual(FileTransfer.remotePath(for: "photo.jpg"), "/sdcard/Download/photo.jpg")
        XCTAssertEqual(FileTransfer.remotePath(for: "a/b:c.png"), "/sdcard/Download/a_b_c.png")
        XCTAssertEqual(FileTransfer.remotePath(for: ""), "/sdcard/Download/file")
        XCTAssertEqual(FileTransfer.remotePath(for: ".."), "/sdcard/Download/file")

        XCTAssertTrue(FileTransfer.isMedia("clip.MP4"))
        XCTAssertTrue(FileTransfer.isMedia("song.m4a"))
        XCTAssertTrue(FileTransfer.isMedia("picture.heic"))
        XCTAssertFalse(FileTransfer.isMedia("notes.pdf"))
        XCTAssertFalse(FileTransfer.isMedia("archive.zip"))

        XCTAssertEqual(FileTransfer.mediaScanURL(for: "/sdcard/Download/a.png"), "file:///sdcard/Download/a.png")

        XCTAssertEqual(
            FileTransfer.pushArguments(serial: "192.168.0.5:37123", localPath: "/tmp/a b.jpg", remotePath: "/sdcard/Download/a b.jpg"),
            ["-s", "192.168.0.5:37123", "push", "/tmp/a b.jpg", "/sdcard/Download/a b.jpg"]
        )

        let scan = FileTransfer.mediaScanArguments(serial: "R58M12ABCDE", remotePath: "/sdcard/Download/a.png")
        XCTAssertEqual(Array(scan.prefix(4)), ["-s", "R58M12ABCDE", "shell", "am"])
        XCTAssertTrue(scan.contains("android.intent.action.MEDIA_SCANNER_SCAN_FILE"))
        XCTAssertEqual(scan.last, "file:///sdcard/Download/a.png")
    }

    // MARK: - 맥 입력기 (한글 → ABC 자동 전환 · 복원)

    private let korean = InputSourceState(
        id: "com.apple.inputmethod.Korean.2SetKorean",
        name: "두벌식",
        isASCIICapable: false
    )

    func testInputSourceWarning() {
        XCTAssertTrue(InputSourcePolicy.shouldWarn(korean))
        XCTAssertFalse(InputSourcePolicy.shouldWarn(.ascii))
        XCTAssertFalse(InputSourcePolicy.shouldWarn(.unknown))
        XCTAssertTrue(InputSourcePolicy.isKorean(korean))
        XCTAssertTrue(InputSourcePolicy.isKorean(InputSourceState(id: "com.apple.keylayout.2SetKorean", name: "Korean", isASCIICapable: false)))
        XCTAssertFalse(InputSourcePolicy.isKorean(InputSourceState(id: "com.google.inputmethod.Japanese.base", name: "Hiragana", isASCIICapable: false)))
    }

    func testSwapGuardSwitchesAndRestores() {
        var guardState = InputSourceSwapGuard(enabled: true)
        XCTAssertEqual(guardState.mirroringActivated(current: .ascii), .none, "이미 영문이면 바꾸지 않는다")

        guard case .switchToASCII(let restore) = guardState.mirroringActivated(current: korean) else {
            return XCTFail("한글 입력기면 영문으로 바꿔야 한다")
        }
        XCTAssertEqual(restore, korean)
        XCTAssertTrue(guardState.hasSavedSource)

        guard case .restore(let source) = guardState.mirroringDeactivated() else {
            return XCTFail("나갈 때 원래 입력기로 되돌려야 한다")
        }
        XCTAssertEqual(source, korean)
        XCTAssertFalse(guardState.hasSavedSource)
        XCTAssertEqual(guardState.mirroringDeactivated(), .none, "두 번 복원하지 않는다")
    }

    func testSwapGuardRespectsDisabledToggle() {
        var off = InputSourceSwapGuard(enabled: false)
        XCTAssertEqual(off.mirroringActivated(current: korean), .none)
        XCTAssertFalse(off.hasSavedSource)
        XCTAssertEqual(off.mirroringDeactivated(), .none)

        var on = InputSourceSwapGuard(enabled: true)
        guard case .switchToASCII = on.mirroringActivated(current: korean) else {
            return XCTFail("켜져 있으면 바꿔야 한다")
        }
        // 도중에 설정을 끄면 곧바로 되돌린다.
        guard case .restore(let source) = on.setEnabled(false) else {
            return XCTFail("토글을 끄면 복원해야 한다")
        }
        XCTAssertEqual(source, korean)
        XCTAssertFalse(on.hasSavedSource)
    }

    func testSwapGuardAfterFailureShowsBannerOnly() {
        var guardState = InputSourceSwapGuard(enabled: true)
        _ = guardState.mirroringActivated(current: korean)
        guardState.switchFailed()
        XCTAssertFalse(guardState.hasSavedSource)
        XCTAssertEqual(guardState.mirroringDeactivated(), .none, "실패했으면 복원할 것도 없다")
        // 실패해도 설정은 켜져 있어 배너로 안내한다.
        XCTAssertTrue(guardState.enabled)
    }

    func testSwapGuardReactivatesAfterManualChange() {
        var guardState = InputSourceSwapGuard(enabled: true)
        _ = guardState.mirroringActivated(current: korean)
        // 사용자가 미러링 창에서 다시 한글로 바꾸고 앱으로 돌아왔다가, 다시 미러링 창을 눌렀다.
        _ = guardState.mirroringDeactivated()
        guard case .switchToASCII(let restore) = guardState.mirroringActivated(current: korean) else {
            return XCTFail("다시 영문으로 바꿔야 한다")
        }
        XCTAssertEqual(restore, korean)
    }

    func testAppLanguageDetection() {
        XCTAssertEqual(AppLanguage.detect(preferred: ["ko-KR", "en-US"]), .ko)
        XCTAssertEqual(AppLanguage.detect(preferred: ["ko"]), .ko)
        XCTAssertEqual(AppLanguage.detect(preferred: ["en-US", "ko-KR"]), .en)
        XCTAssertEqual(AppLanguage.detect(preferred: ["ja-JP"]), .en)
        XCTAssertEqual(AppLanguage.detect(preferred: []), .en)
    }
}

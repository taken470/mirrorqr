import XCTest
@testable import MirrorQRCore

/// v1.2.7 — `adb pair` 재시도 판단 · Bonjour 0.4초 지연/중복 방지 · adb 재시작 순서.
final class PairingRecoveryTests: XCTestCase {
    // MARK: - 실기에서 나온 문구

    /// v1.2.6 실기: 직접 입력(`adb pair 192.168.0.180:33053 904588`)까지 0초 만에 실패했다.
    static let liveFailure =
        "error: protocol fault (couldn't read status message): Undefined error: 0"

    func testLiveProtocolFaultParsesAsProtocolFault() {
        let result = PairingResult.parse(exitCode: 1, output: Self.liveFailure)
        XCTAssertEqual(result, .protocolFault(detail: Self.liveFailure))
        XCTAssertFalse(result.isSuccess)
    }

    func testProtocolFaultHeadlineAndGuidanceMentionAdbRestart() {
        let result = PairingResult.parse(exitCode: 1, output: Self.liveFailure)
        L10n.setLanguage(.ko)
        XCTAssertTrue(result.guidance.contains("adb 재시작"), result.guidance)
        XCTAssertTrue(result.guidance.contains("USB"), result.guidance)
        L10n.setLanguage(.en)
        XCTAssertTrue(result.guidance.contains("Restart adb"), result.guidance)
        XCTAssertTrue(result.guidance.contains("USB"), result.guidance)
        L10n.setLanguage(.ko)
    }

    /// 일부 adb 빌드는 `protocol fault` 없이 뒷부분만 낸다 — 둘 다 같은 오류로 본다.
    func testStatusMessageFailureParsesAsProtocolFault() {
        XCTAssertEqual(
            PairingResult.parse(exitCode: 1, output: "error: couldn't read status message"),
            .protocolFault(detail: "error: couldn't read status message")
        )
        XCTAssertEqual(
            PairingResult.parse(exitCode: 1, output: "Undefined error: 0"),
            .protocolFault(detail: "Undefined error: 0")
        )
    }

    // MARK: - 재시도 판단

    func testTransientMarkerDetection() {
        XCTAssertTrue(PairingRecovery.looksTransient("error: protocol fault (couldn't read status message): Undefined error: 0"))
        XCTAssertTrue(PairingRecovery.looksTransient("PROTOCOL FAULT"))
        XCTAssertFalse(PairingRecovery.looksTransient("failed to connect to '192.168.0.180:33053': Connection refused"))
        XCTAssertFalse(PairingRecovery.looksTransient(""))
    }

    /// adb 빌드·복사 경로에 따라 따옴표가 굽은것(`’`)으로 바뀔 수 있다 — 같은 오류로 본다.
    func testCurlyApostropheVariant() {
        let text = "error: protocol fault (couldn’t read status message): Undefined error: 0"
        XCTAssertTrue(PairingRecovery.looksTransient(text))
        XCTAssertEqual(PairingResult.parse(exitCode: 1, output: text), .protocolFault(detail: text))
        XCTAssertTrue(PairingRecovery.shouldRestartServer(after: .protocolFault(detail: text)))
    }

    func testRetriesProtocolFault() {
        let result = PairingResult.parse(exitCode: 1, output: Self.liveFailure)
        XCTAssertTrue(PairingRecovery.shouldRestartServer(after: result))
    }

    func testRetriesUnknownStatusMessageFailure() {
        XCTAssertTrue(
            PairingRecovery.shouldRestartServer(after: .unknown(detail: "couldn't read status message"))
        )
    }

    /// 폰이 원인인 오류는 adb 를 다시 띄워도 달라지지 않는다 — 재시도하지 않는다.
    func testDoesNotRetryPhoneSideFailures() {
        XCTAssertFalse(PairingRecovery.shouldRestartServer(after: .wrongPassword))
        XCTAssertFalse(
            PairingRecovery.shouldRestartServer(
                after: .unreachable(detail: "failed to connect: Connection refused")
            )
        )
        XCTAssertFalse(
            PairingRecovery.shouldRestartServer(after: .protocolFault(detail: "Connection reset by peer"))
        )
        XCTAssertFalse(
            PairingRecovery.shouldRestartServer(after: .success(Endpoint(host: "192.168.0.42", port: 37123)))
        )
        XCTAssertFalse(PairingRecovery.shouldRestartServer(after: .unknown(detail: "no output")))
    }

    // MARK: - adb 재시작 순서

    func testRestartOrderAndWait() {
        XCTAssertEqual(AdbRestart.kill, "kill-server")
        XCTAssertEqual(AdbRestart.start, "start-server")
        XCTAssertEqual(AdbRestart.delay, 0.5, accuracy: 0.0001)
    }

    func testRestartLogLines() {
        XCTAssertEqual(
            AdbRestart.logLine(step: AdbRestart.kill, output: ""),
            "adb kill-server"
        )
        XCTAssertEqual(
            AdbRestart.logLine(step: AdbRestart.start, output: "* daemon started successfully\nsecond line"),
            "adb start-server — * daemon started successfully"
        )
    }

    // MARK: - Bonjour 0.4초 지연 · 중복 방지

    func testDebounceDelayIsFourHundredMilliseconds() {
        XCTAssertEqual(PairingDebounce.delay, 0.4, accuracy: 0.0001)
    }

    func testSameEndpointIsScheduledOnce() {
        var debounce = PairingDebounce()
        let endpoint = Endpoint(host: "192.168.0.42", port: 37123)
        XCTAssertTrue(debounce.offer(endpoint), "처음 들린 주소는 예약한다")
        XCTAssertFalse(debounce.offer(endpoint), "같은 주소가 또 들려도 다시 걸지 않는다")
        XCTAssertTrue(debounce.isPending)
        XCTAssertTrue(debounce.fire(), "예약한 타이머는 한 번만 울린다")
        XCTAssertFalse(debounce.fire(), "이미 울린 예약은 두 번 울리지 않는다")
        XCTAssertFalse(debounce.isPending)
    }

    func testDifferentEndpointReplacesPendingSchedule() {
        var debounce = PairingDebounce()
        let first = Endpoint(host: "192.168.0.42", port: 37123)
        let second = Endpoint(host: "192.168.0.42", port: 37125)
        XCTAssertTrue(debounce.offer(first))
        XCTAssertTrue(debounce.offer(second), "폰이 새 포트를 알려 오면 예약을 바꾼다")
        XCTAssertTrue(debounce.fire())
        XCTAssertFalse(debounce.isPending)
    }

    func testClearDropsPendingSchedule() {
        var debounce = PairingDebounce()
        XCTAssertTrue(debounce.offer(Endpoint(host: "192.168.0.42", port: 37123)))
        debounce.clear()
        XCTAssertFalse(debounce.isPending)
        XCTAssertFalse(debounce.fire(), "취소(새 QR·중단) 뒤에는 페어링을 걸지 않는다")
    }
}

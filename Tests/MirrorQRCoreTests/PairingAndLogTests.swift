import XCTest
@testable import MirrorQRCore

final class PairingAndLogTests: XCTestCase {
    // MARK: - QR 서비스 이름 맞추기

    func testPairingServiceMatchesExactName() {
        XCTAssertTrue(PairingServiceMatch.matches("MirrorQR-4821", expected: "MirrorQR-4821"))
    }

    func testPairingServiceIgnoresCaseTrailingDotAndLocalDomain() {
        XCTAssertTrue(PairingServiceMatch.matches("mirrorqr-4821", expected: "MirrorQR-4821"))
        XCTAssertTrue(PairingServiceMatch.matches("MirrorQR-4821.", expected: "MirrorQR-4821"))
        XCTAssertTrue(PairingServiceMatch.matches("MirrorQR-4821.local.", expected: "MirrorQR-4821"))
        XCTAssertTrue(PairingServiceMatch.matches(" MirrorQR-4821 ", expected: "MirrorQR-4821"))
    }

    func testPairingServiceAcceptsOnlyPunctuationSuffix() {
        // 이름 뒤에 꼬리표가 붙은 경우는 같은 서비스로 본다.
        XCTAssertTrue(PairingServiceMatch.matches("MirrorQR-4821 (2)", expected: "MirrorQR-4821"))
        // 글자·숫자가 이어지면 다른 이름이다.
        XCTAssertFalse(PairingServiceMatch.matches("MirrorQR-48211", expected: "MirrorQR-4821"))
        XCTAssertFalse(PairingServiceMatch.matches("MirrorQR-4821adb", expected: "MirrorQR-4821"))
    }

    func testPairingServiceRejectsOtherPairingSessions() {
        // 페어링 코드로 연 세션 · 다른 앱 · 예전 QR · 예전 MirrorQR 번호
        XCTAssertFalse(PairingServiceMatch.matches("adb-R58M12ABCDE", expected: "MirrorQR-4821"))
        XCTAssertFalse(PairingServiceMatch.matches("studio-4821", expected: "MirrorQR-4821"))
        XCTAssertFalse(PairingServiceMatch.matches("MirrorQR-0000", expected: "MirrorQR-4821"))
        XCTAssertFalse(PairingServiceMatch.matches("", expected: "MirrorQR-4821"))
        XCTAssertFalse(PairingServiceMatch.matches("MirrorQR-4821", expected: ""))
    }

    func testIgnoredNoticeOnlyForOtherServices() {
        XCTAssertNil(PairingServiceMatch.ignoredNotice(name: "MirrorQR-4821", expected: "MirrorQR-4821"))
        let notice = PairingServiceMatch.ignoredNotice(name: "adb-R58M12ABCDE", expected: "MirrorQR-4821")
        XCTAssertNotNil(notice)
        XCTAssertTrue(notice?.contains("adb-R58M12ABCDE") == true)
        XCTAssertTrue(notice?.contains("MirrorQR-4821") == true)
    }

    // MARK: - adb start-server 기록

    func testStartServerFirstLine() {
        XCTAssertEqual(AdbServerNote.firstLine(of: ""), "")
        XCTAssertEqual(AdbServerNote.firstLine(of: "  \n"), "")
        XCTAssertEqual(
            AdbServerNote.firstLine(of: "* daemon not running; starting now at tcp:5037\n* daemon started successfully\n"),
            "* daemon not running; starting now at tcp:5037"
        )
        XCTAssertEqual(AdbServerNote.firstLine(of: "\r\nerror: could not connect\r\n"), "error: could not connect")
    }

    func testBackgroundCheckDoesNotRecordCleanEmptyOutput() {
        // adb 가 이미 돌고 있으면 출력이 없다 — 15초마다 빈 줄을 남기지 않는다.
        XCTAssertFalse(AdbServerNote.shouldRecord(output: "", conflict: .none, explicit: false))
        XCTAssertFalse(AdbServerNote.shouldRecord(output: "  \n", conflict: .none, explicit: false))
    }

    func testBackgroundCheckRecordsRealOutput() {
        let output = "* daemon not running; starting now at tcp:5037"
        XCTAssertTrue(AdbServerNote.shouldRecord(output: output, conflict: .none, explicit: false))
    }

    func testConflictIsAlwaysRecorded() {
        let conflict = AdbConflict(evidence: ["adb server version (41) doesn't match this client (39)"])
        XCTAssertTrue(AdbServerNote.shouldRecord(output: "", conflict: conflict, explicit: false))
    }

    func testExplicitCheckIsAlwaysRecorded() {
        XCTAssertTrue(AdbServerNote.shouldRecord(output: "", conflict: .none, explicit: true))
    }

    // MARK: - 최근 기록 복사 (최신이 맨 위)

    func testLogExportPutsNewestLineFirst() {
        let lines = [
            "10:00:01  adb start-server — ",
            "10:00:02  adb pair 192.168.0.42:37123 — wrong password",
            "10:00:03  다른 페어링 서비스는 건너뜁니다"
        ]
        let text = LogExport.newestFirst(lines)
        XCTAssertEqual(
            text,
            "10:00:03  다른 페어링 서비스는 건너뜁니다\n" +
            "10:00:02  adb pair 192.168.0.42:37123 — wrong password\n" +
            "10:00:01  adb start-server — "
        )
        XCTAssertEqual(text.split(separator: "\n").first, Substring(lines[2]))
    }

    func testLogExportEmpty() {
        XCTAssertEqual(LogExport.newestFirst([]), "")
        XCTAssertEqual(LogExport.newestFirst(["only"]), "only")
    }
}

import XCTest
@testable import MirrorQRCore

/// v1.2.5 — 드롭존 진행률 · 사이드바 순서 · 두 언어 안내 문구
final class TransferAndSectionsTests: XCTestCase {
    override func setUp() {
        super.setUp()
        L10n.setLanguage(.ko)
    }

    func testByteText() {
        XCTAssertEqual(FileTransfer.byteText(0), "0 B")
        XCTAssertEqual(FileTransfer.byteText(512), "512 B")
        XCTAssertEqual(FileTransfer.byteText(999), "999 B")
        XCTAssertEqual(FileTransfer.byteText(1024), "1.0 KB")
        XCTAssertEqual(FileTransfer.byteText(1536), "1.5 KB")
        XCTAssertEqual(FileTransfer.byteText(1024 * 1024), "1.0 MB")
        XCTAssertEqual(FileTransfer.byteText(12_582_912), "12.0 MB")
        XCTAssertEqual(FileTransfer.byteText(120 * 1024 * 1024), "120 MB")
        XCTAssertEqual(FileTransfer.byteText(1_073_741_824), "1.0 GB")
        // 음수·0 은 0 B 로 (파일 크기를 읽지 못한 경우)
        XCTAssertEqual(FileTransfer.byteText(-1), "0 B")
    }

    func testTransferProgress() {
        var progress = TransferProgress.make(files: [
            (name: "IMG_0001.jpg", byteSize: 2_048),
            (name: "clip.mp4", byteSize: 1_048_576)
        ])
        XCTAssertEqual(progress.total, 2)
        XCTAssertEqual(progress.totalByteText, "1.0 MB")
        XCTAssertEqual(progress.destination, "/sdcard/Download")
        XCTAssertEqual(progress.fraction, 0)
        XCTAssertFalse(progress.isActive)
        XCTAssertFalse(progress.isFinished)
        XCTAssertEqual(progress.items.first?.name, "IMG_0001.jpg")
        XCTAssertEqual(progress.items.first?.byteText, "2.0 KB")

        progress.markSending(0)
        XCTAssertTrue(progress.isActive)
        XCTAssertEqual(progress.currentNumber, 1)
        XCTAssertEqual(progress.counterText, "1 / 2")
        XCTAssertEqual(progress.currentItem?.name, "IMG_0001.jpg")

        progress.markSent(0)
        XCTAssertEqual(progress.sentCount, 1)
        XCTAssertEqual(progress.fraction, 0.5, accuracy: 0.0001)
        XCTAssertEqual(progress.sentBytes, 2_048)
        XCTAssertFalse(progress.isFinished)

        progress.markSending(1)
        progress.markFailed(1)
        XCTAssertTrue(progress.isFinished)
        XCTAssertFalse(progress.isAllSent)
        XCTAssertEqual(progress.failedCount, 1)
        XCTAssertEqual(progress.fraction, 1, accuracy: 0.0001)
        XCTAssertFalse(progress.summary.isEmpty)

        // 모두 성공
        var ok = TransferProgress.make(files: [(name: "a.png", byteSize: 10)])
        ok.markSending(0)
        ok.markSent(0)
        XCTAssertTrue(ok.isAllSent)
        XCTAssertEqual(ok.counterText, "1 / 1")

        // 범위를 벗어난 손번은 무시한다
        var edge = TransferProgress.make(files: [])
        edge.markSent(3)
        XCTAssertEqual(edge.total, 0)
        XCTAssertEqual(edge.fraction, 0)
        XCTAssertFalse(edge.isFinished)
    }

    func testSectionOrder() {
        XCTAssertEqual(AppSection.order(hasDeviceHistory: false), [.guide, .pairing, .connect])
        XCTAssertEqual(AppSection.order(hasDeviceHistory: true), [.connect, .pairing, .guide])

        XCTAssertEqual(AppSection.guide.step(hasDeviceHistory: false), 1)
        XCTAssertEqual(AppSection.pairing.step(hasDeviceHistory: false), 2)
        XCTAssertEqual(AppSection.connect.step(hasDeviceHistory: false), 3)

        XCTAssertEqual(AppSection.connect.step(hasDeviceHistory: true), 1)
        XCTAssertEqual(AppSection.pairing.step(hasDeviceHistory: true), 2)
        XCTAssertEqual(AppSection.guide.step(hasDeviceHistory: true), 3)

        XCTAssertEqual(Set(AppSection.order(hasDeviceHistory: true)), Set(AppSection.allCases))
    }

    func testGuidanceTexts() {
        // 두 언어 모두 핵심 낱말이 들어 있어야 한다 (초보자가 가장 많이 틀리는 지점).
        XCTAssertTrue(Guidance.qrScanKorean.contains("개발자 옵션"))
        XCTAssertTrue(Guidance.qrScanKorean.contains("무선 디버깅"))
        XCTAssertTrue(Guidance.qrScanKorean.contains("QR 코드로 기기 페어링"))
        XCTAssertTrue(Guidance.qrScanEnglish.contains("Developer options"))
        XCTAssertTrue(Guidance.qrScanEnglish.contains("Wireless debugging"))
        XCTAssertTrue(Guidance.qrScanEnglish.contains("Pair device with QR code"))
        XCTAssertTrue(Guidance.qrScanEnglish.contains("Do NOT use the normal Camera app"))

        L10n.setLanguage(.ko)
        XCTAssertEqual(Guidance.qrScanPrimary, Guidance.qrScanKorean)
        XCTAssertEqual(Guidance.qrScanSecondary, Guidance.qrScanEnglish)

        L10n.setLanguage(.en)
        XCTAssertEqual(Guidance.qrScanPrimary, Guidance.qrScanEnglish)
        XCTAssertEqual(Guidance.qrScanSecondary, Guidance.qrScanKorean)

        // 화면 끄고 미러링 — 전원 버튼·단축키·무선 제약 (언어별)
        L10n.setLanguage(.ko)
        XCTAssertTrue(Guidance.screenOffPowerButton.contains("전원 버튼"))
        XCTAssertTrue(Guidance.screenOffWireless.contains("무선"))
        XCTAssertTrue(Guidance.screenOffShortcut.contains("Option"))

        L10n.setLanguage(.en)
        XCTAssertTrue(Guidance.screenOffPowerButton.contains("power button"))
        XCTAssertTrue(Guidance.screenOffWireless.contains("Wi-Fi"))
        XCTAssertTrue(Guidance.screenOffWireless.contains("stay awake"))
        XCTAssertTrue(Guidance.screenOffShortcut.contains("Option"))
    }
}

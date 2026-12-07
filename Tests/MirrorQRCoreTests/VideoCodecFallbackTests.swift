import XCTest
@testable import MirrorQRCore

/// H.265 를 못 만드는 기기·맥에서 H.264 로 자동 전환하는 판단 로직.
final class VideoCodecFallbackTests: XCTestCase {
    func testFallsBackWhenHEVCEncoderMissing() {
        let log = """
        [server] INFO: Device: samsung SM-G973N (Android 12)
        [server] ERROR: Could not create default video encoder for h265
        [server] INFO: Available video encoders:
         --video/avc (h264)
        """
        XCTAssertTrue(VideoCodecFallback.shouldFallBack(toH264: log))
    }

    func testFallsBackWhenNamedHEVCEncoderMissing() {
        let log = "[server] ERROR: Video encoder 'c2.qti.hevc.encoder' for h265 not found"
        XCTAssertTrue(VideoCodecFallback.shouldFallBack(toH264: log))
    }

    func testFallsBackWhenMACDecoderMissing() {
        XCTAssertTrue(VideoCodecFallback.shouldFallBack(toH264: "ERROR: Decoder 'h265': no decoder for h265"))
        XCTAssertTrue(VideoCodecFallback.shouldFallBack(toH264: "ERROR: Decoder 'h265': could not open codec"))
    }

    func testDoesNotFallBackOnNormalRun() {
        let log = """
        INFO: Renderer: opengl
        INFO: OpenGL version: 4.1 ATI-4.8.9
        INFO: Trilinear filtering enabled
        [server] INFO: Using video encoder: 'c2.qti.hevc.encoder'
        """
        XCTAssertFalse(VideoCodecFallback.shouldFallBack(toH264: log))
    }

    func testDoesNotFallBackForH264FailureOrEmptyLog() {
        XCTAssertFalse(VideoCodecFallback.shouldFallBack(toH264: ""))
        XCTAssertFalse(
            VideoCodecFallback.shouldFallBack(
                toH264: "[server] ERROR: Could not create default video encoder for h264"
            )
        )
        XCTAssertFalse(
            VideoCodecFallback.shouldFallBack(
                toH264: "ERROR: Could not connect to 192.168.0.5:45337"
            )
        )
    }

    func testNoticeMentionsTheCodec() {
        L10n.setLanguage(.ko)
        XCTAssertTrue(VideoCodecFallback.notice(codec: .h265).contains("H.265"))
        L10n.setLanguage(.en)
        XCTAssertTrue(VideoCodecFallback.notice(codec: .h265).contains("H.265"))
    }
}

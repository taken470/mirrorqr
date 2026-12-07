import XCTest
@testable import MirrorQRCore

final class QRPayloadTests: XCTestCase {
    func testPayloadFormat() {
        let payload = QRPayload.make(serviceName: "MirrorQR-4821", password: "k7mq3f9tz2")
        XCTAssertEqual(payload, "WIFI:T:ADB;S:MirrorQR-4821;P:k7mq3f9tz2;;")
        XCTAssertTrue(QRPayload.isWellFormed(payload))
    }

    func testEscaping() {
        XCTAssertEqual(QRPayload.escape("a;b"), "a\\;b")
        XCTAssertEqual(QRPayload.escape("a,b:c\\d"), "a\\,b\\:c\\\\d")
        XCTAssertEqual(QRPayload.escape("plain"), "plain")
    }

    func testCredentialsShape() {
        let credentials = QRPayload.credentials()
        XCTAssertTrue(credentials.serviceName.hasPrefix("MirrorQR-"))
        XCTAssertEqual(credentials.serviceName.count, "MirrorQR-".count + 4)
        XCTAssertEqual(credentials.serviceName.count, 13)
        XCTAssertEqual(credentials.password.count, 10)
        XCTAssertFalse(credentials.password.contains(";"))
        XCTAssertTrue(QRPayload.isWellFormed(QRPayload.make(credentials)))
    }

    func testDeterministicGeneratorProducesVariedNames() {
        var generator = SeededGenerator(seed: 42)
        let first = QRPayload.credentials(using: &generator)
        let second = QRPayload.credentials(using: &generator)
        XCTAssertNotEqual(first.serviceName, second.serviceName)
        XCTAssertNotEqual(first.password, second.password)
    }
}

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

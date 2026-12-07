import XCTest
@testable import MirrorQRCore

final class ParsingTests: XCTestCase {
    func testAdbDevicesParsing() {
        let output = """
        * daemon not running; starting now at tcp:5037
        * daemon started successfully
        List of devices attached
        R58M12ABCDE            device usb:1-1 product:beyond1q model:SM_G973N device:beyond1 transport_id:1
        192.168.0.42:37123     device product:shiba model:Pixel_8 device:shiba transport_id:2
        192.168.0.9:40001      unauthorized usb:2-1 transport_id:3
        """
        let devices = AdbDevicesParser.parse(output)
        XCTAssertEqual(devices.count, 3)
        XCTAssertEqual(devices[0].model, "SM_G973N")
        XCTAssertEqual(devices[0].displayName, "SM G973N")
        XCTAssertFalse(devices[0].isWireless)
        XCTAssertTrue(devices[1].isWireless)
        XCTAssertEqual(devices[1].endpoint?.text, "192.168.0.42:37123")
        XCTAssertTrue(devices[2].isUnauthorized)
        XCTAssertFalse(devices[2].isUsable)
    }

    func testAdbDevicesIgnoresNoise() {
        let output = """
        adb server version (41) doesn't match this client (39)
        List of devices attached
        emulator-5554	offline
        """
        let devices = AdbDevicesParser.parse(output)
        XCTAssertEqual(devices.count, 1)
        XCTAssertEqual(devices[0].id, "emulator-5554")
        XCTAssertEqual(devices[0].state, "offline")
    }

    func testMdnsParsing() {
        let output = """
        List of discovered mdns services
        adb-R58M12ABCDE	_adb-tls-pairing._tcp	192.168.0.42:37123
        adb-R58M12ABCDE	_adb-tls-connect._tcp.	192.168.0.42:42117
        MirrorQR-4821	_adb-tls-pairing._tcp.local.	192.168.0.42:37345
        """
        let services = MdnsServiceParser.parse(output)
        XCTAssertEqual(services.count, 3)
        XCTAssertTrue(services[0].isPairing)
        XCTAssertTrue(services[1].isConnect)
        XCTAssertEqual(services[1].type, "_adb-tls-connect._tcp")
        XCTAssertEqual(services[2].name, "MirrorQR-4821")
        XCTAssertEqual(services[2].endpoint.port, 37345)
    }

    func testPairingResultParsing() {
        let success = PairingResult.parse(
            exitCode: 0,
            output: "Successfully paired to 192.168.0.42:37123 [guid=adb-R58M12ABCDE]"
        )
        guard case .success(let endpoint) = success else {
            return XCTFail("success 로 파싱되지 않음: \(success)")
        }
        XCTAssertEqual(endpoint.text, "192.168.0.42:37123")

        XCTAssertEqual(
            PairingResult.parse(exitCode: 1, output: "Failed: Wrong password or connection was dropped."),
            .wrongPassword
        )
        guard case .unreachable = PairingResult.parse(
            exitCode: 1,
            output: "failed to connect to '192.168.0.42:37123': Connection refused"
        ) else {
            return XCTFail("unreachable 로 파싱되지 않음")
        }
        guard case .protocolFault = PairingResult.parse(
            exitCode: 1,
            output: "error: protocol fault (couldn't read status): Connection reset by peer"
        ) else {
            return XCTFail("protocolFault 로 파싱되지 않음")
        }
    }

    func testEndpointParsing() {
        XCTAssertEqual(Endpoint.parse("192.168.0.5:37123")?.host, "192.168.0.5")
        XCTAssertEqual(Endpoint.parse("192.168.0.5:37123")?.port, 37123)
        XCTAssertEqual(Endpoint.parse("[fe80::1]:37125")?.text, "[fe80::1]:37125")
        XCTAssertNil(Endpoint.parse("fe80::1:37125"))
        XCTAssertNil(Endpoint.parse("no-port"))
        XCTAssertNil(Endpoint.parse("192.168.0.5:abc"))
        XCTAssertTrue(Endpoint(host: "10.0.0.2", port: 1).isIPv4)
    }
}

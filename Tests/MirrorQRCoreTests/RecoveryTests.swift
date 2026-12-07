import XCTest
@testable import MirrorQRCore

/// 무선 포트가 바뀌며 남은 offline 기기를 정리하고 새 포트로 다시 붙는 규칙.
final class RecoveryTests: XCTestCase {
    private let staleOutput = """
    List of devices attached
    192.168.0.126:34887    offline product:duchamp model:2311DRK48G transport_id:3
    R58M12ABCDE            device usb:1-1 product:beyond1q model:SM_G973N transport_id:1
    """

    private let servicesOutput = """
    List of discovered mdns services
    adb-R58M12ABCDE\t_adb-tls-connect._tcp\t192.168.0.126:45337
    """

    func testStaleWirelessDetection() {
        let devices = AdbDevicesParser.parse(staleOutput)
        XCTAssertEqual(DeviceRecovery.staleWirelessSerials(in: devices), ["192.168.0.126:34887"])

        // USB 로 꽂힌 offline 은 건드리지 않는다.
        let usbOffline = AdbDevicesParser.parse("""
        List of devices attached
        R58M12ABCDE    offline usb:1-1
        """)
        XCTAssertEqual(DeviceRecovery.staleWirelessSerials(in: usbOffline), [])
    }

    func testConnectTargetsSkipLiveDevices() {
        let devices = AdbDevicesParser.parse(staleOutput)
        let services = MdnsServiceParser.parse(servicesOutput)
        XCTAssertEqual(DeviceRecovery.connectTargets(devices: devices, services: services).map(\.text), ["192.168.0.126:45337"])

        let alreadyLive = AdbDevicesParser.parse("""
        List of devices attached
        192.168.0.126:45337    device product:duchamp model:2311DRK48G transport_id:2
        """)
        XCTAssertTrue(DeviceRecovery.connectTargets(devices: alreadyLive, services: services).isEmpty)
    }

    func testPlanCombinesBothActions() {
        let devices = AdbDevicesParser.parse(staleOutput)
        let services = MdnsServiceParser.parse(servicesOutput)
        let plan = DeviceRecovery.plan(devices: devices, services: services)
        XCTAssertEqual(plan.staleSerials, ["192.168.0.126:34887"])
        XCTAssertEqual(plan.connectTargets.map(\.text), ["192.168.0.126:45337"])
        XCTAssertTrue(plan.needsAction)

        let quiet = DeviceRecovery.plan(devices: [], services: [])
        XCTAssertFalse(quiet.needsAction)
    }

    func testReplacementForChangedPort() {
        let services = MdnsServiceParser.parse(servicesOutput)
        XCTAssertEqual(
            DeviceRecovery.replacement(for: "192.168.0.126:34887", services: services)?.text,
            "192.168.0.126:45337"
        )
        XCTAssertNil(DeviceRecovery.replacement(for: "R58M12ABCDE", services: services))
        XCTAssertNil(DeviceRecovery.replacement(for: "192.168.0.9:40001", services: services))
    }

    func testBestDevicePreference() {
        let devices = AdbDevicesParser.parse(staleOutput)
        // 마지막에 쓰던 무선 기기가 끊겼으면 붙어 있는 다른 기기를 고른다.
        XCTAssertEqual(DeviceRecovery.bestDevice(in: devices, preferredSerial: "192.168.0.126:34887")?.id, "R58M12ABCDE")

        // 같은 IP의 새 포트가 있으면 그것을 고른다.
        let mixed = AdbDevicesParser.parse("""
        List of devices attached
        R58M12ABCDE            device usb:1-1
        192.168.0.126:45337    device product:duchamp
        """)
        XCTAssertEqual(DeviceRecovery.bestDevice(in: mixed, preferredSerial: "192.168.0.126:34887")?.id, "192.168.0.126:45337")

        XCTAssertNil(DeviceRecovery.bestDevice(in: devices.filter { !$0.isUsable }, preferredSerial: nil))
    }

    func testBrandGuess() {
        XCTAssertEqual(DeviceBrand.guess(model: "SM_G973N"), .samsung)
        XCTAssertEqual(DeviceBrand.guess(model: "SM_S928N"), .samsung)
        XCTAssertEqual(DeviceBrand.guess(model: "2311DRK48G"), .xiaomi)
        XCTAssertEqual(DeviceBrand.guess(model: "POCO_X6_Pro"), .xiaomi)
        XCTAssertEqual(DeviceBrand.guess(model: "Redmi Note 12"), .xiaomi)
        XCTAssertEqual(DeviceBrand.guess(model: "Pixel_8"), .other)
        XCTAssertEqual(DeviceBrand.guess(model: nil), .other)
        XCTAssertEqual(DeviceBrand.guess(model: ""), .other)
    }
}

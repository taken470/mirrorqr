import AppKit
import Foundation
import SwiftUI
import DroidQRCore

/// 앱 안에서 핵심 로직과 화면 렌더링을 스스로 점검한다 (`--selftest`).
@MainActor
enum SelfTest {
    static func run() -> Int32 {
        var failures: [String] = []

        func check(_ condition: Bool, _ label: String) {
            if condition {
                print("PASS \(label)")
            } else {
                failures.append(label)
                print("FAIL \(label)")
            }
        }

        // QR 페이로드
        let payload = QRPayload.make(serviceName: "DroidQR-4821", password: "k7mq3f9tz2")
        check(payload == "WIFI:T:ADB;S:DroidQR-4821;P:k7mq3f9tz2;;", "QR 페이로드 형식")
        check(QRPayload.make(serviceName: "a;b", password: "c:d") == "WIFI:T:ADB;S:a\\;b;P:c\\:d;;", "QR 이스케이프")
        check(QRPayload.isWellFormed(payload), "QR 페이로드 검사")
        let credentials = QRPayload.credentials()
        check(credentials.serviceName.hasPrefix("DroidQR-"), "서비스 이름 접두사")
        check(credentials.serviceName.count == "DroidQR-".count + 4, "서비스 이름 자릿수")
        check(credentials.password.count == 10, "비밀번호 길이")

        // 안내문 번호
        check(SetupGuide.circled(1) == "①", "번호 ①")
        check(SetupGuide.circled(10) == "⑩", "번호 ⑩")
        check(SetupGuide.circled(20) == "⑳", "번호 ⑳")
        check(SetupGuide.isNumberingContinuous(SetupGuide.allSections), "안내문 번호 연속")
        check(SetupGuide.stepCount == 14, "안내문 단계 수 14")
        let guideText = SetupGuide.allSections.flatMap { section in
            section.steps.map { "\($0.title) \($0.detail) \($0.path ?? "")" }
        }.joined(separator: " ")
        check(guideText.contains("보안 설정"), "안내문에 USB 디버깅(보안 설정)")
        check(guideText.contains("빠른 설정"), "안내문에 빠른 설정 타일")
        check(guideText.contains("Shift+Space"), "안내문에 한/영 단축키")

        // scrcpy 옵션
        let options = ScrcpyOptions(turnScreenOff: true, alwaysOnTop: true, stayAwake: true)
        let arguments = options.arguments(serial: "192.168.0.42:37123")
        check(arguments == ["--keyboard=uhid", "--turn-screen-off", "--always-on-top", "--stay-awake", "--serial=192.168.0.42:37123"], "scrcpy 인자 조합")
        check(options.commandLine(executable: "/opt/homebrew/bin/scrcpy").contains("--keyboard=uhid"), "scrcpy 명령 미리보기")

        // adb 출력 파싱
        let devicesOutput = """
        List of devices attached
        R58M12ABCDE            device usb:1-1 product:beyond1q model:SM_G973N device:beyond1 transport_id:1
        192.168.0.42:37123     device product:shiba model:Pixel_8 device:shiba transport_id:2
        """
        let devices = AdbDevicesParser.parse(devicesOutput)
        check(devices.count == 2, "adb devices 파싱")
        check(devices.first?.displayName == "SM G973N", "기기 이름 표시")
        check(devices.last?.isWireless == true, "무선 기기 구분")

        let mdnsOutput = """
        List of discovered mdns services
        adb-R58M12ABCDE	_adb-tls-pairing._tcp	192.168.0.42:37123
        adb-R58M12ABCDE	_adb-tls-connect._tcp	192.168.0.42:42117
        """
        let services = MdnsServiceParser.parse(mdnsOutput)
        check(services.count == 2, "adb mdns 파싱")
        check(services.first?.isPairing == true, "페어링 서비스 구분")
        check(services.first?.endpoint.text == "192.168.0.42:37123", "mDNS 주소")

        let paired = PairingResult.parse(exitCode: 0, output: "Successfully paired to 192.168.0.42:37123 [guid=adb-R58M12ABCDE]")
        check(paired.isSuccess, "페어링 성공 파싱")
        check(PairingResult.parse(exitCode: 1, output: "Failed: Wrong password or connection was dropped.") == .wrongPassword, "잘못된 비밀번호 파싱")
        check(PairingResult.parse(exitCode: 1, output: "failed to connect to '192.168.0.42:37123': Connection refused") == .unreachable(detail: "failed to connect to '192.168.0.42:37123': Connection refused"), "연결 거부 파싱")

        check(Endpoint.parse("[fe80::1]:37125")?.text == "[fe80::1]:37125", "IPv6 주소 표기")
        check(ShellQuote.quote("a b;c") == "'a b;c'", "셸 인용")

        let candidates = ToolSearch.candidatePaths(for: "adb", home: "/Users/me", pathDirectories: ["/usr/bin"])
        check(candidates.contains("/opt/homebrew/bin/adb") && candidates.contains("/usr/local/bin/adb"), "도구 경로 후보")
        check(candidates.contains("/Users/me/Library/Android/sdk/platform-tools/adb"), "Android SDK 후보")

        // 실제 그리기
        let qr = QRCodeImage.make(payload, moduleScale: 6)
        check(qr != nil, "QR 이미지 생성")
        if let qr {
            let colors = Snapshot.distinctColorCount(qr, step: 1)
            check(colors >= 2, "QR 이미지가 흑백으로 그려짐 (색 \(colors))")
        }

        let model = AppModel(preview: true)
        let card = AnyView(ConnectView(model: model).background(Theme.canvas))
        if let image = Snapshot.image(of: card, size: CGSize(width: 782, height: 700)) {
            let colors = Snapshot.distinctColorCount(image)
            check(colors > 100, "연결 화면이 그려짐 (색 \(colors))")
        } else {
            check(false, "연결 화면 렌더링")
        }

        print(failures.isEmpty ? "SELFTEST OK" : "SELFTEST FAILED (\(failures.count))")
        return failures.isEmpty ? 0 : 1
    }
}

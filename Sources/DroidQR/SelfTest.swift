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

        func info(_ text: String) {
            print("INFO \(text)")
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

        // 안내문 — 기종별
        check(SetupGuide.circled(1) == "①", "번호 ①")
        check(SetupGuide.circled(10) == "⑩", "번호 ⑩")
        check(SetupGuide.circled(20) == "⑳", "번호 ⑳")
        for brand in DeviceBrand.allCases {
            let sections = SetupGuide.sections(for: brand)
            check(SetupGuide.isNumberingContinuous(sections), "안내문 번호 연속 — \(brand.title)")
            check(SetupGuide.stepCount(for: brand) == 12, "안내문 단계 수 12 — \(brand.title)")
            let text = guideText(for: brand)
            check(!text.contains("brew"), "맥 설치 명령 없음 — \(brand.title)")
            check(!text.contains("Homebrew"), "Homebrew 안내 없음 — \(brand.title)")
            check(text.contains("Shift+Space"), "한/영 단축키 — \(brand.title)")
            check(text.contains("기기 MAC"), "Wi-Fi MAC 안내 — \(brand.title)")
            check(text.contains("무선 디버깅"), "무선 디버깅 안내 — \(brand.title)")
        }
        check(guideText(for: .samsung).contains("빌드번호"), "삼성은 「빌드번호」")
        check(guideText(for: .xiaomi).contains("OS 버전"), "샤오미는 「OS 버전」")
        check(guideText(for: .xiaomi).contains("USB 디버깅(보안 설정)"), "샤오미 보안 설정 안내")
        check(guideText(for: .samsung).contains("휴대폰 MAC") || guideText(for: .samsung).contains("휴대전화 MAC"), "삼성 MAC 주소 안내")

        // 기종 짐작
        check(DeviceBrand.guess(model: "SM_G973N") == .samsung, "기종 짐작 — 삼성")
        check(DeviceBrand.guess(model: "2311DRK48G") == .xiaomi, "기종 짐작 — 포코")
        check(DeviceBrand.guess(model: "POCO F5") == .xiaomi, "기종 짐작 — POCO 이름")
        check(DeviceBrand.guess(model: "Pixel_8") == .other, "기종 짐작 — 기타")

        // scrcpy 옵션 · 키보드 전환
        check(ScrcpyOptions().keyboardMode == .uhid, "키보드 기본값 UHID")
        let uhid = ScrcpyOptions(turnScreenOff: false, alwaysOnTop: true, stayAwake: true, keyboardMode: .uhid)
        check(
            uhid.arguments(serial: "192.168.0.126:45337") == ["--keyboard=uhid", "--always-on-top", "--stay-awake", "--serial=192.168.0.126:45337"],
            "scrcpy 인자 (UHID)"
        )
        let sdk = ScrcpyOptions(turnScreenOff: true, alwaysOnTop: false, stayAwake: false, keyboardMode: .sdk)
        check(sdk.arguments() == ["--keyboard=sdk", "--turn-screen-off"], "scrcpy 인자 (SDK)")
        check(uhid.summary().contains("키보드 UHID"), "옵션 요약 UHID")
        check(sdk.summary().contains("키보드 SDK"), "옵션 요약 SDK")

        // 끊긴 무선 기기 정리 · 포트 변경 복구
        let staleList = """
        List of devices attached
        192.168.0.126:34887    offline product:duchamp model:2311DRK48G transport_id:3
        R58M12ABCDE            device usb:1-1 product:beyond1q model:SM_G973N transport_id:1
        """
        let staleDevices = AdbDevicesParser.parse(staleList)
        let connectServices = MdnsServiceParser.parse("""
        List of discovered mdns services
        adb-R58M12ABCDE\t_adb-tls-connect._tcp\t192.168.0.126:45337
        """)
        let plan = DeviceRecovery.plan(devices: staleDevices, services: connectServices)
        check(plan.staleSerials == ["192.168.0.126:34887"], "offline 무선 기기 찾기")
        check(plan.connectTargets.map(\.text) == ["192.168.0.126:45337"], "새 포트 연결 대상")
        check(DeviceRecovery.replacement(for: "192.168.0.126:34887", services: connectServices)?.text == "192.168.0.126:45337", "포트 변경 대체 주소")
        check(DeviceRecovery.bestDevice(in: staleDevices, preferredSerial: "192.168.0.126:34887")?.id == "R58M12ABCDE", "끊긴 기기 대신 쓸 기기")
        check(DeviceRecovery.bestDevice(in: AdbDevicesParser.parse("""
        List of devices attached
        192.168.0.126:45337    device product:duchamp model:2311DRK48G transport_id:2
        """), preferredSerial: "192.168.0.126:34887")?.id == "192.168.0.126:45337", "같은 IP의 새 포트 선택")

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
        adb-R58M12ABCDE\t_adb-tls-pairing._tcp\t192.168.0.42:37123
        adb-R58M12ABCDE\t_adb-tls-connect._tcp\t192.168.0.42:42117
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

        // 도구 경로 — 번들 내장이 1순위
        check(BundledTools.directory(forExecutableAt: "/Applications/DroidQR.app/Contents/MacOS/DroidQR") == "/Applications/DroidQR.app/Contents/Resources/tools", "번들 도구 경로 계산")
        let bundledCandidates = ToolSearch.candidatePaths(
            for: "adb",
            home: "/Users/me",
            pathDirectories: ["/usr/bin"],
            bundledDirectory: "/Applications/DroidQR.app/Contents/Resources/tools"
        )
        check(bundledCandidates.first == "/Applications/DroidQR.app/Contents/Resources/tools/adb", "번들 adb 가 1순위")
        check(bundledCandidates.contains("/opt/homebrew/bin/adb"), "시스템 adb 는 폴백")
        check(bundledCandidates.contains("/Users/me/Library/Android/sdk/platform-tools/adb"), "Android SDK 후보")

        // 앱 번들에 실제로 들어 있는 도구 실행 점검
        let runningFromApp = Bundle.main.bundlePath.hasSuffix(".app")
        if let directory = BundledTools.directory(forExecutableAt: Bundle.main.executablePath ?? "") {
            let adb = BundledTools.candidates(named: BundledTools.adbName, in: directory).first { FileManager.default.isExecutableFile(atPath: $0) }
            let scrcpy = BundledTools.candidates(named: BundledTools.scrcpyName, in: directory).first { FileManager.default.isExecutableFile(atPath: $0) }
            let server = BundledTools.serverPath(in: directory)
            info("번들 도구 폴더 — \(directory)")
            info("adb — \(adb ?? "없음")")
            info("scrcpy — \(scrcpy ?? "없음")")
            info("scrcpy-server — \(FileManager.default.fileExists(atPath: server) ? "있음" : "없음")")

            if runningFromApp {
                check(adb != nil, "번들에 adb 내장")
                check(scrcpy != nil, "번들에 scrcpy 내장")
                check(FileManager.default.fileExists(atPath: server), "번들에 scrcpy-server 내장")
                if let adb {
                    let version = CommandRunner.run(adb, ["version"], timeout: 15).output
                    check(version.contains("Android Debug Bridge version"), "번들 adb 실행")
                    info(version.split(separator: "\n").first.map(String.init) ?? "")
                }
                if let scrcpy {
                    let version = CommandRunner.run(scrcpy, ["--version"], timeout: 15).output
                    check(version.contains("scrcpy"), "번들 scrcpy 실행")
                    info(version.split(separator: "\n").first.map(String.init) ?? "")
                }
            } else {
                info("앱 번들 밖에서 실행 중 — 내장 도구 검사는 건너뜁니다")
            }
        } else {
            check(!runningFromApp, "번들 도구 폴더 계산")
            info("번들 도구 폴더 없음 (\(Bundle.main.bundlePath))")
        }

        // 실제 그리기
        let qr = QRCodeImage.make(payload, moduleScale: 6)
        check(qr != nil, "QR 이미지 생성")
        if let qr {
            let colors = Snapshot.distinctColorCount(qr, step: 1)
            check(colors >= 2, "QR 이미지가 흑백으로 그려짐 (색 \(colors))")
        }

        let model = AppModel(preview: true)
        let card = AnyView(ConnectView(model: model).background(Theme.canvas))
        if let image = Snapshot.image(of: card, size: CGSize(width: 782, height: 760)) {
            let colors = Snapshot.distinctColorCount(image)
            check(colors > 100, "연결 화면이 그려짐 (색 \(colors))")
        } else {
            check(false, "연결 화면 렌더링")
        }

        print(failures.isEmpty ? "SELFTEST OK" : "SELFTEST FAILED (\(failures.count))")
        return failures.isEmpty ? 0 : 1
    }

    private static func guideText(for brand: DeviceBrand) -> String {
        SetupGuide.sections(for: brand)
            .flatMap { section in section.steps.map { "\($0.title) \($0.detail) \($0.path ?? "")" } }
            .joined(separator: " ")
    }
}

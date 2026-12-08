import AppKit
import Foundation
import SwiftUI
import MirrorQRCore

/// 앱 안에서 핵심 로직과 화면 렌더링을 스스로 점검한다 (`--selftest`).
///
/// 화면 문장은 시스템 언어를 따르므로, 영어·한국어를 모두 고정해 가며 확인한다.
@MainActor
enum SelfTest {
    static func run() -> Int32 {
        var failures: [String] = []
        let originalLanguage = L10n.language
        defer { L10n.setLanguage(originalLanguage) }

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
        let payload = QRPayload.make(serviceName: "MirrorQR-4821", password: "k7mq3f9tz2")
        check(payload == "WIFI:T:ADB;S:MirrorQR-4821;P:k7mq3f9tz2;;", "QR 페이로드 형식")
        check(QRPayload.make(serviceName: "a;b", password: "c:d") == "WIFI:T:ADB;S:a\\;b;P:c\\:d;;", "QR 이스케이프")
        check(QRPayload.isWellFormed(payload), "QR 페이로드 검사")
        let credentials = QRPayload.credentials()
        check(credentials.serviceName.hasPrefix("MirrorQR-"), "서비스 이름 접두사")
        check(credentials.serviceName.count == "MirrorQR-".count + 4, "서비스 이름 자릿수")
        check(credentials.password.count == 10, "비밀번호 길이")
        check(MirrorQRVersion.appName == "MirrorQR", "앱 이름")
        check(MirrorQRVersion.bundleIdentifier == "kr.yeonhwa.mirrorqr", "번들 식별자")

        // 안내문 — 언어별 · 기종별
        for language in AppLanguage.allCases {
            L10n.setLanguage(language)
            let korean = language == .ko
            for brand in DeviceBrand.allCases {
                let sections = SetupGuide.sections(for: brand)
                check(SetupGuide.isNumberingContinuous(sections), "안내문 번호 연속 — \(language.rawValue) \(brand.rawValue)")
                check(SetupGuide.stepCount(for: brand) == 14, "안내문 단계 수 14 — \(language.rawValue) \(brand.rawValue)")
                let text = guideText(for: brand)
                check(!text.contains("brew"), "맥 설치 명령 없음 — \(language.rawValue) \(brand.rawValue)")
                check(!text.contains("Homebrew"), "Homebrew 안내 없음 — \(language.rawValue) \(brand.rawValue)")
                check(text.contains("Shift+Space"), "한/영 단축키 — \(language.rawValue) \(brand.rawValue)")
                check(text.contains("ABC"), "맥 입력기 ABC 안내 — \(language.rawValue) \(brand.rawValue)")
                check(text.contains("MAC"), "Wi-Fi MAC 안내 — \(language.rawValue) \(brand.rawValue)")
                check(
                    korean ? text.contains("권한 모니터링") : text.lowercased().contains("permission monitoring"),
                    "권한 모니터링 안내 — \(language.rawValue) \(brand.rawValue)"
                )
                check(
                    korean ? text.contains("무선 디버깅") : text.contains("Wireless debugging"),
                    "무선 디버깅 안내 — \(language.rawValue) \(brand.rawValue)"
                )
                check(
                    korean ? text.contains("7번") : text.lowercased().contains("seven times"),
                    "개발자 옵션 7번 — \(language.rawValue) \(brand.rawValue)"
                )
            }
        }

        L10n.setLanguage(.ko)
        check(guideText(for: .samsung).contains("빌드번호"), "삼성은 「빌드번호」")
        check(guideText(for: .xiaomi).contains("OS 버전"), "샤오미는 「OS 버전」")
        check(guideText(for: .xiaomi).contains("USB 디버깅(보안 설정)"), "샤오미 보안 설정 안내")
        check(
            guideText(for: .samsung).contains("휴대폰 MAC") || guideText(for: .samsung).contains("휴대전화 MAC"),
            "삼성 MAC 주소 안내"
        )
        check(guideText(for: .xiaomi).contains("권한 모니터링 사용 안 함"), "샤오미 권한 모니터링 안내")

        L10n.setLanguage(.en)
        check(guideText(for: .samsung).contains("Build number"), "영문 — 삼성 Build number")
        check(guideText(for: .xiaomi).contains("OS version"), "영문 — 샤오미 OS version")
        check(guideText(for: .xiaomi).contains("USB debugging (Security settings)"), "영문 — 샤오미 보안 설정")
        check(guideText(for: .xiaomi).contains("Permission monitoring"), "영문 — 권한 모니터링")
        check(guideText(for: .samsung).contains("Phone MAC"), "영문 — 갤럭시 Phone MAC")
        check(SetupGuide.circled(1) == "①" && SetupGuide.circled(20) == "⑳", "번호 원문자")

        // 기종 짐작
        check(DeviceBrand.guess(model: "SM_G973N") == .samsung, "기종 짐작 — 삼성")
        check(DeviceBrand.guess(model: "2311DRK48G") == .xiaomi, "기종 짐작 — 포코")
        check(DeviceBrand.guess(model: "POCO F5") == .xiaomi, "기종 짐작 — POCO 이름")
        check(DeviceBrand.guess(model: "Pixel_8") == .other, "기종 짐작 — 기타")

        // scrcpy 옵션 · 키보드 전환
        check(ScrcpyOptions().keyboardMode == .uhid, "키보드 기본값 UHID")
        check(ScrcpyOptions().videoCodec == .h265, "영상 코덱 기본값 H.265")
        let uhid = ScrcpyOptions(turnScreenOff: false, alwaysOnTop: true, stayAwake: true, keyboardMode: .uhid)
        check(
            uhid.arguments(serial: "192.168.0.126:45337") == [
                "--keyboard=uhid", "--video-codec=h265", "--video-bit-rate=24M",
                "--render-driver=opengl",
                "--always-on-top", "--stay-awake", "--serial=192.168.0.126:45337"
            ],
            "scrcpy 인자 (UHID)"
        )
        check(uhid.arguments().contains("--render-driver=opengl"), "작은 창 — OpenGL 렌더러")
        check(uhid.arguments().contains("--video-codec=h265"), "작은 창 — H.265 기본")
        check(uhid.arguments().contains("--video-bit-rate=24M"), "작은 창 — 24Mbps")
        check(!uhid.arguments().contains { $0.hasPrefix("--max-size") }, "작은 창 — 원본 해상도 유지")
        check(!uhid.arguments().contains("--no-mipmaps"), "미프맵은 끄지 않는다")
        let h264Fallback = uhid.withVideoCodec(.h264).arguments()
        check(h264Fallback.contains("--video-codec=h264"), "H.264 폴백 인자")
        check(!h264Fallback.contains("--video-codec=h265"), "폴백에 H.265 없음")
        check(h264Fallback.contains("--video-bit-rate=24M"), "폴백도 24Mbps 유지")
        let sdk = ScrcpyOptions(turnScreenOff: true, alwaysOnTop: false, stayAwake: false, keyboardMode: .sdk)
        check(
            sdk.arguments() == [
                "--keyboard=sdk", "--video-codec=h265", "--video-bit-rate=24M",
                "--render-driver=opengl", "--turn-screen-off"
            ],
            "scrcpy 인자 (SDK)"
        )
        let defaults = ScrcpyOptions(turnScreenOff: false, alwaysOnTop: false, stayAwake: false, crispSmallWindow: false)
        check(
            defaults.arguments() == ["--keyboard=uhid"],
            "선명한 작은 창 끔 — scrcpy 기본값"
        )
        check(!defaults.arguments().contains("--render-driver=opengl"), "끄면 렌더러 지정 없음")
        check(!defaults.arguments().contains { $0.hasPrefix("--video-codec") }, "끄면 코덱 지정 없음")
        check(uhid.summary().contains("UHID"), "옵션 요약 UHID")
        check(sdk.summary().contains("SDK"), "옵션 요약 SDK")

        // H.265 → H.264 자동 폴백 판단 (scrcpy 5.0.1 실제 오류 문구 기준)
        let hevcFailure = """
        [server] INFO: Device: samsung SM-G973N (Android 12)
        [server] ERROR: Could not create default video encoder for h265
        [server] INFO: Available video encoders:
         --video/avc (h264)
        """
        check(VideoCodecFallback.shouldFallBack(toH264: hevcFailure), "H.265 인코더 없음 — 폴백")
        let unknownEncoder = "[server] ERROR: Video encoder 'c2.qti.hevc.encoder' for h265 not found"
        check(VideoCodecFallback.shouldFallBack(toH264: unknownEncoder), "H.265 인코더 이름 없음 — 폴백")
        let decoderFailure = "ERROR: Decoder 'h265': no decoder for h265"
        check(VideoCodecFallback.shouldFallBack(toH264: decoderFailure), "H.265 디코더 없음 — 폴백")
        let normalRun = """
        INFO: Renderer: opengl
        INFO: OpenGL version: 4.1 ATI-4
        INFO: Trilinear filtering enabled
        [server] INFO: Using video encoder: 'c2.qti.hevc.encoder'
        """
        check(!VideoCodecFallback.shouldFallBack(toH264: normalRun), "정상 실행은 폴백 아님")
        let unrelatedFailure = "[server] ERROR: Could not create default video encoder for h264"
        check(!VideoCodecFallback.shouldFallBack(toH264: unrelatedFailure), "H.264 실패는 폴백 아님")
        check(!VideoCodecFallback.shouldFallBack(toH264: ""), "로그 없음 — 폴백 아님")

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

        // QR 서비스 이름 맞추기 — 같은 와이파이의 다른 페어링 서비스에 먼저 걸리지 않게
        check(PairingServiceMatch.matches("MirrorQR-4821", expected: "MirrorQR-4821"), "QR 서비스 이름 — 같음")
        check(PairingServiceMatch.matches("mirrorqr-4821.local.", expected: "MirrorQR-4821"), "QR 서비스 이름 — 대소문자·도메인 무시")
        check(!PairingServiceMatch.matches("adb-R58M12ABCDE", expected: "MirrorQR-4821"), "QR 서비스 이름 — 페어링 코드 세션은 건너뜀")
        check(!PairingServiceMatch.matches("MirrorQR-0000", expected: "MirrorQR-4821"), "QR 서비스 이름 — 예전 QR 은 건너뜀")
        check(PairingServiceMatch.ignoredNotice(name: "MirrorQR-4821", expected: "MirrorQR-4821") == nil, "같은 서비스는 기록 안 함")
        check(
            PairingServiceMatch.ignoredNotice(name: "studio-4821", expected: "MirrorQR-4821")?.contains("studio-4821") == true,
            "다른 서비스는 이름과 함께 기록"
        )

        // adb start-server — 배경 점검의 빈 줄은 기록을 채우지 않는다
        check(!AdbServerNote.shouldRecord(output: "", conflict: .none, explicit: false), "배경 adb 점검 — 빈 출력은 기록 안 함")
        check(AdbServerNote.shouldRecord(output: "* daemon started successfully", conflict: .none, explicit: false), "adb 데몬 시작 출력은 기록")
        check(AdbServerNote.shouldRecord(output: "", conflict: .none, explicit: true), "직접 확인은 기록")
        check(AdbServerNote.firstLine(of: "* daemon started successfully\n*") == "* daemon started successfully", "adb 출력 첫 줄")

        // v1.2.7 — protocol fault 는 adb 를 다시 시작해 한 번만 더 시도하고, Bonjour 는 0.4초 기다렸다 건다
        let livePairFailure = "error: protocol fault (couldn't read status message): Undefined error: 0"
        let livePairResult = PairingResult.parse(exitCode: 1, output: livePairFailure)
        check(livePairResult == .protocolFault(detail: livePairFailure), "실기 protocol fault 파싱")
        check(PairingRecovery.shouldRestartServer(after: livePairResult), "protocol fault — adb 재시작 뒤 재시도")
        check(
            PairingRecovery.shouldRestartServer(after: .unknown(detail: "couldn't read status message")),
            "status message 오류도 재시도"
        )
        check(!PairingRecovery.shouldRestartServer(after: .wrongPassword), "비밀번호 오류는 재시도 안 함")
        check(
            !PairingRecovery.shouldRestartServer(after: .unreachable(detail: "Connection refused")),
            "연결 거부는 재시도 안 함"
        )
        check(AdbRestart.delay == 0.5, "adb 재시작 대기 0.5초")
        check(AdbRestart.kill == "kill-server" && AdbRestart.start == "start-server", "adb 재시작 순서")
        check(PairingDebounce.delay == 0.4, "Bonjour 페어링 0.4초 지연")
        var pairingDebounce = PairingDebounce()
        let debounceEndpoint = Endpoint(host: "192.168.0.42", port: 37123)
        check(pairingDebounce.offer(debounceEndpoint), "Bonjour 주소 예약")
        check(!pairingDebounce.offer(debounceEndpoint), "같은 주소는 중복 예약하지 않음")
        check(pairingDebounce.fire(), "예약한 페어링 한 번 실행")
        check(!pairingDebounce.fire(), "예약은 두 번 실행되지 않음")
        for language in AppLanguage.allCases {
            L10n.setLanguage(language)
            let guidance = livePairResult.guidance
            check(
                guidance.contains(language == .ko ? "adb 재시작" : "Restart adb"),
                "protocol fault 안내 — adb 재시작 (\(language.rawValue))"
            )
            check(guidance.contains("USB"), "protocol fault 안내 — USB (\(language.rawValue))")
        }
        L10n.setLanguage(.ko)

        // 최근 기록 복사 — 최신 줄이 맨 위
        check(LogExport.newestFirst(["first", "second", "third"]) == "third\nsecond\nfirst", "기록 복사 — 최신 줄이 맨 위")
        check(LogExport.newestFirst([]) == "", "기록 복사 — 빈 기록")
        check(PairingResult.parse(exitCode: 1, output: "Failed: Wrong password or connection was dropped.") == .wrongPassword, "잘못된 비밀번호 파싱")
        check(PairingResult.parse(exitCode: 1, output: "failed to connect to '192.168.0.42:37123': Connection refused") == .unreachable(detail: "failed to connect to '192.168.0.42:37123': Connection refused"), "연결 거부 파싱")

        check(Endpoint.parse("[fe80::1]:37125")?.text == "[fe80::1]:37125", "IPv6 주소 표기")
        check(ShellQuote.quote("a b;c") == "'a b;c'", "셸 인용")

        // adb 충돌 감지 (예전 adb 가 서버를 잡고 있을 때)
        let conflict = AdbConflictDetector.detect(in: """
        adb server version (41) doesn't match this client (39); killing...
        * daemon started successfully
        """)
        check(conflict.isDetected, "adb 충돌 감지")
        check(!AdbConflictDetector.detect(in: "List of devices attached\nR58M12ABCDE device").isDetected, "adb 정상 출력은 충돌 아님")
        let psOutput = """
          123 /opt/homebrew/bin/adb -L tcp:5037 fork-server server
          456 /Applications/MirrorQR.app/Contents/Resources/tools/adb -L tcp:5037 fork-server server
          789 /usr/bin/grep adb
        """
        let foreign = AdbConflictDetector.foreignProcesses(
            inPS: psOutput,
            excluding: ["/Applications/MirrorQR.app/Contents/Resources/tools/adb"]
        )
        check(foreign.count == 1 && foreign[0].contains("/opt/homebrew/bin/adb"), "다른 adb 프로세스 찾기")

        // scrcpy 경고 · 오류
        let scrcpyOutput = """
        INFO: scrcpy 5.0.1 <https://github.com/Genymobile/scrcpy>
        WARN: Could not open audio device
        ERROR: Could not find any USB device
        [server] WARN: input injection failed
        """
        let highlights = ScrcpyLog.highlights(in: scrcpyOutput)
        check(highlights.count == 3, "scrcpy WARN·ERROR 추출")
        check(highlights.first?.severity == .warn, "WARN 구분")
        check(highlights[1].severity == .error, "ERROR 구분")
        check(ScrcpyLog.highlights(in: "INFO: nothing to see").isEmpty, "경고 없으면 비어 있음")

        // 아이콘 로드 실패는 앱 동작과 무관 — 오류로 보여 주지 않는다.
        let iconNoise = """
        ERROR: Could not open icon image: /Applications/MirrorQR.app/Contents/Resources/tools/icons/scrcpy.png
        ERROR: Could not load icon
        ERROR: Could not load disconnected icon
        WARN: Could not set window icon: Invalid window
        """
        check(ScrcpyLog.highlights(in: iconNoise).isEmpty, "아이콘 로드 메시지는 오류로 보지 않음")
        check(ScrcpyLog.isBenign("ERROR: Could not load disconnected icon"), "끊김 아이콘 메시지 무해")
        check(!ScrcpyLog.isBenign("ERROR: Could not find any USB device"), "진짜 오류는 남긴다")

        var tail = ScrcpyLog.Tail()
        let tempLog = FileManager.default.temporaryDirectory
            .appendingPathComponent("mirrorqr-selftest-\(UUID().uuidString).log")
        try? "INFO: start\nWARN: first\n".write(to: tempLog, atomically: true, encoding: .utf8)
        check(tail.readNew(from: tempLog).contains("WARN: first"), "로그 뒷부분 읽기")
        check(tail.readNew(from: tempLog).isEmpty, "새 줄 없으면 빈 결과")
        if let handle = try? FileHandle(forWritingTo: tempLog) {
            handle.seekToEndOfFile()
            try? handle.write(contentsOf: Data("ERROR: later\n".utf8))
            try? handle.close()
        }
        check(tail.readNew(from: tempLog).contains("ERROR: later"), "이어 붙은 줄만 읽기")
        tail.reset()
        check(tail.readNew(from: tempLog).contains("INFO: start"), "처음부터 다시 읽기")
        try? FileManager.default.removeItem(at: tempLog)

        // v1.2.8 — 입력 주입(INJECT_EVENTS) 차단 자동 감지 · 앱 안 자주 묻는 질문(FAQ)
    let injectLine = "Caused by: java.lang.SecurityException: Injecting input events requires the caller (or the source of the instrumentation, if any) to have the INJECT_EVENTS permission."
    check(InputInjectionBlock.isBlocked(in: injectLine), "INJECT_EVENTS 차단 감지")
    check(
        InputInjectionBlock.isBlocked(in: "Make sure you have enabled \"USB debugging (Security Settings)\" and then rebooted your device."),
        "보안 설정 안내 문구 감지"
    )
    check(
        InputInjectionBlock.isBlocked(in: "Make sure you have enabled \"USB debugging (Security settings)\""),
        "보안 설정 문구 감지 — 소문자 settings"
    )
    check(InputInjectionBlock.isBlocked(in: ScrcpyLog.highlights(in: injectLine).map(\.text)) == false, "원인 줄은 WARN 목록에 없음")
    check(
        InputInjectionBlock.detectingLine(in: injectLine)?.contains("INJECT_EVENTS") == true,
        "로그 원문에서 원인 줄 찾기"
    )
    check(
        InputInjectionBlock.detectingLine(in: "ERROR: Could not invoke method\n" + injectLine)?.hasPrefix("Caused by:") == true,
        "앞 줄이 ERROR여도 원인 줄을 돌려줌"
    )
    check(InputInjectionBlock.isBlocked(in: ["WARN: " + injectLine]), "WARN 접두사가 붙어도 감지")
    check(!InputInjectionBlock.isBlocked(in: "INFO: Renderer: opengl"), "정상 로그는 차단 아님")
    check(!InputInjectionBlock.isBlocked(in: ""), "빈 로그는 차단 아님")
    check(!InputInjectionBlock.isBlocked(in: "ERROR: Could not find any USB device"), "다른 오류는 차단 아님")

    for language in AppLanguage.allCases {
        L10n.setLanguage(language)
        let korean = language == .ko
        let faq = FAQ.items
        check(faq.count == 11, "FAQ 11항목 — \(language.rawValue)")
        check(Set(faq.map(\.id)).count == faq.count, "FAQ 항목 이름 중복 없음 — \(language.rawValue)")
        check(
            faq.allSatisfy { !$0.question.isEmpty && !$0.summary.isEmpty && !$0.paragraphs.isEmpty },
            "FAQ 질문·요약·설명 채워짐 — \(language.rawValue)"
        )
        check(faq.contains { $0.id == "input-blocked" && !$0.steps.isEmpty }, "입력 차단 항목에 해결 순서 — \(language.rawValue)")
        let keyboardItems = faq.filter { ["input-blocked", "letters-only", "keyboard-suddenly"].contains($0.id) }
        check(keyboardItems.count == 3, "키보드 문의 3갈래 — \(language.rawValue)")
        check(
            keyboardItems.allSatisfy { $0.question.contains("①") || $0.question.contains("②") || $0.question.contains("③") },
            "키보드 문의 ①②③ 표시 — \(language.rawValue)"
        )
        check(faq.contains { $0.id == "screen-off" }, "화면 끄기 항목 — \(language.rawValue)")
        let faqText = faq.map { item in
            [item.question, item.summary, item.paragraphs.joined(separator: " "), item.steps.joined(separator: " "), item.path ?? ""]
                .joined(separator: " ")
        }.joined(separator: "\n").lowercased()
        for (needle, label) in [
            ("inject_events", "INJECT_EVENTS"),
            ("shift+space", "Shift+Space"),
            ("protocol fault", "protocol fault"),
            ("flag_secure", "FLAG_SECURE"),
            ("option", "Option 단축키"),
            ("/sdcard/download", "/sdcard/Download"),
            ("uhid", "UHID"),
            (korean ? "보안 설정" : "security settings", "보안 설정 항목"),
            (korean ? "로컬 네트워크" : "local network", "로컬 네트워크 항목"),
            (korean ? "기기 mac 사용" : "use device mac", "기기 MAC 사용"),
            (korean ? "추가 설정" : "additional settings", "개발자 옵션 경로"),
            (korean ? "권한 모니터링" : "permission monitoring", "권한 모니터링"),
            (korean ? "재부팅" : "reboot", "1회 재부팅"),
            ("caps lock", "갑자기 안 될 때 — Caps Lock"),
            (korean ? "아직 켜져 있는지" : "still on", "재부팅 뒤 스위치 재확인")
        ] {
            check(faqText.contains(needle), "FAQ — \(label) (\(language.rawValue))")
        }
        check(InputInjectionBlock.title.contains(korean ? "마우스" : "Mouse"), "입력 차단 배너 제목 — \(language.rawValue)")
        check(
            korean ? InputInjectionBlock.detail.contains("USB 디버깅(보안 설정)") : InputInjectionBlock.detail.contains("USB debugging (Security Settings)"),
            "입력 차단 배너 본문 — \(language.rawValue)"
        )
        check(InputInjectionBlock.detail.contains(korean ? "재부팅" : "reboot"), "입력 차단 배너 — 1회 재부팅 — \(language.rawValue)")
        check(
            korean ? InputInjectionBlock.detail.contains("다시 꺼져") : InputInjectionBlock.detail.contains("still ON"),
            "입력 차단 배너 — 재부팅 뒤 스위치 재확인 — \(language.rawValue)"
        )
        check(
            korean ? InputInjectionBlock.path.contains("다시 켜져 있는지") : InputInjectionBlock.path.contains("still ON"),
            "입력 차단 배너 경로 — 재부팅 뒤 재확인 — \(language.rawValue)"
        )
    }
    L10n.setLanguage(.ko)

    // 맥 → 폰 파일 전송 경로
        check(FileTransfer.remotePath(for: "photo.jpg") == "/sdcard/Download/photo.jpg", "파일 전송 경로")
        check(FileTransfer.remotePath(for: "a/b:c.png") == "/sdcard/Download/a_b_c.png", "파일 이름 정리")
        check(FileTransfer.isMedia("clip.MP4") && !FileTransfer.isMedia("notes.pdf"), "미디어 스캔 대상 구분")
        let scanArguments = FileTransfer.mediaScanArguments(serial: "R58M12ABCDE", remotePath: "/sdcard/Download/a.png")
        check(scanArguments.contains("android.intent.action.MEDIA_SCANNER_SCAN_FILE"), "미디어 스캔 브로드캐스트")
        check(scanArguments.last == "file:///sdcard/Download/a.png", "미디어 스캔 주소")

        // 파일 크기 표기 · 드롭존 전송 진행률
        check(FileTransfer.byteText(0) == "0 B", "파일 크기 — 0")
        check(FileTransfer.byteText(999) == "999 B", "파일 크기 — B")
        check(FileTransfer.byteText(1536) == "1.5 KB", "파일 크기 — KB")
        check(FileTransfer.byteText(12_582_912) == "12 MB", "파일 크기 — MB")

        var transfer = TransferProgress.make(files: [
            (name: "a.jpg", byteSize: 2_048),
            (name: "b.mp4", byteSize: 1_048_576)
        ])
        check(transfer.total == 2 && transfer.totalByteText == "1.0 MB", "전송 — 전체 크기")
        check(transfer.fraction == 0 && !transfer.isActive && !transfer.isFinished, "전송 — 시작 상태")
        check(transfer.destination == FileTransfer.remoteDirectory, "전송 — 저장 경로")
        transfer.markSending(0)
        check(transfer.isActive && transfer.currentNumber == 1, "전송 — 보내는 중")
        check(transfer.counterText == "1 / 2", "전송 — 순번 표기")
        transfer.markSent(0)
        check(abs(transfer.fraction - 0.5) < 0.0001 && transfer.sentCount == 1, "전송 — 절반 진행")
        transfer.markSending(1)
        transfer.markFailed(1)
        check(transfer.isFinished && transfer.failedCount == 1 && !transfer.isAllSent, "전송 — 실패 포함 완료")
        check(!transfer.summary.isEmpty, "전송 — 상태 문구")

        // 사이드바 순서 · 두 언어 안내 문구
        for language in AppLanguage.allCases {
            L10n.setLanguage(language)
            let before = AppSection.order(hasDeviceHistory: false)
            let after = AppSection.order(hasDeviceHistory: true)
            check(before == [.guide, .pairing, .connect], "사이드바 첫 실행 순서 — \(language.rawValue)")
            check(after == [.connect, .pairing, .guide], "사이드바 연결 뒤 순서 — \(language.rawValue)")
            check(AppSection.guide.step(hasDeviceHistory: false) == 1, "사이드바 첫 실행 — 처음 설정이 1번")
            check(AppSection.connect.step(hasDeviceHistory: true) == 1, "사이드바 연결 뒤 — 연결이 1번")
            check(Set(before) == Set(AppSection.allCases) && before.count == after.count, "사이드바 — 모든 화면 포함")

            let korean = language == .ko
            let scan = Guidance.qrScanPrimary
            let scanLower = scan.lowercased()
            check(
                korean
                    ? scan.contains("개발자 옵션") && scan.contains("무선 디버깅") && scan.contains("QR 코드로 기기 페어링")
                    : scanLower.contains("developer options") && scanLower.contains("wireless debugging") && scanLower.contains("pair device with qr code"),
                "QR 경고 — 폰 메뉴 안내 (\(language.rawValue))"
            )
            check(
                korean ? scan.contains("반드시") : scan.contains("Do NOT use the normal Camera app"),
                "QR 경고 — 반드시/하지 마세요 (\(language.rawValue))"
            )
            check(
                korean ? Guidance.qrScanSecondary.contains("Developer options") : Guidance.qrScanSecondary.contains("개발자 옵션"),
                "QR 경고 — 두 언어 함께 (\(language.rawValue))"
            )
            check(
                Guidance.screenOffShortcut.contains("Option") && Guidance.screenOffPowerButton.contains("전원") == korean,
                "화면 끄기 — 단축키 안내 (\(language.rawValue))"
            )
            check(
                korean ? Guidance.screenOffPowerButton.contains("전원 버튼") : Guidance.screenOffPowerButton.contains("power button"),
                "화면 끄기 — 전원 버튼 주의 (\(language.rawValue))"
            )
            check(
                korean ? Guidance.screenOffWireless.contains("무선") : Guidance.screenOffWireless.contains("Wi-Fi"),
                "화면 끄기 — 무선 연결 안내 (\(language.rawValue))"
            )
        }
        L10n.setLanguage(.ko)

        // 설정 이전 (DroidQR → MirrorQR)
        let suite = "mirrorqr.selftest.\(UUID().uuidString)"
        if let scratch = UserDefaults(suiteName: suite) {
            scratch.removePersistentDomain(forName: suite)
            scratch.set(true, forKey: "droidqr.alwaysOnTop")
            scratch.set("sdk", forKey: "droidqr.keyboardMode")
            let copied = SettingsMigration.migrate(into: scratch, fromLegacySuite: nil)
            check(copied.contains("mirrorqr.alwaysOnTop"), "설정 이전 — 토글")
            check(scratch.object(forKey: "mirrorqr.alwaysOnTop") as? Bool == true, "설정 이전 — 값")
            check(scratch.string(forKey: "mirrorqr.keyboardMode") == "sdk", "설정 이전 — 키보드 방식")
            scratch.set(false, forKey: "mirrorqr.alwaysOnTop")
            _ = SettingsMigration.migrate(into: scratch, fromLegacySuite: nil)
            check(scratch.object(forKey: "mirrorqr.alwaysOnTop") as? Bool == false, "새 설정이 우선")
            scratch.removePersistentDomain(forName: suite)
        } else {
            check(false, "설정 이전 점검용 UserDefaults")
        }

        // 맥 입력기 — 경고 · 자동 전환/복원
        let koreanSource = InputSourceState(id: "com.apple.inputmethod.Korean.2SetKorean", name: "두벌식", isASCIICapable: false)
        check(InputSourcePolicy.shouldWarn(koreanSource), "한글 입력기 경고")
        check(!InputSourcePolicy.shouldWarn(.ascii), "영문 입력기는 경고 없음")
        check(!InputSourcePolicy.shouldWarn(.unknown), "읽지 못하면 경고 없음")
        check(InputSourcePolicy.isKorean(koreanSource), "한글 입력기 판별")

        var swap = InputSourceSwapGuard(enabled: true)
        check(swap.mirroringActivated(current: .ascii) == .none, "이미 영문이면 전환 없음")
        switch swap.mirroringActivated(current: koreanSource) {
        case .switchToASCII(let restore):
            check(restore == koreanSource, "한글이면 영문 전환 + 기억")
        default:
            check(false, "한글이면 영문 전환")
        }
        check(swap.hasSavedSource, "되돌릴 입력기 기억")
        switch swap.mirroringDeactivated() {
        case .restore(let source):
            check(source == koreanSource, "나갈 때 한글로 복원")
        default:
            check(false, "나갈 때 복원")
        }
        check(!swap.hasSavedSource, "복원 뒤 기억 지움")

        var off = InputSourceSwapGuard(enabled: false)
        check(off.mirroringActivated(current: koreanSource) == .none, "토글 꺼짐 — 전환 안 함")
        var failing = InputSourceSwapGuard(enabled: true)
        _ = failing.mirroringActivated(current: koreanSource)
        failing.switchFailed()
        check(failing.mirroringDeactivated() == .none, "전환 실패 뒤 복원 없음")
        var toggled = InputSourceSwapGuard(enabled: true)
        _ = toggled.mirroringActivated(current: koreanSource)
        switch toggled.setEnabled(false) {
        case .restore(let source):
            check(source == koreanSource, "토글을 끄면 바로 복원")
        default:
            check(false, "토글을 끄면 복원")
        }

        // 앱 안 업데이트 — control.json 파싱 · 버전 비교 · sha256 검증 · 메뉴
        let controlJSON = """
        {
          "version": "1.2.3",
          "build": "7",
          "url": "https://github.com/taken470/mirrorqr/releases/download/v1.2.3/MirrorQR-v1.2.3.zip",
          "sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
          "notes": "앱 안에서 바로 업데이트",
          "release_url": "https://github.com/taken470/mirrorqr/releases/tag/v1.2.3"
        }
        """
        let feed = try? UpdateFeed(data: Data(controlJSON.utf8))
        check(feed?.version == "1.2.3", "control.json 파싱 — 버전")
        check(feed?.build == "7", "control.json 파싱 — 빌드")
        check(feed?.isUsable == true, "control.json 검사 통과")
        check(feed?.zip?.lastPathComponent == "MirrorQR-v1.2.3.zip", "control.json 다운로드 주소")
        check(feed?.release?.lastPathComponent == "v1.2.3", "control.json 릴리스 주소")
        check((try? UpdateFeed(data: Data("{\"version\":\"1.2.3\"}".utf8))) == nil, "control.json 필수 항목 거부")
        check(feed?.isNewer(than: RunningVersion(version: "1.2.2", build: "6")) == true, "새 버전 판별")
        check(feed?.isNewer(than: RunningVersion(version: "1.2.3", build: "7")) == false, "같은 버전은 새 버전 아님")
        check(feed?.isNewer(than: RunningVersion(version: "1.2.3", build: "6")) == true, "빌드 번호가 크면 새 버전")
        check(UpdateVersion.isNewer("1.10.0", than: "1.9.9"), "버전 비교 — 자릿수")
        check(UpdateChannel.controlURL.hasSuffix("taken470/mirrorqr/main/control.json"), "업데이트 피드 주소")

        let digestFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("mirrorqr-selftest-\(UUID().uuidString).zip")
        try? Data("hello".utf8).write(to: digestFile)
        check(
            (try? UpdateDigest.matches(
                digestFile,
                expected: "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"
            )) == true,
            "sha256 검증 — 일치"
        )
        check(
            (try? UpdateDigest.matches(digestFile, expected: String(repeating: "0", count: 64))) == false,
            "sha256 불일치 거부"
        )
        try? FileManager.default.removeItem(at: digestFile)

        for language in AppLanguage.allCases {
            L10n.setLanguage(language)
            let menu = MainMenu.build()
            let hasCheck = menu.items.contains { item in
                item.submenu?.items.contains { $0.action == MainMenu.updateSelector } ?? false
            }
            check(hasCheck, "메뉴에 「업데이트 확인…」 — \(language.rawValue)")
            check(
                menu.items.contains { $0.submenu?.title == L10n.t("Window", "창") },
                "창 메뉴 — \(language.rawValue)"
            )
        }

        // 도구 경로 — 번들 내장이 1순위
        check(BundledTools.directory(forExecutableAt: "/Applications/MirrorQR.app/Contents/MacOS/MirrorQR") == "/Applications/MirrorQR.app/Contents/Resources/tools", "번들 도구 경로 계산")
        let bundledCandidates = ToolSearch.candidatePaths(
            for: "adb",
            home: "/Users/me",
            pathDirectories: ["/usr/bin"],
            bundledDirectory: "/Applications/MirrorQR.app/Contents/Resources/tools"
        )
        check(bundledCandidates.first == "/Applications/MirrorQR.app/Contents/Resources/tools/adb", "번들 adb 가 1순위")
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
            let iconDirectory = BundledTools.iconDirectory(
                in: directory,
                exists: { FileManager.default.fileExists(atPath: $0) }
            )
            info("번들 scrcpy 아이콘 — \(iconDirectory ?? "없음")")

            if runningFromApp {
                check(adb != nil, "번들에 adb 내장")
                check(scrcpy != nil, "번들에 scrcpy 내장")
                check(FileManager.default.fileExists(atPath: server), "번들에 scrcpy-server 내장")
                check(iconDirectory != nil, "번들에 scrcpy 아이콘 내장")
                check(
                    FileManager.default.fileExists(
                        atPath: "\(BundledTools.iconDirectory(in: directory))/\(BundledTools.disconnectedIconName)"
                    ),
                    "번들에 끊김 아이콘 내장"
                )
                if let adb {
                    let version = CommandRunner.run(adb, ["version"], timeout: 15).output
                    check(version.contains("Android Debug Bridge version"), "번들 adb 실행")
                    info(version.split(separator: "\n").first.map(String.init) ?? "")
                }
                if let scrcpy {
                    let version = CommandRunner.run(scrcpy, ["--version"], timeout: 15).output
                    check(version.contains("scrcpy"), "번들 scrcpy 실행")
                    info(version.split(separator: "\n").first.map(String.init) ?? "")
                    // H.265 옵션을 실제 바이너리가 받는지 확인한다 (--no-mipmaps 와 함께 5.0.1 확인)
                    let help = CommandRunner.run(scrcpy, ["--help"], timeout: 15).output
                    check(help.contains("--video-codec="), "번들 scrcpy — 코덱 옵션 지원")
                    check(help.contains("h265"), "번들 scrcpy — H.265 지원")
                    check(help.contains("--render-driver"), "번들 scrcpy — 렌더러 옵션 지원")
                    check(help.contains("--no-mipmaps"), "번들 scrcpy — 밉맵 옵션 지원")
                }
            } else {
                info("앱 번들 밖에서 실행 중 — 내장 도구 검사는 건너뜁니다")
            }
        } else {
            check(!runningFromApp, "번들 도구 폴더 계산")
            info("번들 도구 폴더 없음 (\(Bundle.main.bundlePath))")
        }

        // 실제 그리기 — 두 언어 모두
        let qr = QRCodeImage.make(payload, moduleScale: 6)
        check(qr != nil, "QR 이미지 생성")
        if let qr {
            let colors = Snapshot.distinctColorCount(qr, step: 1)
            check(colors >= 2, "QR 이미지가 흑백으로 그려짐 (색 \(colors))")
        }

        for language in AppLanguage.allCases {
            L10n.setLanguage(language)
            let model = AppModel(preview: true)
            let card = AnyView(ConnectView(model: model).background(Theme.canvas))
            if let image = Snapshot.image(of: card, size: CGSize(width: 782, height: 820)) {
                let colors = Snapshot.distinctColorCount(image)
                check(colors > 100, "연결 화면이 그려짐 — \(language.rawValue) (색 \(colors))")
            } else {
                check(false, "연결 화면 렌더링 — \(language.rawValue)")
            }

            // 입력 주입 차단 배너가 연결 화면 위에 실제로 그려지는지
            let blocked = AppModel(preview: true)
            blocked.previewScrcpyHighlights([
                ScrcpyLog.Entry(severity: .error, text: injectLine)
            ])
            check(blocked.showsInputBlockedBanner, "입력 차단 배너 상태 — \(language.rawValue)")
            let blockedView = AnyView(ConnectView(model: blocked).background(Theme.canvas))
            if let image = Snapshot.image(of: blockedView, size: CGSize(width: 782, height: 900)) {
                check(Snapshot.distinctColorCount(image) > 100, "입력 차단 배너 화면이 그려짐 — \(language.rawValue)")
            } else {
                check(false, "입력 차단 배너 렌더링 — \(language.rawValue)")
            }
            let failed = AppModel(preview: true)
            failed.previewFailure(injectLine)
            check(failed.showsInputBlockedBanner, "실패 문구만 있어도 차단 배너 — \(language.rawValue)")

            // 처음 설정의 FAQ 카드가 그려지는지 (펼친 항목 포함)
            let guide = AppModel(preview: true)
            guide.section = .guide
            if let image = Snapshot.image(
                of: AnyView(GuideView(model: guide).background(Theme.canvas)),
                size: CGSize(width: 900, height: 1500)
            ) {
                check(Snapshot.distinctColorCount(image) > 100, "처음 설정 FAQ 화면이 그려짐 — \(language.rawValue)")
            } else {
                check(false, "처음 설정 FAQ 렌더링 — \(language.rawValue)")
            }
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

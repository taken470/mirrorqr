import Foundation
import MirrorQRCore

/// adb 한 벌. 경로를 값으로 들고 다녀 백그라운드에서도 안전하게 쓴다.
struct AdbClient {
    let path: String?

    var isAvailable: Bool { path != nil }

    private func run(_ arguments: [String], timeout: TimeInterval = 20) -> CommandResult? {
        guard let path else { return nil }
        return CommandRunner.run(path, arguments, timeout: timeout)
    }

    @discardableResult
    func startServer() -> String {
        run(["start-server"], timeout: 15)?.output ?? ""
    }

    /// adb 데몬을 확실히 내렸다가 다시 띄우고, 그 과정을 기록에 남길 줄로 돌려준다.
    ///
    /// 앱을 자동 업데이트로 갈아 끼우는 동안 옛 adb 데몬이 남아 `adb pair` 가 `protocol fault`
    /// 로 끊기는 일이 실기에서 확인됐다. `kill-server` 가 실패해도 `start-server` 는 반드시 부른다
    /// (데몬이 없는 상태로 두면 다음 adb 명령이 처음부터 다시 뜨면서 또 꼬일 수 있다).
    ///
    /// 반환값: `adb kill-server — …`, `adb start-server — …` 두 줄.
    func restartServer() -> [String] {
        var lines: [String] = []
        let killed = run([AdbRestart.kill], timeout: 10)?.output ?? ""
        lines.append(AdbRestart.logLine(step: AdbRestart.kill, output: killed))

        // 데몬이 내려간 뒤 소켓이 풀릴 시간을 준다.
        Thread.sleep(forTimeInterval: AdbRestart.delay)

        let started = startServer()
        lines.append(AdbRestart.logLine(step: AdbRestart.start, output: started))
        return lines
    }

    /// 다른 경로의 adb 가 서버를 잡고 있으면 내장 adb 로 서버를 다시 시작한다.
    /// (예전 앱·Homebrew·Android Studio 의 adb 가 남아 있으면 이 앱의 adb 가 붙지 못하고,
    ///  그 상태에서는 키보드 입력까지 통째로 막힌다 — 실기기에서 확인된 원인.)
    ///
    /// - Parameter explicit: 사용자가 직접 누른 확인(정리·미러링 시작)인지.
    ///   배경 점검(15초)에서는 false 로 두어, adb 가 이미 깨끗하게 돌고 있을 때
    ///   빈 `adb start-server — ` 줄이 기록을 채우지 않게 한다.
    func ensureServer(explicit: Bool = false) -> (notes: [String], conflict: AdbConflict) {
        var notes: [String] = []
        let first = startServer()
        var conflict = AdbConflictDetector.detect(in: first)
        if AdbServerNote.shouldRecord(output: first, conflict: conflict, explicit: explicit) {
            notes.append("adb start-server — \(AdbServerNote.firstLine(of: first))")
        }

        if conflict.isDetected {
            notes.append(L10n.t(
                "Another adb server is in the way — restarting with the bundled adb",
                "다른 adb 서버와 충돌 — 내장 adb로 서버를 다시 시작합니다"
            ))
            let killed = run(["kill-server"], timeout: 10)?.output ?? ""
            notes.append("adb kill-server — \(AdbServerNote.firstLine(of: killed))")
            let second = startServer()
            notes.append("adb start-server — \(AdbServerNote.firstLine(of: second))")
            let after = AdbConflictDetector.detect(in: second)
            conflict = after
            if !after.isDetected {
                notes.append(L10n.t("adb cleaned up — connected again", "adb 충돌을 정리했습니다"))
            }
        }
        return (notes, conflict)
    }

    /// 이 앱의 adb 가 아닌 adb 프로세스 (충돌 안내에 그대로 보여 준다).
    func foreignAdbProcesses(excluding ourPaths: [String]) -> [String] {
        let result = CommandRunner.run("/bin/ps", ["-Ao", "pid=,command="], timeout: 6)
        return AdbConflictDetector.foreignProcesses(inPS: result.output, excluding: ourPaths)
    }

    func devices() -> [AdbDevice] {
        guard let result = run(["devices", "-l"]) else { return [] }
        return AdbDevicesParser.parse(result.output)
    }

    func mdnsServices() -> [MdnsService] {
        guard let result = run(["mdns", "services"], timeout: 6) else { return [] }
        return MdnsServiceParser.parse(result.output)
    }

    func pair(_ endpoint: Endpoint, code: String) -> PairingResult {
        guard let result = run(["pair", endpoint.text, code], timeout: 40) else {
            return .unknown(detail: L10n.t("adb not found", "adb를 찾지 못했습니다"))
        }
        return PairingResult.parse(exitCode: result.status, output: result.output)
    }

    @discardableResult
    func connect(_ endpoint: Endpoint) -> String {
        guard let result = run(["connect", endpoint.text], timeout: 12) else {
            return L10n.t("adb not found", "adb를 찾지 못했습니다")
        }
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @discardableResult
    func disconnect(_ identifier: String) -> String {
        run(["disconnect", identifier], timeout: 8)?.output.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    /// 끊긴 채로 남은 무선 주소를 adb 목록에서 지운다. 로그에 남길 한 줄씩 돌려준다.
    func prune(_ serials: [String]) -> [String] {
        serials.map { identifier in
            let output = disconnect(identifier)
            return output.isEmpty
                ? "adb disconnect \(identifier)"
                : "adb disconnect \(identifier) — \(output)"
        }
    }

    /// 무선 연결이 꼬였을 때(포트 변경·offline 잔존) 한 번에 되살린다.
    /// 1) offline 무선 기기를 정리하고 2) mDNS 가 알려 준 새 포트로 다시 붙인다.
    func recoverWireless(preferredSerial: String?) -> (device: AdbDevice?, notes: [String]) {
        var notes: [String] = []
        var list = devices()
        var services = mdnsServices().filter { $0.isConnect }

        let stale = DeviceRecovery.staleWirelessSerials(in: list)
        if !stale.isEmpty {
            notes.append(contentsOf: prune(stale))
            notes.append(L10n.count(
                stale.count,
                one: "Removed 1 stale wireless device from the list",
                many: "Removed \(stale.count) stale wireless devices from the list",
                korean: "끊긴 무선 기기 \(stale.count)대를 목록에서 정리했습니다"
            ))
            list = devices()
            services = mdnsServices().filter { $0.isConnect }
        }

        var targets = DeviceRecovery.connectTargets(devices: list, services: services)
        if let preferredSerial,
           let replacement = DeviceRecovery.replacement(for: preferredSerial, services: services),
           !list.contains(where: { $0.id == replacement.text && $0.isUsable }),
           !targets.contains(where: { $0.text == replacement.text }) {
            targets.insert(replacement, at: 0)
        }
        if targets.isEmpty, let preferredSerial,
           let endpoint = Endpoint.parse(preferredSerial),
           !stale.contains(preferredSerial),     // 방금 지운 옛 주소를 다시 붙이지 않는다
           !list.contains(where: { $0.id == preferredSerial }) {
            // mDNS 광고가 없어도 마지막 주소로 한 번 시도한다.
            targets.append(endpoint)
        }

        for endpoint in targets {
            let output = connect(endpoint)
            notes.append("adb connect \(endpoint.text) — \(output)")
        }
        if !targets.isEmpty {
            // adb connect 직후에는 기기 상태가 바로 반영되지 않는다.
            Thread.sleep(forTimeInterval: 0.5)
            list = devices()
        }
        return (DeviceRecovery.bestDevice(in: list, preferredSerial: preferredSerial), notes)
    }

    /// 맥의 파일 하나를 폰으로 보낸다 (최대 2분).
    func pushFile(localPath: String, remotePath: String, serial: String) -> CommandResult? {
        run(FileTransfer.pushArguments(serial: serial, localPath: localPath, remotePath: remotePath), timeout: 120)
    }

    /// 방금 보낸 미디어가 갤러리·미디어 앱에 바로 보이도록 스캔을 알린다 (실패해도 전송은 성공).
    @discardableResult
    func scanMedia(remotePath: String, serial: String) -> String {
        run(FileTransfer.mediaScanArguments(serial: serial, remotePath: remotePath), timeout: 15)?.output ?? ""
    }

    func modelName(of identifier: String) -> String? {
        guard let result = run(["-s", identifier, "shell", "getprop", "ro.product.model"], timeout: 8) else {
            return nil
        }
        let value = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    /// 폰에 화면이 꺼져 있으면 깨운다 (연결 직후 첫 입력이 먹히도록).
    @discardableResult
    func wake(identifier: String) -> String {
        run(["-s", identifier, "shell", "input", "keyevent", "KEYCODE_WAKEUP"], timeout: 8)?.output ?? ""
    }
}

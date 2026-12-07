import Foundation
import DroidQRCore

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
            return .unknown(detail: "adb를 찾지 못했습니다")
        }
        return PairingResult.parse(exitCode: result.status, output: result.output)
    }

    @discardableResult
    func connect(_ endpoint: Endpoint) -> String {
        guard let result = run(["connect", endpoint.text], timeout: 12) else {
            return "adb를 찾지 못했습니다"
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
            notes.append("끊긴 무선 기기 \(stale.count)대를 목록에서 정리했습니다")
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

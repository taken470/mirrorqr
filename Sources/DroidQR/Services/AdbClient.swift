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

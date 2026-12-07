import Foundation
import MirrorQRCore

struct CommandResult {
    let output: String
    let status: Int32
    var ok: Bool { status == 0 }
}

/// 짧은 명령을 실행하고 출력을 모은다. adb · scrcpy · 셸 조회에만 쓴다.
enum CommandRunner {
    static func run(_ executable: String, _ arguments: [String], timeout: TimeInterval = 20) -> CommandResult {
        guard FileManager.default.isExecutableFile(atPath: executable) else {
            return CommandResult(
                output: L10n.t("Executable not found: \(executable)", "실행 파일을 찾지 못했습니다: \(executable)"),
                status: 127
            )
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        var environment = ProcessInfo.processInfo.environment
        environment["ADB_MDNS_OPENSCREEN"] = environment["ADB_MDNS_OPENSCREEN"] ?? "1"
        process.environment = environment

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        process.standardInput = FileHandle.nullDevice

        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }

        do {
            try process.run()
        } catch {
            return CommandResult(
                output: L10n.t("Failed to run: \(error.localizedDescription)", "실행 실패: \(error.localizedDescription)"),
                status: 126
            )
        }

        var timedOut = false
        if finished.wait(timeout: .now() + timeout) == .timedOut {
            timedOut = true
            process.terminate()
            _ = finished.wait(timeout: .now() + 2)
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        if timedOut {
            return CommandResult(
                output: output + "\n" + L10n.t("(timed out after \(Int(timeout))s)", "(시간 초과 \(Int(timeout))초)"),
                status: 124
            )
        }
        return CommandResult(output: output, status: process.terminationStatus)
    }

    /// 셸 한 줄을 그대로 실행한다 (로그인 셸 PATH 조회 등).
    static func shell(_ command: String, timeout: TimeInterval = 10) -> String {
        CommandRunner.run("/bin/zsh", ["-lc", command], timeout: timeout).output
    }
}

import Foundation
import DroidQRCore

/// 이 맥에서 실제로 찾은 도구들.
struct ToolEnvironment: Equatable {
    var adbPath: String?
    var scrcpyPath: String?
    var brewPath: String?
    var adbVersion: String?
    var scrcpyVersion: String?
    var pathDirectories: [String] = []

    var isReady: Bool { adbPath != nil && scrcpyPath != nil }
    var missingTools: [String] {
        var missing: [String] = []
        if adbPath == nil { missing.append("adb") }
        if scrcpyPath == nil { missing.append("scrcpy") }
        return missing
    }
    var hasHomebrew: Bool { brewPath != nil }
}

enum ToolDiscovery {
    /// GUI 앱이 물려받는 PATH 는 `/usr/bin:/bin` 뿐인 경우가 많다.
    /// 사용자의 로그인 셸 PATH 를 읽어 Homebrew·SDK 경로를 함께 본다.
    static func loginShellPATH() -> String {
        for shell in ["/bin/zsh", "/bin/bash"] where FileManager.default.isExecutableFile(atPath: shell) {
            let value = CommandRunner.run(shell, ["-lc", "printf %s \"$PATH\""], timeout: 8)
                .output
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { return value }
        }
        return ProcessInfo.processInfo.environment["PATH"] ?? ""
    }

    static func discover() -> ToolEnvironment {
        var environment = ToolEnvironment()
        let home = NSHomeDirectory()

        var directories = ToolSearch.splitPath(loginShellPATH())
        directories.append(contentsOf: ToolSearch.splitPath(ProcessInfo.processInfo.environment["PATH"] ?? ""))
        directories.append("/usr/bin")
        directories.append("/bin")
        environment.pathDirectories = directories

        func locate(_ tool: String) -> String? {
            let candidates = ToolSearch.candidatePaths(for: tool, home: home, pathDirectories: directories)
            return ToolSearch.firstExecutable(in: candidates) { FileManager.default.isExecutableFile(atPath: $0) }
        }

        environment.adbPath = locate("adb")
        environment.scrcpyPath = locate("scrcpy")
        environment.brewPath = locate("brew")

        if let adb = environment.adbPath {
            let result = CommandRunner.run(adb, ["version"], timeout: 10)
            environment.adbVersion = result.output
                .split(separator: "\n")
                .first
                .map { String($0).trimmingCharacters(in: .whitespaces) }
        }
        if let scrcpy = environment.scrcpyPath {
            let result = CommandRunner.run(scrcpy, ["--version"], timeout: 10)
            environment.scrcpyVersion = result.output
                .split(separator: "\n")
                .first
                .map { String($0).trimmingCharacters(in: .whitespaces) }
        }
        return environment
    }
}

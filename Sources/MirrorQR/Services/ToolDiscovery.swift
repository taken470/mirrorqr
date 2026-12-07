import Foundation
import MirrorQRCore

/// 이 맥에서 실제로 찾은 도구들.
struct ToolEnvironment: Equatable {
    var adbPath: String?
    var scrcpyPath: String?
    var scrcpyServerPath: String?
    var brewPath: String?
    var adbVersion: String?
    var scrcpyVersion: String?
    var pathDirectories: [String] = []
    var bundledDirectory: String?

    init(
        adbPath: String? = nil,
        scrcpyPath: String? = nil,
        scrcpyServerPath: String? = nil,
        brewPath: String? = nil,
        adbVersion: String? = nil,
        scrcpyVersion: String? = nil,
        pathDirectories: [String] = [],
        bundledDirectory: String? = nil
    ) {
        self.adbPath = adbPath
        self.scrcpyPath = scrcpyPath
        self.scrcpyServerPath = scrcpyServerPath
        self.brewPath = brewPath
        self.adbVersion = adbVersion
        self.scrcpyVersion = scrcpyVersion
        self.pathDirectories = pathDirectories
        self.bundledDirectory = bundledDirectory
    }

    var isReady: Bool { adbPath != nil && scrcpyPath != nil }
    var missingTools: [String] {
        var missing: [String] = []
        if adbPath == nil { missing.append("adb") }
        if scrcpyPath == nil { missing.append("scrcpy") }
        return missing
    }
    var hasHomebrew: Bool { brewPath != nil }

    /// 앱 안에 넣어 둔 도구를 쓰고 있는지.
    func isBundled(_ path: String?) -> Bool {
        guard let path, let bundledDirectory, !bundledDirectory.isEmpty else { return false }
        return (path as NSString).standardizingPath.hasPrefix((bundledDirectory as NSString).standardizingPath + "/")
    }

    var adbLocationLabel: String { locationLabel(adbPath) }
    var scrcpyLocationLabel: String { locationLabel(scrcpyPath) }

    private func locationLabel(_ path: String?) -> String {
        if isBundled(path) { return L10n.t("Bundled", "앱에 내장") }
        return path ?? L10n.t("Not found", "찾지 못함")
    }
    var usesBundledTools: Bool { isBundled(adbPath) && isBundled(scrcpyPath) }
}

enum ToolDiscovery {
    /// 앱 번들 `Contents/Resources/tools`. SwiftPM 개발 실행에서는 없을 수 있다.
    static func bundledDirectory() -> String? {
        let candidates: [String?] = [
            Bundle.main.executablePath,
            CommandLine.arguments.first
        ]
        for candidate in candidates {
            guard let candidate,
                  let directory = BundledTools.directory(forExecutableAt: candidate),
                  BundledTools.isUsable(directory: directory, isExecutable: isExecutable) else { continue }
            return directory
        }
        if let resources = Bundle.main.resourceURL {
            let directory = resources.appendingPathComponent(BundledTools.folderName, isDirectory: true).path
            if BundledTools.isUsable(directory: directory, isExecutable: isExecutable) {
                return directory
            }
        }
        return nil
    }

    static func isExecutable(_ path: String) -> Bool {
        FileManager.default.isExecutableFile(atPath: path)
    }

    /// GUI 앱이 물려받는 PATH 는 `/usr/bin:/bin` 뿐인 경우가 많다.
    /// 사용자의 로그인 셸 PATH 를 읽어 Homebrew·SDK 경로를 함께 본다.
    /// (앱에 도구가 들어 있으면 셸을 띄우지 않는다 — 첫 실행이 훨씬 빠르고 조용하다.)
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
        let bundled = bundledDirectory()
        environment.bundledDirectory = bundled

        var directories: [String] = []
        if let bundled { directories.append(bundled) }
        if bundled == nil {
            // 번들 도구가 없을 때만 로그인 셸을 뒤져 시스템 설치분을 찾는다.
            directories.append(contentsOf: ToolSearch.splitPath(loginShellPATH()))
        }
        directories.append(contentsOf: ToolSearch.splitPath(ProcessInfo.processInfo.environment["PATH"] ?? ""))
        for standard in ["/usr/bin", "/bin"] where !directories.contains(standard) {
            directories.append(standard)
        }
        environment.pathDirectories = directories

        func locate(_ tool: String) -> String? {
            let candidates = ToolSearch.candidatePaths(
                for: tool,
                home: home,
                pathDirectories: directories,
                bundledDirectory: bundled
            )
            return ToolSearch.firstExecutable(in: candidates, isExecutable: isExecutable)
        }

        environment.adbPath = locate(BundledTools.adbName)
        environment.scrcpyPath = locate(BundledTools.scrcpyName)
        environment.brewPath = locate("brew")
        if let bundled {
            let server = BundledTools.serverPath(in: bundled)
            if FileManager.default.isReadableFile(atPath: server) {
                environment.scrcpyServerPath = server
            }
        }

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

import Foundation

/// adb · scrcpy · Homebrew 를 어디서 찾을지 정한다.
///
/// 특정 맥·특정 경로에 묶이지 않도록 로그인 셸의 PATH 를 먼저 보고,
/// 그다음 Homebrew(애플 실리콘·인텔), MacPorts, Android SDK 기본 위치를 차례로 본다.
public enum ToolSearch {
    public static let homebrewAppleSilicon = "/opt/homebrew/bin"
    public static let homebrewIntel = "/usr/local/bin"
    public static let macPorts = "/opt/local/bin"

    /// 실행 파일 이름(adb, scrcpy, brew)에 대한 후보 경로 목록. 중복은 순서를 지켜 제거한다.
    public static func candidatePaths(for tool: String, home: String, pathDirectories: [String]) -> [String] {
        var candidates: [String] = []
        func add(_ path: String) {
            let normalized = (path as NSString).standardizingPath
            guard !normalized.isEmpty, !candidates.contains(normalized) else { return }
            candidates.append(normalized)
        }

        for directory in pathDirectories {
            let trimmed = directory.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            add((trimmed as NSString).appendingPathComponent(tool))
        }

        add("\(homebrewAppleSilicon)/\(tool)")
        add("\(homebrewIntel)/\(tool)")
        add("\(macPorts)/\(tool)")

        if tool == "adb" {
            add("\(home)/Library/Android/sdk/platform-tools/adb")
            add("\(home)/Android/sdk/platform-tools/adb")
            add("/Applications/Android Studio.app/Contents/sdk/platform-tools/adb")
            add("\(homebrewAppleSilicon)/android-platform-tools/adb")
            add("\(homebrewIntel)/android-platform-tools/adb")
        }
        return candidates
    }

    public static func firstExecutable(in candidates: [String], isExecutable: (String) -> Bool) -> String? {
        candidates.first(where: isExecutable)
    }

    /// 로그인 셸 PATH 를 ":" 로 나눈다. GUI 앱은 보통 /usr/bin:/bin 만 물려받기 때문에 필요하다.
    public static func splitPath(_ pathValue: String) -> [String] {
        pathValue
            .split(separator: ":", omittingEmptySubsequences: true)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}

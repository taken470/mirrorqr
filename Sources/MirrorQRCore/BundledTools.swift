import Foundation

/// 앱 번들 안에 함께 넣은 adb · scrcpy · scrcpy-server 를 찾는 규칙.
///
/// 배포본은 `MirrorQR.app/Contents/Resources/tools/` 아래에 도구를 넣는다.
///   tools/adb              (인텔·애플 실리콘 겸용 fat 바이너리)
///   tools/scrcpy           (유니버설) 또는 tools/scrcpy-arm64 · tools/scrcpy-x86_64
///   tools/scrcpy-server    (아키텍처 공통)
///   tools/icons/scrcpy.png · tools/icons/disconnected.png   (scrcpy 창·연결 끊김 아이콘)
///   tools/LICENSES.txt
///
/// 다른 사람 맥에서도 터미널·Homebrew 없이 `.dmg` 하나로 돌아가게 하는 것이 목적이라
/// 번들 안의 도구를 항상 1순위로 보고, 시스템에 설치된 것은 폴백으로만 둔다.
public enum BundledTools {
    public static let folderName = "tools"
    public static let adbName = "adb"
    public static let scrcpyName = "scrcpy"
    public static let serverName = "scrcpy-server"
    public static let licensesName = "LICENSES.txt"

    /// scrcpy 가 창·연결 끊김 아이콘을 찾는 폴더(`tools/icons`)와 그 안의 파일 이름.
    /// scrcpy 5.x 는 `SCRCPY_ICON_DIR` 에서 이 두 파일을 찾고, 없으면
    /// `ERROR: Could not load disconnected icon` 같은 줄을 남긴다 (`app/src/icon.h`).
    public static let iconsFolderName = "icons"
    public static let windowIconName = "scrcpy.png"
    public static let disconnectedIconName = "disconnected.png"

    /// 배포본의 `tools/`(그리고 DMG 루트)에 함께 넣는 고지·소스 문서.
    /// LICENSES.txt 가 이 문서들을 가리키므로, 하나라도 빠지면 참조가 깨진다.
    public static let noticeDocumentNames = [
        "LICENSES.txt",
        "LICENSE-scrcpy.txt",
        "NOTICE-adb.txt",
        "LICENSE-LGPL-2.1.txt",
        "LICENSE-dav1d.txt",
        "LICENSE-SDL3.txt",
        "LICENSE-zlib.txt",
        "SOURCES.txt"
    ]

    /// 실행 파일 경로에서 `.app/Contents/Resources/tools` 를 계산한다.
    /// `/Applications/MirrorQR.app/Contents/MacOS/MirrorQR` → `/Applications/MirrorQR.app/Contents/Resources/tools`
    public static func directory(forExecutableAt executablePath: String) -> String? {
        guard !executablePath.isEmpty else { return nil }
        let executable = URL(fileURLWithPath: executablePath).standardizedFileURL
        let contents = executable.deletingLastPathComponent().deletingLastPathComponent()
        guard contents.lastPathComponent == "Contents" else { return nil }
        let tools = contents
            .appendingPathComponent("Resources", isDirectory: true)
            .appendingPathComponent(folderName, isDirectory: true)
            .standardizedFileURL
        return tools.path
    }

    /// 이 맥에서 실행 중인 앱 슬라이스에 맞는 파일 이름 접미사. 앞에 오는 것을 먼저 본다.
    public static var hostArchSuffixes: [String] {
        #if arch(arm64)
        return ["arm64", "aarch64"]
        #elseif arch(x86_64)
        return ["x86_64"]
        #else
        return []
        #endif
    }

    /// `tools/` 안에서 도구를 찾을 후보 경로.
    ///
    /// - adb: 공식 배포본이 인텔·애플 실리콘 겸용 fat 바이너리라 이름 그대로가 1순위.
    /// - scrcpy: lipo 로 합치지 못한 빌드에서는 아키텍처별 파일을 먼저 본다
    ///   (합친 빌드에서는 이름 그대로 하나뿐이라 그 파일을 쓴다).
    public static func candidates(named name: String, in directory: String) -> [String] {
        let plain = "\(directory)/\(name)"
        var archSpecific: [String] = []
        for suffix in hostArchSuffixes {
            archSpecific.append("\(directory)/\(name)-\(suffix)")
        }
        if name == adbName {
            return [plain] + archSpecific
        }
        return archSpecific + [plain]
    }

    /// `scrcpy-server` 는 모든 아키텍처가 같은 파일을 쓴다.
    public static func serverPath(in directory: String) -> String {
        "\(directory)/\(serverName)"
    }

    /// `tools/` 안의 아이콘 폴더 경로.
    public static func iconDirectory(in toolsDirectory: String) -> String {
        "\(toolsDirectory)/\(iconsFolderName)"
    }

    /// scrcpy 에 넘길 `SCRCPY_ICON_DIR` 값.
    ///
    /// 창 아이콘이 실제로 있어야 돌려준다 — 없으면 환경변수를 주지 않고
    /// `ScrcpyLog` 가 아이콘 오류 줄을 걸러 낸다.
    public static func iconDirectory(in toolsDirectory: String, exists: (String) -> Bool) -> String? {
        guard !toolsDirectory.isEmpty else { return nil }
        let directory = iconDirectory(in: toolsDirectory)
        guard exists("\(directory)/\(windowIconName)") else { return nil }
        return directory
    }

    public static func licensesPath(in directory: String) -> String {
        "\(directory)/\(licensesName)"
    }

    /// `directory` 안에 실제로 있는 고지·소스 문서의 경로만, 위 목록 순서대로 돌려준다.
    public static func noticeDocuments(in directory: String, exists: (String) -> Bool) -> [String] {
        noticeDocumentNames
            .map { "\(directory)/\($0)" }
            .filter(exists)
    }

    /// 도구를 넣어 둔 폴더인지 (adb·scrcpy 가 실제로 있는지) 확인한다.
    public static func isUsable(directory: String, isExecutable: (String) -> Bool) -> Bool {
        guard !directory.isEmpty else { return false }
        let adb = candidates(named: adbName, in: directory).first(where: isExecutable)
        let scrcpy = candidates(named: scrcpyName, in: directory).first(where: isExecutable)
        return adb != nil && scrcpy != nil
    }
}

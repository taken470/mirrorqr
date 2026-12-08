import Foundation

/// 앱·번들 정보의 단일 출처. build/ci_macos.sh 가 이 파일에서 값을 읽는다.
public enum MirrorQRVersion {
    public static let version = "1.2.7"
    public static let build = "11"
    public static let bundleIdentifier = "kr.yeonhwa.mirrorqr"
    public static let appName = "MirrorQR"
    public static let displayName = "MirrorQR"
    /// 창·사이드바에 쓰는 한 줄 소개 (시스템 언어를 따른다).
    public static var tagline: String {
        L10n.t("Android on your Mac, in one scan", "폰 화면을, 한 번의 스캔으로")
    }
    /// 앱에 함께 들어 있는 adb · scrcpy 의 버전 (안내·진단 화면 표시용).
    public static let bundledScrcpyVersion = "5.0.1"
    public static let copyright = "© 2026 MirrorQR Contributors"
}

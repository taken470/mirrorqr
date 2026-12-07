import Foundation

/// 앱·번들 정보의 단일 출처. build/ci_macos.sh 가 이 파일에서 값을 읽는다.
public enum DroidQRVersion {
    public static let version = "1.1.0"
    public static let build = "2"
    public static let bundleIdentifier = "kr.yeonhwa.droidqr"
    public static let appName = "DroidQR"
    public static let displayName = "DroidQR"
    public static let tagline = "폰 화면을, 한 번의 스캔으로"
    /// 앱에 함께 들어 있는 adb · scrcpy 의 버전 (안내·진단 화면 표시용).
    public static let bundledScrcpyVersion = "5.0.1"
}

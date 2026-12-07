import Foundation

/// 맥에서 고른 파일을 폰의 Download 폴더로 보내는 규칙.
///
/// `adb push` 는 파일 이름을 그대로 받으므로, 경로 구분자나 제어 문자만 걸러 낸다.
/// 사진·영상·음원은 전송 뒤 미디어 스캔을 알려 갤러리·미디어 앱에 바로 보이게 한다.
public enum FileTransfer {
    public static let remoteDirectory = "/sdcard/Download"

    /// 미디어 스캔(갤러리 반영)을 알릴 확장자.
    public static let mediaExtensions: Set<String> = [
        "jpg", "jpeg", "png", "gif", "webp", "heic", "heif", "bmp", "tif", "tiff", "dng",
        "mp4", "mov", "m4v", "mkv", "webm", "3gp", "avi",
        "mp3", "m4a", "aac", "wav", "flac", "ogg", "opus", "amr"
    ]

    /// 폰에 저장할 때 쓸 안전한 파일 이름.
    public static func sanitize(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let replaced = trimmed
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        let cleaned = replaced.filter { character in
            !character.unicodeScalars.contains { scalar in
                scalar.value < 0x20 || scalar.value == 0x7f
            }
        }
        let fallback = cleaned.isEmpty ? "file" : cleaned
        // "." / ".." 는 파일 이름으로 쓸 수 없다.
        return fallback == "." || fallback == ".." ? "file" : fallback
    }

    /// 사람이 읽는 파일 크기 문구 (`845 B`, `1.5 KB`, `12.0 MB`).
    /// 1024 로 나누고, 10 미만이면 소수 한 자리, 그 이상은 정수로 적는다.
    public static func byteText(_ bytes: Int64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var value = Double(max(bytes, 0))
        var index = 0
        while value >= 1024, index < units.count - 1 {
            value /= 1024
            index += 1
        }
        if index == 0 { return "\(Int(value)) B" }
        let text = value < 10 ? String(format: "%.1f", value) : String(format: "%.0f", value)
        return "\(text) \(units[index])"
    }

    /// `adb push` 가 받을 폰 안 경로.
    public static func remotePath(for fileName: String) -> String {
        "\(remoteDirectory)/\(sanitize(fileName))"
    }

    public static func isMedia(_ fileName: String) -> Bool {
        let ext = (sanitize(fileName) as NSString).pathExtension.lowercased()
        return mediaExtensions.contains(ext)
    }

    /// 미디어 스캔 브로드캐스트가 받는 `file://` 주소.
    public static func mediaScanURL(for remotePath: String) -> String {
        "file://\(remotePath)"
    }

    /// `adb push` 인자.
    public static func pushArguments(serial: String, localPath: String, remotePath: String) -> [String] {
        ["-s", serial, "push", localPath, remotePath]
    }

    /// `am broadcast … MEDIA_SCANNER_SCAN_FILE` 인자 (셸을 거치지 않고 그대로 넘긴다).
    public static func mediaScanArguments(serial: String, remotePath: String) -> [String] {
        [
            "-s", serial, "shell", "am", "broadcast",
            "-a", "android.intent.action.MEDIA_SCANNER_SCAN_FILE",
            "-d", mediaScanURL(for: remotePath)
        ]
    }
}

import Foundation

/// QR 로 만든 서비스 이름과, 같은 네트워크에서 들리는 `_adb-tls-pairing._tcp` 이름을 견준다.
///
/// 폰은 QR 의 `S:` 값을 그대로 mDNS 서비스 이름으로 광고한다. 그런데 같은 와이파이에는
/// 예전에 스캔한 QR(`MirrorQR-0000`), 다른 앱의 페어링 세션, 「페어링 코드로 기기 페어링」이
/// 남긴 `adb-…` 서비스가 함께 떠 있을 수 있다. 이런 서비스에 먼저 `adb pair`를 걸면
/// 비밀번호가 달라 wrongPassword 로 끝나고, 정작 지금 QR 과는 페어링하지 못한다.
///
/// 그래서 **QR 의 서비스 이름과 같은 서비스에만** 자동 페어링을 건다.
public enum PairingServiceMatch {
    /// 두 이름이 같은 페어링 서비스인지.
    ///
    /// 앞뒤 공백, 대소문자, mDNS 가 붙이는 `.local` · 끝점(.)은 무시한다.
    /// 이름 뒤에 꼬리표가 붙은 경우(`MirrorQR-4821 (2)`)만 같은 서비스로 보고,
    /// 글자나 숫자가 이어지는 다른 이름(`MirrorQR-48211`, `adb-…`)은 다른 서비스로 본다.
    public static func matches(_ name: String, expected: String) -> Bool {
        let lhs = normalized(name)
        let rhs = normalized(expected)
        guard !lhs.isEmpty, !rhs.isEmpty else { return false }
        if lhs == rhs { return true }
        guard lhs.hasPrefix(rhs) else { return false }
        guard let next = lhs.dropFirst(rhs.count).first else { return true }
        return !(next.isLetter || next.isNumber || next == "-")
    }

    /// QR 과 다른 페어링 서비스를 봤을 때 `최근 기록` 에 남길 한 줄. 같은 서비스면 nil.
    public static func ignoredNotice(name: String, expected: String) -> String? {
        guard !matches(name, expected: expected) else { return nil }
        return L10n.t(
            "Ignored another pairing service — \(name) · waiting for \(expected)",
            "다른 페어링 서비스는 건너뜁니다 — \(name) · \(expected) 기다리는 중"
        )
    }

    private static func normalized(_ value: String) -> String {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        while text.hasSuffix(".") {
            text.removeLast()
        }
        if text.hasSuffix(".local") {
            text.removeLast(".local".count)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

import CryptoKit
import Foundation

/// 내려받은 업데이트 파일이 배포 피드(`control.json`)에 적힌 것과 같은지 확인한다.
///
/// 검증값이 다르면 앱을 바꾸지 않는다 — 중간에 바뀐 파일·덜 받은 파일로 설치하지 않도록.
public enum UpdateDigest {
    /// 데이터의 sha256 (소문자 16진수 64자리).
    public static func sha256(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// 파일의 sha256 — 큰 zip 도 한 번에 다 올리지 않고 1MB 씩 읽는다.
    public static func sha256(ofFileAt url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// 파일이 기대한 검증값과 같은가. 다르면 `false` (설치를 멈추는 신호).
    public static func matches(_ fileURL: URL, expected: String) throws -> Bool {
        let actual = try sha256(ofFileAt: fileURL)
        return actual.caseInsensitiveCompare(expected.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
    }

    /// `control.json` 의 `sha256` 칸으로 쓸 수 있는 형식인가 (64자리 16진수).
    public static func isSHA256Hex(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 64 else { return false }
        return trimmed.allSatisfy { $0.isHexDigit }
    }
}

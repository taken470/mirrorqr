import Foundation

/// 다른 곳에 설치된 adb(예: Homebrew·Android Studio·예전 DroidQR)가 이미 서버를 잡고 있어
/// 내장 adb 가 붙지 못하는 상태. 이때는 키보드·연결이 통째로 먹히지 않는 일이 생긴다.
///
/// `adb` 는 출력으로 원인을 알려 준다.
///   - `adb server version (41) doesn't match this client (39)`
///   - `error: could not install *smartsocket* listener: Address already in use`
///   - `cannot connect to daemon` / `failed to start daemon`
public struct AdbConflict: Equatable {
    /// 감지 근거가 된 줄들 (화면·기록에 그대로 보여 준다).
    public let evidence: [String]

    public init(evidence: [String] = []) {
        self.evidence = evidence
    }

    public static let none = AdbConflict()

    public var isDetected: Bool { !evidence.isEmpty }
    public var summary: String { evidence.first ?? "" }
}

public enum AdbConflictDetector {
    /// adb 출력에서 서버 충돌을 알리는 표지를 찾는다 (대소문자 무시).
    public static let markers: [String] = [
        "doesn't match this client",
        "does not match this client",
        "could not install *smartsocket* listener",
        "address already in use",
        "cannot connect to daemon",
        "failed to start daemon",
        "adb server didn't ack",
        "adb server didn't ACK",
        "adb server is out of date",
        "another adb server",
        "protocol fault"
    ]

    public static func detect(in output: String) -> AdbConflict {
        let lines = output
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var evidence: [String] = []
        for line in lines {
            let lower = line.lowercased()
            if markers.contains(where: { lower.contains($0.lowercased()) }) {
                if !evidence.contains(line) { evidence.append(line) }
            }
        }
        return AdbConflict(evidence: evidence)
    }

    /// `ps` 출력에서 이 앱의 adb 가 아닌 adb 프로세스를 골라낸다.
    /// (다른 경로의 adb 가 서버를 잡고 있으면 그것이 충돌 원인이다.)
    public static func foreignProcesses(inPS output: String, excluding ourPaths: [String]) -> [String] {
        let normalizedOurs = ourPaths
            .map { ($0 as NSString).standardizingPath }
            .filter { !$0.isEmpty }

        var found: [String] = []
        for rawLine in output.split(separator: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let lower = line.lowercased()
            // adb 실행 파일 자체이거나 adb 가 띄운 서버(fork-server)만 본다.
            guard lower.contains("adb") else { continue }
            guard lower.contains("fork-server") || lower.contains("adb start-server")
                || lower.contains("/adb ") || lower.hasSuffix("/adb") else { continue }
            guard !normalizedOurs.contains(where: { line.contains($0) }) else { continue }
            // grep·ps 자기 자신은 뺀다.
            guard !lower.contains("grep") else { continue }
            found.append(line)
        }
        return found
    }
}

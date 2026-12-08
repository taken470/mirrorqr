import Foundation

/// adb 데몬을 내렸다가 다시 올리는 순서 — 앱과 자체 점검이 같은 값을 쓴다.
///
/// v1.2.6 실기: 앱을 자동 업데이트로 여러 번 갈아 끼우는 동안 백그라운드에서 돌던 옛 `adb`
/// 데몬(`127.0.0.1:5037`)이 남아, 새 앱의 `adb pair` 가
/// `error: protocol fault (couldn't read status message): Undefined error: 0` 으로 0초 만에
/// 끊겼다. 앱을 ⌘Q 로 닫아도 adb 데몬은 남으므로, 페어링이 그렇게 끊기면 데몬을 확실히
/// 내렸다 올려야 한다.
public enum AdbRestart {
    public static let kill = "kill-server"
    public static let start = "start-server"

    /// `kill-server` 뒤 다시 띄우기까지 기다리는 시간.
    public static let delay: TimeInterval = 0.5

    /// 재시작 과정을 `최근 기록` 에 남길 한 줄.
    public static func logLine(step: String, output: String) -> String {
        let first = AdbServerNote.firstLine(of: output)
        return first.isEmpty ? "adb \(step)" : "adb \(step) — \(first)"
    }
}

/// `adb pair` 가 끊겼을 때 adb 데몬을 다시 시작해 볼 만한지 판단한다.
public enum PairingRecovery {
    /// 폰이 아니라 **맥 쪽 adb 데몬·TLS 핸드셰이크**가 원인일 수 있는 오류 문구.
    /// 실기에서 확인한 문구를 그대로 넣어 둔다. adb 빌드에 따라 따옴표가 곧은것(`'`)과
    /// 굽은것(`’`)으로 갈리므로, 앞말 없이 가운데 구절만 본다.
    public static let transientMarkers = [
        "protocol fault",
        "read status message",
        "undefined error"
    ]

    /// 이 출력이 데몬·핸드셰이크 때문에 끊긴 것처럼 보이는지.
    public static func looksTransient(_ text: String) -> Bool {
        let lower = text.lowercased()
        return transientMarkers.contains { lower.contains($0) }
    }

    /// 실패한 페어링을 `adb kill-server` → 0.5초 → 한 번 더 시도할지.
    ///
    /// 비밀번호 오류·연결 거부는 adb 를 다시 띄워도 달라지지 않으므로 재시도하지 않는다.
    /// (재시도는 **한 번만** — 같은 실패를 되풀이하지 않는다.)
    public static func shouldRestartServer(after result: PairingResult) -> Bool {
        switch result {
        case .success, .wrongPassword, .unreachable:
            return false
        case .protocolFault(let detail), .unknown(let detail):
            return looksTransient(detail)
        }
    }
}

/// Bonjour 가 페어링 서비스를 알아낸 직후에는 폰의 TLS 페어링 소켓이 아직 준비되지 않았을
/// 수 있다. 그때 바로 `adb pair` 를 걸면 초기 핸드셰이크가 끊기므로, 잠깐(0.4초) 기다렸다가
/// **한 번만** 건다. 같은 주소가 거듭 들려도(1초 폴링·Bonjour 재통지) 중복으로 걸지 않는다.
public struct PairingDebounce {
    /// 폰이 페어링 소켓을 열 시간.
    public static let delay: TimeInterval = 0.4

    private var pending: Endpoint?

    public init() {}

    public var isPending: Bool { pending != nil }

    /// 새로 들린 주소를 예약한다.
    /// - 같은 주소가 이미 예약돼 있으면 `false` (중복 호출 — 부른 쪽은 아무것도 하지 않는다).
    /// - 다른 주소면 예약을 바꾸고 `true` (부른 쪽은 예전 타이머를 취소하고 새로 건다).
    public mutating func offer(_ endpoint: Endpoint) -> Bool {
        guard pending != endpoint else { return false }
        pending = endpoint
        return true
    }

    /// 예약한 타이머가 불렸다. 예약이 남아 있으면 `true` 이고 예약을 비운다.
    /// (그 사이 취소·초기화됐으면 `false` — 페어링을 걸지 않는다.)
    public mutating func fire() -> Bool {
        guard pending != nil else { return false }
        pending = nil
        return true
    }

    public mutating func clear() {
        pending = nil
    }
}

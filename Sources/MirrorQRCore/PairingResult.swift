import Foundation

/// `adb pair` 결과를 사용자가 읽을 수 있는 상태로 바꾼다.
public enum PairingResult: Equatable {
    case success(Endpoint)
    case wrongPassword
    case unreachable(detail: String)
    case protocolFault(detail: String)
    case unknown(detail: String)

    public var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }

    public var headline: String {
        switch self {
        case .success(let endpoint):
            return L10n.t("Paired · \(endpoint.text)", "페어링 완료 · \(endpoint.text)")
        case .wrongPassword:
            return L10n.t("That code doesn't match", "비밀번호가 맞지 않아요")
        case .unreachable:
            return L10n.t("Can't reach the phone", "폰에 닿지 않아요")
        case .protocolFault:
            return L10n.t("Pairing was interrupted", "페어링이 중간에 끊겼어요")
        case .unknown:
            return L10n.t("Couldn't pair", "페어링하지 못했어요")
        }
    }

    public var guidance: String {
        switch self {
        case .success:
            return L10n.t(
                "Now, on the same Wi-Fi, the app finds the phone and connects for you.",
                "이제 같은 와이파이에 있으면 앱이 폰을 자동으로 찾아 연결합니다."
            )
        case .wrongPassword:
            return L10n.t(
                "Type the 6-digit code shown on the phone exactly. With a QR, make a new QR and scan it again.",
                "폰에 뜬 6자리 코드를 그대로 입력해 주세요. QR로 할 때는 QR을 다시 만들어 스캔하세요."
            )
        case .unreachable:
            return L10n.t(
                "Check that the phone and the Mac are on the same Wi-Fi, and that the router's client isolation (AP isolation) is off.",
                "폰과 맥이 같은 와이파이인지, 공유기의 기기 간 통신 차단(AP 격리)이 켜져 있지 않은지 확인해 주세요."
            )
        case .protocolFault:
            return L10n.t(
                "Press “Restart adb” under Mac tools, then open the phone's wireless debugging screen again and scan a new QR. Plugging the phone in over USB once also clears it.",
                "「맥 도구」의 「adb 재시작」을 눌러 adb를 다시 띄운 뒤, 폰의 무선 디버깅 화면을 다시 열고 QR을 새로 만들어 스캔해 주세요. 폰을 USB로 한 번 연결해도 풀립니다."
            )
        case .unknown:
            return L10n.t(
                "Turn the phone's wireless debugging off and on, then try again.",
                "폰의 무선 디버깅을 껐다 켠 뒤 다시 시도해 주세요."
            )
        }
    }

    /// 로그에 남길 원문(없으면 빈 문자열).
    public var detailText: String {
        switch self {
        case .success: return ""
        case .wrongPassword: return "wrong password"
        case .unreachable(let detail), .protocolFault(let detail), .unknown(let detail): return detail
        }
    }

    public static func parse(exitCode: Int32, output: String) -> PairingResult {
        let text = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = text.lowercased()

        if let range = text.range(of: "Successfully paired to") {
            let tail = text[range.upperBound...].trimmingCharacters(in: .whitespaces)
            let address = tail.split(separator: " ").first.map(String.init) ?? ""
            if let endpoint = Endpoint.parse(address) {
                return .success(endpoint)
            }
            return .unknown(detail: text)
        }

        if lower.contains("wrong password") {
            return .wrongPassword
        }
        if lower.contains("failed:") && lower.contains("pairing") {
            return .wrongPassword
        }
        if lower.contains("connection refused") || lower.contains("failed to connect")
            || lower.contains("no route to host") || lower.contains("timed out") {
            return .unreachable(detail: text)
        }
        // 실기(v1.2.6)에서 나온 문구: `error: protocol fault (couldn't read status message):
        // Undefined error: 0` — 데몬·핸드셰이크가 끊긴 경우라 adb 재시작으로 풀린다.
        if lower.contains("protocol fault") || lower.contains("connection reset")
            || lower.contains("couldn't read status message") || lower.contains("undefined error") {
            return .protocolFault(detail: text)
        }
        if exitCode == 0 {
            return .unknown(detail: text.isEmpty ? L10n.t("no output", "출력 없음") : text)
        }
        return .unknown(detail: text)
    }
}

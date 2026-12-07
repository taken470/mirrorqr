import Foundation

/// QR 코드 한 장에 담기는 무선 디버깅 페어링 자격 증명.
public struct PairingCredentials: Equatable {
    public let serviceName: String
    public let password: String

    public init(serviceName: String, password: String) {
        self.serviceName = serviceName
        self.password = password
    }
}

/// Android 의 "QR 코드로 기기 페어링"이 읽는 WIFI 형식 페이로드.
///
/// 폰이 이 QR을 스캔하면 `S:` 의 서비스 이름으로 `_adb-tls-pairing._tcp`
/// mDNS 서비스를 광고하고, 맥은 그 이름을 찾아 `P:` 의 비밀번호로 `adb pair`를 실행한다.
public enum QRPayload {
    public static let servicePrefix = "MirrorQR-"

    public static func make(serviceName: String, password: String) -> String {
        "WIFI:T:ADB;S:\(escape(serviceName));P:\(escape(password));;"
    }

    public static func make(_ credentials: PairingCredentials) -> String {
        make(serviceName: credentials.serviceName, password: credentials.password)
    }

    /// Android 의 Wi-Fi QR 파서는 `\`, `;`, `,`, `:` 앞의 역슬래시만 이스케이프로 읽는다.
    public static func escape(_ value: String) -> String {
        var out = ""
        for character in value {
            switch character {
            case "\\", ";", ",", ":":
                out.append("\\")
                out.append(character)
            default:
                out.append(character)
            }
        }
        return out
    }

    /// 헷갈리는 글자(0/o, 1/l)를 뺀 한 번용 자격 증명.
    public static func credentials<R: RandomNumberGenerator>(using generator: inout R) -> PairingCredentials {
        let digits = Array("0123456789")
        let letters = Array("abcdefghijkmnpqrstuvwxyz23456789")
        var suffix = ""
        for _ in 0..<4 {
            suffix.append(digits.randomElement(using: &generator) ?? "0")
        }
        var password = ""
        for _ in 0..<10 {
            password.append(letters.randomElement(using: &generator) ?? "a")
        }
        return PairingCredentials(serviceName: servicePrefix + suffix, password: password)
    }

    public static func credentials() -> PairingCredentials {
        var generator = SystemRandomNumberGenerator()
        return credentials(using: &generator)
    }

    /// 페이로드 형태가 기대와 같은지 (S: · P: 가 모두 있는지) 확인한다.
    public static func isWellFormed(_ payload: String) -> Bool {
        payload.hasPrefix("WIFI:T:ADB;")
            && payload.contains(";S:")
            && payload.contains(";P:")
            && payload.hasSuffix(";;")
    }
}

import Foundation

/// `호스트:포트` 표기(IPv6 는 브래킷)를 다루는 작은 값 타입.
public struct Endpoint: Equatable, Hashable {
    public let host: String
    public let port: Int

    public init(host: String, port: Int) {
        self.host = host
        self.port = port
    }

    /// `192.168.0.5:37123`, `[fe80::1]:37123` → Endpoint
    public static func parse(_ text: String) -> Endpoint? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("[") {
            guard let close = trimmed.firstIndex(of: "]") else { return nil }
            let host = String(trimmed[trimmed.index(after: trimmed.startIndex)..<close])
            let rest = trimmed[trimmed.index(after: close)...]
            guard rest.hasPrefix(":") else { return nil }
            let portText = rest.dropFirst()
            guard let port = Int(portText) else { return nil }
            return Endpoint(host: host, port: port)
        }
        guard let separator = trimmed.lastIndex(of: ":") else { return nil }
        let host = String(trimmed[trimmed.startIndex..<separator])
        let portText = trimmed[trimmed.index(after: separator)...]
        guard !host.isEmpty, !host.contains(":"), let port = Int(portText) else { return nil }
        return Endpoint(host: host, port: port)
    }

    /// `adb pair` · `adb connect` 가 받는 표기.
    public var text: String {
        host.contains(":") ? "[\(host)]:\(port)" : "\(host):\(port)"
    }

    /// IPv4 주소인지 (같은 폰의 페어링/연결 포트를 짝지을 때 사용).
    public var isIPv4: Bool {
        let parts = host.split(separator: ".")
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { part in
            guard let value = Int(part) else { return false }
            return value >= 0 && value <= 255
        }
    }
}

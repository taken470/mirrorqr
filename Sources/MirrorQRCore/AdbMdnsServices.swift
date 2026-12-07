import Foundation

/// `adb mdns services` 가 알려 주는 광고된 서비스.
///
/// 예)
/// ```
/// List of discovered mdns services
/// adb-R58M12345	_adb-tls-pairing._tcp	192.168.0.5:37123
/// ```
public struct MdnsService: Equatable, Identifiable {
    public let name: String     // 광고 이름 (QR의 S: 값과 같다)
    public let type: String     // _adb-tls-pairing._tcp / _adb-tls-connect._tcp
    public let endpoint: Endpoint

    public init(name: String, type: String, endpoint: Endpoint) {
        self.name = name
        self.type = type
        self.endpoint = endpoint
    }

    public var id: String { "\(type)|\(name)|\(endpoint.text)" }
    public var isPairing: Bool { type.contains("_adb-tls-pairing") }
    public var isConnect: Bool { type.contains("_adb-tls-connect") }
    public var isWirelessDebugging: Bool { isPairing || isConnect }
}

public enum MdnsServiceParser {
    public static func parse(_ output: String) -> [MdnsService] {
        var services: [MdnsService] = []
        var seen = Set<String>()
        for line in output.split(separator: "\n", omittingEmptySubsequences: false) {
            guard let service = parseLine(String(line)), !seen.contains(service.id) else { continue }
            seen.insert(service.id)
            services.append(service)
        }
        return services
    }

    public static func parseLine(_ rawLine: String) -> MdnsService? {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        guard !line.isEmpty else { return nil }
        let lower = line.lowercased()
        guard !lower.hasPrefix("list of discovered") else { return nil }
        guard !lower.hasPrefix("adb server") else { return nil }
        guard lower.contains("_tcp") else { return nil }

        let tokens = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        guard tokens.count >= 3 else { return nil }
        let endpointToken = tokens[tokens.count - 1]
        let typeToken = tokens[tokens.count - 2]
        let name = tokens[0..<(tokens.count - 2)].joined(separator: " ")
        guard let endpoint = Endpoint.parse(endpointToken) else { return nil }
        return MdnsService(name: name, type: normalizeType(typeToken), endpoint: endpoint)
    }

    /// `_adb-tls-pairing._tcp.` / `_adb-tls-pairing._tcp.local.` → `_adb-tls-pairing._tcp`
    public static func normalizeType(_ type: String) -> String {
        var value = type
        if value.hasSuffix(".") { value.removeLast() }
        if value.hasSuffix(".local") { value.removeLast(6) }
        return value
    }
}

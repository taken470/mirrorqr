import Foundation

/// `adb devices -l` 한 줄이 뜻하는 기기.
public struct AdbDevice: Equatable, Identifiable {
    public let id: String            // 일련번호(USB) 또는 ip:port(무선)
    public let state: String         // device / offline / unauthorized / ...
    public let model: String?
    public let product: String?
    public let transportID: Int?

    public init(id: String, state: String, model: String? = nil, product: String? = nil, transportID: Int? = nil) {
        self.id = id
        self.state = state
        self.model = model
        self.product = product
        self.transportID = transportID
    }

    public var endpoint: Endpoint? { Endpoint.parse(id) }
    public var isWireless: Bool { endpoint != nil }
    public var isUsable: Bool { state == "device" }
    public var isUnauthorized: Bool { state == "unauthorized" }

    /// `SM_G973N` → `SM G973N`
    public var displayName: String {
        if let model, !model.isEmpty {
            return model.replacingOccurrences(of: "_", with: " ")
        }
        if isWireless { return L10n.t("Wireless device", "무선 기기") }
        return id
    }

    public var connectionLabel: String {
        isWireless ? L10n.t("Wi-Fi", "무선") : "USB"
    }
}

public enum AdbDevicesParser {
    private static let knownStates: Set<String> = [
        "device", "offline", "unauthorized", "bootloader", "recovery",
        "sideload", "rescue", "host", "no", "authorizing", "connecting"
    ]

    /// `adb devices -l` 출력에서 기기 목록을 뽑는다.
    /// 데몬 안내문, "List of devices attached", `* daemon ...` 같은 잡음은 건너뛴다.
    public static func parse(_ output: String) -> [AdbDevice] {
        var devices: [AdbDevice] = []
        var seen = Set<String>()
        for rawLine in output.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            guard !line.hasPrefix("*") else { continue }
            guard !line.lowercased().hasPrefix("list of devices") else { continue }
            guard !line.lowercased().hasPrefix("adb server") else { continue }
            guard !line.lowercased().hasPrefix("error") else { continue }
            guard !line.lowercased().hasPrefix("failed") else { continue }
            guard !line.lowercased().hasPrefix("cannot") else { continue }
            guard let device = parseLine(line), !seen.contains(device.id) else { continue }
            seen.insert(device.id)
            devices.append(device)
        }
        return devices
    }

    public static func parseLine(_ line: String) -> AdbDevice? {
        let tokens = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        guard tokens.count >= 2 else { return nil }
        let id = tokens[0]
        var state = tokens[1]
        var rest = Array(tokens.dropFirst(2))

        // `adb devices` (without -l) 는 `no permissions (...)` 처럼 상태 뒤에 설명이 붙는다.
        if state == "no" {
            state = "no permissions"
            rest = []
        }
        guard knownStates.contains(state) || state == "no permissions" else { return nil }

        var model: String?
        var product: String?
        var transportID: Int?
        for token in rest {
            guard let separator = token.firstIndex(of: ":") else { continue }
            let key = String(token[token.startIndex..<separator])
            let value = String(token[token.index(after: separator)...])
            switch key {
            case "model": model = value
            case "product": product = value
            case "transport_id": transportID = Int(value)
            default: break
            }
        }
        return AdbDevice(id: id, state: state, model: model, product: product, transportID: transportID)
    }
}

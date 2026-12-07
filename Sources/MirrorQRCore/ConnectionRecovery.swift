import Foundation

/// 무선 디버깅이 껐다 켜져 포트가 바뀌었을 때(예: 34887 → 45337) 생기는
/// 「옛 주소가 offline 으로 남아 scrcpy 가 Server connection failed 로 죽는」 문제를 정리한다.
///
/// 규칙:
/// - 무선 기기 중 `offline` 은 adb 목록에서 지운다(`adb disconnect`).
/// - `_adb-tls-connect._tcp` mDNS 가 알려 준 현재 주소 중, 아직 붙어 있지 않은 곳에 `adb connect` 한다.
public enum DeviceRecovery {
    /// 끊긴 채로 목록에 남아 있는 무선 기기.
    public static func isStale(_ device: AdbDevice) -> Bool {
        guard device.isWireless else { return false }
        switch device.state {
        case "offline", "connecting", "authorizing":
            return true
        default:
            return false
        }
    }

    public static func staleWirelessSerials(in devices: [AdbDevice]) -> [String] {
        devices.filter(isStale).map(\.id)
    }

    /// 새로 붙여야 할 무선 주소. 이미 `device` 상태로 붙어 있는 주소는 뺀다.
    public static func connectTargets(devices: [AdbDevice], services: [MdnsService]) -> [Endpoint] {
        let live = Set(devices.filter { $0.isUsable }.map(\.id))
        var targets: [Endpoint] = []
        for service in services where service.isConnect {
            let text = service.endpoint.text
            guard !live.contains(text) else { continue }
            guard !targets.contains(where: { $0.text == text }) else { continue }
            targets.append(service.endpoint)
        }
        return targets
    }

    /// 지금 목록에서 고를 만한 기기. 마지막에 쓰던 기기 → 같은 IP의 새 포트 → 첫 사용 가능 기기.
    public static func bestDevice(in devices: [AdbDevice], preferredSerial: String?) -> AdbDevice? {
        let usable = devices.filter { $0.isUsable }
        if let preferredSerial, let exact = usable.first(where: { $0.id == preferredSerial }) {
            return exact
        }
        if let preferredSerial,
           let endpoint = Endpoint.parse(preferredSerial),
           let sameHost = usable.first(where: { $0.endpoint?.host == endpoint.host }) {
            return sameHost
        }
        return usable.first
    }

    /// 포트가 바뀐 같은 폰의 새 주소. (mDNS 연결 서비스 중 IP가 같은 것)
    public static func replacement(for serial: String, services: [MdnsService]) -> Endpoint? {
        guard let endpoint = Endpoint.parse(serial) else { return nil }
        let candidates = services.filter { $0.isConnect && $0.endpoint.host == endpoint.host }
        if let differentPort = candidates.first(where: { $0.endpoint.text != serial }) {
            return differentPort.endpoint
        }
        return candidates.first?.endpoint
    }
}

/// 한 번의 점검에서 무엇을 할지 미리 계산해 둔 것.
public struct WirelessRecoveryPlan: Equatable {
    public let staleSerials: [String]
    public let connectTargets: [Endpoint]

    public init(staleSerials: [String], connectTargets: [Endpoint]) {
        self.staleSerials = staleSerials
        self.connectTargets = connectTargets
    }

    public var needsAction: Bool { !staleSerials.isEmpty || !connectTargets.isEmpty }
}

extension DeviceRecovery {
    public static func plan(devices: [AdbDevice], services: [MdnsService]) -> WirelessRecoveryPlan {
        WirelessRecoveryPlan(
            staleSerials: staleWirelessSerials(in: devices),
            connectTargets: connectTargets(devices: devices, services: services)
        )
    }
}

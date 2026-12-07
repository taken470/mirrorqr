import Foundation
import MirrorQRCore

struct BonjourInstance: Equatable {
    let name: String
    let endpoint: Endpoint
}

/// `_adb-tls-pairing._tcp` / `_adb-tls-connect._tcp` 를 macOS Bonjour 로 감시한다.
/// adb 데몬의 mDNS(`adb mdns services`)와 별개로, 앱이 직접 서비스를 해석한다.
final class BonjourBrowser: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
    let type: String
    private let browser = NetServiceBrowser()
    private var services: [NetService] = []
    private var isRunning = false

    var onInstance: ((BonjourInstance) -> Void)?

    init(type: String) {
        self.type = type
        super.init()
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        browser.delegate = self
        browser.searchForServices(ofType: "\(type).", inDomain: "local.")
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        browser.stop()
        services.forEach { $0.stop() }
        services.removeAll()
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        guard !services.contains(where: { $0.name == service.name }) else { return }
        services.append(service)
        service.delegate = self
        service.resolve(withTimeout: 6)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        services.removeAll { $0 === service }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {}

    func netServiceDidResolveAddress(_ sender: NetService) {
        guard let endpoint = Self.endpoint(of: sender) else { return }
        onInstance?(BonjourInstance(name: sender.name, endpoint: endpoint))
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {}

    /// NetService 의 주소들 중 IPv4 를 우선해 `호스트:포트` 를 만든다.
    static func endpoint(of service: NetService) -> Endpoint? {
        guard service.port > 0, let addresses = service.addresses else { return nil }
        var ipv4: String?
        var other: String?
        for data in addresses {
            guard let text = numericHost(from: data) else { continue }
            if text.contains(".") {
                ipv4 = ipv4 ?? text
            } else if !text.contains("%") {
                other = other ?? text
            }
        }
        if let host = ipv4 ?? other {
            return Endpoint(host: host, port: service.port)
        }
        // 주소를 못 읽으면 .local 이름으로 시도한다.
        if let hostName = service.hostName, !hostName.isEmpty {
            let host = hostName.hasSuffix(".")
                ? String(hostName.dropLast())
                : hostName
            return Endpoint(host: host, port: service.port)
        }
        return nil
    }

    static func numericHost(from data: Data) -> String? {
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let status: Int32 = data.withUnsafeBytes { raw -> Int32 in
            guard let base = raw.baseAddress else { return -1 }
            let address = base.assumingMemoryBound(to: sockaddr.self)
            return getnameinfo(address, socklen_t(data.count),
                               &host, socklen_t(host.count),
                               nil, 0, NI_NUMERICHOST)
        }
        guard status == 0 else { return nil }
        let value = String(cString: host)
        return value.isEmpty ? nil : value
    }
}

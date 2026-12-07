import AppKit
import Combine
import DroidQRCore

enum AppSection: String, CaseIterable, Identifiable {
    case connect
    case pairing
    case guide

    var id: String { rawValue }

    var title: String {
        switch self {
        case .connect: return "연결"
        case .pairing: return "QR 페어링"
        case .guide: return "처음 설정"
        }
    }

    var symbol: String {
        switch self {
        case .connect: return "rectangle.on.rectangle"
        case .pairing: return "qrcode"
        case .guide: return "list.number"
        }
    }

    var subtitle: String {
        switch self {
        case .connect: return "폰 화면을 맥에 띄우고 키보드로 조작합니다."
        case .pairing: return "QR 한 장으로 무선 디버깅을 연결합니다."
        case .guide: return "폰과 맥에서 눌러야 할 곳을 번호 순서로 정리했습니다."
        }
    }
}

enum MirrorState: Equatable {
    case idle
    case scanning
    case ready
    case connecting(String)
    case mirroring(String)
    case failed(String)

    var isRunning: Bool {
        if case .mirroring = self { return true }
        return false
    }
}

enum PairingPhase: Equatable {
    case idle
    case waiting
    case found(String)
    case pairing(String)
    case paired(String)
    case failed(String)

    var isBusy: Bool {
        switch self {
        case .waiting, .found, .pairing: return true
        default: return false
        }
    }
}

/// 화면과 실제 adb·scrcpy 동작을 잇는 모델.
final class AppModel: ObservableObject {
    @Published var section: AppSection = .connect

    @Published private(set) var tools = ToolEnvironment()
    @Published private(set) var devices: [AdbDevice] = []
    @Published var selectedDeviceID: String?
    @Published var options = ScrcpyOptions() {
        didSet {
            persistOptions()
            updateCommandPreview()
        }
    }
    @Published var autoWireless: Bool = true {
        didSet { UserDefaults.standard.set(autoWireless, forKey: Keys.autoWireless) }
    }

    @Published private(set) var mirrorState: MirrorState = .idle
    @Published private(set) var credentials = PairingCredentials(serviceName: QRPayload.servicePrefix + "0000", password: "0000000000")
    @Published private(set) var qrImage: NSImage?
    @Published private(set) var phase: PairingPhase = .idle
    @Published private(set) var pairingNote: String?
    @Published private(set) var discoveredPairs: [BonjourInstance] = []
    @Published private(set) var discoveredConnects: [MdnsService] = []
    @Published var manualAddress: String = ""
    @Published var manualCode: String = ""

    @Published private(set) var toast: String?
    @Published private(set) var commandPreview: String = "scrcpy --keyboard=uhid"
    @Published private(set) var isBusy: Bool = false
    @Published private(set) var isMirroring: Bool = false
    @Published private(set) var logLines: [String] = []

    private let defaults = UserDefaults.standard
    private var deviceTimer: Timer?
    private var pairingTimer: Timer?
    private var toastWorkItem: DispatchWorkItem?
    private var pairingPolling = false
    private var pollTick = 0
    private var scrcpyProcess: Process?
    private lazy var bonjourPairing = BonjourBrowser(type: "_adb-tls-pairing._tcp")
    private lazy var bonjourConnect = BonjourBrowser(type: "_adb-tls-connect._tcp")

    private enum Keys {
        static let turnScreenOff = "droidqr.turnScreenOff"
        static let alwaysOnTop = "droidqr.alwaysOnTop"
        static let stayAwake = "droidqr.stayAwake"
        static let autoWireless = "droidqr.autoWireless"
        static let lastDevice = "droidqr.lastDevice"
        static let didPair = "droidqr.hasPairedBefore"
    }

    init(preview: Bool = false) {
        if preview {
            configurePreview()
        } else {
            loadSettings()
            credentials = QRPayload.credentials()
            refreshQRCode()
            updateCommandPreview()
        }
    }

    deinit {
        deviceTimer?.invalidate()
        pairingTimer?.invalidate()
    }

    // MARK: - 시작

    func boot() {
        refreshTools()
        startPolling()
        bonjourConnect.onInstance = { [weak self] instance in
            guard let self else { return }
            self.appendLog("Bonjour 연결 서비스 — \(instance.name) \(instance.endpoint.text)")
        }
        bonjourConnect.start()
    }

    // MARK: - 도구

    func refreshTools(userInitiated: Bool = false) {
        isBusy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let environment = ToolDiscovery.discover()
            DispatchQueue.main.async {
                self.tools = environment
                self.isBusy = false
                self.updateCommandPreview()
                if userInitiated {
                    self.showToast(environment.isReady
                        ? "adb · scrcpy를 찾았습니다"
                        : "도구가 아직 없습니다 — 설치 안내를 확인해 주세요")
                }
                self.refreshDevices(connectWireless: false, announce: false)
            }
        }
    }

    var adbLabel: String { tools.adbPath ?? "없음" }
    var scrcpyLabel: String { tools.scrcpyPath ?? "없음" }
    var hasPairedBefore: Bool { defaults.bool(forKey: Keys.didPair) }

    // MARK: - 기기

    var currentDevice: AdbDevice? {
        if let selectedDeviceID, let device = devices.first(where: { $0.id == selectedDeviceID }) {
            return device
        }
        return devices.first(where: { $0.isUsable }) ?? devices.first
    }

    func selectDevice(_ device: AdbDevice) {
        selectedDeviceID = device.id
        defaults.set(device.id, forKey: Keys.lastDevice)
        updateCommandPreview()
    }

    func refreshDevices(connectWireless: Bool = false, announce: Bool = true) {
        guard let adbPath = tools.adbPath else {
            devices = []
            if announce { showToast("adb가 없습니다 — 처음 설정을 확인해 주세요") }
            return
        }
        if isBusy { return }
        isBusy = true
        let shouldConnect = connectWireless

        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            var list = client.devices()
            var connects = client.mdnsServices().filter { $0.isConnect }

            if shouldConnect {
                for service in connects where !list.contains(where: { $0.id == service.endpoint.text }) {
                    let output = client.connect(service.endpoint)
                    DispatchQueue.main.async {
                        self.appendLog("adb connect \(service.endpoint.text) — \(output)")
                    }
                }
                if !connects.isEmpty {
                    list = client.devices()
                    connects = client.mdnsServices().filter { $0.isConnect }
                }
            }

            let foundDevices = list
            let foundConnects = connects
            DispatchQueue.main.async {
                self.devices = foundDevices
                self.discoveredConnects = foundConnects
                self.isBusy = false
                self.reconcileSelection()
                if case .scanning = self.mirrorState {
                    self.mirrorState = foundDevices.isEmpty ? .idle : .ready
                }
                if announce {
                    self.showToast(foundDevices.isEmpty
                        ? "폰을 찾지 못했습니다 — USB 연결이나 QR 페어링을 확인해 주세요"
                        : "기기 \(foundDevices.count)대를 찾았습니다")
                }
            }
        }
    }

    private func reconcileSelection() {
        let usable = devices.filter { $0.isUsable }
        if let selectedDeviceID, devices.contains(where: { $0.id == selectedDeviceID }) {
            return
        }
        if let last = defaults.string(forKey: Keys.lastDevice),
           let match = usable.first(where: { $0.id == last }) {
            selectedDeviceID = match.id
            updateCommandPreview()
            return
        }
        selectedDeviceID = usable.first?.id ?? devices.first?.id
        if !usable.isEmpty, mirrorState == .idle {
            mirrorState = .ready
        }
        updateCommandPreview()
    }

    // MARK: - 미러링

    func startMirroring() {
        if isMirroring {
            activateScrcpyWindow()
            return
        }
        guard let scrcpy = tools.scrcpyPath else {
            section = .guide
            showToast("scrcpy가 필요합니다 — 설치 안내를 열었습니다")
            return
        }
        guard let device = currentDevice else {
            showToast("먼저 폰을 연결해 주세요")
            return
        }
        if device.isUnauthorized {
            showToast("폰 화면의 「USB 디버깅 허용」을 눌러 주세요")
            return
        }
        mirrorState = .connecting(device.displayName)

        let adbPath = tools.adbPath
        let options = self.options
        let serial = device.id
        let isWireless = device.isWireless

        DispatchQueue.global(qos: .userInitiated).async {
            if isWireless, let endpoint = Endpoint.parse(serial) {
                let output = AdbClient(path: adbPath).connect(endpoint)
                DispatchQueue.main.async {
                    self.appendLog("adb connect \(endpoint.text) — \(output)")
                }
            }
            DispatchQueue.main.async {
                self.launchScrcpy(scrcpy: scrcpy, adbPath: adbPath, serial: serial, options: options)
            }
        }
    }

    private func launchScrcpy(scrcpy: String, adbPath: String?, serial: String, options: ScrcpyOptions) {
        let arguments = options.arguments(serial: serial)
        commandPreview = ShellQuote.join(executable: scrcpy, arguments: arguments)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: scrcpy)
        process.arguments = arguments

        var environment = ProcessInfo.processInfo.environment
        var pathParts = ToolSearch.splitPath(environment["PATH"] ?? "")
        let scrcpyDirectory = URL(fileURLWithPath: scrcpy).deletingLastPathComponent().path
        if !pathParts.contains(scrcpyDirectory) { pathParts.insert(scrcpyDirectory, at: 0) }
        if let adbPath {
            environment["ADB"] = adbPath
            let adbDirectory = URL(fileURLWithPath: adbPath).deletingLastPathComponent().path
            if !pathParts.contains(adbDirectory) { pathParts.insert(adbDirectory, at: 0) }
        }
        environment["PATH"] = pathParts.joined(separator: ":")
        process.environment = environment
        process.standardInput = FileHandle.nullDevice

        AppPaths.ensure(AppPaths.logDirectory)
        if !FileManager.default.fileExists(atPath: AppPaths.scrcpyLog.path) {
            FileManager.default.createFile(atPath: AppPaths.scrcpyLog.path, contents: nil)
        }
        if let handle = try? FileHandle(forWritingTo: AppPaths.scrcpyLog) {
            handle.seekToEndOfFile()
            process.standardOutput = handle
            process.standardError = handle
        } else {
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
        }

        process.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isMirroring = false
                self.scrcpyProcess = nil
                if finished.terminationStatus == 0 {
                    self.mirrorState = .ready
                    self.appendLog("scrcpy 창을 닫았습니다")
                } else {
                    let tail = self.tailOfScrcpyLog()
                    self.mirrorState = .failed(tail.isEmpty
                        ? "scrcpy가 코드 \(finished.terminationStatus)로 끝났습니다"
                        : tail)
                    self.appendLog("scrcpy 종료 (코드 \(finished.terminationStatus)) — \(tail)")
                }
            }
        }

        do {
            try process.run()
            scrcpyProcess = process
            isMirroring = true
            mirrorState = .mirroring(currentDevice?.displayName ?? serial)
            defaults.set(serial, forKey: Keys.lastDevice)
            appendLog("scrcpy 실행 — \(commandPreview)")
        } catch {
            isMirroring = false
            mirrorState = .failed("scrcpy를 실행하지 못했습니다: \(error.localizedDescription)")
            appendLog("scrcpy 실행 실패 — \(error.localizedDescription)")
        }
    }

    func stopMirroring() {
        scrcpyProcess?.terminate()
        appendLog("미러링 창을 닫습니다")
    }

    func activateScrcpyWindow() {
        guard let process = scrcpyProcess else { return }
        if let app = NSRunningApplication(processIdentifier: process.processIdentifier) {
            app.activate(options: [.activateAllWindows])
        }
    }

    private func tailOfScrcpyLog() -> String {
        guard let data = try? Data(contentsOf: AppPaths.scrcpyLog) else { return "" }
        let slice = data.suffix(1200)
        let text = String(data: slice, encoding: .utf8) ?? ""
        let lines = text.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
        return lines.suffix(2).joined(separator: " · ")
    }

    // MARK: - QR 페어링

    func beginPairing() {
        stopPairingBrowsers()
        credentials = QRPayload.credentials()
        refreshQRCode()
        phase = .waiting
        pairingNote = "폰에서 「QR 코드로 기기 페어링」을 열고 이 QR을 비춰 주세요."
        discoveredPairs = []
        manualCode = ""

        bonjourPairing.onInstance = { [weak self] instance in
            guard let self else { return }
            if !self.discoveredPairs.contains(where: { $0.endpoint == instance.endpoint }) {
                self.discoveredPairs.append(instance)
            }
            guard case .waiting = self.phase else { return }
            self.attemptPair(instance.endpoint, code: self.credentials.password, source: "Bonjour")
        }
        bonjourPairing.start()

        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.pollPairing()
        }
        RunLoop.main.add(timer, forMode: .common)
        pairingTimer = timer
    }

    func refreshQRCode() {
        qrImage = QRCodeImage.make(QRPayload.make(credentials), moduleScale: 8)
    }

    var qrPayload: String { QRPayload.make(credentials) }

    func stopPairing() {
        stopPairingBrowsers()
        if phase.isBusy { phase = .idle }
    }

    private func stopPairingBrowsers() {
        bonjourPairing.stop()
        bonjourPairing.onInstance = nil
        pairingTimer?.invalidate()
        pairingTimer = nil
        pairingPolling = false
    }

    private func pollPairing() {
        guard case .waiting = phase, !pairingPolling, let adbPath = tools.adbPath else { return }
        pairingPolling = true
        let expectedName = credentials.serviceName

        DispatchQueue.global(qos: .userInitiated).async {
            let services = AdbClient(path: adbPath).mdnsServices()
            DispatchQueue.main.async {
                self.pairingPolling = false
                guard case .waiting = self.phase else { return }
                for service in services where service.isPairing {
                    if !self.discoveredPairs.contains(where: { $0.endpoint == service.endpoint }) {
                        self.discoveredPairs.append(BonjourInstance(name: service.name, endpoint: service.endpoint))
                    }
                }
                let match = services.first { service in
                    service.isPairing && self.serviceNameMatches(service.name, expected: expectedName)
                }
                if let match {
                    self.attemptPair(match.endpoint, code: self.credentials.password, source: "adb mDNS")
                }
            }
        }
    }

    private func serviceNameMatches(_ name: String, expected: String) -> Bool {
        name == expected || name.contains(expected) || expected.contains(name)
    }

    func attemptPair(_ endpoint: Endpoint, code: String, source: String) {
        switch phase {
        case .pairing, .paired: return
        default: break
        }
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showToast("6자리 코드를 입력해 주세요")
            return
        }
        guard let adbPath = tools.adbPath else {
            phase = .failed("adb가 설치되어 있지 않습니다")
            pairingNote = "처음 설정에서 adb 설치를 먼저 마쳐 주세요."
            return
        }
        phase = .pairing(endpoint.text)
        pairingNote = "폰과 페어링하는 중입니다…"
        appendLog("adb pair \(endpoint.text) — \(source)")

        DispatchQueue.global(qos: .userInitiated).async {
            let result = AdbClient(path: adbPath).pair(endpoint, code: trimmed)
            DispatchQueue.main.async {
                self.finishPairing(with: result)
            }
        }
    }

    private func finishPairing(with result: PairingResult) {
        switch result {
        case .success(let endpoint):
            phase = .paired(endpoint.text)
            pairingNote = "페어링되었습니다. 이제 폰을 연결합니다…"
            defaults.set(true, forKey: Keys.didPair)
            appendLog("페어링 완료 — \(endpoint.text)")
            stopPairingBrowsers()
            showToast("페어링 완료")
            connectAfterPairing(near: endpoint)
        default:
            phase = .failed(result.headline)
            pairingNote = result.guidance
            appendLog("페어링 실패 — \(result.headline) · \(result.detailText)")
        }
    }

    private func connectAfterPairing(near endpoint: Endpoint) {
        guard let adbPath = tools.adbPath else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            var connectedAddress: String?
            for _ in 0..<20 {
                let services = client.mdnsServices().filter { $0.isConnect }
                let match = services.first(where: { $0.endpoint.host == endpoint.host }) ?? services.first
                if let match {
                    let output = client.connect(match.endpoint).lowercased()
                    if output.contains("connected") || output.contains("already") {
                        connectedAddress = match.endpoint.text
                        break
                    }
                }
                Thread.sleep(forTimeInterval: 1.0)
            }
            let list = client.devices()
            DispatchQueue.main.async {
                self.devices = list
                self.reconcileSelection()
                if let connectedAddress {
                    self.phase = .paired(connectedAddress)
                    self.pairingNote = "폰과 연결되었습니다 · \(connectedAddress)"
                    self.appendLog("adb connect \(connectedAddress) — 연결됨")
                } else if let first = list.first(where: { $0.isUsable }) {
                    self.pairingNote = "폰과 연결되었습니다 · \(first.id)"
                } else {
                    self.pairingNote = "페어링은 끝났습니다. 「연결」 화면에서 새로고침을 눌러 주세요."
                }
            }
        }
    }

    func pairManually() {
        guard let endpoint = Endpoint.parse(manualAddress) else {
            phase = .failed("주소를 확인해 주세요")
            pairingNote = "폰에 보이는 IP와 포트를 「192.168.0.5:37123」처럼 적어 주세요."
            return
        }
        attemptPair(endpoint, code: manualCode, source: "직접 입력")
    }

    // MARK: - 설치 안내

    var brewInstallCommand: String { "brew install scrcpy android-platform-tools" }

    var installSummary: String {
        tools.hasHomebrew
            ? "이 맥에는 Homebrew가 있어요. 한 줄이면 설치됩니다."
            : "Homebrew가 없어요. 아래 설치 스크립트가 Homebrew부터 함께 설치합니다."
    }

    var installScript: String {
        var lines: [String] = []
        lines.append("#!/bin/zsh")
        lines.append("# DroidQR — 미러링에 필요한 adb · scrcpy 설치")
        lines.append("echo \"DroidQR: 미러링에 필요한 adb · scrcpy를 설치합니다.\"")
        lines.append("if ! command -v brew >/dev/null 2>&1; then")
        lines.append("  if [ -x /opt/homebrew/bin/brew ]; then eval \"$(/opt/homebrew/bin/brew shellenv)\"")
        lines.append("  elif [ -x /usr/local/bin/brew ]; then eval \"$(/usr/local/bin/brew shellenv)\"")
        lines.append("  else")
        lines.append("    echo \"Homebrew가 없어 먼저 설치합니다. 맥 비밀번호를 물을 수 있습니다.\"")
        lines.append("    /bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"")
        lines.append("    if [ -x /opt/homebrew/bin/brew ]; then eval \"$(/opt/homebrew/bin/brew shellenv)\"; fi")
        lines.append("  fi")
        lines.append("fi")
        lines.append("brew install scrcpy android-platform-tools")
        lines.append("echo")
        lines.append("echo \"설치가 끝났습니다. DroidQR 창에서 「도구 다시 찾기」를 눌러 주세요.\"")
        lines.append("read -n 1 -s -r -p \"아무 키나 누르면 창이 닫힙니다.\"")
        return lines.joined(separator: "\n") + "\n"
    }

    func openInstallInTerminal() {
        AppPaths.ensure(AppPaths.supportDirectory)
        let url = AppPaths.supportDirectory.appendingPathComponent("install-tools.command")
        do {
            try installScript.write(to: url, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
            if !NSWorkspace.shared.open(url) {
                showToast("터미널을 열지 못했습니다 — 명령을 복사해 직접 붙여 넣어 주세요")
            }
        } catch {
            showToast("설치 스크립트를 만들지 못했습니다")
        }
    }

    // MARK: - 공용

    func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast("복사했습니다")
    }

    func showToast(_ text: String) {
        toast = text
        toastWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.toast = nil }
        toastWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2, execute: item)
    }

    func appendLog(_ line: String) {
        let stamp = Self.timeFormatter.string(from: Date())
        logLines.append("\(stamp)  \(line)")
        if logLines.count > 200 {
            logLines.removeFirst(logLines.count - 200)
        }
    }

    private func persistOptions() {
        defaults.set(options.turnScreenOff, forKey: Keys.turnScreenOff)
        defaults.set(options.alwaysOnTop, forKey: Keys.alwaysOnTop)
        defaults.set(options.stayAwake, forKey: Keys.stayAwake)
    }

    private func loadSettings() {
        options = ScrcpyOptions(
            turnScreenOff: defaults.object(forKey: Keys.turnScreenOff) as? Bool ?? false,
            alwaysOnTop: defaults.object(forKey: Keys.alwaysOnTop) as? Bool ?? true,
            stayAwake: defaults.object(forKey: Keys.stayAwake) as? Bool ?? true
        )
        autoWireless = defaults.object(forKey: Keys.autoWireless) as? Bool ?? true
        selectedDeviceID = defaults.string(forKey: Keys.lastDevice)
    }

    func updateCommandPreview() {
        commandPreview = options.commandLine(executable: tools.scrcpyPath ?? "scrcpy", serial: currentDevice?.id)
    }

    private func startPolling() {
        deviceTimer?.invalidate()
        pollTick = 0
        let timer = Timer(timeInterval: 3.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.isBusy || self.isMirroring { return }
            self.pollTick += 1
            // mDNS 조회(adb mdns services)는 15초에 한 번만 — adb 프로세스를 아낀다.
            let deepScan = self.pollTick % 5 == 0
            self.refreshDevices(connectWireless: deepScan && self.autoWireless, announce: false)
        }
        RunLoop.main.add(timer, forMode: .common)
        deviceTimer = timer
    }

    private func configurePreview() {
        tools = ToolEnvironment(
            adbPath: "/opt/homebrew/bin/adb",
            scrcpyPath: "/opt/homebrew/bin/scrcpy",
            brewPath: "/opt/homebrew/bin/brew",
            adbVersion: "Android Debug Bridge version 1.0.41",
            scrcpyVersion: "scrcpy 3.1.1"
        )
        devices = [
            AdbDevice(id: "192.168.0.42:37123", state: "device", model: "SM_G973N", product: "beyond1q", transportID: 2),
            AdbDevice(id: "R58M12ABCDE", state: "device", model: "Pixel_8", product: "shiba", transportID: 1)
        ]
        selectedDeviceID = "192.168.0.42:37123"
        mirrorState = .ready
        credentials = PairingCredentials(serviceName: "DroidQR-4821", password: "k7mq3f9tz2")
        phase = .found("192.168.0.42:37123")
        pairingNote = "폰을 찾았습니다. 잠시만 기다리면 자동으로 페어링됩니다."
        discoveredPairs = [BonjourInstance(name: "DroidQR-4821", endpoint: Endpoint(host: "192.168.0.42", port: 37123))]
        discoveredConnects = [MdnsService(name: "adb-R58M12ABCDE", type: "_adb-tls-connect._tcp", endpoint: Endpoint(host: "192.168.0.42", port: 42117))]
        logLines = [
            "11:02:13  adb devices — 2대 발견",
            "11:02:40  scrcpy 실행 — scrcpy --keyboard=uhid --always-on-top --stay-awake"
        ]
        refreshQRCode()
        updateCommandPreview()
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}

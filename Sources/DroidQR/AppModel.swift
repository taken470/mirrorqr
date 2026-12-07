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
        case .guide: return "폰에서 눌러야 할 곳을 번호 순서로 정리했습니다."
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

    /// 「처음 설정」 안내에 쓸 기종. 기기를 알아보면 자동으로 맞춰 준다.
    @Published private(set) var deviceBrand: DeviceBrand = .other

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
        static let keyboardMode = "droidqr.keyboardMode"
        static let autoWireless = "droidqr.autoWireless"
        static let lastDevice = "droidqr.lastDevice"
        static let didPair = "droidqr.hasPairedBefore"
        static let brand = "droidqr.deviceBrand"
        static let brandChosen = "droidqr.deviceBrandChosen"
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
                    if !environment.isReady {
                        self.showToast("미러링 도구를 찾지 못했습니다 — 앱을 다시 받아 주세요")
                    } else if environment.usesBundledTools {
                        self.showToast("앱에 들어 있는 도구로 연결할 준비가 됐습니다")
                    } else {
                        self.showToast("adb · scrcpy를 찾았습니다")
                    }
                }
                self.refreshDevices(connectWireless: false, announce: false)
            }
        }
    }

    var adbLabel: String { tools.adbLocationLabel }
    var scrcpyLabel: String { tools.scrcpyLocationLabel }
    var hasPairedBefore: Bool { defaults.bool(forKey: Keys.didPair) }

    // MARK: - 기종

    func selectBrand(_ brand: DeviceBrand) {
        deviceBrand = brand
        defaults.set(brand.rawValue, forKey: Keys.brand)
        defaults.set(true, forKey: Keys.brandChosen)
    }

    /// 기기 모델명으로 기종을 짐작한다. 사용자가 직접 고른 적이 있으면 건드리지 않는다.
    private func guessBrandIfNeeded() {
        guard !defaults.bool(forKey: Keys.brandChosen) else { return }
        guard let model = currentDevice?.model, !model.isEmpty else { return }
        let guessed = DeviceBrand.guess(model: model)
        if guessed != deviceBrand {
            deviceBrand = guessed
            defaults.set(guessed.rawValue, forKey: Keys.brand)
        }
    }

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
            if announce { showToast("미러링 도구를 찾지 못했습니다 — 앱을 다시 설치해 주세요") }
            return
        }
        if isBusy { return }
        isBusy = true
        let shouldConnect = connectWireless
        let auto = autoWireless

        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            var list = client.devices()
            var connects = client.mdnsServices().filter { $0.isConnect }
            var plan = DeviceRecovery.plan(devices: list, services: connects)
            var notes: [String] = []

            // 1) 포트가 바뀌며 남은 offline 무선 기기를 정리한다.
            let pruned = plan.staleSerials
            if !pruned.isEmpty {
                for line in client.prune(pruned) { notes.append(line) }
                notes.append("끊긴 무선 기기 \(pruned.count)대를 목록에서 정리했습니다")
                list = client.devices()
                connects = client.mdnsServices().filter { $0.isConnect }
                plan = DeviceRecovery.plan(devices: list, services: connects)
            }

            // 2) 새 포트(mDNS)로 다시 붙인다. 사용자가 새로고침을 눌렀거나,
            //    방금 끊긴 기기를 되살릴 때, 무선 기기가 아직 하나도 없을 때.
            let hasUsableWireless = list.contains { $0.isUsable && $0.isWireless }
            let shouldConnectNow = shouldConnect || (auto && (!pruned.isEmpty || (list.isEmpty && !plan.connectTargets.isEmpty)))
            if shouldConnectNow, !plan.connectTargets.isEmpty {
                for endpoint in plan.connectTargets {
                    let output = client.connect(endpoint)
                    notes.append("adb connect \(endpoint.text) — \(output)")
                }
                list = client.devices()
                connects = client.mdnsServices().filter { $0.isConnect }
            }

            let foundDevices = list
            let foundConnects = connects
            let didPrune = !pruned.isEmpty
            let recovered = hasUsableWireless == false && foundDevices.contains { $0.isUsable }
            DispatchQueue.main.async {
                for note in notes { self.appendLog(note) }
                self.devices = foundDevices
                self.discoveredConnects = foundConnects
                self.isBusy = false
                self.reconcileSelection()
                if case .scanning = self.mirrorState {
                    self.mirrorState = foundDevices.isEmpty ? .idle : .ready
                }
                if didPrune {
                    self.showToast(recovered
                        ? "바뀐 포트로 다시 연결했습니다"
                        : "무선 연결이 끊겼습니다 — 폰의 무선 디버깅을 껐다 켜 주세요")
                } else if announce {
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
            guessBrandIfNeeded()
            return
        }
        let preferred = defaults.string(forKey: Keys.lastDevice)
        if let best = DeviceRecovery.bestDevice(in: devices, preferredSerial: preferred) {
            selectedDeviceID = best.id
            if best.id != preferred {
                defaults.set(best.id, forKey: Keys.lastDevice)
            }
            updateCommandPreview()
            guessBrandIfNeeded()
            if mirrorState == .idle { mirrorState = .ready }
            return
        }
        selectedDeviceID = devices.first?.id
        updateCommandPreview()
        guessBrandIfNeeded()
        _ = usable
    }

    // MARK: - 미러링

    func startMirroring() {
        if isMirroring {
            activateScrcpyWindow()
            return
        }
        guard let scrcpy = tools.scrcpyPath else {
            section = .guide
            showToast("미러링 도구를 찾지 못했습니다 — 앱을 다시 받아 주세요")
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
        let needsRecovery = !device.isUsable

        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            var targetSerial = serial
            var notes: [String] = []

            var recoveredDevice: AdbDevice? = nil
            var gaveUp = false
            if needsRecovery {
                // offline 으로 남은 주소 대신 mDNS 가 알려 준 새 포트로 붙는다.
                let result = client.recoverWireless(preferredSerial: serial)
                notes.append(contentsOf: result.notes)
                recoveredDevice = result.device
                if let recovered = result.device {
                    targetSerial = recovered.id
                } else {
                    gaveUp = true
                }
            } else if let endpoint = Endpoint.parse(serial) {
                let output = client.connect(endpoint)
                notes.append("adb connect \(endpoint.text) — \(output)")
                if let refreshed = client.devices().first(where: { $0.id == serial }), !refreshed.isUsable {
                    let result = client.recoverWireless(preferredSerial: serial)
                    notes.append(contentsOf: result.notes)
                    if let recovered = result.device {
                        targetSerial = recovered.id
                    }
                }
            }

            let finishedNotes = notes
            let gaveUpFinal = gaveUp
            let recoveredFinal = recoveredDevice
            let finalSerial = targetSerial
            DispatchQueue.main.async {
                for note in finishedNotes { self.appendLog(note) }
                if gaveUpFinal {
                    self.mirrorState = .failed("폰을 다시 찾지 못했습니다 — 폰의 무선 디버깅을 껐다 켜 주세요")
                    self.showToast("폰을 다시 찾지 못했습니다")
                    return
                }
                if let recovered = recoveredFinal {
                    self.selectedDeviceID = recovered.id
                } else if let found = self.devices.first(where: { $0.id == finalSerial }) {
                    self.selectedDeviceID = found.id
                }
                self.launchScrcpy(scrcpy: scrcpy, adbPath: adbPath, serial: finalSerial, options: options)
            }
        }
    }

    private func launchScrcpy(scrcpy: String, adbPath: String?, serial: String, options: ScrcpyOptions) {
        let arguments = options.arguments(serial: serial)
        commandPreview = ShellQuote.join(executable: scrcpyDisplayName, arguments: arguments)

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
        // 앱에 넣어 둔 scrcpy-server 를 쓰게 한다 (다른 맥에 server 가 없어도 된다).
        if let server = tools.scrcpyServerPath {
            environment["SCRCPY_SERVER_PATH"] = server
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
            phase = .failed("adb가 준비되어 있지 않습니다")
            pairingNote = "앱을 다시 설치하면 함께 들어 있는 adb로 바로 됩니다."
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

    // MARK: - 라이선스 · 공용

    /// 앱에 들어 있는 adb · scrcpy 의 오픈소스 고지 문서를 연다.
    ///
    /// LICENSES.txt 하나만 열면 그 안에서 가리키는 Apache · LGPL 전문과 산출물까지
    /// 이어서 볼 수 없으므로, 고지 문서가 함께 들어 있는 폴더를 Finder 로 연다.
    /// 폴더를 열 수 없을 때만 LICENSES.txt 를 직접 연다.
    func openLicenses() {
        let manager = FileManager.default
        let exists: (String) -> Bool = { manager.fileExists(atPath: $0) }

        var documentsDirectory: String?
        var documents: [String] = []

        if let bundled = tools.bundledDirectory {
            let found = BundledTools.noticeDocuments(in: bundled, exists: exists)
            if found.count > 1 { documentsDirectory = bundled }
            documents.append(contentsOf: found)
        }
        if let resources = Bundle.main.resourceURL?.path {
            let found = BundledTools.noticeDocuments(in: resources, exists: exists)
            if documentsDirectory == nil, found.count > 1 { documentsDirectory = resources }
            documents.append(contentsOf: found)
        }
        documents.append(
            contentsOf: BundledTools.noticeDocuments(in: AppPaths.supportDirectory.path, exists: exists)
        )

        if let directory = documentsDirectory {
            NSWorkspace.shared.open(URL(fileURLWithPath: directory, isDirectory: true))
            showToast("고지 문서 폴더를 열었습니다")
            return
        }
        if let first = documents.first {
            NSWorkspace.shared.open(URL(fileURLWithPath: first))
            return
        }
        showToast("라이선스 문서를 찾지 못했습니다")
    }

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
        defaults.set(options.keyboardMode.rawValue, forKey: Keys.keyboardMode)
    }

    private func loadSettings() {
        options = ScrcpyOptions(
            turnScreenOff: defaults.object(forKey: Keys.turnScreenOff) as? Bool ?? false,
            alwaysOnTop: defaults.object(forKey: Keys.alwaysOnTop) as? Bool ?? true,
            stayAwake: defaults.object(forKey: Keys.stayAwake) as? Bool ?? true,
            keyboardMode: KeyboardMode(rawValue: defaults.string(forKey: Keys.keyboardMode) ?? "") ?? .uhid
        )
        autoWireless = defaults.object(forKey: Keys.autoWireless) as? Bool ?? true
        selectedDeviceID = defaults.string(forKey: Keys.lastDevice)
        deviceBrand = DeviceBrand(rawValue: defaults.string(forKey: Keys.brand) ?? "") ?? .other
    }

    /// 화면에 보여 줄 scrcpy 이름. 앱에 들어 있는 도구면 긴 경로 대신 `scrcpy` 로 적는다.
    private var scrcpyDisplayName: String {
        tools.usesBundledTools ? "scrcpy" : (tools.scrcpyPath ?? "scrcpy")
    }

    func updateCommandPreview() {
        commandPreview = options.commandLine(executable: scrcpyDisplayName, serial: currentDevice?.id)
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
        let toolsDirectory = "/Applications/DroidQR.app/Contents/Resources/tools"
        tools = ToolEnvironment(
            adbPath: "\(toolsDirectory)/adb",
            scrcpyPath: "\(toolsDirectory)/scrcpy",
            scrcpyServerPath: "\(toolsDirectory)/scrcpy-server",
            adbVersion: "Android Debug Bridge version 1.0.41",
            scrcpyVersion: "scrcpy 5.0.1",
            pathDirectories: [toolsDirectory, "/usr/bin", "/bin"],
            bundledDirectory: toolsDirectory
        )
        devices = [
            AdbDevice(id: "192.168.0.126:45337", state: "device", model: "2311DRK48G", product: "duchamp", transportID: 2),
            AdbDevice(id: "R58M12ABCDE", state: "device", model: "SM_G973N", product: "beyond1q", transportID: 1)
        ]
        selectedDeviceID = "192.168.0.126:45337"
        mirrorState = .ready
        deviceBrand = .xiaomi
        credentials = PairingCredentials(serviceName: "DroidQR-4821", password: "k7mq3f9tz2")
        phase = .found("192.168.0.126:45337")
        pairingNote = "폰을 찾았습니다. 잠시만 기다리면 자동으로 페어링됩니다."
        discoveredPairs = [BonjourInstance(name: "DroidQR-4821", endpoint: Endpoint(host: "192.168.0.126", port: 37123))]
        discoveredConnects = [MdnsService(name: "adb-R58M12ABCDE", type: "_adb-tls-connect._tcp", endpoint: Endpoint(host: "192.168.0.126", port: 45337))]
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

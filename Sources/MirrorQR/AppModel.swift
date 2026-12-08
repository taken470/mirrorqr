import AppKit
import Combine
import MirrorQRCore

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

    /// 미러링 창을 쓰는 동안 맥 입력기를 ABC(영문)로 자동 전환한다 (기본 켜짐).
    @Published var autoASCIIInput: Bool = true {
        didSet {
            defaults.set(autoASCIIInput, forKey: Keys.autoASCIIInput)
            if inputGuard.enabled != autoASCIIInput {
                inputGuard.setEnabled(autoASCIIInput)
            }
        }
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

    /// 지금 맥에 선택된 입력기 (한글이면 배너로 안내한다).
    @Published private(set) var inputSource: InputSourceState = .unknown
    /// 다른 adb 와 충돌한 상태 (정리 버튼을 보여 준다).
    @Published private(set) var adbConflict: AdbConflict = .none
    /// 충돌 상대가 된 다른 경로의 adb 프로세스.
    @Published private(set) var foreignAdbProcesses: [String] = []
    /// scrcpy 가 남긴 WARN · ERROR (실시간으로 화면에 보여 준다).
    @Published private(set) var scrcpyHighlights: [ScrcpyLog.Entry] = []
    /// 이번 실행 로그에 입력 주입 차단(`INJECT_EVENTS`) 문구가 잡혔는지 (샤오미·포코 배너).
    @Published private(set) var inputBlockedInLog = false
    /// 맥 → 폰 파일 전송 중인지.
    @Published private(set) var isTransferring = false
    /// 파일 전송 상태 한 줄 (진행·실패 안내).
    @Published private(set) var transferStatus: String?
    /// 지금 보내는 파일들의 진행 상황 — 드롭존 카드 안에서 보여 준다.
    @Published private(set) var transfer: TransferProgress?
    /// 한 번이라도 QR 페어링에 성공했는지 — 사이드바 순서·첫 실행 안내에 쓴다.
    @Published private(set) var hasPairedBefore = false
    /// 한 번이라도 폰이 연결됐는지 (USB 만 쓴 경우에도 사이드바 순서를 바꾼다).
    @Published private(set) var hasConnectedBefore = false

    private let defaults = UserDefaults.standard
    private var deviceTimer: Timer?
    private var pairingTimer: Timer?
    private var toastWorkItem: DispatchWorkItem?
    private var pairingPolling = false
    /// Bonjour·mDNS 가 알려 준 페어링 주소 — 0.4초 뒤 한 번만 부르도록 예약을 들고 있는다.
    private var pairingDebounce = PairingDebounce()
    private var pendingPairWork: DispatchWorkItem?
    private var pollTick = 0
    private var adbServerChecked = false
    private var scrcpyProcess: Process?
    private var logTimer: Timer?
    private var logTail = ScrcpyLog.Tail()
    private var highlightIDs = Set<String>()
    /// 이번 scrcpy 실행이 시작될 때의 로그 파일 위치 (실패 원인만 읽기 위해).
    private var launchLogOffset: UInt64 = 0
    /// H.265 인코더를 만들지 못한 기기 — 다음 연결부터는 H.264 로 바로 시작한다.
    private var hevcUnsupportedSerials = Set<String>()
    private lazy var bonjourPairing = BonjourBrowser(type: "_adb-tls-pairing._tcp")
    private lazy var bonjourConnect = BonjourBrowser(type: "_adb-tls-connect._tcp")
    private lazy var inputMonitor = InputSourceMonitor()
    private let inputGuard = InputSourceGuard(enabled: true)

    private enum Keys {
        static let turnScreenOff = SettingsMigration.prefix + "turnScreenOff"
        static let alwaysOnTop = SettingsMigration.prefix + "alwaysOnTop"
        static let stayAwake = SettingsMigration.prefix + "stayAwake"
        static let keyboardMode = SettingsMigration.prefix + "keyboardMode"
        static let crispSmallWindow = SettingsMigration.prefix + "crispSmallWindow"
        static let autoWireless = SettingsMigration.prefix + "autoWireless"
        static let autoASCIIInput = SettingsMigration.prefix + "autoASCIIInput"
        static let lastDevice = SettingsMigration.prefix + "lastDevice"
        static let didPair = SettingsMigration.prefix + "hasPairedBefore"
        static let didConnect = SettingsMigration.prefix + "hasConnectedBefore"
        static let brand = SettingsMigration.prefix + "deviceBrand"
        static let brandChosen = SettingsMigration.prefix + "deviceBrandChosen"
        static let hevcUnsupportedSerials = SettingsMigration.prefix + "hevcUnsupportedSerials"
    }

    init(preview: Bool = false) {
        if preview {
            configurePreview()
        } else {
            SettingsMigration.migrate(into: defaults)
            loadSettings()
            credentials = QRPayload.credentials()
            refreshQRCode()
            updateCommandPreview()
            inputSource = InputSourceMonitor.current()
        }
        // 첫 실행이면 「처음 설정」부터 연다 — 사이드바 순서와 같은 규칙이다.
        section = isSetupComplete ? .connect : .guide
        wireInputGuard()
    }

    deinit {
        deviceTimer?.invalidate()
        pairingTimer?.invalidate()
        logTimer?.invalidate()
    }

    // MARK: - 시작

    func boot() {
        refreshTools()
        startPolling()
        startInputMonitoring()
        bonjourConnect.onInstance = { [weak self] instance in
            guard let self else { return }
            self.appendLog(L10n.t(
                "Bonjour connect service — \(instance.name) \(instance.endpoint.text)",
                "Bonjour 연결 서비스 — \(instance.name) \(instance.endpoint.text)"
            ))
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
                        self.showToast(L10n.t(
                            "Mirroring tools are missing — please download the app again",
                            "미러링 도구를 찾지 못했습니다 — 앱을 다시 받아 주세요"
                        ))
                    } else if environment.usesBundledTools {
                        self.showToast(L10n.t(
                            "Ready — using the tools inside the app",
                            "앱에 들어 있는 도구로 연결할 준비가 됐습니다"
                        ))
                    } else {
                        self.showToast(L10n.t("Found adb · scrcpy", "adb · scrcpy를 찾았습니다"))
                    }
                }
                self.refreshDevices(connectWireless: false, announce: false)
            }
        }
    }

    var adbLabel: String { tools.adbLocationLabel }
    var scrcpyLabel: String { tools.scrcpyLocationLabel }

    /// 처음 설정을 마친 상태 — 페어링에 성공했거나 폰이 한 번이라도 연결됐다.
    var isSetupComplete: Bool { hasPairedBefore || hasConnectedBefore }

    /// 사이드바에 세울 순서 (첫 실행이면 「처음 설정」 부터, 이미 써 봤으면 「연결」부터).
    var sectionOrder: [AppSection] { AppSection.order(hasDeviceHistory: isSetupComplete) }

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
            if announce {
                showToast(L10n.t(
                    "Mirroring tools are missing — please install the app again",
                    "미러링 도구를 찾지 못했습니다 — 앱을 다시 설치해 주세요"
                ))
            }
            return
        }
        if isBusy { return }
        isBusy = true
        let shouldConnect = connectWireless
        let auto = autoWireless
        let needsServerCheck = !adbServerChecked || connectWireless

        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            var notes: [String] = []

            // 0) 다른 경로의 adb 가 서버를 잡고 있으면 내장 adb 로 다시 시작한다.
            var conflict = AdbConflict.none
            var foreign: [String] = []
            if needsServerCheck {
                let check = client.ensureServer()
                notes.append(contentsOf: check.notes)
                conflict = check.conflict
                if conflict.isDetected {
                    var excluding = [adbPath]
                    if let bundled = self.tools.bundledDirectory { excluding.append(bundled) }
                    foreign = client.foreignAdbProcesses(excluding: excluding)
                }
            }

            var list = client.devices()
            var connects = client.mdnsServices().filter { $0.isConnect }
            var plan = DeviceRecovery.plan(devices: list, services: connects)

            // 1) 포트가 바뀌며 남은 offline 무선 기기를 정리한다.
            let pruned = plan.staleSerials
            if !pruned.isEmpty {
                for line in client.prune(pruned) { notes.append(line) }
                notes.append(L10n.count(
                    pruned.count,
                    one: "Removed 1 stale wireless device from the list",
                    many: "Removed \(pruned.count) stale wireless devices from the list",
                    korean: "끊긴 무선 기기 \(pruned.count)대를 목록에서 정리했습니다"
                ))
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
            let foundConflict = conflict
            let foundForeign = foreign
            let checkedServer = needsServerCheck
            DispatchQueue.main.async {
                for note in notes { self.appendLog(note) }
                self.devices = foundDevices
                self.discoveredConnects = foundConnects
                self.isBusy = false
                if checkedServer {
                    self.adbServerChecked = true
                    self.adbConflict = foundConflict
                    self.foreignAdbProcesses = foundForeign
                }
                self.reconcileSelection()
                self.noteConnectedDevice(foundDevices)
                self.refreshInputSource()
                if case .scanning = self.mirrorState {
                    self.mirrorState = foundDevices.isEmpty ? .idle : .ready
                }
                if didPrune {
                    self.showToast(recovered
                        ? L10n.t("Reconnected on the new port", "바뀐 포트로 다시 연결했습니다")
                        : L10n.t(
                            "The wireless connection dropped — turn wireless debugging off and on",
                            "무선 연결이 끊겼습니다 — 폰의 무선 디버깅을 껐다 켜 주세요"
                        ))
                } else if announce {
                    self.showToast(foundDevices.isEmpty
                        ? L10n.t(
                            "No phone found — check the USB cable or pair with a QR code",
                            "폰을 찾지 못했습니다 — USB 연결이나 QR 페어링을 확인해 주세요"
                        )
                        : L10n.count(
                            foundDevices.count,
                            one: "Found 1 device",
                            many: "Found \(foundDevices.count) devices",
                            korean: "기기 \(foundDevices.count)대를 찾았습니다"
                        ))
                }
            }
        }
    }

    /// 폰이 한 번이라도 연결됐다면 기록해 둔다 — 사이드바가 「연결」부터 시작하도록.
    private func noteConnectedDevice(_ list: [AdbDevice]) {
        guard !hasConnectedBefore, list.contains(where: { $0.isUsable }) else { return }
        hasConnectedBefore = true
        defaults.set(true, forKey: Keys.didConnect)
    }

    private func reconcileSelection() {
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
    }

    // MARK: - 미러링

    func startMirroring() {
        if isMirroring {
            activateScrcpyWindow()
            return
        }
        guard let scrcpy = tools.scrcpyPath else {
            section = .guide
            showToast(L10n.t(
                "Mirroring tools are missing — please download the app again",
                "미러링 도구를 찾지 못했습니다 — 앱을 다시 받아 주세요"
            ))
            return
        }
        guard let device = currentDevice else {
            showToast(L10n.t("Connect a phone first", "먼저 폰을 연결해 주세요"))
            return
        }
        if device.isUnauthorized {
            showToast(L10n.t(
                "Tap “Allow USB debugging” on the phone screen",
                "폰 화면의 「USB 디버깅 허용」을 눌러 주세요"
            ))
            return
        }
        mirrorState = .connecting(device.displayName)
        refreshInputSource()

        let adbPath = tools.adbPath
        let options = self.options
        let serial = device.id
        let needsRecovery = !device.isUsable
        let autoASCII = autoASCIIInput
        let bundled = tools.bundledDirectory

        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            var targetSerial = serial
            var notes: [String] = []

            // 다른 adb 가 서버를 잡고 있으면 먼저 정리한다 (키보드가 안 먹던 원인).
            var conflict = AdbConflict.none
            let serverCheck = client.ensureServer(explicit: true)
            notes.append(contentsOf: serverCheck.notes)
            conflict = serverCheck.conflict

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

            var foreign: [String] = []
            if conflict.isDetected {
                var excluding: [String] = []
                if let adbPath { excluding.append(adbPath) }
                if let bundled { excluding.append(bundled) }
                foreign = client.foreignAdbProcesses(excluding: excluding)
            }

            let finishedNotes = notes
            let gaveUpFinal = gaveUp
            let recoveredFinal = recoveredDevice
            let finalSerial = targetSerial
            let conflictFinal = conflict
            let foreignFinal = foreign
            DispatchQueue.main.async {
                for note in finishedNotes { self.appendLog(note) }
                self.adbConflict = conflictFinal
                self.foreignAdbProcesses = foreignFinal
                if gaveUpFinal {
                    self.mirrorState = .failed(L10n.t(
                        "Couldn't find the phone again — turn wireless debugging off and on",
                        "폰을 다시 찾지 못했습니다 — 폰의 무선 디버깅을 껐다 켜 주세요"
                    ))
                    self.showToast(L10n.t("Couldn't find the phone again", "폰을 다시 찾지 못했습니다"))
                    return
                }
                if let recovered = recoveredFinal {
                    self.selectedDeviceID = recovered.id
                } else if let found = self.devices.first(where: { $0.id == finalSerial }) {
                    self.selectedDeviceID = found.id
                }
                self.launchScrcpy(scrcpy: scrcpy, adbPath: adbPath, serial: finalSerial, options: options)
                if autoASCII { self.inputGuard.pollFrontmost() }
            }
        }
    }

    private func launchScrcpy(
        scrcpy: String,
        adbPath: String?,
        serial: String,
        options: ScrcpyOptions,
        forceCodec: VideoCodec? = nil
    ) {
        // 이 기기가 예전에 H.265 인코더를 만들지 못했으면 처음부터 H.264 로 간다.
        var options = options
        if let forceCodec {
            options.videoCodec = forceCodec
        } else if options.crispSmallWindow, hevcUnsupportedSerials.contains(serial) {
            options.videoCodec = .h264
        }
        let launchedCodec: VideoCodec? = options.crispSmallWindow ? options.videoCodec : nil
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
        // scrcpy 창 아이콘·연결 끊김 아이콘을 앱 번들(tools/icons)에서 찾게 한다.
        // 없으면 scrcpy 가 `ERROR: Could not load disconnected icon` 을 남긴다.
        if let toolsDirectory = tools.bundledDirectory,
           let iconDirectory = BundledTools.iconDirectory(
               in: toolsDirectory,
               exists: { FileManager.default.fileExists(atPath: $0) }
           ) {
            environment["SCRCPY_ICON_DIR"] = iconDirectory
        }
        environment["PATH"] = pathParts.joined(separator: ":")
        process.environment = environment
        process.standardInput = FileHandle.nullDevice

        AppPaths.ensure(AppPaths.logDirectory)
        if !FileManager.default.fileExists(atPath: AppPaths.scrcpyLog.path) {
            FileManager.default.createFile(atPath: AppPaths.scrcpyLog.path, contents: nil)
        }
        if let handle = try? FileHandle(forWritingTo: AppPaths.scrcpyLog) {
            launchLogOffset = handle.seekToEndOfFile()
            process.standardOutput = handle
            process.standardError = handle
        } else {
            launchLogOffset = 0
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
        }

        process.terminationHandler = { [weak self] finished in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isMirroring = false
                self.scrcpyProcess = nil
                self.stopLogWatching(drain: true)
                self.inputGuard.end()
                self.refreshInputSource()
                if finished.terminationStatus == 0 {
                    self.mirrorState = .ready
                    self.appendLog(L10n.t("scrcpy window closed", "scrcpy 창을 닫았습니다"))
                } else {
                    // H.265 인코더·디코더를 못 만든 경우만 H.264 로 한 번 더 시도한다.
                    if let launchedCodec, launchedCodec == .h265 {
                        let runLog = self.readScrcpyLog(from: self.launchLogOffset)
                        if VideoCodecFallback.shouldFallBack(toH264: runLog) {
                            self.hevcUnsupportedSerials.insert(serial)
                            self.persistHEVCFallback()
                            let notice = VideoCodecFallback.notice(codec: .h265)
                            self.appendLog(notice)
                            self.showToast(notice)
                            self.mirrorState = .connecting(self.currentDevice?.displayName ?? serial)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                                guard let self else { return }
                                self.launchScrcpy(
                                    scrcpy: scrcpy,
                                    adbPath: adbPath,
                                    serial: serial,
                                    options: options,
                                    forceCodec: .h264
                                )
                            }
                            return
                        }
                    }
                    let tail = self.tailOfScrcpyLog()
                    self.mirrorState = .failed(tail.isEmpty
                        ? L10n.t(
                            "scrcpy exited with code \(finished.terminationStatus)",
                            "scrcpy가 코드 \(finished.terminationStatus)로 끝났습니다"
                        )
                        : tail)
                    self.appendLog(L10n.t(
                        "scrcpy exited (code \(finished.terminationStatus)) — \(tail)",
                        "scrcpy 종료 (코드 \(finished.terminationStatus)) — \(tail)"
                    ))
                }
            }
        }

        do {
            try process.run()
            scrcpyProcess = process
            isMirroring = true
            mirrorState = .mirroring(currentDevice?.displayName ?? serial)
            defaults.set(serial, forKey: Keys.lastDevice)
            appendLog(L10n.t("scrcpy started — \(commandPreview)", "scrcpy 실행 — \(commandPreview)"))
            startLogWatching()
            inputGuard.begin(pid: process.processIdentifier)
            refreshInputSource()
        } catch {
            isMirroring = false
            mirrorState = .failed(L10n.t(
                "Couldn't start scrcpy: \(error.localizedDescription)",
                "scrcpy를 실행하지 못했습니다: \(error.localizedDescription)"
            ))
            appendLog(L10n.t(
                "scrcpy failed to start — \(error.localizedDescription)",
                "scrcpy 실행 실패 — \(error.localizedDescription)"
            ))
        }
    }

    func stopMirroring() {
        scrcpyProcess?.terminate()
        appendLog(L10n.t("Closing the mirror window", "미러링 창을 닫습니다"))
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
        let lines = text.split(separator: "\n").map(String.init)
            .filter { !$0.isEmpty && !ScrcpyLog.isBenign($0) }
        return lines.suffix(2).joined(separator: " · ")
    }

    /// 이번 실행에서 새로 붙은 로그만 읽는다 (지난 실행의 실패 문구와 섞이지 않게).
    private func readScrcpyLog(from offset: UInt64) -> String {
        guard let handle = try? FileHandle(forReadingFrom: AppPaths.scrcpyLog) else { return "" }
        defer { try? handle.close() }
        do {
            try handle.seek(toOffset: offset)
            let data = handle.readDataToEndOfFile()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }

    private func persistHEVCFallback() {
        defaults.set(Array(hevcUnsupportedSerials).sorted(), forKey: Keys.hevcUnsupportedSerials)
    }

    // MARK: - scrcpy 경고 · 오류 실시간 표시

    private func startLogWatching() {
        logTail.reset()
        highlightIDs = []
        scrcpyHighlights = []
        inputBlockedInLog = false
        logTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.drainScrcpyLog()
        }
        RunLoop.main.add(timer, forMode: .common)
        logTimer = timer
        drainScrcpyLog()
    }

    private func stopLogWatching(drain: Bool) {
        if drain { drainScrcpyLog() }
        logTimer?.invalidate()
        logTimer = nil
    }

    /// 로그 파일에서 새로 붙은 WARN · ERROR 를 기록과 화면에 올린다.
    private func drainScrcpyLog() {
        let chunk = logTail.readNew(from: AppPaths.scrcpyLog)
        guard !chunk.isEmpty else { return }
        for entry in ScrcpyLog.highlights(in: chunk) where !highlightIDs.contains(entry.id) {
            highlightIDs.insert(entry.id)
            scrcpyHighlights.append(entry)
            appendLog("\(entry.severity.rawValue) — \(entry.text)")
        }
        // INJECT_EVENTS 안내는 WARN/ERROR 접두사가 없는 `Caused by:` 줄에 남는다.
        // 로그 원문에서 찾아 한 번만 화면 경고로 올리고, 배너를 띄운다.
        if !inputBlockedInLog, let line = InputInjectionBlock.detectingLine(in: chunk) {
            inputBlockedInLog = true
            let entry = ScrcpyLog.Entry(severity: .error, text: line)
            if !highlightIDs.contains(entry.id) {
                highlightIDs.insert(entry.id)
                scrcpyHighlights.append(entry)
            }
            appendLog(InputInjectionBlock.title + " — " + InputInjectionBlock.detail)
        }
        scrcpyHighlights = ScrcpyLog.trimmed(scrcpyHighlights)
    }

    // MARK: - 맥 입력기 (한/영)

    private func startInputMonitoring() {
        refreshInputSource()
        inputMonitor.onChange = { [weak self] state in
            guard let self else { return }
            self.inputSource = state
        }
        inputMonitor.start()
    }

    func refreshInputSource() {
        let state = InputSourceMonitor.current()
        if state != inputSource {
            inputSource = state
        }
    }

    private func wireInputGuard() {
        inputGuard.onLog = { [weak self] line in self?.appendLog(line) }
        inputGuard.onStateChange = { [weak self] state in self?.inputSource = state }
    }

    /// 지금 맥 입력기 때문에 글자가 안 들어갈 수 있는지 (경고 배너).
    var showsInputSourceBanner: Bool {
        InputSourcePolicy.shouldWarn(inputSource)
    }

    /// scrcpy 기록(또는 연결 실패 문구)에 입력 주입 차단(`INJECT_EVENTS`) 흔적이 있는지.
    /// 샤오미·포코·레드미에서 화면만 나오고 마우스·키보드가 안 될 때 참이 된다.
    var showsInputBlockedBanner: Bool {
        if inputBlockedInLog { return true }
        if InputInjectionBlock.isBlocked(in: scrcpyHighlights.map(\.text)) { return true }
        if case let .failed(message) = mirrorState, InputInjectionBlock.isBlocked(in: message) { return true }
        return false
    }

    /// 배너에 띄울 문장. 조합 중인 입력기 이름을 함께 보여 준다.
    var inputSourceBannerText: String {
        let name = inputSource.name.isEmpty ? inputSource.id : inputSource.name
        if L10n.isKorean {
            return "맥 입력기가 \(name) 상태라 글자가 안 들어갈 수 있습니다. 메뉴 막대에서 영문(ABC)으로 바꾸고, 한/영 전환은 미러링 창 안에서 Shift+Space를 눌러 주세요."
        }
        return "Your Mac input source is \(name) (non-ASCII), which can block letter input. Switch macOS input to ABC, and press Shift+Space inside the mirror window to toggle Korean/IME."
    }

    // MARK: - adb 충돌 정리

    func resolveAdbConflict() {
        guard let adbPath = tools.adbPath else { return }
        let bundled = tools.bundledDirectory
        isBusy = true
        appendLog(L10n.t("Cleaning up adb and reconnecting…", "adb를 정리하고 다시 연결합니다…"))
        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            let check = client.ensureServer(explicit: true)
            var excluding = [adbPath]
            if let bundled { excluding.append(bundled) }
            let foreign = client.foreignAdbProcesses(excluding: excluding)
            DispatchQueue.main.async {
                for note in check.notes { self.appendLog(note) }
                self.adbConflict = check.conflict
                self.foreignAdbProcesses = foreign
                self.adbServerChecked = true
                self.isBusy = false
                if check.conflict.isDetected {
                    self.showToast(L10n.t(
                        "Another adb is still running — see the note in the app",
                        "다른 adb가 아직 남아 있습니다 — 앱의 안내를 확인해 주세요"
                    ))
                } else {
                    self.showToast(L10n.t("adb cleaned up", "adb를 정리했습니다"))
                    self.refreshDevices(connectWireless: true, announce: false)
                }
            }
        }
    }

    // MARK: - adb 재시작 (사이드바 「맥 도구」)

    /// 사용자가 직접 누르는 adb 재시작 — `kill-server` 뒤 곧바로 `start-server` 로 띄우고
    /// 기기를 다시 찾는다. 페어링이 `protocol fault` 로 끊길 때의 처방이다.
    func restartAdbServer() {
        guard let adbPath = tools.adbPath else {
            showToast(L10n.t(
                "Mirroring tools are missing — please download the app again",
                "미러링 도구를 찾지 못했습니다 — 앱을 다시 받아 주세요"
            ))
            return
        }
        guard !isBusy else { return }
        isBusy = true
        appendLog(L10n.t("Restarting adb…", "adb를 다시 시작합니다…"))
        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            let lines = client.restartServer()
            DispatchQueue.main.async {
                for line in lines { self.appendLog(line) }
                self.adbConflict = .none
                self.foreignAdbProcesses = []
                self.adbServerChecked = true
                self.isBusy = false
                self.showToast(L10n.t(
                    "adb restarted — finding the phone again",
                    "adb를 다시 시작했습니다 — 폰을 다시 찾습니다"
                ))
                self.refreshDevices(connectWireless: true, announce: false)
            }
        }
    }

    // MARK: - QR 페어링

    func beginPairing() {
        stopPairingBrowsers()
        credentials = QRPayload.credentials()
        refreshQRCode()
        phase = .waiting
        pairingNote = L10n.t(
            "On the phone open “Pair device with QR code” and point it at this QR.",
            "폰에서 「QR 코드로 기기 페어링」을 열고 이 QR을 비춰 주세요."
        )
        discoveredPairs = []
        manualCode = ""

        bonjourPairing.onInstance = { [weak self] instance in
            guard let self else { return }
            let isNew = !self.discoveredPairs.contains(where: { $0.endpoint == instance.endpoint })
            // 진단·화면을 위해 들리는 서비스는 모두 기록해 둔다.
            if isNew { self.discoveredPairs.append(instance) }
            // 지금 QR 과 같은 서비스에만 자동 페어링을 건다. 예전 QR 이나 다른 페어링
            // 세션이 먼저 잡히면 wrongPassword 로 끝나 진짜 QR 의 페어링이 막힌다.
            guard PairingServiceMatch.matches(
                instance.name,
                expected: self.credentials.serviceName
            ) else {
                if isNew,
                   let notice = PairingServiceMatch.ignoredNotice(
                       name: instance.name,
                       expected: self.credentials.serviceName
                   ) {
                    self.appendLog(notice)
                }
                return
            }
            guard self.isWaitingForPairing else { return }
            self.scheduleAttemptPair(instance.endpoint, code: self.credentials.password, source: "Bonjour")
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
        // 예약해 둔 페어링이 있으면 취소한다 (새 QR 과 섞이지 않게).
        pendingPairWork?.cancel()
        pendingPairWork = nil
        pairingDebounce.clear()
    }

    private func pollPairing() {
        guard isWaitingForPairing, !pairingPolling, let adbPath = tools.adbPath else { return }
        pairingPolling = true
        let expectedName = credentials.serviceName

        DispatchQueue.global(qos: .userInitiated).async {
            let services = AdbClient(path: adbPath).mdnsServices()
            DispatchQueue.main.async {
                self.pairingPolling = false
                guard self.isWaitingForPairing else { return }
                for service in services where service.isPairing {
                    if !self.discoveredPairs.contains(where: { $0.endpoint == service.endpoint }) {
                        self.discoveredPairs.append(BonjourInstance(name: service.name, endpoint: service.endpoint))
                    }
                }
                let match = services.first { service in
                    service.isPairing && PairingServiceMatch.matches(service.name, expected: expectedName)
                }
                if let match {
                    self.scheduleAttemptPair(match.endpoint, code: self.credentials.password, source: "adb mDNS")
                }
            }
        }
    }

    /// 아직 페어링을 걸기 전인지 (0.4초 예약을 기다리는 「폰 발견」 단계 포함).
    private var isWaitingForPairing: Bool {
        switch phase {
        case .waiting, .found: return true
        default: return false
        }
    }

    /// 서비스를 알아낸 즉시가 아니라 **아주 잠깐(0.4초) 뒤** 페어링을 건다.
    ///
    /// 폰이 `_adb-tls-pairing._tcp` 를 광고한 직후에는 TLS 페어링 소켓이 아직 준비되지 않았을
    /// 수 있다. 그때 바로 `adb pair` 를 걸면 초기 핸드셰이크가 끊긴다(v1.2.6 실기). 같은 주소로
    /// Bonjour 통지와 1초 폴링이 겹쳐도 예약은 하나만 남긴다.
    private func scheduleAttemptPair(_ endpoint: Endpoint, code: String, source: String) {
        guard isWaitingForPairing else { return }
        // 같은 주소가 이미 예약돼 있으면 중복 호출이다 — 그대로 둔다.
        guard pairingDebounce.offer(endpoint) else { return }
        pendingPairWork?.cancel()

        // 화면에는 「폰 발견」으로 먼저 알리고, 기다리는 동안 타이머를 하나만 건다.
        phase = .found(endpoint.text)
        pairingNote = L10n.t(
            "Found the phone — pairing in a moment…",
            "폰을 찾았습니다. 잠시 뒤 자동으로 페어링합니다…"
        )

        let address = endpoint.text
        let waitMilliseconds = Int((PairingDebounce.delay * 1000).rounded())
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.pairingDebounce.fire() else { return }
            self.pendingPairWork = nil
            guard case .found = self.phase else { return }
            self.appendLog(L10n.t(
                "Pairing \(address) — waited \(waitMilliseconds) ms so the phone is ready",
                "\(address) 페어링 — 폰이 준비되도록 \(waitMilliseconds)ms 기다렸습니다"
            ))
            self.attemptPair(endpoint, code: code, source: source)
        }
        pendingPairWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + PairingDebounce.delay, execute: work)
    }

    func attemptPair(_ endpoint: Endpoint, code: String, source: String) {
        switch phase {
        case .pairing, .paired: return
        default: break
        }
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showToast(L10n.t("Type the 6-digit code", "6자리 코드를 입력해 주세요"))
            return
        }
        guard let adbPath = tools.adbPath else {
            phase = .failed(L10n.t("adb isn't ready", "adb가 준비되어 있지 않습니다"))
            pairingNote = L10n.t(
                "Installing the app again brings adb with it.",
                "앱을 다시 설치하면 함께 들어 있는 adb로 바로 됩니다."
            )
            return
        }
        phase = .pairing(endpoint.text)
        pairingNote = L10n.t("Pairing with the phone…", "폰과 페어링하는 중입니다…")
        appendLog("adb pair \(endpoint.text) — \(source)")

        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            var result = client.pair(endpoint, code: trimmed)
            var notes: [String] = []

            // v1.2.7 — 앱을 여러 번 업데이트하는 동안 백그라운드에 남은 옛 adb 데몬이
            // `protocol fault (couldn't read status message): Undefined error: 0` 으로 페어링을
            // 끊는다. 그런 오류만 adb 를 내렸다 올린 뒤 **한 번만** 다시 시도한다.
            if PairingRecovery.shouldRestartServer(after: result) {
                DispatchQueue.main.async {
                    guard case .pairing = self.phase else { return }
                    self.pairingNote = L10n.t(
                        "The adb server got in the way — restarting adb and trying once more…",
                        "adb 서버가 방해했습니다 — adb를 다시 시작하고 한 번 더 시도합니다…"
                    )
                }
                notes.append(L10n.t(
                    "adb pair broke on a stale adb server — restarting adb and trying once more",
                    "adb 데몬이 꼬여 페어링이 끊겼습니다 — adb를 다시 시작하고 한 번 더 시도합니다"
                ))
                notes.append(contentsOf: client.restartServer())
                result = client.pair(endpoint, code: trimmed)
                notes.append(result.isSuccess
                    ? L10n.t("Paired on the second try", "다시 시도한 끝에 페어링했습니다")
                    : L10n.t(
                        "Still not pairing after the adb restart",
                        "adb를 다시 시작해도 페어링되지 않았습니다"
                    ))
            }

            let finalResult = result
            let finishedNotes = notes
            DispatchQueue.main.async {
                for note in finishedNotes { self.appendLog(note) }
                self.finishPairing(with: finalResult)
            }
        }
    }

    private func finishPairing(with result: PairingResult) {
        switch result {
        case .success(let endpoint):
            phase = .paired(endpoint.text)
            pairingNote = L10n.t(
                "Paired. Connecting to the phone now…",
                "페어링되었습니다. 이제 폰을 연결합니다…"
            )
            defaults.set(true, forKey: Keys.didPair)
            hasPairedBefore = true
            appendLog(L10n.t("Paired — \(endpoint.text)", "페어링 완료 — \(endpoint.text)"))
            stopPairingBrowsers()
            showToast(L10n.t("Paired", "페어링 완료"))
            connectAfterPairing(near: endpoint)
        default:
            phase = .failed(result.headline)
            pairingNote = result.guidance
            appendLog(L10n.t(
                "Pairing failed — \(result.headline) · \(result.detailText)",
                "페어링 실패 — \(result.headline) · \(result.detailText)"
            ))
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
                    self.pairingNote = L10n.t(
                        "Connected to the phone · \(connectedAddress)",
                        "폰과 연결되었습니다 · \(connectedAddress)"
                    )
                    self.appendLog(L10n.t(
                        "adb connect \(connectedAddress) — connected",
                        "adb connect \(connectedAddress) — 연결됨"
                    ))
                } else if let first = list.first(where: { $0.isUsable }) {
                    self.pairingNote = L10n.t(
                        "Connected to the phone · \(first.id)",
                        "폰과 연결되었습니다 · \(first.id)"
                    )
                } else {
                    self.pairingNote = L10n.t(
                        "Pairing finished. Press Refresh on the Connect screen.",
                        "페어링은 끝났습니다. 「연결」 화면에서 새로고침을 눌러 주세요."
                    )
                }
            }
        }
    }

    func pairManually() {
        guard let endpoint = Endpoint.parse(manualAddress) else {
            phase = .failed(L10n.t("Check the address", "주소를 확인해 주세요"))
            pairingNote = L10n.t(
                "Type the IP and port shown on the phone like “192.168.0.5:37123”.",
                "폰에 보이는 IP와 포트를 「192.168.0.5:37123」처럼 적어 주세요."
            )
            return
        }
        attemptPair(endpoint, code: manualCode, source: L10n.t("typed by hand", "직접 입력"))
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
            showToast(L10n.t("Opened the notices folder", "고지 문서 폴더를 열었습니다"))
            return
        }
        if let first = documents.first {
            NSWorkspace.shared.open(URL(fileURLWithPath: first))
            return
        }
        showToast(L10n.t("Couldn't find the license documents", "라이선스 문서를 찾지 못했습니다"))
    }

    // MARK: - 파일 보내기 (맥 → 폰 Download)

    /// 파일 고르기 창을 열어 고른 파일들을 폰으로 보낸다.
    func pickFilesToSend() {
        guard currentDevice?.isUsable == true, tools.adbPath != nil else {
            showToast(L10n.t("Connect a phone first", "먼저 폰을 연결해 주세요"))
            return
        }
        let panel = NSOpenPanel()
        panel.title = L10n.t("Send files to the phone", "폰으로 보낼 파일 고르기")
        panel.prompt = L10n.t("Send", "보내기")
        panel.message = L10n.t(
            "Files are copied to /sdcard/Download on the phone.",
            "고른 파일은 폰의 /sdcard/Download 로 복사됩니다."
        )
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = true
        if panel.runModal() == .OK {
            sendFiles(panel.urls)
        }
    }

    /// 드롭·선택된 파일들을 `adb push` 로 폰의 Download 폴더에 보낸다.
    func sendFiles(_ urls: [URL]) {
        guard !isTransferring else {
            FileDrop.discardTemporaryCopies(in: urls)
            showToast(L10n.t("Waiting for the previous files", "먼저 보내는 파일이 끝나기를 기다려 주세요"))
            return
        }
        guard let adbPath = tools.adbPath else {
            showToast(L10n.t(
                "Mirroring tools are missing — please download the app again",
                "미러링 도구를 찾지 못했습니다 — 앱을 다시 받아 주세요"
            ))
            return
        }
        guard let device = currentDevice, device.isUsable else {
            showToast(L10n.t("Connect a phone first", "먼저 폰을 연결해 주세요"))
            return
        }
        let files = urls.filter { url in
            var directory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &directory)
            return exists && !directory.boolValue
        }
        guard !files.isEmpty else {
            FileDrop.discardTemporaryCopies(in: urls)
            showToast(L10n.t("No files to send", "보낼 파일이 없습니다"))
            return
        }

        let serial = device.id
        let items = files.enumerated().map { index, url in
            TransferItem(
                id: index,
                name: FileTransfer.sanitize(url.lastPathComponent),
                byteSize: Self.byteSize(of: url)
            )
        }
        let progress = TransferProgress(items: items)
        transfer = progress
        isTransferring = true
        transferStatus = progress.summary
        appendLog(L10n.count(
            files.count,
            one: "Sending 1 file to the phone…",
            many: "Sending \(files.count) files to the phone…",
            korean: "폰으로 파일 \(files.count)개를 보냅니다…"
        ))

        DispatchQueue.global(qos: .userInitiated).async {
            let client = AdbClient(path: adbPath)
            var sent: [String] = []
            var failed: [String] = []

            for (index, url) in files.enumerated() {
                let name = items[index].name
                DispatchQueue.main.async {
                    guard var current = self.transfer else { return }
                    current.markSending(index)
                    self.transfer = current
                    self.transferStatus = current.summary
                }
                let remote = FileTransfer.remotePath(for: name)
                let result = client.pushFile(localPath: url.path, remotePath: remote, serial: serial)
                let didSend = result?.status == 0
                if didSend {
                    // 사진·영상·음원은 갤러리·미디어 앱에 바로 보이도록 스캔을 알린다.
                    if FileTransfer.isMedia(name) {
                        client.scanMedia(remotePath: remote, serial: serial)
                    }
                    sent.append(name)
                } else {
                    failed.append(name)
                }
                DispatchQueue.main.async {
                    guard var current = self.transfer else { return }
                    if didSend { current.markSent(index) } else { current.markFailed(index) }
                    self.transfer = current
                    self.transferStatus = current.summary
                }
                // 드롭 때문에 임시로 복사해 둔 파일이면 보낸 뒤 지운다.
                FileDrop.removeTemporaryCopy(for: url)
            }

            let sentFinal = sent
            let failedFinal = failed
            DispatchQueue.main.async {
                self.isTransferring = false
                for name in sentFinal {
                    self.appendLog(L10n.t(
                        "File sent: \(name) → /sdcard/Download/",
                        "파일 전송 완료: \(name) → /sdcard/Download/"
                    ))
                }
                for name in failedFinal {
                    self.appendLog(L10n.t("File failed: \(name)", "파일 전송 실패: \(name)"))
                }
                // 카드가 완료(✓) 모습을 그대로 보여 줄 수 있게 진행 상황은 남긴다.
                if let finished = self.transfer {
                    self.transferStatus = finished.summary
                }
                if failedFinal.isEmpty {
                    self.transferStatus = nil
                    self.showToast(L10n.count(
                        sentFinal.count,
                        one: "Sent 1 file to Download",
                        many: "Sent \(sentFinal.count) files to Download",
                        korean: "파일 \(sentFinal.count)개를 Download로 보냈습니다"
                    ))
                } else {
                    let message = L10n.t(
                        "\(failedFinal.count) file(s) failed to send",
                        "\(failedFinal.count)개 파일을 보내지 못했습니다"
                    )
                    self.transferStatus = message
                    self.showToast(message)
                }
            }
        }
    }

    /// 드롭존 카드의 완료 표시를 지운다.
    func clearTransfer() {
        guard !isTransferring else { return }
        transfer = nil
        transferStatus = nil
    }

    private static func byteSize(of url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }

    func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast(L10n.t("Copied", "복사했습니다"))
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

    /// `최근 기록` 전체를 최신 줄부터 맨 위에 오게 클립보드로 복사한다.
    func copyRecentLog() {
        guard !logLines.isEmpty else {
            showToast(L10n.t("There is no log to copy yet", "복사할 기록이 아직 없습니다"))
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(LogExport.newestFirst(logLines), forType: .string)
        showToast(L10n.t("Copied the log — newest line first", "기록을 복사했습니다 — 최신 줄부터"))
    }

    private func persistOptions() {
        defaults.set(options.turnScreenOff, forKey: Keys.turnScreenOff)
        defaults.set(options.alwaysOnTop, forKey: Keys.alwaysOnTop)
        defaults.set(options.stayAwake, forKey: Keys.stayAwake)
        defaults.set(options.keyboardMode.rawValue, forKey: Keys.keyboardMode)
        defaults.set(options.crispSmallWindow, forKey: Keys.crispSmallWindow)
    }

    private func loadSettings() {
        hasPairedBefore = defaults.bool(forKey: Keys.didPair)
        hasConnectedBefore = defaults.bool(forKey: Keys.didConnect)
        options = ScrcpyOptions(
            turnScreenOff: defaults.object(forKey: Keys.turnScreenOff) as? Bool ?? false,
            alwaysOnTop: defaults.object(forKey: Keys.alwaysOnTop) as? Bool ?? true,
            stayAwake: defaults.object(forKey: Keys.stayAwake) as? Bool ?? true,
            keyboardMode: KeyboardMode(rawValue: defaults.string(forKey: Keys.keyboardMode) ?? "") ?? .uhid,
            crispSmallWindow: defaults.object(forKey: Keys.crispSmallWindow) as? Bool ?? true
        )
        autoWireless = defaults.object(forKey: Keys.autoWireless) as? Bool ?? true
        autoASCIIInput = defaults.object(forKey: Keys.autoASCIIInput) as? Bool ?? true
        selectedDeviceID = defaults.string(forKey: Keys.lastDevice)
        deviceBrand = DeviceBrand(rawValue: defaults.string(forKey: Keys.brand) ?? "") ?? .other
        hevcUnsupportedSerials = Set(defaults.stringArray(forKey: Keys.hevcUnsupportedSerials) ?? [])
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
            if self.isMirroring {
                // 미러링 중에는 앞에 있는 창과 입력기만 확인한다 (가볍게).
                self.inputGuard.pollFrontmost()
                return
            }
            if self.isBusy { return }
            self.pollTick += 1
            // mDNS 조회(adb mdns services)는 15초에 한 번만 — adb 프로세스를 아낀다.
            let deepScan = self.pollTick % 5 == 0
            self.refreshDevices(connectWireless: deepScan && self.autoWireless, announce: false)
        }
        RunLoop.main.add(timer, forMode: .common)
        deviceTimer = timer
    }

    // MARK: - 미리보기 (화면 캡처용)

    private func configurePreview() {
        let toolsDirectory = "/Applications/MirrorQR.app/Contents/Resources/tools"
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
        hasPairedBefore = true
        hasConnectedBefore = true
        credentials = PairingCredentials(serviceName: "MirrorQR-4821", password: "k7mq3f9tz2")
        phase = .found("192.168.0.126:45337")
        pairingNote = L10n.t(
            "Found the phone. Pairing starts automatically in a moment.",
            "폰을 찾았습니다. 잠시만 기다리면 자동으로 페어링됩니다."
        )
        discoveredPairs = [BonjourInstance(name: "MirrorQR-4821", endpoint: Endpoint(host: "192.168.0.126", port: 37123))]
        discoveredConnects = [MdnsService(name: "adb-R58M12ABCDE", type: "_adb-tls-connect._tcp", endpoint: Endpoint(host: "192.168.0.126", port: 45337))]
        inputSource = InputSourceState(id: "com.apple.keylayout.ABC", name: "ABC", isASCIICapable: true)
        logLines = [
            "11:02:13  " + L10n.t("adb devices — 2 found", "adb devices — 2대 발견"),
            "11:02:40  " + L10n.t(
                "scrcpy started — scrcpy --keyboard=uhid --always-on-top --stay-awake",
                "scrcpy 실행 — scrcpy --keyboard=uhid --always-on-top --stay-awake"
            )
        ]
        refreshQRCode()
        updateCommandPreview()
    }

    /// 캡처용: 한글 입력기 상태를 흉내 낸다.
    func previewInputSource(_ state: InputSourceState) {
        inputSource = state
    }

    /// 캡처용: scrcpy 경고·오류를 흉내 낸다.
    func previewScrcpyHighlights(_ entries: [ScrcpyLog.Entry]) {
        scrcpyHighlights = entries
        inputBlockedInLog = InputInjectionBlock.isBlocked(in: entries.map(\.text))
    }

    /// 캡처용: 연결 실패 문구를 흉내 낸다 (입력 주입 차단 배너 확인용).
    func previewFailure(_ message: String) {
        mirrorState = .failed(message)
    }

    /// 캡처용: adb 충돌 안내를 흉내 낸다.
    func previewAdbConflict(_ conflict: AdbConflict, foreign: [String] = []) {
        adbConflict = conflict
        foreignAdbProcesses = foreign
    }

    /// 캡처용: 파일 전송 중·완료 모습을 흉내 낸다.
    func previewTransfer(_ progress: TransferProgress) {
        transfer = progress
        isTransferring = progress.isActive
        transferStatus = progress.summary
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}

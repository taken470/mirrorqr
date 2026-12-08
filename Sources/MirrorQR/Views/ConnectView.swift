import AppKit
import SwiftUI
import MirrorQRCore

struct ConnectView: View {
    @ObservedObject var model: AppModel
    @State private var isScreenDropTargeted = false

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 15) {
                PageHeader(
                    title: L10n.t("Connect", "연결"),
                    subtitle: AppSection.connect.subtitle,
                    statusText: statusText,
                    statusColor: statusColor
                )
                if model.showsInputBlockedBanner {
                    WarningBanner(
                        title: InputInjectionBlock.title,
                        detail: InputInjectionBlock.detail + "\n" + InputInjectionBlock.path,
                        symbol: "hand.raised.fill",
                        tint: Theme.warning,
                        actionTitle: InputInjectionBlock.actionTitle,
                        action: { model.section = .guide }
                    )
                }
                if model.showsInputSourceBanner {
                    WarningBanner(
                        title: L10n.t(
                            "Mac input source is non-ASCII — letters may not arrive",
                            "맥 입력기가 한글 상태라 글자가 안 들어갈 수 있습니다"
                        ),
                        detail: model.inputSourceBannerText,
                        actionTitle: L10n.t("Check again", "다시 확인"),
                        action: { model.refreshInputSource() }
                    )
                }
                if !model.tools.isReady {
                    toolsMissingBanner
                }
                if model.adbConflict.isDetected {
                    AdbConflictCard(
                        conflict: model.adbConflict,
                        foreign: model.foreignAdbProcesses,
                        isBusy: model.isBusy,
                        onClean: { model.resolveAdbConflict() }
                    )
                }
                HStack(alignment: .top, spacing: 15) {
                    VStack(spacing: 15) {
                        heroCard
                        commandCard
                        // 화면 가운데 빈 자리를 채우는 큰 드롭존 (스크롤 안에서는 300pt, 넓으면 최대 420pt)
                        fileDropZone
                            .frame(minHeight: 240, idealHeight: 300, maxHeight: 340)
                    }
                    optionsCard
                        .frame(width: 292)
                }
                devicesCard
                if !model.scrcpyHighlights.isEmpty {
                    ScrcpyIssuesCard(
                        entries: model.scrcpyHighlights,
                        logPath: "~/Library/Logs/MirrorQR/scrcpy.log"
                    )
                }
                if !model.hasPairedBefore {
                    firstRunHint
                }
            }
        }
        // 창 어디에 파일을 떨어뜨려도 폰으로 보낸다 (카드 밖 드롭도 받도록 화면 전체에 건다).
        .onDrop(of: FileDrop.types, isTargeted: $isScreenDropTargeted) { providers in
            handleScreenDrop(providers)
        }
        .overlay {
            if isScreenDropTargeted { screenDropOverlay }
        }
    }

    /// 화면 전체 드롭 — 연결된 기기가 없으면 `sendFiles` 가 토스트로 알려 준다.
    private func handleScreenDrop(_ providers: [NSItemProvider]) -> Bool {
        guard !providers.isEmpty else { return false }
        FileDrop.collect(providers) { urls in
            guard !urls.isEmpty else { return }
            model.sendFiles(urls)
        }
        return true
    }

    /// 드래그 중일 때만 보이는 안내 테두리 (드롭을 막지 않도록 히트테스트 끔).
    private var screenDropOverlay: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Theme.accentSoft.opacity(0.12))
                )
            Label(
                L10n.t("Drop to send to the phone", "놓으면 폰으로 보냅니다"),
                systemImage: "arrow.up.doc.fill"
            )
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(Theme.accent)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(Capsule().fill(Theme.card))
        }
        .padding(10)
        .allowsHitTesting(false)
    }

    // MARK: 상태

    private var statusText: String {
        switch model.mirrorState {
        case .idle, .scanning: return L10n.t("Looking for a phone", "폰 찾는 중")
        case .ready: return L10n.t("Ready to connect", "연결 준비됨")
        case .connecting: return L10n.t("Connecting", "연결 중")
        case .mirroring: return L10n.t("Mirroring", "미러링 중")
        case .failed: return L10n.t("Needs a look", "확인 필요")
        }
    }

    private var statusColor: Color {
        switch model.mirrorState {
        case .idle, .scanning: return Theme.subink
        case .ready: return Theme.success
        case .connecting: return Theme.accent
        case .mirroring: return Theme.success
        case .failed: return Theme.danger
        }
    }

    private var heroTitle: String {
        switch model.mirrorState {
        case .mirroring(let name): return L10n.t("Mirroring \(name)", "\(name) 미러링 중")
        case .connecting(let name): return L10n.t("Connecting to \(name)", "\(name)에 연결하는 중")
        case .failed: return L10n.t("Something went wrong", "연결에 문제가 있어요")
        case .idle, .scanning:
            return model.devices.isEmpty
                ? L10n.t("Looking for your phone", "폰을 찾고 있어요")
                : L10n.t("Ready to connect", "연결할 준비가 됐어요")
        case .ready:
            return model.currentDevice.map { L10n.t("\($0.displayName) is ready", "\($0.displayName) 준비됨") }
                ?? L10n.t("Ready to connect", "연결할 준비가 됐어요")
        }
    }

    private var heroDetail: String {
        switch model.mirrorState {
        case .mirroring:
            return L10n.t(
                "The phone is in its own window. Type with the Mac keyboard.",
                "폰 화면이 새 창에 떠 있습니다. 맥 키보드로 그대로 입력하세요."
            )
        case .connecting(let name):
            return L10n.t(
                "Connecting to \(name) with adb, then opening the scrcpy window.",
                "\(name)에 adb로 접속한 뒤 scrcpy 창을 엽니다."
            )
        case .failed(let message):
            return message
        case .idle, .scanning:
            return L10n.t(
                "A phone on the same Wi-Fi, or plugged in over USB, appears here by itself.",
                "같은 와이파이에 있거나 USB로 연결하면 자동으로 나타납니다."
            )
        case .ready:
            return L10n.t(
                "Press “Start mirroring” to open the phone in a Mac window.",
                "「미러링 시작」을 누르면 폰 화면이 맥 창으로 열립니다."
            )
        }
    }

    private var primaryButtonTitle: String {
        if model.isMirroring { return L10n.t("Mirror window", "미러링 창") }
        if case .failed = model.mirrorState { return L10n.t("Try again", "다시 시도") }
        return L10n.t("Start mirroring", "미러링 시작")
    }

    // MARK: 카드

    private var toolsMissingBanner: some View {
        Card(padding: 14, background: Theme.warning.opacity(0.10)) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.warning)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("Mirroring tools are missing", "미러링 도구를 찾지 못했어요"))
                        .font(Theme.heading(13))
                        .foregroundColor(Theme.ink)
                    Text(L10n.t(
                        "Couldn't read \(model.tools.missingTools.joined(separator: " · ")) that should be inside the app. Download the app again and put it in Applications.",
                        "앱 안에 들어 있어야 할 \(model.tools.missingTools.joined(separator: " · "))를 읽지 못했습니다. 앱을 다시 받아 「응용 프로그램」에 넣어 주세요."
                    ))
                    .font(Theme.caption(11))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Button(L10n.t("Find tools again", "도구 다시 찾기")) { model.refreshTools(userInitiated: true) }
                    .buttonStyle(PrimaryButtonStyle())
                Button(L10n.t("First setup", "처음 설정")) { model.section = .guide }
                    .buttonStyle(QuietButtonStyle())
            }
        }
    }

    private var heroCard: some View {
        Card(padding: 20) {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    Circle().fill(Theme.accentSoft).frame(width: 64, height: 64)
                    Circle().strokeBorder(Theme.accent.opacity(0.20), lineWidth: 1).frame(width: 64, height: 64)
                    Image(systemName: "iphone")
                        .font(.system(size: 25, weight: .regular))
                        .foregroundColor(Theme.accent)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(heroTitle)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(heroDetail)
                        .font(Theme.caption(11.5))
                        .foregroundColor(Theme.subink)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 5) {
                        if let device = model.currentDevice {
                            MiniChip(
                                text: device.connectionLabel,
                                symbol: device.isWireless ? "wifi" : "link",
                                tint: Theme.accent
                            )
                            if device.isUnauthorized {
                                MiniChip(
                                    text: L10n.t("Allow needed", "승인 필요"),
                                    symbol: "exclamationmark.triangle.fill",
                                    tint: Theme.warning
                                )
                            } else if !device.isUsable {
                                MiniChip(
                                    text: L10n.t("Reconnect", "다시 연결"),
                                    symbol: "arrow.triangle.2.circlepath",
                                    tint: Theme.warning
                                )
                            }
                        } else {
                            MiniChip(text: L10n.t("No device", "기기 없음"), symbol: "minus.circle")
                        }
                    }
                }
                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 7) {
                    Button {
                        model.startMirroring()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: model.isMirroring ? "macwindow" : "play.fill")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(primaryButtonTitle)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(model.currentDevice == nil)
                    .opacity(model.currentDevice == nil ? 0.45 : 1)

                    HStack(spacing: 5) {
                        Button(L10n.t("Refresh", "새로고침")) {
                            model.refreshDevices(connectWireless: true)
                        }
                        .buttonStyle(QuietButtonStyle(compact: true))
                        if model.isMirroring {
                            Button(L10n.t("Close", "닫기")) { model.stopMirroring() }
                                .buttonStyle(QuietButtonStyle(compact: true))
                        }
                    }
                }
            }
        }
    }

    private var optionsCard: some View {
        Card(padding: 17) {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text(L10n.t("Connection options", "연결 옵션"))
                        .font(Theme.heading(13.5))
                        .foregroundColor(Theme.ink)
                    Spacer()
                    Text("scrcpy")
                        .font(Theme.monospacedSmall)
                        .foregroundColor(Theme.faint)
                }

                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 7) {
                        Image(systemName: "keyboard")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(Theme.accent)
                            .frame(width: 16, height: 16)
                        Text(L10n.t("Keyboard mode", "키보드 방식"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Theme.ink)
                        Spacer(minLength: 4)
                    }
                    HStack(spacing: 6) {
                        ForEach(KeyboardMode.allCases) { mode in
                            ChoiceChip(
                                title: mode.title,
                                caption: mode.shortLabel,
                                isSelected: model.options.keyboardMode == mode
                            ) {
                                model.options.keyboardMode = mode
                            }
                        }
                    }
                    TipLine(
                        symbol: "command",
                        text: L10n.t(
                            "Shift + Space switches EN/KR",
                            "Shift + Space 로 한/영 전환"
                        )
                    )
                    AlertNote(
                        text: L10n.t(
                            "If letters don't type: set the Mac input to ABC, then press Shift+Space inside the mirror window.",
                            "글자가 안 쳐지면 맥 입력기를 ABC(영문)로 바꾸고, 미러링 창 안에서 Shift+Space로 한/영 전환하세요."
                        )
                    )
                }

                divider

                ToggleRow(
                    symbol: "textformat.size",
                    title: L10n.t(
                        "Crisp small window (HEVC · OpenGL)",
                        "선명한 작은 창 (HEVC·OpenGL)"
                    ),
                    caption: L10n.t(
                        "Native resolution · HEVC 24 Mbps · OpenGL mipmap filtering keeps text sharp; H.264 if the phone can't encode HEVC",
                        "원본 해상도 · HEVC 24Mbps · OpenGL 밉맵 보정으로 창을 줄여도 또렷하게 (H.265 미지원 기기는 H.264로 자동 전환)"
                    ),
                    isOn: $model.options.crispSmallWindow
                )
                divider
                ToggleRow(
                    symbol: "character.cursor.ibeam",
                    title: L10n.t("Auto-switch Mac input to ABC", "맥 입력기 자동 영문(ABC) 전환"),
                    caption: L10n.t(
                        "While the mirror window is in front",
                        "미러링 창을 쓰는 동안"
                    ),
                    isOn: $model.autoASCIIInput
                )
                divider
                ToggleRow(
                    symbol: "moon.fill",
                    title: L10n.t("Turn the phone screen off", "폰 화면 끄고 미러링"),
                    caption: L10n.t("Phone stays black, Mac shows it", "폰은 검게, 맥에는 그대로"),
                    isOn: $model.options.turnScreenOff
                )
                .help(Guidance.screenOffBody)
                if model.options.turnScreenOff {
                    TurnScreenOffNote(
                        stayAwake: model.options.stayAwake,
                        onEnableStayAwake: { model.options.stayAwake = true }
                    )
                }
                divider
                ToggleRow(
                    symbol: "pin.fill",
                    title: L10n.t("Keep on top", "항상 위에 두기"),
                    caption: L10n.t("Pin the window above other apps", "다른 앱 위에 창 고정"),
                    isOn: $model.options.alwaysOnTop
                )
                divider
                ToggleRow(
                    symbol: "sun.max.fill",
                    title: L10n.t("Stay awake", "화면 꺼짐 방지"),
                    caption: L10n.t("Keep the phone from locking", "미러링 중 폰이 잠기지 않게"),
                    isOn: $model.options.stayAwake
                )
                divider
                ToggleRow(
                    symbol: "wifi",
                    title: L10n.t("Auto-connect wirelessly", "무선 자동 연결"),
                    caption: L10n.t("On the same Wi-Fi, by itself", "같은 와이파이에서 알아서"),
                    isOn: $model.autoWireless
                )
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.stroke)
            .frame(height: 1)
    }

    private var devicesCard: some View {
        Card(padding: 17) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 7) {
                    Text(L10n.t("Devices", "기기"))
                        .font(Theme.heading(13.5))
                        .foregroundColor(Theme.ink)
                    Text("\(model.devices.count)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.subink)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Theme.softFill))
                    Spacer()
                    Button {
                        model.refreshDevices(connectWireless: true)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "wifi")
                                .font(.system(size: 9, weight: .semibold))
                            Text(L10n.t("Find wireless devices", "무선 기기 찾기"))
                                .font(.system(size: 10.5, weight: .medium))
                        }
                    }
                    .buttonStyle(QuietButtonStyle(compact: true))
                }

                if model.devices.isEmpty {
                    emptyDevices
                } else {
                    VStack(spacing: 0) {
                        ForEach(model.devices) { device in
                            deviceRow(device)
                            if device.id != model.devices.last?.id {
                                Rectangle()
                                    .fill(Theme.stroke)
                                    .frame(height: 1)
                                    .padding(.leading, 43)
                            }
                        }
                    }
                }
            }
        }
    }

    private var fileDropZone: some View {
        FileDropZone(
            deviceName: model.currentDevice?.displayName,
            isEnabled: model.currentDevice?.isUsable == true,
            transfer: model.transfer,
            onPick: { model.pickFilesToSend() },
            onDrop: { urls in model.sendFiles(urls) },
            onClear: { model.clearTransfer() }
        )
    }

    private func deviceRow(_ device: AdbDevice) -> some View {
        let selected = model.selectedDeviceID == device.id
        return Button {
            model.selectDevice(device)
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(selected ? Theme.accentSoft : Theme.softFill)
                        .frame(width: 32, height: 32)
                    Image(systemName: device.isWireless ? "wifi" : "link")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(selected ? Theme.accent : Theme.subink)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(device.displayName)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(Theme.ink)
                    Text(device.id)
                        .font(Theme.monospacedSmall)
                        .foregroundColor(Theme.faint)
                }
                Spacer(minLength: 8)
                StatusPill(
                    text: pillText(for: device),
                    color: device.isUsable ? Theme.success : Theme.warning
                )
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13))
                    .foregroundColor(selected ? Theme.accent : Theme.faint.opacity(0.45))
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func pillText(for device: AdbDevice) -> String {
        if device.isUsable { return device.connectionLabel }
        if device.isUnauthorized { return L10n.t("Allow needed", "승인 필요") }
        if device.state == "offline" { return L10n.t("Offline · reconnect", "끊김 · 다시 연결") }
        return device.state
    }

    private var emptyDevices: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Image(systemName: "wifi.slash")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(Theme.faint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("No phone in sight", "폰이 보이지 않아요"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Theme.ink)
                    Text(L10n.t(
                        "Plug in USB, or pair once with a QR code and it will be found on the same Wi-Fi from then on.",
                        "USB로 꽂거나, QR로 한 번 페어링해 두면 같은 와이파이에서 자동으로 찾습니다."
                    ))
                    .font(Theme.caption(11))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 6) {
                Button(L10n.t("Pair with QR", "QR로 페어링")) {
                    model.section = .pairing
                    model.beginPairing()
                }
                .buttonStyle(QuietButtonStyle(compact: true))
                Button(L10n.t("See first setup", "처음 설정 보기")) {
                    model.section = .guide
                }
                .buttonStyle(QuietButtonStyle(compact: true))
            }
        }
        .padding(.vertical, 3)
    }

    private var firstRunHint: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.accent)
            Text(L10n.t(
                "First time? Pair once with a QR code. After that, one button on the same Wi-Fi.",
                "처음이라면 QR로 한 번만 페어링하세요. 그다음부터는 같은 와이파이에서 버튼 하나로 연결됩니다."
            ))
            .font(Theme.caption(11))
            .foregroundColor(Theme.subink)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(L10n.t("QR pairing", "QR 페어링")) {
                model.section = .pairing
                model.beginPairing()
            }
            .buttonStyle(QuietButtonStyle(compact: true))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.accentSoft.opacity(0.75))
        )
    }

    private var commandCard: some View {
        Card(padding: 15) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(L10n.t("Command", "실행할 명령"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.faint)
                        .tracking(0.4)
                    Spacer()
                    Text(model.options.summary())
                        .font(Theme.caption(10))
                        .foregroundColor(Theme.faint)
                }
                CommandBox(command: model.commandPreview) {
                    model.copyToPasteboard(model.commandPreview)
                }
                if let last = model.logLines.last {
                    Text(last)
                        .font(Theme.monospacedSmall)
                        .foregroundColor(Theme.faint)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
    }
}

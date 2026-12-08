import SwiftUI
import MirrorQRCore

struct PairingView: View {
    @ObservedObject var model: AppModel
    @State private var showManual = false

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 15) {
                PageHeader(
                    title: L10n.t("QR Pairing", "QR 페어링"),
                    subtitle: AppSection.pairing.subtitle,
                    statusText: phaseText,
                    statusColor: phaseColor
                )
                HStack(alignment: .top, spacing: 15) {
                    qrCard
                        .frame(width: 340)
                    VStack(spacing: 15) {
                        statusCard
                        quickStepsCard
                        manualCard
                    }
                }
                if !model.logLines.isEmpty {
                    LogCard(lines: model.logLines, onCopy: { model.copyRecentLog() })
                }
            }
        }
    }

    // MARK: 상태

    private var phaseText: String {
        switch model.phase {
        case .idle: return L10n.t("Ready", "준비")
        case .waiting: return L10n.t("Waiting for the QR", "QR 기다리는 중")
        case .found: return L10n.t("Phone found", "폰 발견")
        case .pairing: return L10n.t("Pairing", "페어링 중")
        case .paired: return L10n.t("Paired", "페어링 완료")
        case .failed: return L10n.t("Try again", "다시 시도")
        }
    }

    private var phaseColor: Color {
        switch model.phase {
        case .idle: return Theme.subink
        case .waiting, .found, .pairing: return Theme.accent
        case .paired: return Theme.success
        case .failed: return Theme.danger
        }
    }

    private var stageStates: [StageState] {
        switch model.phase {
        case .idle: return [.pending, .pending, .pending, .pending]
        case .waiting: return [.done, .active, .pending, .pending]
        case .found: return [.done, .done, .active, .pending]
        case .pairing: return [.done, .done, .done, .active]
        case .paired: return [.done, .done, .done, .done]
        case .failed: return [.done, .done, .done, .failed]
        }
    }

    private var foundAddress: String? {
        switch model.phase {
        case .found(let address), .pairing(let address), .paired(let address):
            return address
        default:
            return nil
        }
    }

    private var stageTitles: [(String, String?)] {
        let address = foundAddress ?? model.discoveredPairs.last?.endpoint.text
        let waitingDetail: String? = {
            if case .waiting = model.phase {
                return model.pairingNote ?? L10n.t(
                    "Open “Pair device with QR code” on the phone.",
                    "폰에서 「QR 코드로 기기 페어링」을 열어 주세요."
                )
            }
            return nil
        }()
        let finalDetail: String? = {
            switch model.phase {
            case .paired, .failed: return model.pairingNote
            default: return nil
            }
        }()
        return [
            (L10n.t("QR is ready", "QR을 준비했어요"), model.credentials.serviceName),
            (L10n.t("Waiting for the phone to scan", "폰이 QR을 읽기를 기다리는 중"), waitingDetail),
            (
                L10n.t("Phone found", "폰을 찾았어요"),
                address.map {
                    L10n.t(
                        "\($0) · \(max(model.discoveredPairs.count, 1)) mDNS service(s) seen",
                        "\($0) · mDNS \(max(model.discoveredPairs.count, 1))개 감지"
                    )
                }
            ),
            (L10n.t("Paired", "페어링 완료"), finalDetail)
        ]
    }

    // MARK: 카드

    private var qrCard: some View {
        Card(padding: 17) {
            VStack(spacing: 13) {
                HStack(spacing: 6) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.accent)
                    Text(L10n.t("Point the phone at this QR", "이 QR을 폰으로 비추세요"))
                        .font(Theme.heading(12.5))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 0)
                }

                PairingScanWarning()

                ZStack {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(Color.white)
                    if let qr = model.qrImage {
                        Image(nsImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 248, height: 248)
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }
                .frame(width: 282, height: 282)
                .overlay(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(Theme.stroke, lineWidth: 1)
                )

                VStack(spacing: 5) {
                    credentialRow(label: L10n.t("Service", "서비스"), value: model.credentials.serviceName)
                    credentialRow(label: L10n.t("Password", "비밀번호"), value: model.credentials.password)
                }

                HStack(spacing: 6) {
                    Button {
                        model.beginPairing()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 9, weight: .semibold))
                            Text(L10n.t("New QR", "QR 새로 만들기"))
                                .font(.system(size: 11, weight: .medium))
                        }
                    }
                    .buttonStyle(QuietButtonStyle(compact: true))
                    Spacer(minLength: 0)
                    CopyButton(text: model.qrPayload)
                }
            }
        }
    }

    private func credentialRow(label: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(Theme.caption(10))
                .foregroundColor(Theme.faint)
                .frame(width: 58, alignment: .leading)
            Text(value)
                .font(Theme.monospaced)
                .foregroundColor(Theme.subink)
                .lineLimit(1)
            Spacer(minLength: 0)
            CopyButton(text: value, compact: true)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.softFill))
    }

    private var statusCard: some View {
        Card(padding: 17) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L10n.t("Pairing status", "페어링 상태"))
                        .font(Theme.heading(13.5))
                        .foregroundColor(Theme.ink)
                    Spacer()
                    Text(model.phase.isBusy
                        ? L10n.t("Watching", "자동 감시 중")
                        : L10n.t("Idle", "대기"))
                        .font(Theme.caption(10))
                        .foregroundColor(Theme.faint)
                }
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(stageTitles.indices), id: \.self) { index in
                        TimelineRow(
                            state: stageStates[min(index, stageStates.count - 1)],
                            title: stageTitles[index].0,
                            detail: stageTitles[index].1,
                            isLast: index == stageTitles.count - 1
                        )
                    }
                }
            }
        }
    }

    private var quickStepsCard: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.t("On the phone", "폰에서 할 일"))
                        .font(Theme.heading(13))
                        .foregroundColor(Theme.ink)
                    Spacer()
                    Button(L10n.t("Full guide", "전체 안내")) { model.section = .guide }
                        .buttonStyle(QuietButtonStyle(compact: true))
                }
                miniStep(
                    1,
                    L10n.t("Turn on Wireless debugging", "무선 디버깅 켜기"),
                    L10n.t("Developer options › Wireless debugging", "개발자 옵션 › 무선 디버깅")
                )
                miniStep(
                    2,
                    L10n.t("Tap “Pair device with QR code”", "「QR 코드로 기기 페어링」 누르기"),
                    L10n.t("Top of the Wireless debugging screen", "무선 디버깅 화면 위쪽")
                )
                miniStep(
                    3,
                    L10n.t("Point it at this QR", "이 화면의 QR 비추기"),
                    L10n.t("It pairs by itself in a few seconds", "몇 초 안에 자동으로 페어링됩니다")
                )
                AlertNote(
                    text: L10n.t(
                        "Letters not typing? Set the Mac input to ABC, then press Shift+Space inside the mirror window.",
                        "글자가 안 쳐지면 맥 입력기를 ABC(영문)로 바꾸고, 미러링 창 안에서 Shift+Space로 한/영 전환하세요."
                    )
                )
            }
        }
    }

    private func miniStep(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            StepBadge(number: number, size: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(Theme.caption(10))
                    .foregroundColor(Theme.faint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var manualCard: some View {
        Card(padding: 15) {
            VStack(alignment: .leading, spacing: 9) {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { showManual.toggle() }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: showManual ? "chevron.down" : "chevron.right")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundColor(Theme.faint)
                        Text(L10n.t("Pair with IP · code", "IP · 코드로 직접 페어링"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(Theme.ink)
                        Spacer()
                        Text(L10n.t("If the QR fails", "QR이 안 될 때"))
                            .font(Theme.caption(10))
                            .foregroundColor(Theme.faint)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if showManual {
                    HStack(spacing: 7) {
                        TextField("192.168.0.5:37123", text: $model.manualAddress)
                            .textFieldStyle(.roundedBorder)
                            .font(Theme.monospaced)
                        TextField(L10n.t("6 digits", "6자리"), text: $model.manualCode)
                            .textFieldStyle(.roundedBorder)
                            .font(Theme.monospaced)
                            .frame(width: 84)
                        Button(L10n.t("Pair", "페어링")) { model.pairManually() }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    Text(L10n.t(
                        "Type the IP:port and 6-digit code shown under “Pair device with pairing code” on the phone.",
                        "폰의 무선 디버깅 › 「페어링 코드로 기기 페어링」에 보이는 IP:포트와 6자리 코드를 적어 주세요."
                    ))
                    .font(Theme.caption(10))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

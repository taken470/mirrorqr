import SwiftUI
import MirrorQRCore

struct GuideView: View {
    @ObservedObject var model: AppModel

    private var sections: [SetupSection] { SetupGuide.sections(for: model.deviceBrand) }
    private var stepCount: Int { SetupGuide.stepCount(for: model.deviceBrand) }

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 15) {
                PageHeader(
                    title: L10n.t("First setup", "처음 설정"),
                    subtitle: AppSection.guide.subtitle,
                    statusText: L10n.t("\(stepCount) steps on the phone", "폰에서 \(stepCount)단계"),
                    statusColor: Theme.accent
                )
                inputSourceNotice
                brandCard
                introCard
                toolsCard
                ForEach(sections) { section in
                    sectionCard(section, tag: model.deviceBrand.shortTitle)
                }
                troubleCard
                FAQCard()
            }
        }
    }

    // MARK: 입력기 주의 (빨간 글씨)

    private var inputSourceNotice: some View {
        Card(padding: 16, background: Theme.alert.opacity(0.07)) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Theme.alert)
                    Text(L10n.t("If letters don't type", "글자가 안 쳐질 때"))
                        .font(Theme.heading(13.5))
                        .foregroundColor(Theme.alert)
                    Spacer(minLength: 0)
                }
                Text(L10n.t(
                    "Switch the Mac input source to English (ABC). To toggle Korean/IME inside the phone, press Shift+Space in the mirror window — do not type through the Mac Korean input method.",
                    "맥 입력기를 영문(ABC)으로 전환하세요. 한/영 전환은 미러링 창 안에서 Shift+Space를 누르면 됩니다. 맥의 한글 입력기 상태로는 글자가 폰에 들어가지 않습니다."
                ))
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.alert)
                .fixedSize(horizontal: false, vertical: true)
                Text(L10n.t(
                    "MirrorQR switches the Mac input to ABC by itself while the mirror window is in front (Connection options → “Auto-switch Mac input to ABC”) and restores your Korean input when you leave it.",
                    "MirrorQR는 미러링 창을 쓰는 동안 맥 입력기를 스스로 ABC로 바꾸고(연결 옵션 → 「맥 입력기 자동 영문(ABC) 전환」, 기본 켜짐), 창에서 나가면 원래 입력기로 되돌립니다."
                ))
                .font(Theme.caption(11))
                .foregroundColor(Theme.subink)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.alert.opacity(0.30), lineWidth: 1)
        )
    }

    // MARK: 기종

    private var brandCard: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.accentSoft)
                            .frame(width: 29, height: 29)
                        Image(systemName: "iphone")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.accent)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L10n.t("Phone model", "폰 기종"))
                            .font(Theme.heading(13))
                            .foregroundColor(Theme.ink)
                        Text(L10n.t(
                            "The steps below use the real menu names for the model you pick.",
                            "고른 기종에 맞춰 실제 설정 메뉴 이름을 보여 줍니다."
                        ))
                        .font(Theme.caption(10.5))
                        .foregroundColor(Theme.subink)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 6) {
                    ForEach(DeviceBrand.allCases) { brand in
                        BrandChip(brand: brand, isSelected: model.deviceBrand == brand) {
                            model.selectBrand(brand)
                        }
                    }
                }
            }
        }
    }

    private var introCard: some View {
        Card(padding: 16, background: Theme.accentSoft) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checklist")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.accent)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.t("\(stepCount) steps on the phone — that's all", "폰에서 \(stepCount)단계면 끝납니다"))
                        .font(Theme.heading(13))
                        .foregroundColor(Theme.ink)
                    Text(L10n.t(
                        "adb · scrcpy live inside the app, so there is nothing to install on the Mac. Just tap and type on the phone in the numbered order.",
                        "미러링 도구(adb · scrcpy)가 앱 안에 들어 있어 맥에는 설치할 것이 없습니다. 번호 순서대로 폰에서 누르고 입력하면 됩니다."
                    ))
                    .font(Theme.caption(11))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Button {
                    model.copyToPasteboard(plainTextGuide())
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc").font(.system(size: 9, weight: .semibold))
                        Text(L10n.t("Copy guide", "안내 복사")).font(.system(size: 11, weight: .medium))
                    }
                }
                .buttonStyle(QuietButtonStyle(compact: true))
            }
        }
    }

    private var toolsCard: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(model.tools.isReady ? Theme.accentSoft : Theme.warning.opacity(0.12))
                            .frame(width: 29, height: 29)
                        Image(systemName: model.tools.isReady ? "shippingbox" : "exclamationmark.triangle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(model.tools.isReady ? Theme.accent : Theme.warning)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.tools.isReady
                            ? L10n.t("Mirroring tools are bundled", "미러링 도구 내장")
                            : L10n.t("Mirroring tools not found", "미러링 도구를 찾지 못함"))
                            .font(Theme.heading(12.5))
                            .foregroundColor(Theme.ink)
                        Text(toolsDetail)
                            .font(Theme.caption(10.5))
                            .foregroundColor(Theme.subink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Button(L10n.t("Find tools again", "도구 다시 찾기")) { model.refreshTools(userInitiated: true) }
                        .buttonStyle(QuietButtonStyle(compact: true))
                    Button(L10n.t("Licenses", "라이선스")) { model.openLicenses() }
                        .buttonStyle(QuietButtonStyle(compact: true))
                }
                Rectangle()
                    .fill(Theme.stroke)
                    .frame(height: 1)
                HStack(spacing: 6) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Theme.faint)
                    Text(L10n.t(
                        "This app uses FFmpeg (LGPLv2.1) and other open-source tools — see Licenses.",
                        "이 앱은 FFmpeg(LGPLv2.1) 등 오픈소스를 사용합니다 — 라이선스를 참고하세요."
                    ))
                    .font(Theme.caption(10.5))
                    .foregroundColor(Theme.subink)
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var toolsDetail: String {
        guard model.tools.isReady else {
            return L10n.t(
                "Couldn't read adb · scrcpy inside the app. Download the app again and put it in Applications.",
                "앱 안의 adb · scrcpy를 읽지 못했습니다. 앱을 다시 받아 「응용 프로그램」에 넣어 주세요."
            )
        }
        let adb = model.tools.adbVersion ?? "adb"
        let scrcpy = model.tools.scrcpyVersion ?? "scrcpy \(MirrorQRVersion.bundledScrcpyVersion)"
        return L10n.t(
            "\(adb) · \(scrcpy) — runs straight from the app.",
            "\(adb) · \(scrcpy) — 앱 안에서 바로 실행됩니다."
        )
    }

    // MARK: 단계

    private func sectionCard(_ section: SetupSection, tag: String) -> some View {
        Card(padding: 17) {
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.accentSoft)
                            .frame(width: 29, height: 29)
                        Image(systemName: section.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(section.title)
                                .font(Theme.heading(13.5))
                                .foregroundColor(Theme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(tag)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(Theme.subink)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(Theme.softFill))
                        }
                        Text(section.summary)
                            .font(Theme.caption(10.5))
                            .foregroundColor(Theme.subink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: 13) {
                    ForEach(section.steps) { step in
                        stepRow(step)
                    }
                }
                .padding(.leading, 1)
            }
        }
    }

    private func stepRow(_ step: SetupStep) -> some View {
        HStack(alignment: .top, spacing: 10) {
            StepBadge(number: step.number)
            VStack(alignment: .leading, spacing: 5) {
                Text(step.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(step.detail)
                    .font(Theme.caption(11))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
                if let path = step.path {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.turn.down.right")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundColor(Theme.accent)
                        Text(path)
                            .font(Theme.monospacedSmall)
                            .foregroundColor(Theme.subink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.softFill))
                }
                if let command = step.command {
                    CommandBox(command: command) {
                        model.copyToPasteboard(command)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 막힐 때

    private var troubleCard: some View {
        Card(padding: 17) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 7) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.warning)
                    Text(L10n.t("When you're stuck", "막힐 때 확인할 것"))
                        .font(Theme.heading(13))
                        .foregroundColor(Theme.ink)
                }
                troubleRow(
                    L10n.t("No phone in the list", "폰이 목록에 안 보여요"),
                    L10n.t(
                        "Check that the phone and the Mac are on the same Wi-Fi and no VPN is on. If the router's client isolation (AP isolation) is on, QR pairing won't work either.",
                        "폰과 맥이 같은 와이파이인지, VPN이 켜져 있지 않은지 확인하세요. 공유기의 「기기 간 통신 차단(AP 격리)」이 켜져 있으면 QR 페어링이 되지 않습니다."
                    )
                )
                troubleRow(
                    L10n.t("It connects, then drops and the address changes", "연결이 됐다가 끊기고 주소가 바뀌어요"),
                    L10n.t(
                        "Press Refresh — mDNS finds the new port and reconnects. If it keeps happening, wireless debugging is turning itself off: set Wi-Fi to “Use device MAC” and turn power saving off (steps 6–7).",
                        "「새로고침」을 누르면 mDNS로 바뀐 포트를 찾아 다시 붙습니다. 계속되면 무선 디버깅이 저절로 꺼지는지 확인하세요 — Wi-Fi를 「기기 MAC 사용」으로, 절전 끄기(처음 설정 ⑥⑦)."
                    )
                )
                troubleRow(
                    L10n.t("Letters don't type (numbers do)", "글자가 안 들어가요 (숫자는 들어가요)"),
                    L10n.t(
                        "The Mac input source is Korean, so macOS holds the letters back. Switch to ABC and press Shift+Space inside the mirror window. MirrorQR also switches to ABC by itself while the mirror window is in front.",
                        "맥 입력기가 한글 상태라 macOS가 글자를 붙잡고 있습니다. ABC로 바꾸고 미러링 창 안에서 Shift+Space를 누르세요. MirrorQR는 미러링 창을 쓰는 동안 스스로 ABC로 전환합니다."
                    )
                )
                troubleRow(
                    L10n.t("KVK / EN-KR won't switch", "한/영이 안 바뀌어요"),
                    L10n.t(
                        "Press Shift+Space in the mirror window. Check Gboard › Physical keyboard › Input language switch. With UHID the phone sees a real keyboard.",
                        "미러링 창에서 Shift+Space. Gboard › 물리 키보드 › 입력 언어 전환에서 단축키를 확인하세요. UHID는 폰이 실제 키보드로 인식합니다."
                    )
                )
                troubleRow(
                    L10n.t("Wireless debugging won't stay connected", "무선 연결이 자꾸 끊겨요"),
                    L10n.t(
                        "An older adb (Homebrew, Android Studio, a previous install) can hold the adb server. MirrorQR notices the conflict and offers “Clean up adb” at the top of the Connect screen.",
                        "예전 adb(Homebrew·Android Studio·이전 설치본)가 adb 서버를 잡고 있을 수 있습니다. MirrorQR가 충돌을 알아채면 「연결」 화면 위에 「adb 정리」 버튼을 보여 줍니다."
                    )
                )
                troubleRow(
                    L10n.t("The scrcpy window closes right away", "scrcpy 창이 바로 닫혀요"),
                    L10n.t(
                        "Look at “scrcpy warnings · errors” on the Connect screen — WARN/ERROR lines now appear there as they happen, and the full log is at ~/Library/Logs/MirrorQR/scrcpy.log. If “Allow USB debugging” is still waiting on the phone, tap Allow.",
                        "「연결」 화면의 「scrcpy 경고 · 오류」를 보세요. WARN/ERROR 줄이 생기는 대로 화면에 뜨고, 전체 기록은 ~/Library/Logs/MirrorQR/scrcpy.log 에 있습니다. 폰에 「USB 디버깅 허용」 창이 남아 있으면 허용을 눌러야 합니다."
                    )
                )
            }
        }
    }

    // MARK: 막힐 때 — 한 줄 안내

    private func troubleRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(Theme.ink)
            Text(detail)
                .font(Theme.caption(10.5))
                .foregroundColor(Theme.subink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func plainTextGuide() -> String {
        var lines: [String] = [
            L10n.t(
                "MirrorQR — Android on your Mac (first setup · \(model.deviceBrand.title))",
                "MirrorQR — 안드로이드 화면을 맥으로 (처음 설정 · \(model.deviceBrand.title))"
            ),
            L10n.t(
                "The mirroring tools are inside the app — nothing to install on the Mac.",
                "미러링 도구는 앱에 들어 있어 맥에는 설치할 것이 없습니다."
            ),
            L10n.t(
                "If letters don't type: set the Mac input to ABC, and press Shift+Space inside the mirror window to switch EN/KR.",
                "글자가 안 쳐지면 맥 입력기를 ABC(영문)로 바꾸고, 미러링 창 안에서 Shift+Space로 한/영 전환하세요."
            ),
            ""
        ]
        for section in sections {
            lines.append("[\(section.title)]")
            for step in section.steps {
                lines.append("\(SetupGuide.circled(step.number)) \(step.title)")
                lines.append("   \(step.detail)")
                if let path = step.path { lines.append("   " + L10n.t("Where: \(path)", "위치: \(path)")) }
                if let command = step.command { lines.append("   " + L10n.t("Command: \(command)", "명령: \(command)")) }
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }
}

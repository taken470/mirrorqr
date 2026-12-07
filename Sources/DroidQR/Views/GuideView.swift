import SwiftUI
import DroidQRCore

struct GuideView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                PageHeader(
                    title: "처음 설정",
                    subtitle: AppSection.guide.subtitle,
                    statusText: "\(SetupGuide.stepCount)단계",
                    statusColor: Theme.accent
                )
                introCard
                if !model.tools.isReady {
                    installCard
                }
                ForEach(SetupGuide.phoneSections) { section in
                    sectionCard(section, tag: "폰")
                }
                ForEach(SetupGuide.macSections) { section in
                    sectionCard(section, tag: "맥")
                }
                troubleCard
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 28)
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
                    Text("한 번만 해 두면, 다음부터는 버튼 하나입니다")
                        .font(Theme.heading(13))
                        .foregroundColor(Theme.ink)
                    Text("폰에서 \(SetupGuide.phoneSections.reduce(0) { $0 + $1.steps.count })단계, 맥에서 \(SetupGuide.macSections.reduce(0) { $0 + $1.steps.count })단계. 번호 순서대로 누르고 입력하면 됩니다.")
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
                        Text("안내 복사").font(.system(size: 11, weight: .medium))
                    }
                }
                .buttonStyle(QuietButtonStyle(compact: true))
            }
        }
    }

    private var installCard: some View {
        Card(padding: 17) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.accentSoft)
                            .frame(width: 28, height: 28)
                        Image(systemName: "terminal")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.accent)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text("맥에 도구 설치")
                            .font(Theme.heading(13))
                            .foregroundColor(Theme.ink)
                        Text(model.installSummary)
                            .font(Theme.caption(10.5))
                            .foregroundColor(Theme.subink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                CommandBox(command: model.brewInstallCommand) {
                    model.copyToPasteboard(model.brewInstallCommand)
                }
                HStack(spacing: 6) {
                    Button("터미널로 설치") { model.openInstallInTerminal() }
                        .buttonStyle(PrimaryButtonStyle())
                    Button("도구 다시 찾기") { model.refreshTools(userInitiated: true) }
                        .buttonStyle(QuietButtonStyle(compact: true))
                    Spacer(minLength: 0)
                    Text(model.tools.pathDirectories.count > 0 ? " PATH \(model.tools.pathDirectories.count)곳 확인" : "")
                        .font(Theme.monospacedSmall)
                        .foregroundColor(Theme.faint)
                }
            }
        }
    }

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

    private var troubleCard: some View {
        Card(padding: 17) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 7) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(Theme.warning)
                    Text("막힐 때 확인할 것")
                        .font(Theme.heading(13))
                        .foregroundColor(Theme.ink)
                }
                troubleRow("폰이 목록에 안 보여요", "폰과 맥이 같은 와이파이인지, VPN이 켜져 있지 않은지 확인하세요. 공유기의 「기기 간 통신 차단(AP 격리)」이 켜져 있으면 QR 페어링이 되지 않습니다.")
                troubleRow("페어링이 실패해요", "폰의 무선 디버깅을 껐다 켜고 「QR 새로 만들기」로 다시 스캔하세요. 화면이 꺼지면 페어링 광고도 멈춥니다.")
                troubleRow("USB로는 되는데 무선이 안 돼요", "USB 디버깅(보안 설정)을 켜고, 개발자 옵션의 무선 디버깅에서 「이 네트워크에서 항상 허용」을 체크하세요.")
                troubleRow("한/영이 안 바뀌어요", "미러링 창에서 Shift+Space. Gboard › 물리 키보드 › 입력 언어 전환에서 단축키를 확인하세요.")
                troubleRow("scrcpy 창이 바로 닫혀요", "~/.config/scrcpy 또는 앱의 기록을 확인하세요. 폰에 「USB 디버깅 허용」 창이 남아 있으면 허용을 눌러야 합니다.")
            }
        }
    }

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
        var lines: [String] = ["DroidQR — 안드로이드 화면을 맥으로 (처음 설정)", ""]
        for section in SetupGuide.allSections {
            lines.append("[\(section.title)]")
            for step in section.steps {
                lines.append("\(SetupGuide.circled(step.number)) \(step.title)")
                lines.append("   \(step.detail)")
                if let path = step.path { lines.append("   위치: \(path)") }
                if let command = step.command { lines.append("   명령: \(command)") }
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }
}

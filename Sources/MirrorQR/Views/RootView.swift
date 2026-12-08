import SwiftUI
import MirrorQRCore

struct RootView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(model: model)
            Rectangle()
                .fill(Theme.stroke)
                .frame(width: 1)
            ZStack(alignment: .bottom) {
                Theme.canvas
                content
                if let toast = model.toast {
                    ToastView(text: toast)
                        .padding(.bottom, 18)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 960, minHeight: 640)
        .background(Theme.canvas)
    }

    @ViewBuilder
    private var content: some View {
        switch model.section {
        case .connect:
            ConnectView(model: model)
        case .pairing:
            PairingView(model: model)
        case .guide:
            GuideView(model: model)
        }
    }
}

struct SidebarView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                AppMark(size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(MirrorQRVersion.displayName)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.ink)
                    Text(L10n.t("Android mirroring", "안드로이드 미러링"))
                        .font(Theme.caption(10.5))
                        .foregroundColor(Theme.faint)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 18)

            VStack(spacing: 3) {
                ForEach(model.sectionOrder) { section in
                    NavItem(
                        section: section,
                        step: section.step(hasDeviceHistory: model.isSetupComplete),
                        isSelected: model.section == section
                    ) {
                        model.section = section
                        if section == .pairing, !model.phase.isBusy, !isPaired {
                            model.beginPairing()
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            // 페어링·연결을 마치는 순간 순서가 바뀌므로 부드럽게 옮긴다.
            .animation(.easeInOut(duration: 0.22), value: model.sectionOrder)

            Spacer(minLength: 12)

            if !model.tools.isReady {
                missingToolsCallout
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
            }

            toolFooter
        }
        .frame(width: 218)
        .background(Theme.sidebar)
    }

    private var isPaired: Bool {
        if case .paired = model.phase { return true }
        return false
    }

    private var missingToolsCallout: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(Theme.warning)
                Text(L10n.t(
                    "Missing \(model.tools.missingTools.joined(separator: " · "))",
                    "\(model.tools.missingTools.joined(separator: " · ")) 없음"
                ))
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(Theme.ink)
            }
            Text(L10n.t(
                "Download the app again, put it in Applications, then press “Find tools again”.",
                "앱을 다시 받아 「응용 프로그램」에 넣고 「도구 다시 찾기」를 눌러 주세요."
            ))
            .font(Theme.caption(10))
            .foregroundColor(Theme.subink)
            .fixedSize(horizontal: false, vertical: true)
            Button(L10n.t("First setup", "처음 설정")) {
                model.section = .guide
            }
            .buttonStyle(QuietButtonStyle(compact: true))
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.warning.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Theme.warning.opacity(0.22), lineWidth: 1)
        )
    }

    private var toolFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.t("Mac tools", "맥 도구"))
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(Theme.faint)
                    .tracking(0.6)
                Spacer()
                Button {
                    model.restartAdbServer()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "bolt.horizontal.circle")
                            .font(.system(size: 8.5, weight: .semibold))
                        Text(L10n.t("Restart adb", "adb 재시작"))
                            .font(.system(size: 9, weight: .semibold))
                    }
                }
                .buttonStyle(.plain)
                .foregroundColor(model.tools.isReady ? Theme.subink : Theme.faint.opacity(0.6))
                .disabled(!model.tools.isReady || model.isBusy)
                .help(L10n.t(
                    "Restart the adb server — use it when pairing keeps stopping with “protocol fault”",
                    "adb 서버를 껐다 켭니다 — 「protocol fault」로 페어링이 끊길 때 눌러 주세요"
                ))
                Button {
                    model.refreshTools(userInitiated: true)
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 9.5, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundColor(Theme.faint)
                .help(L10n.t("Find tools again", "도구 다시 찾기"))
            }
            ToolStatusRow(name: "adb", path: model.tools.adbPath, version: model.tools.adbVersion, location: model.adbLabel)
            ToolStatusRow(name: "scrcpy", path: model.tools.scrcpyPath, version: model.tools.scrcpyVersion, location: model.scrcpyLabel)
            updateRow
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            Rectangle()
                .fill(Theme.stroke)
                .frame(height: 1),
            alignment: .top
        )
    }

    /// 「업데이트 확인…」 — 메뉴와 같은 동작. 옆에 지금 버전을 함께 적어 둔다.
    private var updateRow: some View {
        HStack(spacing: 6) {
            Button {
                Updater.shared.checkForUpdates(interactive: true)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 9, weight: .semibold))
                    Text(L10n.t("Check for Updates…", "업데이트 확인…"))
                        .font(.system(size: 10.5, weight: .medium))
                }
            }
            .buttonStyle(QuietButtonStyle(compact: true))
            .help(L10n.t("Look for a newer MirrorQR", "새 MirrorQR 버전이 있는지 확인합니다"))
            Spacer(minLength: 0)
            Text("v\(MirrorQRVersion.version)")
                .font(Theme.caption(10))
                .foregroundColor(Theme.faint)
                .help(L10n.t("Build \(MirrorQRVersion.build)", "빌드 \(MirrorQRVersion.build)"))
        }
        .padding(.top, 2)
    }
}

struct NavItem: View {
    let section: AppSection
    /// 지금 순서에서 몇 번째인지 (1부터) — 「1. 처음 설정」순으로 읽히게 한다.
    let step: Int
    let isSelected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isSelected ? Theme.accent.opacity(0.18) : Theme.softFill)
                    Text("\(step)")
                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                        .foregroundColor(isSelected ? Theme.accent : Theme.faint)
                }
                .frame(width: 18, height: 18)

                Image(systemName: section.symbol)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(isSelected ? Theme.accent : Theme.faint)
                    .frame(width: 17)
                Text(section.title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? Theme.ink : Theme.subink)
                Spacer(minLength: 0)
                if isSelected {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 5, height: 5)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? Theme.accentSoft : (hovering ? Theme.softFill.opacity(0.55) : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("\(step). \(section.title) — \(section.subtitle)")
    }
}

struct ToolStatusRow: View {
    let name: String
    let path: String?
    let version: String?
    var location: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            Circle()
                .fill(path == nil ? Theme.danger : Theme.success)
                .frame(width: 5.5, height: 5.5)
                .padding(.top, 4)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(Theme.ink)
                Text(location ?? path ?? L10n.t("Not found", "찾지 못함"))
                    .font(Theme.monospacedSmall)
                    .foregroundColor(Theme.faint)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
    }
}

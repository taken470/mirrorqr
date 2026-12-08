import AppKit
import SwiftUI
import UniformTypeIdentifiers
import MirrorQRCore

// MARK: - 카드 · 표면

struct Card<Content: View>: View {
    var padding: CGFloat
    var background: Color
    @ViewBuilder var content: Content

    init(padding: CGFloat = 18, background: Color = Theme.card, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.background = background
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 5)
    }
}

struct AppMark: View {
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(LinearGradient(
                    colors: [
                        Color(nsColor: .mirrorAdaptive(
                            light: NSColor(srgbRed: 0.24, green: 0.33, blue: 0.74, alpha: 1),
                            dark: NSColor(srgbRed: 0.31, green: 0.42, blue: 0.92, alpha: 1)
                        )),
                        Theme.accent
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
            Image(systemName: "qrcode")
                .font(.system(size: size * 0.50, weight: .semibold))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
        )
        .shadow(color: Theme.accent.opacity(0.30), radius: size * 0.18, x: 0, y: size * 0.06)
    }
}

struct StatusPill: View {
    let text: String
    let color: Color
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 9, weight: .bold))
            } else {
                Circle().fill(color).frame(width: 6, height: 6)
            }
            Text(text).font(.system(size: 11, weight: .semibold))
        }
        .foregroundColor(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(color.opacity(0.12)))
    }
}

struct MiniChip: View {
    let text: String
    var symbol: String? = nil
    var tint: Color = Theme.subink

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 8.5, weight: .semibold))
            }
            Text(text).font(.system(size: 10.5, weight: .medium)).lineLimit(1)
        }
        .foregroundColor(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 2.5)
        .background(Capsule().fill(Theme.softFill))
    }
}

struct PageHeader: View {
    let title: String
    let subtitle: String
    let statusText: String
    let statusColor: Color

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(Theme.title())
                    .foregroundColor(Theme.ink)
                Text(subtitle)
                    .font(Theme.body(12.5))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            StatusPill(text: statusText, color: statusColor)
        }
    }
}

// MARK: - 버튼

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.accent.opacity(configuration.isPressed ? 0.82 : 1))
            )
            .shadow(color: Theme.accent.opacity(0.28), radius: 7, x: 0, y: 3)
    }
}

struct QuietButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11.5, weight: .medium))
            .foregroundColor(Theme.subink)
            .padding(.horizontal, compact ? 7 : 11)
            .padding(.vertical, compact ? 4 : 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.softFill.opacity(configuration.isPressed ? 1 : 0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Theme.stroke, lineWidth: 1)
            )
    }
}

struct CopyButton: View {
    var text: String
    var compact: Bool = false
    @State private var copied = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                copied = false
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 9.5, weight: .semibold))
                if !compact {
                    Text(copied ? L10n.t("Copied", "복사됨") : L10n.t("Copy", "복사"))
                        .font(.system(size: 10.5, weight: .medium))
                }
            }
            .foregroundColor(copied ? Theme.success : Theme.subink)
            .padding(.horizontal, compact ? 6 : 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Theme.softFill))
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.12), value: copied)
    }
}

// MARK: - 입력 · 안내 조각

struct SwitchToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.16)) { isOn.toggle() }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? Theme.accent : Theme.switchOff)
                    .frame(width: 34, height: 20)
                Circle()
                    .fill(Color.white)
                    .frame(width: 16, height: 16)
                    .padding(2)
                    .shadow(color: Color.black.opacity(0.18), radius: 1.5, x: 0, y: 1)
            }
            .frame(width: 34, height: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t("Toggle setting", "설정 켜기/끄기"))
        .accessibilityValue(isOn ? L10n.t("On", "켜짐") : L10n.t("Off", "꺼짐"))
    }
}

struct ToggleRow: View {
    let symbol: String
    let title: String
    let caption: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(isOn ? Theme.accent : Theme.faint)
                .frame(width: 16, height: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(caption)
                    .font(Theme.caption(10.5))
                    .foregroundColor(Theme.faint)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            SwitchToggle(isOn: $isOn)
        }
    }
}

struct StepBadge: View {
    let number: Int
    var size: CGFloat = 26

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                .fill(Theme.accentSoft)
            Text(SetupGuide.circled(number))
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundColor(Theme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.horizontal, 2)
        }
        .frame(width: size, height: size)
    }
}

struct CommandBox: View {
    let command: String
    var onCopy: () -> Void = {}

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "chevron.left.forwardslash.chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(Theme.faint)
            Text(command)
                .font(Theme.monospaced)
                .foregroundColor(Theme.subink)
                .lineLimit(2)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Spacer(minLength: 4)
            CopyButton(text: command, compact: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.softFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }
}

enum StageState: Equatable {
    case done
    case active
    case pending
    case failed
}

struct TimelineRow: View {
    let state: StageState
    let title: String
    let detail: String?
    let isLast: Bool

    private var dotColor: Color {
        switch state {
        case .done: return Theme.success
        case .active: return Theme.accent
        case .pending: return Theme.softFill
        case .failed: return Theme.danger
        }
    }

    private var iconName: String {
        switch state {
        case .done: return "checkmark"
        case .active: return "ellipsis"
        case .pending: return "minus"
        case .failed: return "exclamationmark"
        }
    }

    private var iconColor: Color {
        switch state {
        case .pending: return Theme.faint
        default: return .white
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                ZStack {
                    Circle().fill(dotColor).frame(width: 18, height: 18)
                    Image(systemName: iconName)
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(iconColor)
                }
                if !isLast {
                    Rectangle()
                        .fill(Color.primary.opacity(0.10))
                        .frame(width: 1.5)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, 3)
                }
            }
            .frame(width: 18)
            .frame(maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: state == .active ? .semibold : .regular))
                    .foregroundColor(state == .pending ? Theme.faint : Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail, !detail.isEmpty {
                    Text(detail)
                        .font(Theme.caption(10.5))
                        .foregroundColor(Theme.subink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, isLast ? 0 : 12)
            Spacer(minLength: 0)
        }
    }
}

struct LogCard: View {
    let lines: [String]
    var onCopy: (() -> Void)? = nil

    private var tail: [String] { Array(lines.suffix(5)) }

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(L10n.t("Recent log", "최근 기록"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.faint)
                        .tracking(0.4)
                    Spacer(minLength: 0)
                    if let onCopy, !lines.isEmpty {
                        Button(action: onCopy) {
                            HStack(spacing: 4) {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 9, weight: .semibold))
                                Text(L10n.t("Copy", "복사"))
                                    .font(.system(size: 10, weight: .medium))
                            }
                        }
                        .buttonStyle(QuietButtonStyle(compact: true))
                        .help(L10n.t(
                            "Copies the whole log with the newest line at the top",
                            "기록 전체를 최신 줄이 맨 위에 오게 복사합니다"
                        ))
                    }
                }
                if tail.isEmpty {
                    Text(L10n.t("No entries yet", "아직 기록이 없습니다"))
                        .font(Theme.monospacedSmall)
                        .foregroundColor(Theme.faint)
                } else {
                    ForEach(Array(tail.indices), id: \.self) { index in
                        Text(tail[index])
                            .font(Theme.monospacedSmall)
                            .foregroundColor(Theme.subink)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
        }
    }
}

struct ToastView: View {
    let text: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.success)
            Text(text)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(Theme.ink)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .background(
            Capsule().fill(Theme.card)
        )
        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.12), radius: 14, x: 0, y: 6)
    }
}

// MARK: - 고르기 (키보드 방식 · 기종)

/// 두세 개 중 하나를 고르는 작은 칩. 선택되면 강조색으로 채운다.
struct ChoiceChip: View {
    let title: String
    var caption: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(isSelected ? Theme.accent : Theme.subink)
                    .lineLimit(1)
                if let caption {
                    Text(caption)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(isSelected ? Theme.accent.opacity(0.85) : Theme.faint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, caption == nil ? 5 : 4)
            .background(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .fill(isSelected ? Theme.accentSoft : Theme.softFill.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                    .strokeBorder(isSelected ? Theme.accent.opacity(0.42) : Theme.stroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// 기종 고르기 — 아이콘 + 이름.
struct BrandChip: View {
    let brand: DeviceBrand
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: brand.symbol)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(isSelected ? Theme.accent : Theme.faint)
                Text(brand.title)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? Theme.ink : Theme.subink)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundColor(Theme.accent)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(isSelected ? Theme.accentSoft : Theme.softFill.opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .strokeBorder(isSelected ? Theme.accent.opacity(0.42) : Theme.stroke, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// 한 줄 팁 — 작고 조용하게.
struct TipLine: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundColor(Theme.accent)
            Text(text)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundColor(Theme.subink)
                .lineLimit(1)
                .minimumScaleFactor(0.9)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3.5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Theme.accentSoft.opacity(0.7))
        )
    }
}

// MARK: - 경고 · 진단 (입력기 · adb 충돌 · scrcpy 경고)

/// 화면 위쪽에 띄우는 눈에 띄는 경고 배너. 빨간 톤으로 한눈에 보이게 한다.
struct WarningBanner: View {
    let title: String
    let detail: String
    var symbol: String = "exclamationmark.triangle.fill"
    /// 아이콘·테두리 색. 기본은 빨강, 주황 안내에는 Theme.warning 을 넘긴다.
    var tint: Color = Theme.alert
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.14))
                    .frame(width: 26, height: 26)
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(tint)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(tint)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(Theme.caption(11))
                    .foregroundColor(Theme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(QuietButtonStyle(compact: true))
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tint.opacity(0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.28), lineWidth: 1)
        )
    }
}

/// 자주 묻는 질문 카드 — 처음 설정 화면과 캡처가 같은 뷰를 쓴다.
struct FAQCard: View {
    var body: some View {
        Card(padding: 17) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 8) {
                    Image(systemName: "questionmark.bubble")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.accent)
                    Text(FAQ.title)
                        .font(Theme.heading(13.5))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 6)
                    Text("\(FAQ.items.count)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.subink)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Theme.softFill))
                }
                Text(FAQ.subtitle)
                    .font(Theme.caption(10.5))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(FAQ.items) { item in
                        if item.id != FAQ.items.first?.id {
                            Rectangle()
                                .fill(Theme.stroke)
                                .frame(height: 1)
                        }
                        FAQRow(item: item, initiallyExpanded: item.id == FAQ.items.first?.id)
                    }
                }

                HStack(spacing: 5) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Theme.faint)
                    Text(FAQ.documentHint)
                        .font(Theme.caption(10))
                        .foregroundColor(Theme.faint)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

/// 자주 묻는 질문 한 줄 — 누르면 펼쳐지는 카드.
struct FAQRow: View {
    let item: FAQItem
    var initiallyExpanded: Bool = false

    @State private var expanded: Bool

    init(item: FAQItem, initiallyExpanded: Bool = false) {
        self.item = item
        self.initiallyExpanded = initiallyExpanded
        _expanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) { expanded.toggle() }
            } label: {
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(expanded ? Theme.accentSoft : Theme.softFill)
                            .frame(width: 26, height: 26)
                        Image(systemName: item.symbol)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(expanded ? Theme.accent : Theme.subink)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.question)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(item.summary)
                            .font(Theme.caption(10.5))
                            .foregroundColor(Theme.subink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Theme.faint)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .padding(.top, 3)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(item.paragraphs.indices, id: \.self) { index in
                        Text(item.paragraphs[index])
                            .font(Theme.caption(11))
                            .foregroundColor(Theme.subink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !item.steps.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(item.steps.indices, id: \.self) { index in
                                HStack(alignment: .top, spacing: 7) {
                                    Text("\(index + 1)")
                                        .font(.system(size: 9, weight: .bold, design: .rounded))
                                        .foregroundColor(Theme.accent)
                                        .frame(width: 15, height: 15)
                                        .background(Circle().fill(Theme.accentSoft))
                                    Text(item.steps[index])
                                        .font(Theme.caption(11))
                                        .foregroundColor(Theme.ink.opacity(0.86))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    if let path = item.path {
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
                }
                .padding(.top, 9)
                .padding(.leading, 36)
            }
        }
    }
}

/// scrcpy 가 남긴 WARN · ERROR 를 화면에 보여 준다 (지금까지는 파일에만 남았다).
struct ScrcpyIssuesCard: View {
    let entries: [ScrcpyLog.Entry]
    let logPath: String

    private var latest: [ScrcpyLog.Entry] { Array(entries.suffix(4)) }

    var body: some View {
        Card(padding: 15) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: "exclamationmark.bubble")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.warning)
                    Text(L10n.t("scrcpy warnings · errors", "scrcpy 경고 · 오류"))
                        .font(Theme.heading(12.5))
                        .foregroundColor(Theme.ink)
                    Spacer(minLength: 6)
                    CopyButton(text: entries.map(\.text).joined(separator: "\n"), compact: true)
                }
                ForEach(latest) { entry in
                    HStack(alignment: .top, spacing: 6) {
                        Text(entry.severity.tag)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(entry.severity == .error ? Theme.alert : Theme.warning)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(
                                Capsule().fill((entry.severity == .error ? Theme.alert : Theme.warning).opacity(0.12))
                            )
                        Text(entry.text)
                            .font(Theme.monospacedSmall)
                            .foregroundColor(Theme.subink)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
                Text(L10n.t("Full log: \(logPath)", "전체 기록: \(logPath)"))
                    .font(Theme.monospacedSmall)
                    .foregroundColor(Theme.faint)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }
}

/// 다른 adb 와 충돌했을 때 정리 버튼과 근거를 보여 준다.
struct AdbConflictCard: View {
    let conflict: AdbConflict
    let foreign: [String]
    let isBusy: Bool
    let onClean: () -> Void

    var body: some View {
        Card(padding: 15, background: Theme.warning.opacity(0.10)) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "bolt.horizontal.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.warning)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.t("Another adb is in the way", "다른 adb와 충돌하고 있어요"))
                        .font(Theme.heading(13))
                        .foregroundColor(Theme.ink)
                    Text(L10n.t(
                        "An older adb (Homebrew, Android Studio or a previous install) is holding the adb server, so the bundled adb — and keyboard input — can't attach. Clean it up to restart the bundled adb and reconnect.",
                        "예전 adb(Homebrew·Android Studio·이전 설치본)가 adb 서버를 잡고 있어 앱의 adb와 키보드 입력이 붙지 못합니다. 정리하면 앱에 들어 있는 adb로 다시 시작하고 연결합니다."
                    ))
                    .font(Theme.caption(11))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
                    if let first = conflict.evidence.first {
                        Text(first)
                            .font(Theme.monospacedSmall)
                            .foregroundColor(Theme.faint)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                    if !foreign.isEmpty {
                        Text(foreign.prefix(3).joined(separator: "\n"))
                            .font(Theme.monospacedSmall)
                            .foregroundColor(Theme.faint)
                            .lineLimit(3)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                }
                Spacer(minLength: 8)
                Button(L10n.t("Clean up adb", "adb 정리")) { onClean() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(isBusy)
                    .opacity(isBusy ? 0.5 : 1)
            }
        }
    }
}

/// 꼭 봐야 하는 주의 문구 — 빨간 글자로 눈에 띄게.
struct AlertNote: View {
    let text: String
    var symbol: String = "exclamationmark.circle.fill"

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(Theme.alert)
                .padding(.top, 0.5)
            Text(text)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(Theme.alert)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.alert.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(Theme.alert.opacity(0.22), lineWidth: 1)
        )
    }
}

// MARK: - 파일 보내기 (드롭존)

/// 드롭으로 들어온 주소를 스레드 안전하게 모은다.
final class DroppedURLs {
    private let lock = NSLock()
    private var values: [URL] = []

    func append(_ url: URL) {
        lock.lock()
        values.append(url)
        lock.unlock()
    }

    var all: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return values
    }
}

/// 맥 파일을 끌어다 놓거나 눌러서 폰의 Download 폴더로 보내는 영역.
///
/// macOS 에서 드롭이 먹히지 않던 원인은 두 가지였다.
///  - 드롭존이 `Button` 이라 클릭 대상이 먼저 가로챘다. → 탭 제스처 + 호버·드롭 하이라이트로 분리.
///  - `.onDrop(of: [UTType.fileURL])` 만 받아 Finder 가 보내는 `public.url` 표현을 놓쳤다.
///    → `FileDrop.types`(fileURL + url)와 단계별 파싱(`FileDrop.collect`)을 쓴다.
struct FileDropZone: View {
    let deviceName: String?
    let isEnabled: Bool
    let transfer: TransferProgress?
    let onPick: () -> Void
    let onDrop: ([URL]) -> Void
    let onClear: () -> Void
    @State private var isTargeted = false
    @State private var isHovering = false

    /// 드롭 중이거나 마우스를 올렸을 때 (켜져 있을 때만).
    private var isActive: Bool { isEnabled && (isTargeted || isHovering) }
    private var isWorking: Bool { transfer?.isActive == true }
    private var hasResult: Bool { transfer.map { $0.isFinished } ?? false }

    private var tint: Color {
        if !isEnabled { return Theme.faint }
        if hasResult { return transfer?.isAllSent == true ? Theme.success : Theme.warning }
        return isActive ? Theme.accent : Theme.subink
    }

    private var title: String {
        if let transfer, transfer.isFinished {
            return transfer.isAllSent
                ? L10n.t("Files sent to the phone", "폰으로 보냈습니다")
                : L10n.t("Some files didn't go through", "일부 파일을 보내지 못했습니다")
        }
        if transfer != nil {
            return L10n.t("Sending to the phone…", "폰으로 보내는 중…")
        }
        if !isEnabled {
            return L10n.t("Drop files here once a phone is connected", "폰을 연결하면 여기에 파일을 넣을 수 있습니다")
        }
        return L10n.t("Send files to the phone", "폰으로 파일 보내기")
    }

    private var subtitle: String {
        if let transfer { return transfer.summary }
        if !isEnabled {
            return L10n.t(
                "Photos · videos · documents · any file",
                "사진 · 영상 · 문서 · 아무 파일이나"
            )
        }
        return L10n.t(
            "They land in Download on the phone",
            "폰의 Download 폴더에 저장됩니다"
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            header
            if let transfer {
                TransferDetail(progress: transfer, onClear: onClear)
            } else {
                emptyBody
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isTargeted ? Theme.accentSoft.opacity(0.85) : Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    tint.opacity(isActive || hasResult ? 0.65 : 0.38),
                    style: StrokeStyle(lineWidth: isTargeted ? 2 : 1.5, dash: isTargeted ? [] : [7, 5])
                )
        )
        .shadow(color: Color.black.opacity(0.05), radius: 12, x: 0, y: 5)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .opacity(isEnabled ? 1 : 0.8)
        .onTapGesture {
            guard isEnabled, !isWorking else { return }
            onPick()
        }
        .onHover { inside in
            isHovering = inside && isEnabled
        }
        .onDrop(of: FileDrop.types, isTargeted: $isTargeted) { providers in
            guard isEnabled, !isWorking, !providers.isEmpty else { return false }
            FileDrop.collect(providers) { urls in
                if !urls.isEmpty { onDrop(urls) }
            }
            return true
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Circle()
                    .fill(isTargeted ? Theme.accentSoft : Theme.softFill)
                    .frame(width: 46, height: 46)
                if isWorking {
                    ProgressView()
                        .controlSize(.small)
                } else if hasResult {
                    Image(systemName: transfer?.isAllSent == true ? "checkmark" : "exclamationmark")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(tint)
                } else {
                    Image(systemName: isTargeted ? "arrow.down.doc.fill" : "arrow.up.doc.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(isEnabled ? Theme.accent : Theme.faint)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(isEnabled ? Theme.ink : Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(Theme.caption(11))
                    .foregroundColor(Theme.subink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            if let transfer, transfer.total > 0 {
                Text(transfer.counterText)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(Theme.accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.accentSoft))
            }
        }
    }

    /// 아직 보낸 파일이 없을 때 — 가운데에 크게 「끌어다 놓기」를 보여 주고,
    /// 아래에 저장 위치·기기·고르기 버튼을 둔다.
    private var emptyBody: some View {
        VStack(spacing: 10) {
            Spacer(minLength: 6)
            VStack(spacing: 9) {
                ZStack {
                    Circle()
                        .fill(isActive ? Theme.accentSoft : Theme.softFill)
                        .frame(width: 62, height: 62)
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(isEnabled ? Theme.accent : Theme.faint)
                }
                Text(L10n.t("Drop files here", "여기에 파일을 끌어다 놓으세요"))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(isEnabled ? Theme.ink : Theme.subink)
                Text(L10n.t(
                    "or click to pick files — photos, videos, documents",
                    "클릭해서 골라도 됩니다 · 사진 · 영상 · 문서"
                ))
                .font(Theme.caption(11))
                .foregroundColor(Theme.faint)
            }
            .frame(maxWidth: .infinity)
            Spacer(minLength: 6)
            HStack(spacing: 6) {
                DropZoneChip(symbol: "folder.fill", text: FileTransfer.remoteDirectory, tint: Theme.accent)
                if let deviceName {
                    DropZoneChip(symbol: "iphone", text: deviceName, tint: Theme.subink)
                } else {
                    DropZoneChip(
                        symbol: "iphone.slash",
                        text: L10n.t("No phone", "폰 없음"),
                        tint: Theme.warning
                    )
                }
                Spacer(minLength: 4)
                Button {
                    onPick()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text(L10n.t("Choose files…", "파일 고르기…"))
                            .font(.system(size: 11, weight: .medium))
                    }
                }
                .buttonStyle(QuietButtonStyle(compact: true))
                .disabled(!isEnabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 드롭존 아래에 붙는 작은 정보 칩.
struct DropZoneChip: View {
    let symbol: String
    let text: String
    var tint: Color = Theme.subink

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 8.5, weight: .semibold))
            Text(text)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .lineLimit(1)
        }
        .foregroundColor(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(tint.opacity(0.10)))
        .overlay(Capsule().strokeBorder(tint.opacity(0.18), lineWidth: 1))
    }
}

/// 전송 중·완료일 때 드롭존 안에 보이는 진행 상황 (진행률 · 파일 목록 · 저장 위치).
struct TransferDetail: View {
    let progress: TransferProgress
    let onClear: () -> Void

    private var tint: Color {
        if progress.isAllSent { return Theme.success }
        if progress.failedCount > 0 && progress.isFinished { return Theme.warning }
        return Theme.accent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ProgressBar(fraction: progress.fraction, tint: tint)

            HStack(spacing: 8) {
                Text(progress.isFinished
                    ? L10n.t("\(progress.sentCount)/\(progress.total) done", "\(progress.sentCount)/\(progress.total) 완료")
                    : L10n.t("\(progress.settledCount) of \(progress.total) done", "\(progress.total)개 중 \(progress.settledCount)개 완료"))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Theme.subink)
                Spacer(minLength: 6)
                Text(progress.totalByteText)
                    .font(Theme.monospacedSmall)
                    .foregroundColor(Theme.faint)
            }

            VStack(spacing: 3) {
                ForEach(progress.items.prefix(5)) { item in
                    TransferRow(item: item)
                }
                if progress.items.count > 5 {
                    Text(L10n.t(
                        "+ \(progress.items.count - 5) more file(s)",
                        "+ \(progress.items.count - 5)개 더"
                    ))
                    .font(Theme.caption(9.5))
                    .foregroundColor(Theme.faint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 18)
                }
            }

            Spacer(minLength: 6)

            HStack(spacing: 6) {
                DropZoneChip(symbol: "folder.fill", text: progress.destination, tint: Theme.accent)
                if progress.isFinished {
                    Text(progress.isAllSent
                        ? L10n.t("Check Gallery · Files on the phone", "폰의 갤러리 · 파일 앱에서 확인하세요")
                        : L10n.t("Check the cable or Wi-Fi, then try again", "연결을 확인하고 다시 보내 주세요"))
                        .font(Theme.caption(10))
                        .foregroundColor(Theme.faint)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                if progress.isFinished {
                    Button {
                        onClear()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "xmark")
                                .font(.system(size: 8, weight: .bold))
                            Text(L10n.t("Clear", "지우기"))
                                .font(.system(size: 10, weight: .medium))
                        }
                    }
                    .buttonStyle(QuietButtonStyle(compact: true))
                }
            }
        }
    }
}

/// 파일 한 개의 상태 줄 (대기 · 전송 중 · 완료 · 실패).
struct TransferRow: View {
    let item: TransferItem

    private var symbol: String {
        switch item.state {
        case .waiting: return "circle"
        case .sending: return "arrow.up.circle.fill"
        case .sent: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        }
    }

    private var tint: Color {
        switch item.state {
        case .waiting: return Theme.faint.opacity(0.6)
        case .sending: return Theme.accent
        case .sent: return Theme.success
        case .failed: return Theme.danger
        }
    }

    private var stateText: String {
        switch item.state {
        case .waiting: return L10n.t("Waiting", "대기")
        case .sending: return L10n.t("Sending", "보내는 중")
        case .sent: return L10n.t("Sent", "완료")
        case .failed: return L10n.t("Failed", "실패")
        }
    }

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 12)
            Text(item.name)
                .font(.system(size: 10.5, weight: item.state == .sending ? .semibold : .regular))
                .foregroundColor(item.state == .waiting ? Theme.subink : Theme.ink)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 6)
            Text(item.byteText)
                .font(Theme.monospacedSmall)
                .foregroundColor(Theme.faint)
            Text(stateText)
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 44, alignment: .trailing)
        }
    }
}

/// 가는 진행률 막대 (끝난 파일 수 기준).
struct ProgressBar: View {
    let fraction: Double
    var tint: Color = Theme.accent

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.softFill)
                Capsule()
                    .fill(tint)
                    .frame(width: max(proxy.size.width * min(max(fraction, 0), 1), fraction > 0 ? 6 : 0))
            }
        }
        .frame(height: 7)
        .animation(.easeInOut(duration: 0.25), value: fraction)
    }
}

// MARK: - QR 페어링 경고 (일반 카메라 앱으로 스캔하는 실수 막기)

/// QR 바로 위에 놓는 진한 빨간 안내. 한국어·영어 문장을 함께 보여 준다.
struct PairingScanWarning: View {
    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Theme.danger)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 5) {
                Text(Guidance.qrScanTitle)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(Theme.danger)
                    .fixedSize(horizontal: false, vertical: true)
                Text(Guidance.qrScanPrimary)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.danger)
                    .fixedSize(horizontal: false, vertical: true)
                Text(Guidance.qrScanSecondary)
                    .font(.system(size: 9.5, weight: .regular))
                    .foregroundColor(Theme.danger.opacity(0.80))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.danger.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Theme.danger.opacity(0.45), lineWidth: 1.2)
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 폰 화면 끄고 미러링 안내

/// 「폰 화면 끄고 미러링」을 켰을 때 토글 아래에 붙는 안내.
///
/// scrcpy 5.0.1 확인 결과
///  - `--turn-screen-off` 는 미러링을 시작할 때 **패널만** 끄고 영상은 그대로 보낸다 (MOD+o / MOD+Shift+o 로 켜고 끔).
///  - 폰의 물리 POWER 버튼은 안드로이드가 항상 화면을 켜는 쪽으로 처리하므로, 누르면 잠금 화면이 뜨고
///    미러링 창에도 잠금 화면(검정)이 보인다.
///  - `--stay-awake` 는 **USB 로 충전 중일 때만** 효력이 있다. 무선(TCP/IP)만으로 연결하면 효과가 없다.
struct TurnScreenOffNote: View {
    let stayAwake: Bool
    let onEnableStayAwake: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: "power")
                    .font(.system(size: 9.5, weight: .bold))
                Text(Guidance.screenOffHeadline)
                    .font(.system(size: 10.5, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(Theme.alert)

            note(Guidance.screenOffPowerButton)
            note(Guidance.screenOffShortcut)
            if stayAwake {
                note(Guidance.screenOffWireless)
            } else {
                note(Guidance.screenOffWireless)
                Button {
                    onEnableStayAwake()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 8.5, weight: .semibold))
                        Text(Guidance.stayAwakeSuggestion)
                            .font(.system(size: 10, weight: .medium))
                    }
                }
                .buttonStyle(QuietButtonStyle(compact: true))
            }
            Text(Guidance.screenOffNeedsRestart)
                .font(.system(size: 9))
                .foregroundColor(Theme.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.alert.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Theme.alert.opacity(0.22), lineWidth: 1)
        )
        .help(Guidance.screenOffBody)
    }

    private func note(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Text("·")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(Theme.alert.opacity(0.8))
            Text(text)
                .font(.system(size: 9.8))
                .foregroundColor(Theme.subink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

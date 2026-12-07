import AppKit
import SwiftUI
import DroidQRCore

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
                        Color(nsColor: .droidAdaptive(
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
                    Text(copied ? "복사됨" : "복사")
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
        .accessibilityLabel("설정 켜기/끄기")
        .accessibilityValue(isOn ? "켜짐" : "꺼짐")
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

    private var tail: [String] { Array(lines.suffix(5)) }

    var body: some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("최근 기록")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Theme.faint)
                    .tracking(0.4)
                if tail.isEmpty {
                    Text("아직 기록이 없습니다")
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

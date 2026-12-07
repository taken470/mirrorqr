import AppKit
import SwiftUI

extension NSColor {
    static func mirrorAdaptive(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
    }
}

/// 색·글꼴의 단일 출처. 화면 전체가 같은 톤을 쓰도록 여기만 고친다.
enum Theme {
    static let accent = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.16, green: 0.36, blue: 0.93, alpha: 1),
        dark: NSColor(srgbRed: 0.45, green: 0.61, blue: 1.00, alpha: 1)
    ))
    static let accentSoft = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.918, green: 0.941, blue: 1.000, alpha: 1),
        dark: NSColor(srgbRed: 0.129, green: 0.192, blue: 0.353, alpha: 1)
    ))
    static let canvas = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.953, green: 0.965, blue: 0.984, alpha: 1),
        dark: NSColor(srgbRed: 0.105, green: 0.114, blue: 0.133, alpha: 1)
    ))
    static let sidebar = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.988, green: 0.990, blue: 0.997, alpha: 1),
        dark: NSColor(srgbRed: 0.137, green: 0.145, blue: 0.169, alpha: 1)
    ))
    static let card = Color(nsColor: .mirrorAdaptive(
        light: .white,
        dark: NSColor(srgbRed: 0.165, green: 0.176, blue: 0.204, alpha: 1)
    ))
    static let softFill = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.949, green: 0.957, blue: 0.973, alpha: 1),
        dark: NSColor(srgbRed: 0.196, green: 0.208, blue: 0.239, alpha: 1)
    ))
    static let stroke = Color(nsColor: .mirrorAdaptive(
        light: NSColor(white: 0, alpha: 0.07),
        dark: NSColor(white: 1, alpha: 0.10)
    ))
    static let switchOff = Color(nsColor: .mirrorAdaptive(
        light: NSColor(white: 0.78, alpha: 1),
        dark: NSColor(white: 0.32, alpha: 1)
    ))
    static let ink = Color(nsColor: .labelColor)
    static let subink = Color(nsColor: .secondaryLabelColor)
    static let faint = Color(nsColor: .tertiaryLabelColor)
    static let success = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.06, green: 0.60, blue: 0.35, alpha: 1),
        dark: NSColor(srgbRed: 0.30, green: 0.82, blue: 0.52, alpha: 1)
    ))
    static let warning = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.84, green: 0.53, blue: 0.04, alpha: 1),
        dark: NSColor(srgbRed: 0.98, green: 0.72, blue: 0.25, alpha: 1)
    ))
    static let danger = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.82, green: 0.23, blue: 0.20, alpha: 1),
        dark: NSColor(srgbRed: 0.97, green: 0.45, blue: 0.42, alpha: 1)
    ))

    /// 안내문에서 꼭 봐야 하는 주의 문구 (라이트·다크 모두 선명한 빨강).
    static let alert = Color(nsColor: .mirrorAdaptive(
        light: NSColor(srgbRed: 0.86, green: 0.16, blue: 0.14, alpha: 1),
        dark: NSColor(srgbRed: 1.00, green: 0.40, blue: 0.36, alpha: 1)
    ))

    static let monospaced = Font.system(size: 11.5, weight: .regular, design: .monospaced)
    static let monospacedSmall = Font.system(size: 10.5, weight: .regular, design: .monospaced)

    static func title(_ size: CGFloat = 26) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    static func heading(_ size: CGFloat = 14.5) -> Font {
        .system(size: size, weight: .semibold, design: .rounded)
    }

    static func body(_ size: CGFloat = 12.5) -> Font {
        .system(size: size, weight: .regular)
    }

    static func caption(_ size: CGFloat = 11.5) -> Font {
        .system(size: size, weight: .regular)
    }
}

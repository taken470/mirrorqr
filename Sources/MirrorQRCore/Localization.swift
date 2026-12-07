import Foundation

/// 앱이 말하는 언어. macOS 시스템 언어를 따른다 — 한국어면 한국어, 그 밖에는 영어.
public enum AppLanguage: String, CaseIterable, Identifiable, Equatable {
    case en
    case ko

    public var id: String { rawValue }

    /// 메뉴·화면 표기에 쓰는 이름 (그 언어로 적는다).
    public var displayName: String {
        switch self {
        case .en: return "English"
        case .ko: return "한국어"
        }
    }

    /// `Locale.preferredLanguages` 의 첫 항목으로 언어를 고른다.
    /// 한국어(`ko`, `ko-KR`, `ko_KR`)만 한국어로 보고 나머지는 영어(기본)로 본다.
    public static func detect(preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard let first = preferred.first?.lowercased(), !first.isEmpty else { return .en }
        let normalized = first.replacingOccurrences(of: "_", with: "-")
        return normalized.hasPrefix("ko") ? .ko : .en
    }
}

/// 화면에 나가는 모든 문장의 단일 출처.
///
/// 영어·한국어 두 문장을 함께 받아 지금 언어의 것을 돌려주므로, 문장 하나를 새로 넣을 때
/// 두 언어를 모두 적지 않으면 컴파일되지 않는다 (한쪽 언어가 조용히 빠지는 일이 없다).
/// `--selftest`·`--render-shots` 는 `setLanguage` 로 언어를 고정해 두 언어를 모두 점검한다.
public enum L10n {
    public private(set) static var language: AppLanguage = AppLanguage.detect()

    public static func setLanguage(_ language: AppLanguage) {
        self.language = language
    }

    public static var isKorean: Bool { language == .ko }

    /// 영어 · 한국어 중 지금 언어의 문장.
    public static func t(_ english: String, _ korean: String) -> String {
        language == .ko ? korean : english
    }

    /// 수량에 따라 달라지는 문장. (영어의 복수형을 지킨다)
    public static func count(_ value: Int, one english: String, many englishMany: String, korean: String) -> String {
        if language == .ko { return korean }
        return value == 1 ? english : englishMany
    }
}

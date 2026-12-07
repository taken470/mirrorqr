import Foundation

/// 이름을 바꾸기 전(DroidQR)에 저장해 둔 설정을 그대로 이어 쓴다.
///
/// 키 이름은 `mirrorqr.*` 로 새로 두되, 처음 실행할 때 옛 키(`droidqr.*`)와
/// 옛 번들 도메인(`kr.yeonhwa.droidqr`)에 남아 있는 값을 한 번만 복사한다.
/// 이미 새 키가 있으면 그 값을 이긴다(사용자가 최근에 바꾼 설정을 덮지 않는다).
public enum SettingsMigration {
    public static let prefix = "mirrorqr."
    public static let legacyKeyPrefix = "droidqr."
    public static let legacySuiteName = "kr.yeonhwa.droidqr"

    /// 옮겨야 하는 설정 이름 (접두사 제외).
    public static let keys = [
        "turnScreenOff",
        "alwaysOnTop",
        "stayAwake",
        "keyboardMode",
        "crispSmallWindow",
        "autoWireless",
        "autoASCIIInput",
        "lastDevice",
        "hasPairedBefore",
        "deviceBrand",
        "deviceBrandChosen"
    ]

    /// 옮긴 키 이름들을 돌려준다. 옮길 것이 없으면 빈 배열.
    @discardableResult
    public static func migrate(
        into defaults: UserDefaults,
        fromLegacySuite suiteName: String? = legacySuiteName
    ) -> [String] {
        var copied: [String] = []

        func copy(from source: UserDefaults) {
            for key in keys {
                let newKey = prefix + key
                guard defaults.object(forKey: newKey) == nil else { continue }
                guard let value = source.object(forKey: legacyKeyPrefix + key) else { continue }
                defaults.set(value, forKey: newKey)
                copied.append(newKey)
            }
        }

        copy(from: defaults)
        if let suiteName, let legacy = UserDefaults(suiteName: suiteName) {
            copy(from: legacy)
        }
        return copied
    }
}

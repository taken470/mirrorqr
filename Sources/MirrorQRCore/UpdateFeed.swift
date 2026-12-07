import Foundation

/// 업데이트 피드(`control.json`)를 두는 공개 주소.
///
/// 저장소 이름이 `droidqr` → `mirrorqr` 로 바뀌어도 GitHub 이 옛 주소를 새 주소로 넘겨 주므로
/// 두 주소를 차례로 시도한다 (앞 주소가 404·연결 실패면 다음 주소).
public enum UpdateChannel {
    public static let controlURLs: [String] = [
        "https://raw.githubusercontent.com/taken470/droidqr/main/control.json",
        "https://raw.githubusercontent.com/taken470/mirrorqr/main/control.json"
    ]

    /// 지금 쓰는 대표 주소 (안내·점검용).
    public static var controlURL: String { controlURLs[0] }
}

/// 지금 실행 중인 앱의 버전 한 벌. 피드와 견줄 때 쓴다.
public struct RunningVersion: Equatable {
    public var version: String
    public var build: String

    public init(version: String, build: String = "") {
        self.version = version
        self.build = build
    }

    public var description: String {
        build.isEmpty ? "v\(version)" : "v\(version) (\(build))"
    }
}

/// 저장소 루트의 `control.json` — 새 버전의 번호·내려받을 주소·검증값·릴리스 노트.
///
/// ```json
/// {
///   "version": "1.2.2",
///   "build": "6",
///   "url": "https://github.com/taken470/droidqr/releases/download/v1.2.2/MirrorQR-v1.2.2.zip",
///   "sha256": "…64자리…",
///   "notes": "…",
///   "release_url": "https://github.com/taken470/droidqr/releases/tag/v1.2.2"
/// }
/// ```
public struct UpdateFeed: Codable, Equatable {
    public var version: String
    public var build: String
    public var url: String
    public var sha256: String
    public var notes: String
    public var releaseURL: String

    enum CodingKeys: String, CodingKey {
        case version
        case build
        case url
        case sha256
        case notes
        case releaseURL = "release_url"
    }

    public init(
        version: String,
        build: String = "",
        url: String,
        sha256: String,
        notes: String = "",
        releaseURL: String = ""
    ) {
        self.version = version
        self.build = build
        self.url = url
        self.sha256 = sha256
        self.notes = notes
        self.releaseURL = releaseURL
    }

    /// 관대하게 읽는다 — `build` 는 숫자(6)로도 문자열("6")로도 적을 수 있고,
    /// `notes`·`release_url` 이 빠져도 된다. 형식은 `init(data:)` 에서 검사한다.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = UpdateFeed.text(container, .version)
        build = UpdateFeed.text(container, .build)
        url = UpdateFeed.text(container, .url)
        sha256 = UpdateFeed.text(container, .sha256)
        notes = UpdateFeed.text(container, .notes)
        releaseURL = UpdateFeed.text(container, .releaseURL)
    }

    /// 문자열 칸을 문자열·숫자 어느 쪽으로 적어도 읽는다.
    private static func text(_ container: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> String {
        if let value = try? container.decode(String.self, forKey: key) {
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let value = try? container.decode(Int.self, forKey: key) {
            return String(value)
        }
        return ""
    }

    /// 배포 피드로 쓸 수 있는지 검사한다.
    public init(data: Data) throws {
        let decoded = try JSONDecoder().decode(UpdateFeed.self, from: data)
        guard decoded.isUsable else { throw UpdateFeedError.invalid }
        self = decoded
    }

    /// 버전 번호가 있고, zip 주소가 https 이고, sha256 이 64자리 16진수여야 한다.
    public var isUsable: Bool {
        let trimmedVersion = version.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedVersion.isEmpty, trimmedVersion.contains(where: { $0.isNumber }) else { return false }
        guard url.lowercased().hasPrefix("https://"), URL(string: url) != nil else { return false }
        guard UpdateDigest.isSHA256Hex(sha256) else { return false }
        return true
    }

    public var zip: URL? { URL(string: url) }
    public var release: URL? {
        let trimmed = releaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return URL(string: trimmed)
    }

    public var shortNotes: String {
        notes.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 지금 쓰는 버전보다 새 버전인가 — 번호를 먼저 보고, 같으면 빌드 번호를 본다.
    public func isNewer(than running: RunningVersion) -> Bool {
        switch UpdateVersion.compare(version, running.version) {
        case .orderedDescending:
            return true
        case .orderedAscending:
            return false
        case .orderedSame:
            return UpdateVersion.number(build) > UpdateVersion.number(running.build)
        }
    }
}

public enum UpdateFeedError: Error, Equatable {
    case invalid
}

/// `1.0.0` · `v1.2.10` · `1.2.2-beta` 같은 버전 문자열 비교.
public enum UpdateVersion {
    /// 왼쪽이 작으면 `.orderedAscending`.
    public static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = components(lhs)
        let right = components(rhs)
        let count = max(left.count, right.count)
        for index in 0..<count {
            let l = index < left.count ? left[index] : 0
            let r = index < right.count ? right[index] : 0
            if l != r { return l < r ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }

    public static func isNewer(_ candidate: String, than current: String) -> Bool {
        compare(candidate, current) == .orderedDescending
    }

    /// `"6"` → 6, 비어 있거나 숫자가 아니면 0.
    public static func number(_ text: String) -> Int {
        Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    static func components(_ text: String) -> [Int] {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("v") || value.hasPrefix("V") { value.removeFirst() }
        return value.split(separator: ".", omittingEmptySubsequences: false).map { part in
            Int(part.prefix(while: { $0.isNumber })) ?? 0
        }
    }
}

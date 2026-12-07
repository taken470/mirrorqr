import Foundation

/// scrcpy 가 내보내는 경고·오류 줄을 화면에 보여 주기 위해 골라낸다.
///
/// scrcpy 는 표준 출력·표준 오류를 한 파일(`~/Library/Logs/MirrorQR/scrcpy.log`)에 남기고,
/// 키보드가 왜 안 들어가는지 같은 원인도 여기에 `WARN:` / `ERROR:` 로 적는다.
/// 그동안 앱 화면에는 아무것도 보이지 않아 사용자가 원인을 알 수 없었다.
public enum ScrcpyLog {
    public enum Severity: String, Equatable, Comparable {
        case warn = "WARN"
        case error = "ERROR"

        public static func < (lhs: Severity, rhs: Severity) -> Bool {
            lhs == .warn && rhs == .error
        }

        /// 화면에 붙는 짧은 표기.
        public var tag: String {
            switch self {
            case .warn: return L10n.t("Warning", "경고")
            case .error: return L10n.t("Error", "오류")
            }
        }
    }

    public struct Entry: Equatable, Identifiable {
        public let severity: Severity
        public let text: String

        public init(severity: Severity, text: String) {
            self.severity = severity
            self.text = text
        }

        public var id: String { "\(severity.rawValue)|\(text)" }
    }

    /// 한 줄이 경고·오류인지 보고, 맞으면 Severity 를 돌려준다.
    public static func severity(of line: String) -> Severity? {
        let upper = line.uppercased()
        if upper.contains("ERROR:") || upper.hasPrefix("ERROR ") || upper.contains("] ERROR") {
            return .error
        }
        if upper.contains("WARN:") || upper.hasPrefix("WARN ") || upper.contains("] WARN") {
            return .warn
        }
        return nil
    }

    /// 글 전체에서 경고·오류 줄만 뽑는다 (앞뒤 공백 정리, 같은 줄 중복 제거).
    public static func highlights(in text: String) -> [Entry] {
        var entries: [Entry] = []
        var seen = Set<String>()
        for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, let severity = severity(of: line) else { continue }
            let entry = Entry(severity: severity, text: line)
            guard !seen.contains(entry.id) else { continue }
            seen.insert(entry.id)
            entries.append(entry)
        }
        return entries
    }

    /// 로그 파일에서 아직 읽지 않은 뒷부분만 읽어 준다.
    /// scrcpy 가 파일을 새로 만들면(크기가 줄면) 처음부터 다시 읽는다.
    public struct Tail {
        public private(set) var offset: UInt64 = 0

        public init() {}

        public mutating func reset() {
            offset = 0
        }

        public mutating func readNew(from url: URL) -> String {
            guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
                  let size = attributes[.size] as? UInt64 else {
                return ""
            }
            if size < offset {
                offset = 0
            }
            guard size > offset else { return "" }
            guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
            defer { try? handle.close() }
            do {
                try handle.seek(toOffset: offset)
                let data = handle.readDataToEndOfFile()
                offset += UInt64(data.count)
                return String(data: data, encoding: .utf8) ?? ""
            } catch {
                return ""
            }
        }
    }

    /// 화면에 보여 줄 만큼만 남긴다 (최근 것이 아래).
    public static func trimmed(_ entries: [Entry], limit: Int = 40) -> [Entry] {
        guard entries.count > limit else { return entries }
        return Array(entries.suffix(limit))
    }
}

import Foundation

/// 셸 명령을 화면에 보여 주거나 클립보드에 복사할 때 쓰는 인용.
public enum ShellQuote {
    public static func quote(_ value: String) -> String {
        guard !value.isEmpty else { return "''" }
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_./=:@%+,")
        if value.unicodeScalars.allSatisfy({ safe.contains($0) }) {
            return value
        }
        return "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    public static func join(executable: String, arguments: [String]) -> String {
        ([quote(executable)] + arguments.map(quote)).joined(separator: " ")
    }
}
